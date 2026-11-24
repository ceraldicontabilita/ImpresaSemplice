-- 0658: «Cose da guardare»: importi con il punto delle migliaia e la virgola dei decimali (10.731,05 €) e singolare di «comunicazione».
do $$
declare f text;
begin
  f := pg_get_functiondef('privato.cose_da_guardare_interna()'::regprocedure);
  f := replace(f, 'to_char(x, ''FM999G999G990D00'')', 'translate(to_char(x, ''FM999G999G990D00''), '',.'', ''.,'')');
  f := replace(f, 'to_char((select coalesce(sum(saldo), 0) from public.f24_unici), ''FM999G999G990'')', 'translate(to_char((select coalesce(sum(saldo), 0) from public.f24_unici), ''FM999G999G990''), '',.'', ''.,'')');
  f := replace(f, '''titolo'', n || '' comunicazioni di lavoro da vedere''', '''titolo'', n || case when n = 1 then '' comunicazione di lavoro da vedere'' else '' comunicazioni di lavoro da vedere'' end');
  if f !~ 'translate\(to_char\(x' or f !~ 'comunicazione di lavoro' then raise exception 'funzione non modificata'; end if;
  execute f;
end $$;
