-- Fatture estere: autofattura, ritardo e ravvedimento proposto (titolare, 08/12/2026).
-- Il gestionale legge la posta, registra la fattura estera, aspetta l'autofattura (TD17/TD18/TD19, emessa su Aruba),
-- avvisa se manca e, se è in ritardo, propone il ravvedimento con F24. Non emette autofatture e non paga F24.
-- Norma: art. 6, comma 9-bis, primo periodo, D.Lgs. 471/1997 (D.Lgs. 87/2024: sanzione fissa da 500 a 10.000 euro,
-- violazioni dal 01/09/2024), riduzioni dell'art. 13 D.Lgs. 472/1997, codice tributo 8911.

-- 1. Il lettore registra solo fatture dal 2026 (i registri anteriori sono stati tolti il 27/11/2026).
alter table public.fatture_estere_scartate add column if not exists motivo text;

-- 2. L'autofattura collegata alla fattura estera. Fonte: XML dello SdI (tabella fatture) o dichiarazione del titolare.
insert into public.albero_tabelle (tabella, ramo, ruolo, nota)
values ('fatture_estere_autofatture', 'Fatture', 'legame', 'autofattura TD17/TD18/TD19 che integra una fattura estera, con data di invio allo SdI')
on conflict (tabella) do nothing;
insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione, nota) values
  ('fatture_estere_autofatture', 'fattura_estera_id', 'fatture_estere', 'documento_id', 'chiave esterna', 'la fattura estera integrata'),
  ('fatture_estere_autofatture', 'fattura_id', 'fatture', 'id', 'chiave esterna', 'XML dell''autofattura arrivato dallo SdI, se c''è')
on conflict do nothing;
create table if not exists public.fatture_estere_autofatture (
  id bigint generated always as identity primary key,
  fattura_estera_id uuid not null references public.fatture_estere(documento_id),
  numero text not null check (btrim(numero) <> ''),
  data_documento date not null,
  inviata_il date not null,
  tipo_documento text check (tipo_documento in ('TD17', 'TD18', 'TD19')),
  fonte text not null check (fonte in ('xml_sdi', 'dichiarazione')),
  fattura_id uuid references public.fatture(id),
  dichiarato_da text,
  nota text,
  creato_il timestamptz not null default now(),
  rimosso_il timestamptz,
  rimosso_motivo text,
  check (inviata_il >= data_documento),
  check ((rimosso_il is null) = (rimosso_motivo is null))
);
create unique index if not exists fatture_estere_autofatture_attiva
  on public.fatture_estere_autofatture (fattura_estera_id) where rimosso_il is null;
alter table public.fatture_estere_autofatture enable row level security;
drop policy if exists lettura_ammessi on public.fatture_estere_autofatture;
create policy lettura_ammessi on public.fatture_estere_autofatture for select to authenticated using ((select public.ammesso()));
grant select on public.fatture_estere_autofatture to authenticated;
comment on table public.fatture_estere_autofatture is
  'Autofattura (TD17/TD18/TD19) che integra una fattura estera. inviata_il = trasmissione allo SdI: decide se è nei termini. Una riga rimossa resta come storia.';

-- 3. Registrare o togliere l'autofattura (titolare). Togliere non cancella: segna la riga come rimossa.
create or replace function public.fattura_estera_registra_autofattura(
  p_fattura uuid, p_numero text, p_data date, p_inviata_il date default null,
  p_tipo text default null, p_fattura_xml uuid default null, p_nota text default null)
