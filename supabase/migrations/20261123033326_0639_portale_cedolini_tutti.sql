do $$
declare d text;
begin
  d := pg_get_functiondef('public.portale_dati(text)'::regprocedure);
  if position('order by ce.anno desc, ce.mese desc limit 36) c' in d) > 0 then
    d := replace(d, 'order by ce.anno desc, ce.mese desc limit 36) c', 'order by ce.anno desc, ce.mese desc, ce.tipo) c');
    execute d;
  end if;
end $$;
