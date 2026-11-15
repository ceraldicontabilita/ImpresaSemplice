-- Applicata il 15/11/2026: ricevute di bonifico collegate al movimento bancario e verbali collegati al pagamento.
create table if not exists public.ricevute_bonifico_mb as
  select d.id documento_id, (regexp_match(t.testo, 'RIF\.\s*INTERNO\s*(MB[0-9A-Z]{8,12})'))[1] mb
  from public.documenti d join public.documenti_testo t on t.documento_id = d.id
  where d.categoria = 'Banca - bonifici e contabili' and d.esito_lettura = 'conservato';
create index if not exists ricevute_bonifico_mb_mb on public.ricevute_bonifico_mb(mb);
create table if not exists public.movimenti_banca_mb as
  select id movimento_id, (regexp_match(descrizione, '(MB[0-9A-Z]{8,12})'))[1] mb
  from public.movimenti_banca where descrizione ~ 'MB[0-9A-Z]{8,12}';
create index if not exists movimenti_banca_mb_mb on public.movimenti_banca_mb(mb);
alter table public.ricevute_bonifico_mb enable row level security;
alter table public.movimenti_banca_mb enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'ricevute_bonifico_mb' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.ricevute_bonifico_mb for select to authenticated using ((select public.ammesso())); end if;
  if not exists (select 1 from pg_policies where tablename = 'movimenti_banca_mb' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.movimenti_banca_mb for select to authenticated using ((select public.ammesso())); end if;
end $$;

-- Movimento ↔ ricevuta (stesso codice MB); le righe di spese e commissioni hanno relazione «commissione del bonifico».
insert into public.collegamenti(da_tipo, da_id, a_tipo, a_id, relazione, fonte, nota)
select distinct 'movimento', m.movimento_id::text, 'documento', r.documento_id::text,
  case when mv.descrizione !~ 'FAVORE' and mv.descrizione ~* '(SPESE|COMM|PERC)' then 'commissione del bonifico' else 'ricevuta di bonifico' end,
  'riordino 15/11/2026', 'stesso codice MB ' || r.mb
from public.ricevute_bonifico_mb r join public.movimenti_banca_mb m using (mb) join public.movimenti_banca mv on mv.id = m.movimento_id
where not exists (select 1 from public.collegamenti c where c.da_tipo = 'movimento' and c.da_id = m.movimento_id::text and c.a_id = r.documento_id::text);

-- Verbale ↔ ricevuta (stesso numero di verbale, lettere + 11 cifre) e prima nota del pagamento con le due prove:
-- fatto una volta il 15/11/2026 (19 pagamenti, 2.668,90 €, fonte «riordino documenti 15/11/2026»).
