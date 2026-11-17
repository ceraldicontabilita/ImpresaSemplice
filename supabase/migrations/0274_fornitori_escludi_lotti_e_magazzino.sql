-- 0274: due scelte distinte sul fornitore, come nel vecchio gestionale (17/11/2026, su richiesta del titolare):
--  * «Escludi da Lotti»: i prodotti del fornitore non entrano in Lotti (coda da associare, proposte, dizionario) = lotti_fornitori.stato 'non_merce';
--  * «Escludi dal magazzino»: la merce del fornitore non entra nel magazzino (giacenze, FIFO, scarichi) = fornitori_anagrafica.escluso_magazzino.
-- Prima le due scelte erano legate: la scheda scriveva una sola cosa e l'altra la seguiva. Ora sono indipendenti, con motivo, data, chi e storico.
-- Escludere o includere non cancella niente: le fatture restano contabili, i lotti e gli articoli già creati restano dove sono.
-- Un fornitore escluso da Lotti è anche fuori dal magazzino (il magazzino parte dai fornitori di merce). Nessuna parola di cancellazione.

alter table public.lotti_fornitori add column if not exists motivo_esclusione text;
alter table public.lotti_fornitori add column if not exists motivo_magazzino text;
alter table public.lotti_fornitori add column if not exists magazzino_deciso_il timestamptz;
alter table public.lotti_fornitori add column if not exists magazzino_deciso_da text;

create table if not exists public.fornitori_esclusioni_storico (
  id bigint generated always as identity primary key,
  soggetto_id uuid not null,
  scelta text not null check (scelta in ('lotti', 'magazzino')),
  escluso boolean,
  motivo text,
  deciso_da text,
  deciso_il timestamptz not null default now()
);
create index if not exists fornitori_esclusioni_storico_soggetto on public.fornitori_esclusioni_storico (soggetto_id, deciso_il desc);
alter table public.fornitori_esclusioni_storico enable row level security;
do $p$ begin
  if not exists (select 1 from pg_policy where polrelid = 'public.fornitori_esclusioni_storico'::regclass and polname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.fornitori_esclusioni_storico for select using ((select public.ammesso()));
  end if;
end $p$;

-- Scelta unica dalla scheda fornitore: stato per Lotti (merce / non_merce / da_decidere), escludi dal magazzino (vero / falso), motivo.
create or replace function public.fornitore_esclusioni_salva(p_soggetto uuid, p_lotti_stato text, p_escludi_magazzino boolean, p_motivo text default null)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare v_prima text; v_mag_prima boolean; v_mag boolean;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_lotti_stato not in ('merce', 'non_merce', 'da_decidere') then raise exception 'stato per Lotti non valido'; end if;
  perform public.fornitore_assicura(p_soggetto);
  select stato into v_prima from public.lotti_fornitori where soggetto_id = p_soggetto;
  select escluso_magazzino into v_mag_prima from public.fornitori_anagrafica where soggetto_id = p_soggetto;
  -- un fornitore fuori da Lotti è anche fuori dal magazzino
  v_mag := case when p_lotti_stato = 'non_merce' then true else p_escludi_magazzino end;
  if v_prima is distinct from p_lotti_stato then
    update public.lotti_fornitori set stato = p_lotti_stato, deciso_il = now(), deciso_da = auth.jwt()->>'email',
           motivo_esclusione = case when p_lotti_stato = 'non_merce' then nullif(btrim(p_motivo), '') else null end
     where soggetto_id = p_soggetto;
    insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
    values (p_soggetto, 'lotti', case p_lotti_stato when 'non_merce' then true when 'merce' then false else null end, nullif(btrim(p_motivo), ''), auth.jwt()->>'email');
  elsif p_lotti_stato = 'non_merce' and nullif(btrim(p_motivo), '') is not null then
    update public.lotti_fornitori set motivo_esclusione = btrim(p_motivo) where soggetto_id = p_soggetto;
  end if;
  if v_mag_prima is distinct from v_mag then
    update public.fornitori_anagrafica set escluso_magazzino = v_mag, aggiornato_il = now(), aggiornato_da = auth.jwt()->>'email' where soggetto_id = p_soggetto;
    update public.lotti_fornitori set magazzino_deciso_il = now(), magazzino_deciso_da = auth.jwt()->>'email',
           motivo_magazzino = case when v_mag then nullif(btrim(p_motivo), '') else null end
     where soggetto_id = p_soggetto;
    insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, motivo, deciso_da)
    values (p_soggetto, 'magazzino', v_mag, nullif(btrim(p_motivo), ''), auth.jwt()->>'email');
  end if;
end $function$;

