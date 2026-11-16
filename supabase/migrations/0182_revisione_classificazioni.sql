-- Revisione a campione delle classificazioni (16/11/2026): per ogni categoria fino a 8 documenti a caso con testo.
-- Un revisore legge il testo e dice se la categoria è giusta, sbagliata o dubbia. Nessun cambio ai documenti: i cambi si applicano dopo il controllo.
create table if not exists public.revisione_classificazioni (
  id bigserial primary key, documento_id uuid not null unique, categoria_attuale text, gruppo int,
  giudizio text check (giudizio in ('giusta', 'sbagliata', 'dubbia')), categoria_suggerita text, motivo text, rivisto_il timestamptz);
alter table public.revisione_classificazioni enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'revisione_classificazioni' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.revisione_classificazioni for select to authenticated using ((select public.ammesso())); end if;
end $$;
insert into public.revisione_classificazioni (documento_id, categoria_attuale, gruppo)
select id, categoria, abs(hashtext(id::text)) % 6 from (
  select d.id, d.categoria, row_number() over (partition by d.categoria order by md5(d.id::text)) rn
  from public.documenti d join public.documenti_testo t on t.documento_id = d.id
  where d.categoria is not null and d.categoria not like 'Da eliminare%' and d.categoria <> 'Fatture - metadati SdI' and length(t.testo) > 80) x
where rn <= 8
on conflict (documento_id) do nothing;
