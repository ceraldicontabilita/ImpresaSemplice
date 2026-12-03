insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione, nota)
values
  ('fatture_estere', 'soggetto_id', 'soggetti', 'id', 'chiave esterna', 'Paese e partita IVA del fornitore letti dalla fattura'),
  ('preventivi_pagamenti', 'soggetto_id', 'soggetti', 'id', 'chiave esterna', 'Soggetto documentato, anche dalla fattura collegata')
on conflict do nothing;

alter table public.fatture_estere add column soggetto_id uuid references public.soggetti(id);
alter table public.preventivi_pagamenti add column soggetto_id uuid references public.soggetti(id);

create function public.fornitore_estero_da_iva(p_paese text, p_iva text)
returns uuid
language sql
stable
set search_path = ''
as $$
  with chiave as (
    select upper(btrim(p_paese)) as paese,
           regexp_replace(upper(p_iva), '[^A-Z0-9]', '', 'g') as iva
  )
  select case when count(*) = 1 then min(s.id::text)::uuid end
  from public.soggetti s
  cross join chiave c
  cross join lateral (select regexp_replace(upper(s.partita_iva), '[^A-Z0-9]', '', 'g') as iva) s_iva
  where c.paese ~ '^[A-Z]{2}$' and left(c.iva, 2) = c.paese and length(c.iva) >= 5
    and upper(btrim(s.paese)) = c.paese and s_iva.iva in (c.iva, substr(c.iva, 3));
$$;

-- Inserire solo identità fiscali lette dalle fatture presenti e coerenti
-- fra tutte le copie. Conservare eventuali anagrafiche già esistenti.
with letti as (
  select upper(btrim(paese)) as paese, regexp_replace(upper(id_iva), '[^A-Z0-9]', '', 'g') as iva,
         btrim(fornitore) as nome
  from public.fatture_estere
  where nullif(btrim(fornitore), '') is not null
), certi as (
  select paese, iva, min(nome) as nome
  from letti
  where paese ~ '^[A-Z]{2}$' and left(iva, 2) = paese and length(iva) >= 5
  group by paese, iva
  having count(distinct upper(nome)) = 1
)
insert into public.soggetti (paese, partita_iva, denominazione)
select c.paese, substr(c.iva, 3), c.nome
from certi c
where not exists (
  select 1 from public.soggetti s where upper(btrim(s.paese)) = c.paese
    and regexp_replace(upper(s.partita_iva), '[^A-Z0-9]', '', 'g') in (c.iva, substr(c.iva, 3))
)
on conflict (paese, partita_iva) where partita_iva is not null do nothing;

update public.fatture_estere e
set soggetto_id = public.fornitore_estero_da_iva(e.paese, e.id_iva)
where e.soggetto_id is null;

update public.preventivi_pagamenti p
set soggetto_id = f.soggetto_id
from public.fatture f
where p.fattura_id = f.id and f.verso = 'ricevuta' and f.soggetto_id is not null and p.soggetto_id is null;

create function public.fattura_estera_compila_soggetto()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if (TG_OP = 'UPDATE' and (new.paese, new.id_iva) is distinct from (old.paese, old.id_iva))
     or new.soggetto_id is null then
    new.soggetto_id := public.fornitore_estero_da_iva(new.paese, new.id_iva);
  end if;
  return new;
end
$$;

create trigger fattura_estera_compila_soggetto
before insert or update of paese, id_iva on public.fatture_estere
for each row execute function public.fattura_estera_compila_soggetto();

create function public.preventivo_compila_soggetto()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.fattura_id is not null then
    select f.soggetto_id into new.soggetto_id
    from public.fatture f where f.id = new.fattura_id and f.verso = 'ricevuta';
  elsif TG_OP = 'UPDATE' and old.fattura_id is not null and new.soggetto_id is not distinct from old.soggetto_id then
    new.soggetto_id := null;
  end if;
  return new;
end
$$;

create trigger preventivo_compila_soggetto
before insert or update of fattura_id on public.preventivi_pagamenti
for each row execute function public.preventivo_compila_soggetto();

update public.albero_relazioni
set protezione = 'copia di prova o storico', nota = 'Denominazione originale. Il collegamento alla persona giuridica usa soggetto_id quando la prova lo consente.'
where (da_tabella, da_colonna) = ('preventivi_pagamenti', 'fornitore');

update public.albero_relazioni
set protezione = 'copia di prova o storico', nota = 'Denominazione riportata in fattura. Il legame attivo usa soggetto_id.'
where (da_tabella, da_colonna) = ('fatture_estere', 'fornitore');


