-- Eseguire nell'ambiente SQL di test dopo la migrazione. Il controllo ripristina tutte le righe.
begin;
create temporary table pp_prima on commit drop as select id,to_jsonb(p) as prima from public.prima_nota p;
select set_config('request.jwt.claims','{"role":"service_role"}', true);
do $test$
declare risultato jsonb; variazioni int;
begin
  risultato := public.contabilita_pagamenti_elettronici();
  if risultato->>'paypal_riconciliate' is distinct from '0' or risultato->>'paypal_nuove' is distinct from '0' then raise exception 'Eseguita registrazione PayPal'; end if;
  if exists (select from pp_prima b full join public.prima_nota p using(id) where b.id is null or p.id is null or (to_jsonb(p) <> b.prima and (b.prima->>'registro' is distinct from 'carta' or b.prima->>'esito' is distinct from 'dichiarato' or p.riferimento not like 'Carta %'))) then raise exception 'Variazione fuori dal ramo carta dichiarato'; end if;
  select count(*) into variazioni from pp_prima b join public.prima_nota p using(id) where to_jsonb(p) <> b.prima;
  if variazioni <> (risultato->>'carte_riconciliate')::integer then raise exception 'Conteggio carte incoerente'; end if;
  risultato := public.contabilita_pagamenti_elettronici();
  if risultato <> '{"paypal_riconciliate":0,"paypal_nuove":0,"carte_riconciliate":0}'::jsonb then raise exception 'Seconda esecuzione non idempotente'; end if;
end $test$;
rollback;
