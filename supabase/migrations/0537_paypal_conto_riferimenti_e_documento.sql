-- 0537: riferimenti dell'estratto PayPal ufficiale nel documento «Genera estratto conto PayPal» (richiesta del titolare 20/11/2026:
-- «inserisci i riferimenti che sono nei file: numero contratto, posizione, id gestore»).
-- 1) i 5 PDF ufficiali di giugno–ottobre 2026 messi su Drive (Estratti PayPal) e collegati ai documenti letti con 0536
-- 2) tabella paypal_conto: i dati del conto scritti nei PDF ufficiali (codice conto commerciante, ID PayPal, intestatario, gestore)
-- 3) funzione paypal_estratto_documento(anno, mese): tutto il necessario per il documento (conto, estratto ufficiale se c'è, righe con email del beneficiario
--    e riferimento del mandato SDD della banca, oltre a pagamento↔caricamento↔fattura di paypal_estratto_mese)
insert into public.documenti_posizioni (documento_id, drive_id, percorso, visto_il)
select d.id, v.drive, '1iF8vRE8YdixrEdsPgwnT54YfUSXZ-srR', now()
from (values
  ('ESTRATTO PAYPAL UFFICIALE - conto 84B9EHMDDE6B4 - 2026-06 - dal 01-06-2026 al 30-06-2026.pdf', '174gi_m96MoCQfWuaEyqBjSDEUfg54ga2'),
  ('ESTRATTO PAYPAL UFFICIALE - conto 84B9EHMDDE6B4 - 2026-07 - dal 01-07-2026 al 31-07-2026.pdf', '1BDgj7TpanuC0q1NeaMtA59Bql0xIWKtb'),
  ('ESTRATTO PAYPAL UFFICIALE - conto 84B9EHMDDE6B4 - 2026-08 - dal 01-08-2026 al 31-08-2026.pdf', '1YEUyAndJ9gYLULT5_LS5iKZBNr9i9IZy'),
  ('ESTRATTO PAYPAL UFFICIALE - conto 84B9EHMDDE6B4 - 2026-09 - dal 01-09-2026 al 30-09-2026.pdf', '1SeUTyDIUkAbhxGaJJi-FiskJ5mrjGgxy'),
  ('ESTRATTO PAYPAL UFFICIALE - conto 84B9EHMDDE6B4 - 2026-10 - dal 01-10-2026 al 31-10-2026.pdf', '1Y0hqAGClx5c9dK7fNGYefETO-6k7NFwi')
) v(nome, drive)
join public.documenti d on d.nome_file = v.nome
where not exists (select 1 from public.documenti_posizioni p where p.documento_id = d.id);

create table if not exists public.paypal_conto (
  id integer primary key default 1 check (id = 1),
  codice_conto_commerciante text not null,
  id_paypal text not null,
  intestatario text,
  indirizzo text,
  gestore text,
  sede_gestore text,
  registro_imprese_gestore text,
  fonte text,
  creato_il timestamptz not null default now()
);
alter table public.paypal_conto enable row level security;
do $mig$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'paypal_conto' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.paypal_conto for select using ((select public.ammesso()));
  end if;
end $mig$;
insert into public.paypal_conto (id, codice_conto_commerciante, id_paypal, intestatario, indirizzo, gestore, sede_gestore, registro_imprese_gestore, fonte)
values (1, '84B9EHMDDE6B4', 'acquisticeraldi@gmail.com', 'ceraldi group srl', 'piazza Carità 14, 80134 Napoli',
        'PayPal (Europe) S.à r.l et Cie, S.C.A.', '22-24 Boulevard Royal, L-2449 Lussemburgo', 'R.C.S. Luxembourg B 118 349',
        'estratti conto ufficiali PayPal «84B9EHMDDE6B4-MSR-…» (giugno–ottobre 2026), caricati dal titolare il 20/11/2026')
on conflict (id) do nothing;

create or replace function public.paypal_estratto_documento(p_anno integer, p_mese integer)
returns jsonb language sql stable security invoker set search_path = '' as $f$
with righe as (
  select r.*, row_number() over () as ord from public.paypal_estratto_mese(p_anno, p_mese) r
), arr as (
  select coalesce(jsonb_agg((to_jsonb(r) - 'ord') || jsonb_build_object('email', pm.email, 'tariffa', pm.tariffa, 'banca_descr', mb.descrizione) order by r.ord), '[]'::jsonb) as righe
  from righe r join public.paypal_movimenti pm on pm.transaction_id = r.transaction_id left join public.movimenti_banca mb on mb.id = r.banca_mov
), uff as (
  select e.dal, e.al, e.saldo_iniziale, e.saldo_finale, e.movimenti, d.nome_file,
         (select p.drive_id from public.documenti_posizioni p where p.documento_id = e.documento_id order by p.id limit 1) as drive_id
  from public.paypal_estratti e join public.documenti d on d.id = e.documento_id
  where e.saldo_iniziale is not null and e.dal = make_date(p_anno, p_mese, 1) and coalesce(d.categoria, '') not like 'Da eliminare%'
  order by e.documento_id limit 1
)
select jsonb_build_object(
  'conto', (select to_jsonb(c) from public.paypal_conto c limit 1),
  'ufficiale', (select to_jsonb(u) from uff u),
  'righe', (select righe from arr),
  'mandato_sdd', (select substring(x->>'banca_descr' from 'SDD CORE: ([A-Za-z0-9]+)') from jsonb_array_elements((select righe from arr)) x where x->>'banca_descr' ilike '%SDD CORE%' limit 1)
);
$f$;
grant execute on function public.paypal_estratto_documento(integer, integer) to authenticated;