returns bigint
language plpgsql security definer set search_path to ''
as $function$
declare v_id bigint; v_oggi date := (now() at time zone 'Europe/Rome')::date;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  if not exists (select 1 from public.fatture_estere where documento_id = p_fattura) then
    raise exception 'fattura estera non trovata' using errcode = 'P0002'; end if;
  if p_numero is null or btrim(p_numero) = '' then raise exception 'numero dell''autofattura mancante' using errcode = '22023'; end if;
  if p_data is null or p_data > v_oggi or coalesce(p_inviata_il, p_data) > v_oggi then
    raise exception 'data mancante o futura' using errcode = '22023'; end if;
  if coalesce(p_inviata_il, p_data) < p_data then raise exception 'invio anteriore alla data del documento' using errcode = '22023'; end if;
  if p_tipo is not null and p_tipo not in ('TD17', 'TD18', 'TD19') then raise exception 'tipo documento non ammesso' using errcode = '22023'; end if;
  if p_fattura_xml is not null and not exists (select 1 from public.fatture where id = p_fattura_xml and tipo_documento in ('TD17', 'TD18', 'TD19')) then
    raise exception 'XML dello SdI non trovato o non è un''autofattura' using errcode = 'P0002'; end if;
  perform pg_advisory_xact_lock(hashtextextended('autofattura:' || p_fattura::text, 0));
  if exists (select 1 from public.fatture_estere_autofatture where fattura_estera_id = p_fattura and rimosso_il is null) then
    raise exception 'autofattura già registrata per questa fattura: toglierla prima' using errcode = '23505'; end if;
  insert into public.fatture_estere_autofatture (fattura_estera_id, numero, data_documento, inviata_il, tipo_documento, fonte, fattura_id, dichiarato_da, nota)
  values (p_fattura, btrim(p_numero), p_data, coalesce(p_inviata_il, p_data), p_tipo,
          case when p_fattura_xml is null then 'dichiarazione' else 'xml_sdi' end, p_fattura_xml,
          coalesce(auth.jwt()->>'email', current_user), nullif(btrim(coalesce(p_nota, '')), ''))
  returning id into v_id;
  perform public.avvisi_fatture_estere();
  return v_id;
end $function$;

create or replace function public.fattura_estera_togli_autofattura(p_fattura uuid, p_motivo text)
returns integer
language plpgsql security definer set search_path to ''
as $function$
declare n int;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_motivo is null or btrim(p_motivo) = '' then raise exception 'motivo mancante' using errcode = '22023'; end if;
  update public.fatture_estere_autofatture set rimosso_il = now(),
    rimosso_motivo = btrim(p_motivo) || ' (' || coalesce(auth.jwt()->>'email', current_user) || ')'
  where fattura_estera_id = p_fattura and rimosso_il is null;
  get diagnostics n = row_count;
  if n > 0 then perform public.avvisi_fatture_estere(); end if;
  return n;
end $function$;

-- Decisione del titolare: autofattura non dovuta (per esempio spesa personale pagata con carta personale).
alter table public.fatture_estere add column if not exists autofattura_non_dovuta text;
comment on column public.fatture_estere.autofattura_non_dovuta is
  'Decisione del titolare: autofattura non dovuta, con motivo, autore e data. Vuoto = dovuta.';

create or replace function public.fattura_estera_autofattura_non_dovuta(p_fattura uuid, p_motivo text)
returns integer
language plpgsql security definer set search_path to ''
as $function$
declare n int;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  update public.fatture_estere set autofattura_non_dovuta = case when p_motivo is null or btrim(p_motivo) = '' then null
    else btrim(p_motivo) || ' (' || coalesce(auth.jwt()->>'email', current_user) || ', '
         || to_char((now() at time zone 'Europe/Rome')::date, 'DD/MM/YYYY') || ')' end
  where documento_id = p_fattura;
  get diagnostics n = row_count;
  if n = 0 then raise exception 'fattura estera non trovata' using errcode = 'P0002'; end if;
  perform public.avvisi_fatture_estere();
  return n;
end $function$;
revoke all on function public.fattura_estera_autofattura_non_dovuta(uuid, text) from public, anon;
grant execute on function public.fattura_estera_autofattura_non_dovuta(uuid, text) to authenticated;

revoke all on function public.fattura_estera_registra_autofattura(uuid, text, date, date, text, uuid, text) from public, anon;
revoke all on function public.fattura_estera_togli_autofattura(uuid, text) from public, anon;
grant execute on function public.fattura_estera_registra_autofattura(uuid, text, date, date, text, uuid, text) to authenticated;
grant execute on function public.fattura_estera_togli_autofattura(uuid, text) to authenticated;

