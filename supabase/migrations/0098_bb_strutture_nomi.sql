-- B&B: nome della struttura modificabile. La storia dei nomi resta: un nome indica sempre la stessa struttura, così i link di pagamento
-- con un nome vecchio continuano ad arrivare alla struttura giusta. Strutture di prova: Hotel A e Hotel B (il titolare le rinomina).
create table if not exists public.bb_strutture_nomi (
  id bigserial primary key,
  struttura_id uuid not null references public.bb_strutture (id),
  nome text not null,
  nome_norm text not null,
  dal timestamptz not null default now()
);
create unique index if not exists bb_strutture_nomi_norm_unico on public.bb_strutture_nomi (nome_norm);
alter table public.bb_strutture_nomi enable row level security;
create policy lettura_ammessi on public.bb_strutture_nomi for select to authenticated using (public.ammesso());
revoke all on public.bb_strutture_nomi from anon;
grant select on public.bb_strutture_nomi to authenticated;

create or replace function public.bb_norm_nome(p text) returns text language sql immutable set search_path = '' as
$$ select lower(regexp_replace(btrim(coalesce(p, '')), '\s+', ' ', 'g')) $$;

insert into public.bb_strutture (nome) select 'Hotel A' where not exists (select 1 from public.bb_strutture where lower(nome) = 'hotel a');
insert into public.bb_strutture (nome) select 'Hotel B' where not exists (select 1 from public.bb_strutture where lower(nome) = 'hotel b');
insert into public.bb_strutture_nomi (struttura_id, nome, nome_norm)
select id, nome, public.bb_norm_nome(nome) from public.bb_strutture on conflict (nome_norm) do nothing;

create or replace function public.bb_struttura_crea(p_nome text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if public.bb_norm_nome(p_nome) = '' then raise exception 'il nome non può essere vuoto'; end if;
  if exists (select 1 from public.bb_strutture_nomi where nome_norm = public.bb_norm_nome(p_nome)) then raise exception 'esiste già una struttura con questo nome'; end if;
  insert into public.bb_strutture (nome) values (btrim(p_nome)) returning id into v_id;
  insert into public.bb_strutture_nomi (struttura_id, nome, nome_norm) values (v_id, btrim(p_nome), public.bb_norm_nome(p_nome));
  return v_id;
end $$;

create or replace function public.bb_struttura_rinomina(p_id uuid, p_nome text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if public.bb_norm_nome(p_nome) = '' then raise exception 'il nome non può essere vuoto'; end if;
  if not exists (select 1 from public.bb_strutture where id = p_id) then raise exception 'struttura inesistente'; end if;
  if exists (select 1 from public.bb_strutture_nomi where nome_norm = public.bb_norm_nome(p_nome) and struttura_id <> p_id) then
    raise exception 'questo nome è già di un''altra struttura'; end if;
  update public.bb_strutture set nome = btrim(p_nome) where id = p_id;
  insert into public.bb_strutture_nomi (struttura_id, nome, nome_norm) values (p_id, btrim(p_nome), public.bb_norm_nome(p_nome)) on conflict (nome_norm) do nothing;
end $$;
revoke all on function public.bb_struttura_crea(text), public.bb_struttura_rinomina(uuid, text), public.bb_norm_nome(text) from public, anon;
grant execute on function public.bb_struttura_crea(text), public.bb_struttura_rinomina(uuid, text) to authenticated;

-- l'assegnazione dei link ora riconosce anche i nomi vecchi (un nome = una sola struttura)
create or replace function public.bb_ricariche_da_link()
returns table (assegnate integer, da_vedere integer)
language plpgsql security definer set search_path = '' as $$
declare t record; v_nome text; v_s uuid; v_ok integer := 0; v_no integer := 0; v_min numeric; v_max numeric;
begin
  select valore::numeric into v_min from public.impostazioni where chiave = 'bb_ricarica_min';
  select valore::numeric into v_max from public.impostazioni where chiave = 'bb_ricarica_max';
  for t in select * from public.sumup_ricariche_da_assegnare s
           join lateral (select x.dati->>'product_summary' as descr from public.sumup_transazioni x where x.codice = s.codice) d on true
           where d.descr ~* '^\s*ricarica colazioni\s*[–—-]\s*.+' loop
    v_nome := public.bb_norm_nome((regexp_match(t.descr, '^\s*ricarica colazioni\s*[–—-]\s*(.+?)\s*$', 'i'))[1]);
    select struttura_id into v_s from public.bb_strutture_nomi where nome_norm = v_nome;
    if v_s is null or t.importo < v_min or t.importo > v_max then v_no := v_no + 1; continue; end if;
    begin
      insert into public.bb_ricariche (struttura_id, importo, metodo, ambiente, stato, sumup_codice, importo_catturato, valuta, registrata_da, nota)
      values (v_s, t.importo, 'carta', 'live', 'catturata', t.codice, t.importo, 'EUR', 'link SumUp', 'link di pagamento «' || t.descr || '», assegnato in automatico');
      insert into public.bb_movimenti_wallet (struttura_id, ricarica_id, tipo, importo)
      select v_s, r.id, 'ricarica', t.importo from public.bb_ricariche r where r.sumup_codice = t.codice;
      v_ok := v_ok + 1;
    exception when unique_violation then v_no := v_no + 1;
    end;
  end loop;
  return query select v_ok, v_no;
end $$;
revoke all on function public.bb_ricariche_da_link() from public, anon, authenticated;
