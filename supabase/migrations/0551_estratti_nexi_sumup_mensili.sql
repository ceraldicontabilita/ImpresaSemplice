-- 0551: PDF mensili «fatti dal gestionale» per le carte Nexi e per SumUp, come quello di PayPal (richiesta del titolare, 21/11/2026: «li fai la stessa cosa»).
-- Funzione del server `estratti-pdf-mensili` (tipo nexi | sumup): legge nexi_estratto_documento / sumup_estratto_documento, costruisce il PDF, lo carica con lo script Apps Script del titolare
-- (cartelle Drive 03 Banca e pagamenti / «Estratti carte Nexi (con documenti)» e «Estratti SumUp (con accrediti)») e lo registra qui.
-- Nexi: un estratto per carta, con chiusura nel mese; l'addebito si cerca tra i movimenti della banca (SDD Nexi Payments); per ogni spesa si cercano documenti con lo stesso importo
-- (documenti_candidati: sono candidati, non collegamenti). SumUp: somma dei resoconti giornalieri (o resoconto mensile ufficiale), accrediti in banca con causale SumUp e differenza da verificare.
-- Lavori: SumUp il giorno 5, Nexi il giorno 20 (l'addebito in banca è il 15).
create table if not exists public.estratti_mensili_generati (
  tipo text not null check (tipo in ('nexi', 'sumup')),
  anno integer not null,
  mese integer not null check (mese between 1 and 12),
  documento_id uuid not null references public.documenti(id),
  drive_id text not null,
  righe integer not null,
  generato_il timestamptz not null default now(),
  primary key (tipo, anno, mese)
);
alter table public.estratti_mensili_generati enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'estratti_mensili_generati' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.estratti_mensili_generati for select using ((select public.ammesso()));
  end if;
end $$;

create or replace function public.registra_estratto_mensile_generato(p_tipo text, p_anno integer, p_mese integer, p_sha text, p_nome text, p_dim integer, p_drive_id text, p_righe integer, p_cartella text)
returns uuid language plpgsql security definer set search_path = '' as $f$
declare v_doc uuid;
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'non autorizzato'; end if;
  select documento_id into v_doc from public.estratti_mensili_generati where tipo = p_tipo and anno = p_anno and mese = p_mese;
  if v_doc is null then
    select id into v_doc from public.documenti where sha256 = p_sha;
    if v_doc is null then
      insert into public.documenti (sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, motivo, categoria, anno_riferimento)
      values (p_sha, 'da_classificare', p_nome, 'application/pdf', p_dim, now(), 'conservato', 'estratto mensile ' || p_tipo || ' con documenti, fatto dal gestionale (non è il PDF ufficiale)', case when p_tipo = 'nexi' then 'Carte - estratti con documenti' else 'SumUp - resoconti con accrediti' end, p_anno)
      returning id into v_doc;
    end if;
    insert into public.estratti_mensili_generati (tipo, anno, mese, documento_id, drive_id, righe) values (p_tipo, p_anno, p_mese, v_doc, p_drive_id, p_righe);
    insert into public.documenti_posizioni (documento_id, drive_id, percorso, visto_il)
    select v_doc, p_drive_id, p_cartella, now() where not exists (select 1 from public.documenti_posizioni x where x.documento_id = v_doc and x.drive_id = p_drive_id);
  else
    update public.documenti set sha256 = p_sha, nome_file = p_nome, dimensione = p_dim, letto_il = now() where id = v_doc;
    update public.estratti_mensili_generati set drive_id = p_drive_id, righe = p_righe, generato_il = now() where tipo = p_tipo and anno = p_anno and mese = p_mese;
    update public.documenti_posizioni set drive_id = p_drive_id, visto_il = now() where documento_id = v_doc;
  end if;
  return v_doc;
end $f$;
grant execute on function public.registra_estratto_mensile_generato(text, integer, integer, text, text, integer, text, integer, text) to service_role;

create or replace function public.nexi_estratto_documento(p_anno integer, p_mese integer)
returns jsonb language sql stable security invoker set search_path = '' as $f$
select jsonb_build_object('estratti', coalesce((
  select jsonb_agg(jsonb_build_object(
    'carta', e.carta, 'chiusura', e.chiusura, 'spese', e.spese, 'precedente', e.precedente, 'bollo', e.bollo, 'spese_invio', e.spese_invio,
    'addebito', e.addebito, 'movimenti', e.movimenti, 'nome_file', d.nome_file,
    'drive_id', (select p.drive_id from public.documenti_posizioni p where p.documento_id = e.documento_id order by p.id limit 1),
    'banca', (select jsonb_build_object('mov', b.id, 'data', b.data_contabile, 'importo', b.importo, 'mandato', substring(b.descrizione from '(?i)sdd core: (\S+)'))
              from public.movimenti_banca b
              where b.descrizione ilike '%carta di credito nexi%' and abs(b.importo) = e.addebito and b.data_contabile between e.chiusura and e.chiusura + 30
              order by b.data_contabile limit 1),
    'righe', (select coalesce(jsonb_agg(jsonb_build_object('data', m.data, 'descrizione', m.descrizione, 'importo', m.importo,
                'candidati', (select coalesce(jsonb_agg(jsonb_build_object('fonte', c.fonte, 'riferimento', c.riferimento, 'data', c.data)), '[]'::jsonb)
                              from public.documenti_candidati(m.importo, m.data, 30) c)) order by m.ordine), '[]'::jsonb)
              from public.carte_movimenti m where m.documento_id = e.documento_id)
  ) order by e.chiusura, e.carta)
  from public.carte_estratti e join public.documenti d on d.id = e.documento_id
  where e.chiusura >= make_date(p_anno, p_mese, 1) and e.chiusura < (make_date(p_anno, p_mese, 1) + interval '1 month')::date
), '[]'::jsonb));
$f$;
grant execute on function public.nexi_estratto_documento(integer, integer) to authenticated;

create or replace function public.sumup_estratto_documento(p_anno integer, p_mese integer)
returns jsonb language sql stable security invoker set search_path = '' as $f$
with q as (select make_date(p_anno, p_mese, 1) as dal, (make_date(p_anno, p_mese, 1) + interval '1 month')::date as al)
select jsonb_build_object(
  'giorni', (select coalesce(jsonb_agg(jsonb_build_object('data', r.periodo_inizio, 'lordo', r.lordo, 'in_attesa', r.in_attesa, 'commissioni', r.commissioni,
                'rimborsi', r.rimborsi_detrazioni, 'depositato', r.depositato,
                'drive_id', (select p.drive_id from public.documenti_posizioni p where p.documento_id = r.documento_id order by p.id limit 1)) order by r.periodo_inizio), '[]'::jsonb)
             from public.sumup_rendiconti r, q where r.tipo = 'giorno' and r.periodo_inizio >= q.dal and r.periodo_inizio < q.al),
  'mese', (select jsonb_build_object('lordo', r.lordo, 'in_attesa', r.in_attesa, 'commissioni', r.commissioni, 'rimborsi', r.rimborsi_detrazioni, 'depositato', r.depositato,
                'nome_file', d.nome_file, 'drive_id', (select p.drive_id from public.documenti_posizioni p where p.documento_id = r.documento_id order by p.id limit 1))
           from public.sumup_rendiconti r join public.documenti d on d.id = r.documento_id, q where r.tipo = 'mese' and r.periodo_inizio >= q.dal and r.periodo_inizio < q.al limit 1),
  'coerenza', (select to_jsonb(c) from public.sumup_coerenza_mesi c, q where c.mese = q.dal),
  'banca', (select coalesce(jsonb_agg(jsonb_build_object('mov', b.id, 'data', b.data_contabile, 'importo', b.importo, 'descrizione', left(b.descrizione, 110)) order by b.data_contabile, b.id), '[]'::jsonb)
            from public.movimenti_banca b, q where b.descrizione ilike '%sumup%' and b.importo > 0 and b.data_contabile >= q.dal and b.data_contabile < q.al)
);
$f$;
grant execute on function public.sumup_estratto_documento(integer, integer) to authenticated;

create or replace view public.estratti_documenti with (security_invoker = true) as
with e as (
  select 'Banco BPM / BNL (conti correnti)'::text as gruppo, c.banca::text as societa, ('conto ' || c.iban)::text as conto, 'Estratto conto'::text as tipo,
         x.documento_id, x.data_inizio as dal, x.data_fine as al,
         ('saldo iniziale ' || x.saldo_iniziale || ' · saldo finale ' || x.saldo_finale)::text as dettaglio
  from public.estratti x join public.conti c on c.id = x.conto_id
  union all
  select 'Carte di credito', 'Nexi', 'carta finale ' || x.carta, 'Estratto carta di credito',
         x.documento_id, x.chiusura - 30, x.chiusura,
         'spese ' || x.spese || ' · addebito in banca ' || x.addebito
  from public.carte_estratti x
  union all
  select 'Carte di credito', 'BNL', 'carta ' || x.posizione, 'Estratto carta di credito',
         x.documento_id, x.data_estratto - 30, x.data_estratto,
         'spese ' || x.spese || ' · saldo ' || x.saldo_attuale
  from public.carte_bnl_estratti x
  union all
  select 'PayPal', 'PayPal', 'conto PayPal',
         case when x.saldo_iniziale is null then 'Riepilogo da API PayPal con fatture (non è il PDF ufficiale)' else 'Estratto PayPal' end,
         x.documento_id, x.dal, x.al,
         case when x.saldo_iniziale is null then x.movimenti || ' movimenti' else 'saldo iniziale ' || x.saldo_iniziale || ' · saldo finale ' || x.saldo_finale end
  from public.paypal_estratti x
  union all
  select 'PayPal', 'PayPal', 'conto PayPal', 'Estratto conto PayPal con fatture (fatto dal gestionale)',
         x.documento_id, make_date(x.anno, x.mese, 1), (make_date(x.anno, x.mese, 1) + interval '1 month - 1 day')::date,
         x.movimenti || ' movimenti, con le fatture pagate · aggiornato il ' || to_char(x.generato_il at time zone 'Europe/Rome', 'DD/MM/YYYY')
  from public.paypal_estratti_generati x
  union all
  select case when x.tipo = 'nexi' then 'Carte di credito' else 'SumUp' end, case when x.tipo = 'nexi' then 'Nexi' else 'SumUp' end,
         case when x.tipo = 'nexi' then 'carte di credito' else 'conto SumUp' end,
         case when x.tipo = 'nexi' then 'Estratto carta con documenti (fatto dal gestionale)' else 'Resoconto del mese con accrediti in banca (fatto dal gestionale)' end,
         x.documento_id, make_date(x.anno, x.mese, 1), (make_date(x.anno, x.mese, 1) + interval '1 month - 1 day')::date,
         x.righe || (case when x.tipo = 'nexi' then ' movimenti' else ' giorni' end) || ' · aggiornato il ' || to_char(x.generato_il at time zone 'Europe/Rome', 'DD/MM/YYYY')
  from public.estratti_mensili_generati x
  union all
  select 'SumUp', 'SumUp', 'conto SumUp', case when x.tipo = 'mese' then 'Resoconto del mese' else 'Resoconto del giorno' end,
         x.documento_id, x.periodo_inizio, x.periodo_fine, 'lordo ' || x.lordo || ' · commissioni ' || x.commissioni || ' · depositato ' || x.depositato
  from public.sumup_rendiconti x
  union all
  select 'POS', 'Nexi POS', 'incassi POS', 'Estratto POS',
         x.documento_id, x.periodo_inizio, x.periodo_fine, 'lordo ' || x.lordo || ' · commissioni ' || x.commissioni || ' · netto ' || x.netto
  from public.pos_nexi_estratti x
  union all
  select 'POS', 'POS esercente ' || x.esercente, 'incassi POS', 'Estratto POS',
         x.documento_id, x.periodo - 30, x.periodo, 'incassi ' || x.importo || ' · commissioni ' || x.commissioni
  from public.pos_estratti x
)
select e.gruppo, e.societa, e.conto, e.tipo, date_trunc('month', e.al)::date as mese, e.dal, e.al, e.dettaglio,
       e.documento_id, d.nome_file,
       (select p.drive_id from public.documenti_posizioni p where p.documento_id = e.documento_id order by p.id limit 1) as drive_id
from e join public.documenti d on d.id = e.documento_id
where coalesce(d.categoria, '') not like 'Da eliminare%';

alter view public.estratti_documenti set (security_invoker = true);

select cron.schedule('estratto-sumup-mensile', '30 4 5 * *', $c$select public.avvia_funzione('estratti-pdf-mensili', '{"tipo": "sumup", "auto": true}'::jsonb)$c$);
select cron.schedule('estratto-nexi-mensile', '40 4 20 * *', $c$select public.avvia_funzione('estratti-pdf-mensili', '{"tipo": "nexi", "auto": true}'::jsonb)$c$);