-- La scheda non lega più le due scelte: escluso_magazzino scritto da fornitore_salva non cambia lo stato per Lotti.
create or replace function public.fornitore_salva(p_soggetto uuid, p_campi jsonb)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare k text; v_na text[];
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  perform public.fornitore_assicura(p_soggetto);
  foreach k in array array['email','pec','agente_email','email_ordini'] loop
    if p_campi ? k and nullif(btrim(p_campi->>k), '') is not null and (p_campi->>k) !~ '^[^\s@,;]+@[^\s@,;]+\.[^\s@,;]+$' then
      raise exception 'indirizzo non valido (%): scrivi un solo indirizzo email', k;
    end if;
  end loop;
  if p_campi ? 'metodo' and nullif(p_campi->>'metodo', '') is not null and (p_campi->>'metodo') not in ('cassa','banca','misto','non si paga') then
    raise exception 'modalità di pagamento non valida';
  end if;
  if p_campi ? 'non_applicabile' then
    select coalesce(array_agg(x), '{}') into v_na from jsonb_array_elements_text(p_campi->'non_applicabile') x
     where x in ('email','pec','telefono','agente','email_agente','email_ordini');
  end if;
  update public.fornitori_anagrafica set
    email = case when p_campi ? 'email' then nullif(btrim(p_campi->>'email'), '') else email end,
    pec = case when p_campi ? 'pec' then nullif(btrim(p_campi->>'pec'), '') else pec end,
    telefono = case when p_campi ? 'telefono' then nullif(btrim(p_campi->>'telefono'), '') else telefono end,
    agente_nome = case when p_campi ? 'agente_nome' then nullif(btrim(p_campi->>'agente_nome'), '') else agente_nome end,
    agente_telefono = case when p_campi ? 'agente_telefono' then nullif(btrim(p_campi->>'agente_telefono'), '') else agente_telefono end,
    agente_email = case when p_campi ? 'agente_email' then nullif(btrim(p_campi->>'agente_email'), '') else agente_email end,
    email_ordini = case when p_campi ? 'email_ordini' then nullif(btrim(p_campi->>'email_ordini'), '') else email_ordini end,
    iban = case when p_campi ? 'iban' then nullif(upper(replace(p_campi->>'iban', ' ', '')), '') else iban end,
    metodo = case when p_campi ? 'metodo' then nullif(p_campi->>'metodo', '') else metodo end,
    cessato = case when p_campi ? 'cessato' then (p_campi->>'cessato')::boolean else cessato end,
    non_applicabile = case when p_campi ? 'non_applicabile' then v_na else non_applicabile end,
    aggiornato_il = now(), aggiornato_da = auth.jwt()->>'email'
  where soggetto_id = p_soggetto;
end $function$;

-- Il magazzino non vede la merce dei fornitori esclusi dal magazzino.
create or replace view public.magazzino_lotti with (security_invoker = true) as
 SELECT fr.id AS riga_id,
    f.id AS fattura_id,
    f.numero,
    f.data AS data_fattura,
    s.id AS soggetto_id,
    s.denominazione AS fornitore,
    btrim(regexp_replace(fr.descrizione, '\s+'::text, ' '::text, 'g'::text)) AS descrizione,
    nn.id AS nome_nostro_id,
    nn.nome AS nome_nostro,
    lotti_codice_fornitore(fr.descrizione) AS lotto_fornitore,
    (((f.numero || ' · '::text) || to_char(f.data::timestamp with time zone, 'DD/MM/YYYY'::text)) || ' · '::text) || s.denominazione AS lotto,
    fr.quantita AS carico,
    e.u AS unita,
    COALESCE(m.scaricato, 0::numeric) AS scaricato,
    fr.quantita - COALESCE(m.scaricato, 0::numeric) AS giacenza,
    (lotto_base(fr.descrizione, e.u, 'pezzi'::text) ->> 'base'::text)::numeric AS pezzi_per_unita,
    (fr.quantita - COALESCE(m.scaricato, 0::numeric)) * ((lotto_base(fr.descrizione, e.u, 'pezzi'::text) ->> 'base'::text)::numeric) AS pezzi_giacenza
   FROM fatture_righe fr
     CROSS JOIN LATERAL ( SELECT unita_dedotta(fr.descrizione, fr.unita_misura, fr.quantita) AS u) e
     JOIN fatture f ON f.id = fr.fattura_id
     JOIN soggetti s ON s.id = f.soggetto_id
     JOIN lotti_fornitori lf ON lf.soggetto_id = f.soggetto_id AND lf.stato = 'merce'::text
     LEFT JOIN fornitori_anagrafica fa ON fa.soggetto_id = f.soggetto_id
     LEFT JOIN articoli_fornitore af ON af.soggetto_id = f.soggetto_id AND af.chiave = lotti_chiave(fr.descrizione)
     LEFT JOIN nomi_nostri nn ON nn.id = af.nome_nostro_id
     LEFT JOIN ( SELECT magazzino_movimenti.riga_id,
            sum(
                CASE
                    WHEN magazzino_movimenti.tipo = 'storno'::text THEN - magazzino_movimenti.quantita
                    ELSE magazzino_movimenti.quantita
                END) AS scaricato
           FROM magazzino_movimenti
          GROUP BY magazzino_movimenti.riga_id) m ON m.riga_id = fr.id
  WHERE f.verso = 'ricevuta'::text AND f.data >= '2026-09-01'::date AND NOT COALESCE(f.nota_credito, false) AND COALESCE(fr.prezzo_totale, 0::numeric) <> 0::numeric AND COALESCE(fr.quantita, 0::numeric) > 0::numeric AND COALESCE(af.stato, 'da_associare'::text) <> 'escluso'::text
    AND COALESCE(fa.escluso_magazzino, false) = false;

