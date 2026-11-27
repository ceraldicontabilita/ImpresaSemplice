-- 0664: «Cose da guardare»: singolare di «addebito diretto» (1 addebito diretto non arrivato / non ancora scaduto).
do $$
declare f text;
begin
  f := pg_get_functiondef('privato.cose_da_guardare_interna()'::regprocedure);
  f := replace(f, '''titolo'', n || '' addebiti diretti non arrivati dopo oltre 45 giorni dalla fattura''', '''titolo'', n || case when n = 1 then '' addebito diretto non arrivato dopo oltre 45 giorni dalla fattura'' else '' addebiti diretti non arrivati dopo oltre 45 giorni dalla fattura'' end');
  f := replace(f, '''titolo'', n || '' addebiti diretti non ancora scaduti''', '''titolo'', n || case when n = 1 then '' addebito diretto non ancora scaduto'' else '' addebiti diretti non ancora scaduti'' end');
  if f !~ 'addebito diretto non arrivato' or f !~ 'addebito diretto non ancora scaduto' then raise exception 'funzione non modificata'; end if;
  execute f;
end $$;
