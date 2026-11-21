-- 0573: UNILAV lette in automatico e «Rapporto di lavoro» nell'anagrafica e nel portale (richiesta del titolare, 21/11/2026):
-- «non una pagina della persona: i suoi UNILAV nell'anagrafica del dipendente, collegati al suo portale, così il dipendente vede assunzioni, rinnovi, cessazioni e i cedolini;
-- all'arrivo di un nuovo UNILAV la posizione del dipendente si aggiorna (da tirocinante a dipendente, a tempo indeterminato o altro contratto)».
-- Il testo delle ricevute «CO Campania» è già in documenti_testo (lettore dei documenti): qui si legge il CONTENUTO (mai il titolo del file), si registra in unilav_letti
-- e la vista anagrafica_collaboratori (che prende l'ultima comunicazione) aggiorna da sola il contratto. La cessazione si registra e si segnala, ma NON mette il dipendente tra i cessati da sola.

alter table public.unilav_letti
  add column if not exists documento_id uuid,
  add column if not exists dipendente_id uuid,
  add column if not exists codice_fiscale text,
  add column if not exists codice_comunicazione text,
  add column if not exists protocollo text,
  add column if not exists data_evento date,          -- data della trasformazione o della cessazione
  add column if not exists qualifica text,
  add column if not exists retribuzione_annua numeric,
  add column if not exists promotore text,            -- tirocini: ente promotore
  add column if not exists motivo text,               -- cessazione: motivo; trasformazione: tipo
  add column if not exists letto_da text,
  add column if not exists visto_il timestamptz;
create unique index if not exists unilav_letti_codice_uq on public.unilav_letti (codice_comunicazione) where codice_comunicazione is not null;
create index if not exists unilav_letti_dip on public.unilav_letti (dipendente_id);

-- Registro dei documenti già letti (un documento = una riga; due copie della stessa comunicazione non fanno due righe nello storico).
create table if not exists public.unilav_documenti (
  documento_id uuid primary key,
  unilav_id bigint,
  esito text not null,
  letto_il timestamptz not null default now()
);
alter table public.unilav_documenti enable row level security;
create policy lettura_ammessi on public.unilav_documenti for select to authenticated using ((select public.ammesso()));
grant select on public.unilav_documenti to authenticated;

-- Lettore: per ogni documento con testo «Comunicazione Obbligatoria Unificato UniLav» non ancora letto, estrae i campi e li registra.
create or replace function public.unilav_leggi_nuovi() returns integer
language plpgsql security definer set search_path = public as $$
declare r record; t text; v_tipo text; v_cf text; v_cogn text; v_nome text; v_nom text; v_dip uuid; v_id bigint; v_cod text; v_prot text;
  v_inizio date; v_fine date; v_evento date; v_invio date; v_tip text; v_orario text; v_ore text; v_lett text; v_qual text; v_retr numeric; v_prom text; v_motivo text; v_note text;
  n integer := 0;
  v_m text[];
begin
  for r in
    select d.id, x.testo from public.documenti d join public.documenti_testo x on x.documento_id = d.id
    where x.testo ~* 'Comunicazione Obbligatoria Unificato UniLav' and x.testo ~ 'Codice comunicazione'
      and not exists (select 1 from public.unilav_documenti k where k.documento_id = d.id)
    order by d.creato_il
  loop
    t := r.testo; v_note := null;
    v_cod := substring(t from 'Codice comunicazione\s+([0-9]+)');
    v_prot := substring(t from 'Numero Protocollo\s+([0-9]+)');
    v_tipo := case when t ~ 'Sezione [0-9.]+ - Cessazione' then 'cessazione'
                   when t ~ 'Sezione [0-9.]+ - Trasformazione' then 'trasformazione'
                   when t ~ 'Sezione [0-9.]+ - Proroga' then 'proroga'
                   when t ~ 'Sezione [0-9.]+ - Inizio' then 'assunzione' end;
    -- il lavoratore è il codice fiscale seguito subito da Cognome, Nome e Sesso (nelle ricevute c'è anche un altro «Cognome»: quello del legale rappresentante)
    v_m := regexp_match(t, 'Codice fiscale\s+([A-Z0-9]{16})\s+Cognome\s+(\S[^\n]*?)\s+Nome\s+(\S[^\n]*?)\s+Sesso');
    v_cf := v_m[1]; v_cogn := v_m[2]; v_nome := v_m[3];
    if v_tipo is null or v_cod is null or (v_cf is null and (v_cogn is null or v_nome is null)) then
      insert into public.unilav_documenti (documento_id, esito) values (r.id, 'non_riconosciuto: tipo, codice o lavoratore mancanti');
      continue;
    end if;
    v_nom := upper(btrim(coalesce(v_cogn, ''))) || ' ' || upper(btrim(coalesce(v_nome, '')));
    v_inizio := to_date(substring(t from 'Data inizio\s+([0-9]{2}/[0-9]{2}/[0-9]{4})'), 'DD/MM/YYYY');
    v_invio := to_date(substring(t from 'Data invio\s+([0-9]{2}/[0-9]{2}/[0-9]{4})'), 'DD/MM/YYYY');
    v_fine := case v_tipo when 'proroga' then to_date(substring(t from 'Data fine proroga\s+([0-9]{2}/[0-9]{2}/[0-9]{4})'), 'DD/MM/YYYY')
                          when 'assunzione' then to_date(substring(t from 'Data fine\s+([0-9]{2}/[0-9]{2}/[0-9]{4})'), 'DD/MM/YYYY') end;
    v_evento := case v_tipo when 'cessazione' then to_date(substring(t from 'Data cessazione\s+([0-9]{2}/[0-9]{2}/[0-9]{4})'), 'DD/MM/YYYY')
                            when 'trasformazione' then to_date(substring(t from 'Data trasformazione\s+([0-9]{2}/[0-9]{2}/[0-9]{4})'), 'DD/MM/YYYY') end;
    v_tip := lower(regexp_replace(substring(t from 'Tipologia contrattuale\s+[A-Z]\.[0-9]{2}\.[0-9]{2}\s*-\s*([^\n]+)'), '^LAVORO (A )?', '', 'i'));
    v_lett := substring(t from 'Tipo orario\s+([A-Z])\s*-');
    v_ore := substring(t from 'Ore settimanali medie\s+([0-9]+)');
    v_orario := case v_lett when 'F' then 'tempo pieno' when 'P' then 'part-time' || coalesce(' ' || v_ore || ' h', '') else null end;
    v_qual := btrim(substring(t from 'Qualifica professionale\s+([^\n]+)'));
    v_retr := nullif(substring(t from 'Retribuzione\s+([0-9]+)'), '')::numeric;
    v_prom := btrim(substring(t from 'CF soggetto promotore\s+[0-9A-Z]+\s+Denominazione\s+([^\n]+)'));
    v_motivo := case v_tipo when 'cessazione' then btrim(substring(t from 'Motivo cessazione\s+([^\n]+)'))
                            when 'trasformazione' then btrim(substring(t from 'Codice trasformazione\s+([^\n]+)')) end;
    if v_tipo in ('assunzione') and v_inizio is null then v_note := 'data di inizio non letta: da controllare'; end if;
    select id into v_dip from public.dipendenti where (v_cf is not null and upper(codice_fiscale) = v_cf) or upper(nominativo) = v_nom order by (upper(codice_fiscale) = v_cf) desc nulls last limit 1;
    -- Già registrata (stessa comunicazione letta da un'altra copia del PDF)?
    select id into v_id from public.unilav_letti where codice_comunicazione = v_cod;
    if v_id is null then
      -- Riga inserita a mano in passato: stessa persona, stesso tipo, stessa data di inizio.
      select id into v_id from public.unilav_letti
      where codice_comunicazione is null and upper(nominativo) = v_nom and documento = v_tipo and data_inizio is not distinct from v_inizio order by id limit 1;
      if v_id is not null then
        update public.unilav_letti set documento_id = r.id, dipendente_id = v_dip, codice_fiscale = v_cf, codice_comunicazione = v_cod, protocollo = v_prot,
          data_evento = v_evento, qualifica = v_qual, retribuzione_annua = v_retr, promotore = v_prom, motivo = v_motivo, letto_da = 'lettore automatico (collegata a riga già presente)'
        where id = v_id;
        insert into public.unilav_documenti (documento_id, unilav_id, esito) values (r.id, v_id, 'collegata a riga già presente');
      else
        insert into public.unilav_letti (nominativo, documento, data_inizio, data_fine, tipologia, orario, data_invio, nota, documento_id, dipendente_id, codice_fiscale,
          codice_comunicazione, protocollo, data_evento, qualifica, retribuzione_annua, promotore, motivo, letto_da, visto_il)
        values (v_nom, v_tipo, v_inizio, v_fine, v_tip, v_orario, v_invio, v_note, r.id, v_dip, v_cf, v_cod, v_prot, v_evento, v_qual, v_retr, v_prom, v_motivo, 'lettore automatico',
                case when v_invio is not null and v_invio < current_date - 14 then now() end)
        returning id into v_id;
        insert into public.unilav_documenti (documento_id, unilav_id, esito) values (r.id, v_id, 'registrata');
        n := n + 1;
      end if;
    else
      insert into public.unilav_documenti (documento_id, unilav_id, esito) values (r.id, v_id, 'copia della stessa comunicazione');
    end if;
  end loop;
  return n;
end $$;
revoke execute on function public.unilav_leggi_nuovi() from public, anon, authenticated;
grant execute on function public.unilav_leggi_nuovi() to service_role;

-- Storico del rapporto di una persona (UNILAV + periodi documentati a mano, come il tirocinio): usato dall'anagrafica e dal portale.
-- Senza importi: la retribuzione non si mostra.
create or replace function public.rapporto_eventi(p_dip uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  with d as (select id, upper(nominativo) as nom from public.dipendenti where id = p_dip),
  u as (
    select jsonb_build_object('fonte', 'UNILAV', 'tipo', x.documento, 'dal', x.data_inizio, 'al', x.data_fine, 'data_evento', x.data_evento, 'tipologia', x.tipologia, 'orario', x.orario,
             'qualifica', x.qualifica, 'promotore', x.promotore, 'motivo', x.motivo, 'inviata_il', x.data_invio, 'nuova', x.visto_il is null, 'documento_id', x.documento_id, 'id', x.id) as e,
           coalesce(x.data_evento, x.data_inizio, x.data_invio) as ord
    from public.unilav_letti x, d where x.dipendente_id = d.id or (x.dipendente_id is null and upper(x.nominativo) = d.nom)
  ),
  p as (
    select jsonb_build_object('fonte', 'periodo documentato', 'tipo', rp.tipo, 'dal', rp.dal, 'al', rp.al, 'tipologia', rp.tipo, 'promotore', rp.ente_promotore, 'nota', rp.nota) as e,
           coalesce(rp.dal, current_date) as ord
    from public.rapporti_periodi rp, d where upper(rp.nominativo) = d.nom
      and not exists (select 1 from public.unilav_letti x where (x.dipendente_id = d.id or upper(x.nominativo) = d.nom) and x.documento = 'assunzione' and x.data_inizio = rp.dal)
  )
  select coalesce(jsonb_agg(e order by ord desc), '[]'::jsonb) from (select e, ord from u union all select e, ord from p) z
$$;
revoke execute on function public.rapporto_eventi(uuid) from public, anon, authenticated;
grant execute on function public.rapporto_eventi(uuid) to service_role;

-- Per il gestionale (utenti ammessi): con la retribuzione annua e il numero del documento.
create or replace function public.dipendente_rapporto(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  return public.rapporto_eventi(p_id);
end $$;
grant execute on function public.dipendente_rapporto(uuid) to authenticated;

-- «Visto»: toglie l'etichetta «nuova» dalle comunicazioni di una persona.
create or replace function public.dipendente_unilav_visto(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  update public.unilav_letti set visto_il = now() where visto_il is null and (dipendente_id = p_id or (dipendente_id is null and upper(nominativo) = (select upper(nominativo) from public.dipendenti where id = p_id)));
end $$;
grant execute on function public.dipendente_unilav_visto(uuid) to authenticated;

-- Portale: aggiunge 'rapporto' (assunzione, proroghe, trasformazioni, cessazione, tirocinio) ai dati del dipendente (stessa funzione di prima + una chiave).
create or replace function public.portale_dati(p_token text) returns jsonb
language plpgsql security definer set search_path to '' as $$
declare v uuid; r jsonb;
begin
  v := public.portale_sessione(p_token);
  select jsonb_build_object(
    'nome', (select nominativo from public.dipendenti where id = v),
    'sede_configurata', exists (select 1 from public.sedi where attiva and lat is not null and lon is not null),
    'turni', coalesce((select jsonb_agg(jsonb_build_object('data', t.data, 'turno', ti.nome, 'inizio', ti.inizio, 'fine', ti.fine, 'per', sd.nominativo) order by t.data)
                         from public.turni t join public.turni_tipi ti on ti.id = t.tipo_id left join public.dipendenti sd on sd.id = t.sostituisce_id
                        where t.dipendente_id = v and t.data >= current_date and t.data < current_date + 15), '[]'::jsonb),
    'timbrature', coalesce((select jsonb_agg(jsonb_build_object('momento', x.momento, 'tipo', x.tipo, 'fuori_raggio', x.fuori_raggio) order by x.momento desc)
                              from (select momento, tipo, fuori_raggio from public.timbrature where dipendente_id = v and not annullata and momento > now() - interval '7 days' order by momento desc limit 30) x), '[]'::jsonb),
    'richieste', coalesce((select jsonb_agg(jsonb_build_object('tipo', q.tipo, 'dal', q.dal, 'al', q.al, 'stato', q.stato, 'nota', q.nota_decisione) order by q.creata_il desc)
                             from (select tipo, dal, al, stato, nota_decisione, creata_il from public.richieste_assenza where dipendente_id = v order by creata_il desc limit 20) q), '[]'::jsonb),
    'cedolini', coalesce((select jsonb_agg(jsonb_build_object('documento_id', c.documento_id, 'anno', c.anno, 'mese', c.mese, 'tipo', c.tipo, 'netto', c.netto) order by c.anno desc, c.mese desc)
                            from (select ce.documento_id, ce.anno, ce.mese, ce.tipo, ce.netto from public.cedolini ce join public.dipendenti d on d.codice_fiscale = ce.codice_fiscale and d.id = v where ce.documento_id is not null order by ce.anno desc, ce.mese desc limit 36) c), '[]'::jsonb),
    'documenti', coalesce((select jsonb_agg(jsonb_build_object('documento_id', x.id, 'gruppo', x.gruppo, 'nome', x.nome_file, 'anno', x.anno_riferimento) order by x.gruppo, x.creato_il desc)
                             from (select d.id, d.nome_file, d.anno_riferimento, d.creato_il,
                                          case when d.categoria = 'Personale - certificazioni uniche' then 'CU'
                                               when d.categoria = 'Personale - comunicazioni obbligatorie' then 'Comunicazioni obbligatorie (Unilav)'
                                               when d.categoria = 'Personale - contratti' then 'Contratti'
                                               when d.categoria = 'Personale - dichiarazioni dei dipendenti' then 'Dimissioni e dichiarazioni'
                                               when d.categoria in ('Personale - formazione', 'Formazione 4.0', 'Fondo nuove competenze', 'Tirocini') then 'Formazione e attestati'
                                               when d.categoria = 'Personale - presenze' then 'Fogli presenze' end as gruppo
                                     from public.documenti_persone dp join public.documenti d on d.id = dp.documento_id
                                    where dp.dipendente_id = v and not dp.multipla and dp.fonte = 'codice fiscale nel testo') x
                            where x.gruppo is not null), '[]'::jsonb),
    'rapporto', (select coalesce(jsonb_agg(e - 'id' - 'nuova' - 'motivo' - 'nota'), '[]'::jsonb) from jsonb_array_elements(public.rapporto_eventi(v)) e)) into r;
  return r;
end $$;

-- Anagrafica: conta le comunicazioni UNILAV ancora da vedere (colonna in fondo; il resto della vista non cambia).
create or replace view public.anagrafica_collaboratori as
 WITH letto AS (
         SELECT DISTINCT ON ((upper(u.nominativo))) upper(u.nominativo) AS nom,
            u.tipologia,
            u.orario,
            u.data_fine,
            u.documento
           FROM unilav_letti u
          WHERE (u.documento = ANY (ARRAY['assunzione'::text, 'proroga'::text, 'trasformazione'::text]))
          ORDER BY (upper(u.nominativo)), u.data_invio DESC NULLS LAST, u.data_inizio DESC NULLS LAST
        )
 SELECT d.id,
    d.nominativo,
    d.codice_fiscale,
    d.attivo,
    d.origine,
    d.ruolo,
    COALESCE(d.contratto_manuale, l.tipologia) AS contratto,
        CASE
            WHEN (d.contratto_manuale IS NOT NULL) THEN COALESCE(d.contratto_fonte, 'inserito a mano'::text)
            WHEN (l.tipologia IS NOT NULL) THEN (('comunicazione obbligatoria ('::text || l.documento) || ')'::text)
            ELSE NULL::text
        END AS contratto_fonte,
        CASE
            WHEN (d.contratto_manuale IS NULL) THEN l.orario
            ELSE NULL::text
        END AS orario,
        CASE
            WHEN ((d.contratto_manuale IS NULL) AND d.attivo AND (l.data_fine IS NOT NULL) AND (l.data_fine < CURRENT_DATE)) THEN l.data_fine
            ELSE NULL::date
        END AS contratto_scaduto_il,
    COALESCE(d.assunzione_manuale, r.assunzione) AS assunzione,
        CASE
            WHEN (NOT d.attivo) THEN COALESCE(d.cessazione_manuale, r.cessazione)
            ELSE NULL::date
        END AS cessazione,
    r.ultimo_cedolino,
    (d.pin_hash IS NOT NULL) AS pin_impostato,
    d.pin_impostato_il,
    (SELECT count(*) FROM unilav_letti x WHERE x.visto_il IS NULL AND (x.dipendente_id = d.id OR (x.dipendente_id IS NULL AND upper(x.nominativo) = upper(d.nominativo)))) AS unilav_da_vedere
   FROM ((dipendenti d
     LEFT JOIN rapporti_lavoro r ON ((upper(r.nominativo) = upper(d.nominativo))))
     LEFT JOIN letto l ON ((l.nom = upper(d.nominativo))))
  WHERE ammesso();
grant select on public.anagrafica_collaboratori to authenticated;
