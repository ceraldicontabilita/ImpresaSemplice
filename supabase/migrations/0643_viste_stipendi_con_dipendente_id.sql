-- 0631: viste degli stipendi con dipendente_id (titolare 22/11/2026: «parti dalle viste degli stipendi»; l'albero è la regola, le pagine usano l'id).
-- 1) il trigger dipendente_id_compila ricalcola l'id quando cambia il nome (riassegnazioni dei pagamenti), se l'id non è stato cambiato a mano;
-- 2) dipendente_id aggiunto come ultima colonna di cedolini_pagamento_stato, pagamenti_cedolino_stato, paghe_cedolini e paghe_pagamenti
--    (la pagina «Fascicolo paghe» le legge; il resto delle viste raggruppa per nome uguale per ogni persona, ora identico al nome intero).
create or replace function public.dipendente_id_compila() returns trigger
language plpgsql as $fn$
begin
  if tg_op = 'UPDATE' and new.dipendente is distinct from old.dipendente and new.dipendente_id is not distinct from old.dipendente_id then
    new.dipendente_id := public.dipendente_id_da_nome(new.dipendente);
  elsif new.dipendente_id is null and nullif(trim(new.dipendente), '') is not null then
    new.dipendente_id := public.dipendente_id_da_nome(new.dipendente);
  end if;
  return new;
end $fn$;

do $do$
declare r record; d text;
begin
  for r in select * from (values ('cedolini_pagamento_stato', 'c'), ('pagamenti_cedolino_stato', 'p'), ('paghe_cedolini', 'p'), ('paghe_pagamenti', 'p')) as t(v, a) loop
    d := pg_get_viewdef(('public.' || r.v)::regclass);
    d := regexp_replace(d, ';\s*$', '');
    if d !~ E'\n   FROM \\(' or d ~ 'dipendente_id' then raise exception 'vista % non adatta', r.v; end if;
    d := regexp_replace(d, E'\n   FROM \\(', E',\n    ' || r.a || E'.dipendente_id\n   FROM (');
    execute 'create or replace view public.' || r.v || ' with (security_invoker = true) as ' || d;
  end loop;
end $do$;
