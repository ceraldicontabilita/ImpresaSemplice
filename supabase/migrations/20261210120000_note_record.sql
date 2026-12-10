-- Note del titolare su un record (per ora il fornitore), come la timeline di un CRM: restano e si rileggono.
insert into public.albero_tabelle(tabella, ramo, ruolo, nota) values ('note_record', 'Fornitori', 'dati', 'Note del titolare su un record (fornitore): restano e si rileggono, come la timeline di un CRM.') on conflict (tabella) do nothing;
create table if not exists public.note_record (
  id bigint generated always as identity primary key,
  tipo text not null check (tipo in ('fornitore')),
  chiave text not null,
  testo text not null check (btrim(testo) <> ''),
  creato_il timestamptz not null default now(),
  creato_da text
);
create index if not exists note_record_tipo_chiave on public.note_record(tipo, chiave, creato_il desc);
alter table public.note_record enable row level security;
drop policy if exists lettura_ammessi on public.note_record;
create policy lettura_ammessi on public.note_record for select to authenticated using (public.ammesso());
grant select on public.note_record to authenticated;
create or replace function public.nota_record_aggiungi(p_tipo text, p_chiave text, p_testo text)
returns void language plpgsql security definer set search_path = '' as $f$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  insert into public.note_record(tipo, chiave, testo, creato_da) values (p_tipo, p_chiave, p_testo, auth.jwt()->>'email');
end $f$;
create or replace function public.nota_record_elimina(p_id bigint)
returns void language plpgsql security definer set search_path = '' as $f$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  delete from public.note_record where id = p_id;
end $f$;
grant execute on function public.nota_record_aggiungi(text, text, text) to authenticated;
grant execute on function public.nota_record_elimina(bigint) to authenticated;
