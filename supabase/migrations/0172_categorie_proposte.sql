-- Proposte di categoria per i PDF ancora da classificare (letti dal testo). Si controllano e poi si applicano a documenti.categoria.
create table if not exists public.categorie_proposte (
  id bigserial primary key, documento_id uuid not null, categoria text not null, motivo text, gruppo int,
  proposto_il timestamptz default now());
create unique index if not exists categorie_proposte_documento_uq on public.categorie_proposte (documento_id);
alter table public.categorie_proposte enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'categorie_proposte' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.categorie_proposte for select to authenticated using ((select public.ammesso())); end if;
end $$;
