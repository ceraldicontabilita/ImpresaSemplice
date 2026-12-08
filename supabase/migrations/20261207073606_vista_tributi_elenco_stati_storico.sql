do $$
declare d text := pg_get_viewdef('public.tributi_elenco_stati'::regclass, true);
begin
  d := replace(d, $q$'Non pagato (cartella da saldare)'$q$, $q$'Pagamento non trovato (cartella da saldare)'$q$);
  d := replace(d, $q$ELSE 'Non pagato'::text$q$, $q$ELSE 'Pagamento non trovato'::text$q$);
  d := replace(d, $q$WHEN base.esito_f24 = 'pagato_in_ritardo'::text THEN 'Pagato in ritardo'::text$q$,
     $q$WHEN base.esito_f24 = 'pagato_in_ritardo'::text THEN 'Pagato in ritardo'::text WHEN base.esito_f24 = 'pagato_trovato_in_cassetto'::text THEN 'Pagato (trovato nel Cassetto)'::text$q$);
  d := replace(d, $q$'pagato_parziale_differenza'::text]$q$, $q$'pagato_parziale_differenza'::text, 'pagato_importo_diverso'::text]$q$);
  if position('Pagato (trovato nel Cassetto)' in d)=0 or position('Pagamento non trovato''::text' in d)=0 or position('pagato_importo_diverso' in d)=0 then
    raise exception 'sostituzione non riuscita: %', left(d, 3000);
  end if;
  execute 'create or replace view public.tributi_elenco_stati with (security_invoker = true) as ' || d;
end $$;
