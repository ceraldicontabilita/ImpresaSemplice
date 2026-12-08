do $$
declare d text := pg_get_viewdef('public.tributi_pagina'::regclass, true);
declare a text := $q$'da_confermare', p.da_confermare) ORDER BY p.ruolo)$q$;
declare b text := $q$'da_confermare', p.da_confermare, 'esito_banca', p.esito_banca, 'movimento_id', p.movimento_id, 'data_addebito', mb.data_contabile, 'importo_addebito', mb.importo) ORDER BY p.ruolo)$q$;
begin
  if position(a in d)=0 then raise exception 'punto di innesto non trovato'; end if;
  d := replace(d, a, b);
  d := replace(d, $q$LEFT JOIN documenti doc ON doc.id = p.documento_id$q$, $q$LEFT JOIN documenti doc ON doc.id = p.documento_id
             LEFT JOIN movimenti_banca mb ON mb.id = p.movimento_id$q$);
  if position('mb.data_contabile' in d)=0 or position('LEFT JOIN movimenti_banca mb' in d)=0 then raise exception 'sostituzione incompleta'; end if;
  execute 'create or replace view public.tributi_pagina as ' || d;
end $$;
