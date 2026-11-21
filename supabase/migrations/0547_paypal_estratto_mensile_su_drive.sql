-- 0547: ogni mese il PDF «Estratto conto PayPal con le fatture pagate» si fa da solo e va su Drive (richiesta del titolare, 21/11/2026: «salva ogni mese il PDF PayPal su Drive»).
-- La funzione del server `paypal-estratto-pdf` legge paypal_estratto_documento(anno, mese), costruisce il PDF, lo mette in Drive «03 Banca e pagamenti / Estratti PayPal»
-- e lo registra qui con registra_paypal_estratto_generato. Compare nella sezione Estratti accanto agli estratti ufficiali, con la dicitura «fatto dal gestionale».
-- pg_cron: il giorno 2 di ogni mese crea il PDF del mese scorso; il giorno 10 lo rifà (arrivano gli ultimi addebiti della banca e le fatture collegate nel frattempo).
create table if not exists public.paypal_estratti_generati (
  anno integer not null,
  mese integer not null check (mese between 1 and 12),
  documento_id uuid not null references public.documenti(id),
  drive_id text not null,
  movimenti integer not null,
  generato_il timestamptz not null default now(),
  primary key (anno, mese)
);
alter table public.paypal_estratti_generati enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'paypal_estratti_generati' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.paypal_estratti_generati for select using ((select public.ammesso()));
  end if;
end $$;

create or replace function public.registra_paypal_estratto_generato(p_anno integer, p_mese integer, p_sha text, p_nome text, p_dim integer, p_drive_id text, p_movimenti integer)
returns uuid language plpgsql security definer set search_path = '' as $f$
declare v_doc uuid;
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'non autorizzato'; end if;
  select documento_id into v_doc from public.paypal_estratti_generati where anno = p_anno and mese = p_mese;
  if v_doc is null then
    select id into v_doc from public.documenti where sha256 = p_sha;
    if v_doc is null then
      insert into public.documenti (sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, motivo, categoria, anno_riferimento)
      values (p_sha, 'da_classificare', p_nome, 'application/pdf', p_dim, now(), 'conservato', 'estratto conto PayPal con fatture, fatto dal gestionale (non è il PDF ufficiale)', 'PayPal - estratti con fatture', p_anno)
      returning id into v_doc;
    end if;
    insert into public.paypal_estratti_generati (anno, mese, documento_id, drive_id, movimenti) values (p_anno, p_mese, v_doc, p_drive_id, p_movimenti);
    insert into public.documenti_posizioni (documento_id, drive_id, percorso, visto_il)
    select v_doc, p_drive_id, '1iF8vRE8YdixrEdsPgwnT54YfUSXZ-srR', now()
    where not exists (select 1 from public.documenti_posizioni x where x.documento_id = v_doc and x.drive_id = p_drive_id);
  else
    update public.documenti set sha256 = p_sha, nome_file = p_nome, dimensione = p_dim, letto_il = now() where id = v_doc;
    update public.paypal_estratti_generati set drive_id = p_drive_id, movimenti = p_movimenti, generato_il = now() where anno = p_anno and mese = p_mese;
  end if;
  return v_doc;
end $f$;
grant execute on function public.registra_paypal_estratto_generato(integer, integer, text, text, integer, text, integer) to service_role;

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

select cron.schedule('paypal-estratto-mensile', '20 4 2 * *', $c$select public.avvia_funzione('paypal-estratto-pdf', '{"auto": true}'::jsonb)$c$);
select cron.schedule('paypal-estratto-aggiorna', '20 4 10 * *', $c$select public.avvia_funzione('paypal-estratto-pdf', '{"auto": true, "rifai": true}'::jsonb)$c$);
