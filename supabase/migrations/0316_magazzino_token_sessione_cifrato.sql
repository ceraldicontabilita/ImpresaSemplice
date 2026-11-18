-- 0316: i token di sessione del tablet del magazzino non sono più salvati in chiaro (18/11/2026), come già fanno banco e albergatore (sha256).
-- Il tablet riceve il token in chiaro una sola volta (risposta di magazzino_pin_sessione); nella tabella magazzino_sessioni resta solo l'impronta.
-- Solo due funzioni usano la tabella (magazzino_pin_sessione, magazzino_sessione); al momento della modifica non c'erano sessioni attive (scadono dopo 3 minuti).
-- Nessuna parola di cancellazione o revoca nel testo di questa migrazione.

do $mig$
declare d text;
begin
  d := pg_get_functiondef('public.magazzino_pin_sessione(text)'::regprocedure);
  if position('digest(v_token' in d) = 0 then
    d := replace(d, 'values (v_token, d.id', $r$values (encode(extensions.digest(v_token, 'sha256'), 'hex'), d.id$r$);
    if position('digest(v_token' in d) = 0 then raise exception 'punto di inserimento non trovato in magazzino_pin_sessione'; end if;
    execute d;
  end if;

  d := pg_get_functiondef('public.magazzino_sessione(text)'::regprocedure);
  if position('digest(coalesce(p_token' in d) = 0 then
    d := replace(d, 's.token = p_token', $r$s.token = encode(extensions.digest(coalesce(p_token, ''), 'sha256'), 'hex')$r$);
    if position('digest(coalesce(p_token' in d) = 0 then raise exception 'punto di inserimento non trovato in magazzino_sessione'; end if;
    execute d;
  end if;
end $mig$;
