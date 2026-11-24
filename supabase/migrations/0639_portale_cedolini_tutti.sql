-- 0639 (23/11/2026): il portale del dipendente mostra TUTTI i suoi cedolini (prima solo gli ultimi 36),
-- perché ora ci sono anche gli storici fino al 2011 (titolare: «Sì, tutti gli anni»). Ordine: anno, mese, tipo.
do $$
declare d text;
begin
  d := pg_get_functiondef('public.portale_dati(text)'::regprocedure);
  if position('order by ce.anno desc, ce.mese desc limit 36) c' in d) > 0 then
    d := replace(d, 'order by ce.anno desc, ce.mese desc limit 36) c', 'order by ce.anno desc, ce.mese desc, ce.tipo) c');
    execute d;
  end if;
end $$;