-- 4. Stato dell'autofattura per ogni fattura estera.
create or replace view public.fatture_estere_autofattura_controllo with (security_invoker = true) as
with oggi as (select (now() at time zone 'Europe/Rome')::date as d)
select f.documento_id, f.fornitore, f.paese, f.id_iva, f.soggetto_id, f.numero, f.data, f.valuta, f.totale,
       f.data_ricezione, f.scadenza_integrazione, f.tipo_proposto, f.storica,
       date_trunc('month', coalesce(f.data_ricezione, f.data))::date as mese_liquidazione,
       a.id as autofattura_id, a.numero as autofattura_numero, a.data_documento as autofattura_data,
       a.inviata_il as autofattura_inviata_il, a.tipo_documento as autofattura_tipo, a.fonte as autofattura_fonte,
       a.fattura_id as autofattura_xml_id, a.dichiarato_da as autofattura_dichiarata_da, a.nota as autofattura_nota,
       f.autofattura_non_dovuta,
       case
         when a.id is null and f.autofattura_non_dovuta is not null then 'non dovuta'
         when a.id is null and (coalesce(f.imposta, 0) <> 0 or f.anomalia ilike '%IVA%') and f.inversione_contabile is not true
           then 'da verificare: IVA esposta'
         when f.storica then 'storica'
         when f.scadenza_integrazione is null then 'scadenza da verificare'
         when a.id is not null and a.inviata_il <= f.scadenza_integrazione then 'emessa nei termini'
         when a.id is not null then 'emessa in ritardo'
         when (select d from oggi) <= f.scadenza_integrazione then 'da emettere'
         else 'scaduta: da emettere'
       end as stato_autofattura,
       case when f.scadenza_integrazione is not null and not coalesce(f.storica, false)
              and (a.id is not null or f.autofattura_non_dovuta is null)
              and coalesce(a.inviata_il, (select d from oggi)) > f.scadenza_integrazione
            then coalesce(a.inviata_il, (select d from oggi)) - f.scadenza_integrazione end as giorni_ritardo
from public.fatture_estere f
left join public.fatture_estere_autofatture a on a.fattura_estera_id = f.documento_id and a.rimosso_il is null;
grant select on public.fatture_estere_autofattura_controllo to authenticated;

-- 5. Ravvedimento proposto: una sanzione per fornitore e per liquidazione (mese di ricezione).
-- Sanzione minima 500 euro ridotta: 1/9 entro 90 giorni dalla scadenza, 1/8 entro il 30 aprile dell'anno dopo, poi 1/7.
-- È una proposta: nasce come debito solo quando lo studio conferma e si paga l'F24.
create or replace view public.fatture_estere_ravvedimento_proposto with (security_invoker = true) as
with oggi as (select (now() at time zone 'Europe/Rome')::date as d),
r as (
  select coalesce(c.soggetto_id::text, c.id_iva, lower(c.fornitore)) as chiave_fornitore,
         min(c.fornitore) as fornitore, c.mese_liquidazione,
         min(c.scadenza_integrazione) as violazione_il,
         count(*) as fatture,
         count(*) filter (where c.stato_autofattura = 'scaduta: da emettere') as da_emettere,
         array_agg(c.numero order by c.data) as numeri_fatture,
         array_agg(c.autofattura_numero order by c.data) filter (where c.autofattura_numero is not null) as autofatture,
         array_agg(c.documento_id order by c.data) as documenti,
         max(c.autofattura_inviata_il) as ultima_autofattura_il
  from public.fatture_estere_autofattura_controllo c
  where c.stato_autofattura in ('emessa in ritardo', 'scaduta: da emettere')
  group by 1, 3
)
select r.*,
       (select d from oggi) - r.violazione_il as giorni_dalla_scadenza,
       case when (select d from oggi) - r.violazione_il <= 90 then 'a-bis)'
            when (select d from oggi) <= make_date(extract(year from r.violazione_il)::int + 1, 4, 30) then 'b)'
            else 'b-bis)' end as lettera,
       case when (select d from oggi) - r.violazione_il <= 90 then '1/9'
            when (select d from oggi) <= make_date(extract(year from r.violazione_il)::int + 1, 4, 30) then '1/8'
            else '1/7' end as riduzione,
       500.00::numeric(12,2) as sanzione_minima,
       round(500.00 / case when (select d from oggi) - r.violazione_il <= 90 then 9
                           when (select d from oggi) <= make_date(extract(year from r.violazione_il)::int + 1, 4, 30) then 8
                           else 7 end, 2)::numeric(12,2) as sanzione_ridotta,
       '8911'::text as codice_tributo,
       extract(year from r.violazione_il)::int as anno_riferimento,
       0.00::numeric(12,2) as interessi,
       case when r.da_emettere > 0 then 'emettere prima le autofatture mancanti'
            else 'pronto per F24: da confermare con lo studio' end as stato_proposta