-- Sulla scheda: motivo e data delle due scelte (colonne in fondo, le altre non cambiano).
create or replace view public.fornitori_scheda with (security_invoker = true) as
 SELECT a.soggetto_id,
    a.chiave,
    s.denominazione,
    a.partita_iva,
    a.codice_fiscale,
    a.email,
    a.pec,
    a.telefono,
    a.agente_nome,
    a.agente_telefono,
    a.agente_email,
    a.email_ordini,
    a.iban,
    a.metodo,
    a.escluso_magazzino,
    COALESCE(a.cessato, false) AS cessato,
    a.non_applicabile,
    a.origine,
    a.aggiornato_il,
    lf.stato AS lotti_stato,
    ( SELECT max(f.data) AS max
           FROM fatture f
          WHERE f.soggetto_id = a.soggetto_id AND f.verso = 'ricevuta'::text) AS ultima_fattura,
    ( SELECT count(*) AS count
           FROM fatture f
          WHERE f.soggetto_id = a.soggetto_id AND f.verso = 'ricevuta'::text) AS n_fatture,
    array_remove(ARRAY[
        CASE
            WHEN NULLIF(btrim(COALESCE(a.email, ''::text)), ''::text) IS NULL AND NOT ('email'::text = ANY (a.non_applicabile)) THEN 'email'::text
            ELSE NULL::text
        END,
        CASE
            WHEN NULLIF(btrim(COALESCE(a.pec, ''::text)), ''::text) IS NULL AND NOT ('pec'::text = ANY (a.non_applicabile)) THEN 'PEC'::text
            ELSE NULL::text
        END,
        CASE
            WHEN NULLIF(btrim(COALESCE(a.telefono, ''::text)), ''::text) IS NULL AND NOT ('telefono'::text = ANY (a.non_applicabile)) THEN 'telefono'::text
            ELSE NULL::text
        END,
        CASE
            WHEN NULLIF(btrim(COALESCE(a.agente_nome, ''::text)), ''::text) IS NULL AND NOT ('agente'::text = ANY (a.non_applicabile)) THEN 'agente'::text
            ELSE NULL::text
        END,
        CASE
            WHEN NULLIF(btrim(COALESCE(a.agente_email, ''::text)), ''::text) IS NULL AND NOT ('email_agente'::text = ANY (a.non_applicabile)) AND NOT ('agente'::text = ANY (a.non_applicabile)) THEN 'email agente'::text
            ELSE NULL::text
        END,
        CASE
            WHEN NULLIF(btrim(COALESCE(a.email_ordini, ''::text)), ''::text) IS NULL AND NOT ('email_ordini'::text = ANY (a.non_applicabile)) THEN 'email per gli ordini'::text
            ELSE NULL::text
        END,
        CASE
            WHEN a.metodo IS NULL THEN 'modalità di pagamento'::text
            ELSE NULL::text
        END], NULL::text) AS mancanti,
    lf.motivo_esclusione,
    lf.motivo_magazzino,
    lf.deciso_il AS lotti_deciso_il,
    lf.magazzino_deciso_il
   FROM fornitori_anagrafica a
     JOIN soggetti s ON s.id = a.soggetto_id
     LEFT JOIN lotti_fornitori lf ON lf.soggetto_id = a.soggetto_id;

-- I pulsanti della pagina Associa › Fornitori (Merce / Non è merce / Da decidere) toccano solo la scelta per Lotti: «Merce» non rimette il fornitore nel magazzino se era stato escluso a parte.
create or replace function public.lotti_segna_fornitore(p_soggetto uuid, p_stato text)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  if p_stato not in ('da_decidere', 'merce', 'non_merce') then raise exception 'stato non valido'; end if;
  perform public.fornitore_assicura(p_soggetto);
  update public.lotti_fornitori set stato = p_stato, deciso_il = now(), deciso_da = auth.jwt()->>'email' where soggetto_id = p_soggetto;
  insert into public.fornitori_esclusioni_storico (soggetto_id, scelta, escluso, deciso_da)
  values (p_soggetto, 'lotti', case p_stato when 'non_merce' then true when 'merce' then false else null end, auth.jwt()->>'email');
  update public.fornitori_anagrafica set escluso_magazzino = case p_stato when 'non_merce' then true when 'merce' then coalesce(escluso_magazzino, false) else escluso_magazzino end,
         aggiornato_il = now(), aggiornato_da = auth.jwt()->>'email'
   where soggetto_id = p_soggetto;
end $function$;