CREATE OR REPLACE FUNCTION public.albero_controllo()
 RETURNS TABLE(gravita text, problema text, tabella text, colonna text, dettaglio text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare rr record; n bigint;
begin
  return query select 'errore'::text, 'tabella fuori dall''albero'::text, c.relname::text, null::text, 'scriverla in albero_tabelle con il suo ramo'::text
    from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind in ('r','p')
      and not exists (select 1 from albero_tabelle t where t.tabella = c.relname);
  return query select 'errore'::text, 'tabella senza ramo'::text, t.tabella, null::text, 'ramo «da assegnare»'::text
    from albero_tabelle t where t.ramo = 'da assegnare';
  return query select 'errore'::text, 'chiave esterna fuori dall''albero'::text, c.conrelid::regclass::text, a.attname::text, 'punta a ' || c.confrelid::regclass::text
    from pg_constraint c
    cross join lateral generate_subscripts(c.conkey,1) k(i)
    join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[k.i]
    where c.contype = 'f' and c.connamespace = 'public'::regnamespace
      and not exists (select 1 from albero_relazioni r where r.da_tabella = c.conrelid::regclass::text and r.da_colonna = a.attname);
  return query select 'errore'::text, 'legame scritto ma non protetto'::text, r.da_tabella, r.da_colonna, 'manca la chiave esterna verso ' || r.a_tabella
    from albero_relazioni r where r.protezione = 'chiave esterna'
      and not exists (select 1 from pg_constraint c
                      cross join lateral generate_subscripts(c.conkey,1) k(i)
                      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[k.i]
                      join pg_attribute af on af.attrelid = c.confrelid and af.attnum = c.confkey[k.i]
                      where c.contype = 'f' and c.conrelid::regclass::text = r.da_tabella and a.attname = r.da_colonna
                        and c.confrelid::regclass::text = r.a_tabella and af.attname = r.a_colonna);
  return query select 'errore'::text, 'colonna id fuori dall''albero'::text, col.table_name::text, col.column_name::text, 'scriverla in albero_relazioni'::text
    from information_schema.columns col
    join pg_class k on k.relname = col.table_name and k.relnamespace = 'public'::regnamespace and k.relkind in ('r','p')
    where col.table_schema = 'public' and (col.column_name ~ '_id$' or col.column_name ~ '^id_')
      and not exists (select 1 from albero_relazioni r where r.da_tabella = col.table_name and r.da_colonna = col.column_name)
      and not exists (select 1 from pg_constraint p join pg_attribute a on a.attrelid = p.conrelid and a.attnum = any(p.conkey)
                      where p.contype = 'p' and p.conrelid = k.oid and a.attname = col.column_name and array_length(p.conkey,1) = 1);
  return query select 'errore'::text, 'collegamento non previsto'::text, 'collegamenti'::text, x.da_tipo || ' → ' || x.a_tipo, count(*)::text || ' righe'
    from collegamenti x where not exists (select 1 from collegamenti_ammessi m where m.da_tipo = x.da_tipo and m.a_tipo = x.a_tipo)
    group by x.da_tipo, x.a_tipo;
  for rr in select ct.tipo, ct.tabella, ct.colonna from collegamenti_tipi ct loop
    execute format('select count(*) from collegamenti x where (x.da_tipo = $1 and not exists (select 1 from public.%1$I t where t.%2$I::text = x.da_id))
                       or (x.a_tipo = $1 and not exists (select 1 from public.%1$I t where t.%2$I::text = x.a_id))', rr.tabella, rr.colonna)
      into n using rr.tipo;
    if n > 0 then return query select 'dato da sistemare'::text, 'collegamento verso una riga che non esiste'::text, 'collegamenti'::text, rr.tipo, n::text || ' righe'; end if;
  end loop;
  -- Each source column is paired with the target at the same ordinal.
  -- For NOT VALID keys verify the entire tuple, including MATCH FULL partial nulls.
  for rr in
    select c.conrelid::regclass::text t,
           string_agg(a.attname, ', ' order by k.i) col,
           c.confrelid::regclass::text a_t, c.confmatchtype,
           string_agg(format('x.%I is not null', a.attname), ' AND ' order by k.i) all_present,
           string_agg(format('x.%I is not null', a.attname), ' OR ' order by k.i) any_present,
           string_agg(format('y.%I = x.%I', af.attname, a.attname), ' AND ' order by k.i) matches
    from pg_constraint c
    cross join lateral generate_subscripts(c.conkey,1) k(i)
    join pg_attribute a on a.attrelid=c.conrelid and a.attnum=c.conkey[k.i]
    join pg_attribute af on af.attrelid=c.confrelid and af.attnum=c.confkey[k.i]
    where c.contype='f' and c.connamespace='public'::regnamespace and not c.convalidated
    group by c.oid, c.conrelid, c.confrelid, c.confmatchtype
  loop
    execute format('select count(*) from %s x where (%s) and not exists (select 1 from %s y where %s)',
      rr.t, case when rr.confmatchtype='f' then rr.any_present else rr.all_present end,
      rr.a_t, rr.matches) into n;
    if n > 0 then return query select 'dato da sistemare'::text, 'riga che punta a una riga che non esiste'::text, rr.t, rr.col, n::text || ' righe'; end if;
  end loop;
  return query
    select 'dato da sistemare'::text, 'soggetto da documentare'::text,
           'preventivi_pagamenti'::text, 'soggetto_id'::text, count(*)::text || ' righe'
    from public.preventivi_pagamenti where soggetto_id is null having count(*) > 0;
  return query
    select 'dato da sistemare'::text, 'identita fiscale da verificare'::text,
           'fatture_estere'::text, 'soggetto_id'::text, count(*)::text || ' righe'
    from public.fatture_estere where soggetto_id is null having count(*) > 0;
  for rr in select * from albero_relazioni ar where ar.protezione = 'per testo: da sistemare' loop
    execute format('select count(*) from public.%I x where nullif(trim(x.%I::text), '''') is not null and not exists (select 1 from public.%I y where upper(trim(y.%I::text)) = upper(trim(x.%I::text)))',
                   rr.da_tabella, rr.da_colonna, rr.a_tabella, rr.a_colonna, rr.da_colonna) into n;
    if n > 0 then return query select 'dato da sistemare'::text, 'legame per testo che non trova la riga'::text, rr.da_tabella, rr.da_colonna, n::text || ' righe senza ' || rr.a_tabella; end if;
  end loop;
end $function$;