from r;
grant select on public.fatture_estere_ravvedimento_proposto to authenticated;

-- 6. Autofatture arrivate come XML dello SdI e non ancora collegate.
create or replace view public.fatture_estere_autofatture_sdi_libere with (security_invoker = true) as
select f.id as fattura_id, f.tipo_documento, f.numero, f.data, f.totale, f.denominazione_fornitore_xml as controparte, f.soggetto_id
from public.fatture f
where f.tipo_documento in ('TD17', 'TD18', 'TD19')
  and not exists (select 1 from public.fatture_estere_autofatture a where a.fattura_id = f.id and a.rimosso_il is null);
grant select on public.fatture_estere_autofatture_sdi_libere to authenticated;

-- 7. Avvisi: autofattura da emettere, autofattura in ritardo con ravvedimento proposto.
create or replace function public.avvisi_fatture_estere()
returns integer
language plpgsql security definer set search_path to ''
as $function$
declare n int; v_oggi date := (now() at time zone 'Europe/Rome')::date;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato'; elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  insert into public.avvisi (tipo, per, documento_id, testo, scadenza)
  select 'fattura_estera_integrazione', 'commercialista', f.documento_id,
         public.fattura_estera_promemoria(f), public.fattura_estera_data_promemoria(f)
  from public.fatture_estere f where not f.storica and f.autofattura_non_dovuta is null
    and not exists (select 1 from public.fatture_estere_autofatture a where a.fattura_estera_id = f.documento_id and a.rimosso_il is null)
  on conflict (tipo, documento_id) do update set testo=excluded.testo, scadenza=excluded.scadenza
    where public.avvisi.stato='aperto'
      and (public.avvisi.testo, public.avvisi.scadenza) is distinct from (excluded.testo, excluded.scadenza);
  get diagnostics n = row_count;

  insert into public.avvisi (tipo, per, documento_id, testo)
  select 'fattura_estera_pagamento', 'titolare', f.documento_id,
         'Fattura estera di ' || f.fornitore || coalesce(' n. ' || f.numero, '') || ': ' || f.pagamento || '.'
  from public.fatture_estere f
  where not f.storica and f.movimento_id is null and f.paypal_id is null and num_nonnulls(f.estratto_carta_id,f.movimento_sumup_codice,f.resoconto_commissioni_id) = 0 and f.metodo_letto is distinct from 'trattenuta sui versamenti'
  on conflict (tipo, documento_id) do update set testo = excluded.testo where public.avvisi.stato = 'aperto';

  update public.avvisi a set stato = 'chiuso', chiuso_il = now()
  from public.fatture_estere f
  where a.tipo = 'fattura_estera_pagamento' and a.documento_id = f.documento_id and a.stato = 'aperto'
    and (num_nonnulls(f.movimento_id,f.paypal_id,f.estratto_carta_id,f.movimento_sumup_codice,f.resoconto_commissioni_id)>0);

  -- Autofattura da emettere: dal settimo giorno prima della scadenza, e dopo.
  insert into public.avvisi (tipo, per, documento_id, testo, scadenza)
  select 'fattura_estera_autofattura', 'titolare', c.documento_id,
         case when c.stato_autofattura = 'da emettere'
              then 'Emettere su Aruba l''autofattura ' || coalesce(left(c.tipo_proposto, 4), 'TD17/TD18') || ' per ' || c.fornitore
                   || coalesce(' n. ' || c.numero, '') || ' entro il ' || to_char(c.scadenza_integrazione, 'DD/MM/YYYY') || '.'
              else 'Autofattura ' || coalesce(left(c.tipo_proposto, 4), 'TD17/TD18') || ' per ' || c.fornitore || coalesce(' n. ' || c.numero, '')
                   || ' non emessa: scaduta il ' || to_char(c.scadenza_integrazione, 'DD/MM/YYYY') || ' (' || c.giorni_ritardo
                   || ' giorni). Emetterla su Aruba e poi pagare il ravvedimento proposto.' end,
         c.scadenza_integrazione
  from public.fatture_estere_autofattura_controllo c
  where (c.stato_autofattura = 'da emettere' and c.scadenza_integrazione - 7 <= v_oggi)
     or c.stato_autofattura = 'scaduta: da emettere'
  on conflict (tipo, documento_id) do update set testo = excluded.testo, scadenza = excluded.scadenza
    where public.avvisi.stato = 'aperto' and public.avvisi.testo is distinct from excluded.testo;

  -- Ravvedimento proposto: un avviso per fornitore e liquidazione, sulla prima fattura del gruppo.
  insert into public.avvisi (tipo, per, documento_id, testo)
  select 'fattura_estera_ravvedimento', 'titolare', r.documenti[1],
         'Ravvedimento proposto per ' || r.fornitore || ', liquidazione ' || to_char(r.mese_liquidazione, 'MM/YYYY') || ': sanzione '
         || to_char(r.sanzione_ridotta, 'FM999G990D00') || ' € (500 € ridotti a ' || r.riduzione || '), codice tributo 8911, anno '
         || r.anno_riferimento || '. ' || case when r.da_emettere > 0 then 'Prima emettere le autofatture mancanti. ' else '' end
         || 'Da confermare con lo studio prima di pagare.'
  from public.fatture_estere_ravvedimento_proposto r
  on conflict (tipo, documento_id) do update set testo = excluded.testo
    where public.avvisi.stato = 'aperto' and public.avvisi.testo is distinct from excluded.testo;

  -- Chiusure: autofattura emessa o non dovuta; promemoria allo studio superato; ravvedimento non più proposto.
  update public.avvisi a set stato = 'chiuso', chiuso_il = now()
  from public.fatture_estere_autofattura_controllo c
  where a.documento_id = c.documento_id and a.stato = 'aperto'
    and a.tipo in ('fattura_estera_autofattura', 'fattura_estera_integrazione')
    and c.stato_autofattura in ('emessa nei termini', 'emessa in ritardo', 'non dovuta');
  update public.avvisi a set stato = 'chiuso', chiuso_il = now()
  where a.tipo = 'fattura_estera_ravvedimento' and a.stato = 'aperto'
    and not exists (select 1 from public.fatture_estere_ravvedimento_proposto r where r.documenti[1] = a.documento_id);
  return n;
