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
  for rr in select * from albero_relazioni ar where ar.protezione = 'per testo: da sistemare' loop
    if rr.da_tabella='preventivi_pagamenti' and rr.da_colonna='fornitore' then
      select count(*) into n from public.preventivi_pagamenti p
      where nullif(trim(p.fornitore),'') is not null
        and not exists(select 1 from public.fatture f join public.soggetti s on s.id=f.soggetto_id where f.id=p.fattura_id)
        and not exists(select 1 from public.soggetti s where upper(trim(s.denominazione))=upper(trim(p.fornitore)));
    else
    execute format('select count(*) from public.%I x where nullif(trim(x.%I::text), '''') is not null and not exists (select 1 from public.%I y where upper(trim(y.%I::text)) = upper(trim(x.%I::text)))',
                   rr.da_tabella, rr.da_colonna, rr.a_tabella, rr.a_colonna, rr.da_colonna) into n;
    end if;
    if n > 0 then return query select 'dato da sistemare'::text, 'legame per testo che non trova la riga'::text, rr.da_tabella, rr.da_colonna, n::text || ' righe senza ' || rr.a_tabella; end if;
  end loop;
end $function$

