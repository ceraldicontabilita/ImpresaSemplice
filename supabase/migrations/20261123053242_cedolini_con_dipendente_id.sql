insert into public.albero_relazioni(da_tabella, da_colonna, a_tabella, a_colonna, protezione) values
  ('cedolini', 'dipendente_id', 'dipendenti', 'id', 'chiave esterna')
on conflict do nothing;

alter table public.cedolini add column if not exists dipendente_id uuid references public.dipendenti(id);

create or replace function public.cedolino_dipendente_id() returns trigger
language plpgsql security definer set search_path = public as $fn$
declare v_n integer; v_id uuid;
begin
  if new.dipendente_id is null then
    new.dipendente_id := public.dipendente_id_da_nome(new.nominativo);
    if new.dipendente_id is null and nullif(trim(new.codice_fiscale), '') is not null then
      select count(*), min(id::text)::uuid into v_n, v_id from public.dipendenti where upper(trim(codice_fiscale)) = upper(trim(new.codice_fiscale));
      if v_n = 1 then new.dipendente_id := v_id; end if;
    end if;
  end if;
  return new;
end $fn$;

create trigger cedolino_dipendente_id before insert or update of nominativo, codice_fiscale on public.cedolini for each row execute function public.cedolino_dipendente_id();

update public.cedolini c set dipendente_id = public.dipendente_id_da_nome(c.nominativo) where c.dipendente_id is null and nullif(trim(c.nominativo), '') is not null;
update public.cedolini c set dipendente_id = (select min(d.id::text)::uuid from public.dipendenti d where upper(trim(d.codice_fiscale)) = upper(trim(c.codice_fiscale)))
 where c.dipendente_id is null and nullif(trim(c.codice_fiscale), '') is not null
   and (select count(*) from public.dipendenti d where upper(trim(d.codice_fiscale)) = upper(trim(c.codice_fiscale))) = 1;

do $$
declare v text; d text;
begin
  foreach v in array array['cedolini_elenco', 'cedolini_voci_elenco'] loop
    d := pg_get_viewdef(('public.' || v)::regclass);
    if d !~ 'dipendente_id' then
      d := regexp_replace(d, ';\s*$', '');
      if v = 'cedolini_elenco' then
        d := replace(d, E'    tipo\n   FROM cedolini c', E'    tipo,\n    dipendente_id\n   FROM cedolini c');
      else
        d := replace(d, E'AS drive_id\n   FROM (cedolini_voci v', E'AS drive_id,\n    c.dipendente_id\n   FROM (cedolini_voci v');
      end if;
      if d !~ 'dipendente_id' then raise exception 'vista % non modificata', v; end if;
      execute 'create or replace view public.' || v || ' with (security_invoker = true) as ' || d;
    end if;
  end loop;
end $$;