end $function$;

-- 8. Il lettore delle fatture estere: solo dal 2026; dopo la lettura aggiorna pagamenti e avvisi.
create or replace function public.leggi_fatture_estere(p_limite integer default 500)
returns integer
language plpgsql security definer set search_path to ''
as $function$
declare r record; a jsonb; n int := 0; doppio uuid; v_data date;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato'; elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  for r in
    select d.id, d.nome_file, t.testo
    from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where d.tipo = 'da_classificare' and d.esito_lettura = 'conservato'
      and (d.categoria is null or d.categoria in ('Fatture estere', 'Camera di Commercio', 'POS e pagamenti elettronici', 'altro'))
      and not exists (select 1 from public.fatture_estere f where f.documento_id = d.id)
      and not exists (select 1 from public.fatture_estere_scartate s where s.documento_id = d.id)
      and left(t.testo, 900) ~* '(invoice|fattura|rechnung|facture|factura|faktura)'
      and t.testo ~* '04523831214|ceraldi'
    limit p_limite
  loop
    a := public.analizza_fattura_estera(r.testo, r.nome_file);
    if a is null then
      insert into public.fatture_estere_scartate (documento_id, motivo) values (r.id, 'non è una fattura estera') on conflict do nothing;
      continue;
    end if;
    v_data := coalesce((a->>'data')::date, (a->>'data_ricezione')::date);
    if v_data is null or v_data < date '2026-01-01' then
      -- I registri partono dal 2026 (decisione del 27/11/2026): il documento resta in archivio con il motivo.
      insert into public.fatture_estere_scartate (documento_id, motivo)
      values (r.id, case when v_data is null then 'fattura estera senza data letta: da verificare' else 'fattura estera anteriore al 2026' end)
      on conflict do nothing;
      continue;
    end if;
    select f.documento_id into doppio from public.fatture_estere f
    where f.id_iva = a->>'id_iva' and f.numero = a->>'numero' limit 1;
    if doppio is not null then
      update public.documenti set categoria = 'Da eliminare - Fatture estere doppie',
        motivo = 'fattura estera già letta da un altro file' where id = r.id;
      continue;
    end if;
    insert into public.fatture_estere (documento_id, fornitore, paese, id_iva, numero, data, valuta, imponibile, imposta, totale,
      inversione_contabile, servizi, tipo_proposto, data_ricezione, fonte_ricezione, scadenza_integrazione, metodo_letto, storica, anomalia)
    values (r.id, a->>'fornitore', a->>'paese', a->>'id_iva', a->>'numero', (a->>'data')::date, a->>'valuta',
      (a->>'imponibile')::numeric, (a->>'imposta')::numeric, (a->>'totale')::numeric, (a->>'inversione_contabile')::boolean,
      (a->>'servizi')::boolean, a->>'tipo_proposto', (a->>'data_ricezione')::date, a->>'fonte_ricezione',
      (date_trunc('month', coalesce((a->>'data_ricezione')::date, (a->>'data')::date)) + interval '1 month 14 days')::date,
      a->>'metodo_letto', false, a->>'anomalia');
    update public.documenti set categoria = 'Fatture estere',
      anno_riferimento = extract(year from v_data)::int,
      motivo = case when a->>'anomalia' is not null then 'fattura estera, ' || (a->>'anomalia') else 'fattura estera letta' end
    where id = r.id;
    n := n + 1;
  end loop;
  perform public.aggancia_fatture_estere();
  perform public.avvisi_fatture_estere();
  return n;
end $function$;

-- 9. Lavori pianificati: il lettore torna attivo ogni 15 minuti; gli avvisi si ricalcolano ogni mattina (scadenze che maturano).
select cron.alter_job(j.jobid, schedule := '3-59/15 * * * *', active := true)
from cron.job j where j.jobname = 'leggi-fatture-estere';
select cron.schedule('fatture-estere-scadenze', '25 5 * * *', $$select public.avvisi_fatture_estere()$$)
where not exists (select 1 from cron.job where jobname = 'fatture-estere-scadenze');

-- 10. Provenienza aggiornata.
update public.fonti_dati
set lavori = array['posta-leggi', 'posta-parole', 'posta-storage-ingressi', 'leggi-fatture-estere', 'fatture-estere-scadenze']::text[],
    tabelle = 'fatture_estere, fatture_estere_scartate, fatture_estere_autofatture, paypal_movimenti, avvisi',
    viste = 'fatture_estere_elenco, fatture_estere_autofattura_controllo, fatture_estere_ravvedimento_proposto, fatture_estere_autofatture_sdi_libere',
    associazione = associazione || ' Autofattura: registrata dall''XML dello SdI o dichiarata dal titolare; la data di invio allo SdI decide se è nei termini (15 del mese dopo la ricezione). In ritardo: ravvedimento proposto per fornitore e liquidazione (art. 6, c. 9-bis, D.Lgs. 471/1997, minimo 500 € ridotto, codice 8911).',
    aggiornato_il = now()
where chiave = 'fatture_estere';
