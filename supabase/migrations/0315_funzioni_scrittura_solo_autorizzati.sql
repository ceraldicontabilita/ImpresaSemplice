-- 0315: 23 funzioni SECURITY DEFINER si potevano chiamare senza accesso (ruolo anon, con la sola chiave pubblica del sito) e non controllavano chi sei:
-- prima_nota_inserisci (scrive la prima nota), avviso_imposta_chiuso (chiude gli avvisi delle imposte), carica_* e leggi_* dei documenti di carte, POS, SumUp,
-- PayPal, Satispay e fatture estere, aggancia_*, avvisi_fatture_estere, ricalcola_incassi_pos. Trovate il 18/11/2026 insieme alla falla delle viste (0314).
-- Correzione senza revoche: all'inizio di ognuna una guardia — «anon» respinto; «authenticated» respinto se non è in utenti_ammessi (il sito permette di creare un accesso da soli);
-- passano le chiamate senza utente (comandi dal database, funzioni di servizio con service_role, cron). Stesso schema già usato dalle funzioni avvia_*.
-- Non toccate: carta_pubblica (menu pubblico), bb_ospite_apri (ospite con codice), bb_alb_camere (albergatore con token) e le funzioni che controllano già ammesso() o il ruolo.
-- La pagina Prima nota (utente autorizzato) continua a funzionare. Nessuna parola di cancellazione o revoca.

do $mig$
declare r record; d text; guardia constant text :=
  E'begin\n  if coalesce(auth.role(), '''') = ''anon'' then raise exception ''non autorizzato''; ' ||
  E'elsif coalesce(auth.role(), '''') = ''authenticated'' and not public.ammesso() then raise exception ''non autorizzato''; end if;';
begin
  for r in
    select p.oid, p.proname
    from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.prokind = 'f' and p.prosecdef
      and has_function_privilege('anon', p.oid, 'execute')
      and p.prosrc !~* 'ammesso\(\)' and p.prosrc !~* 'auth\.role\(\)'
      and p.proname not in ('carta_pubblica', 'bb_ospite_apri', 'bb_alb_camere')
  loop
    d := pg_get_functiondef(r.oid);
    d := regexp_replace(d, '\mbegin\M', guardia, 'i');
    if position('non autorizzato' in d) = 0 then raise exception 'guardia non inserita in %', r.proname; end if;
    execute d;
  end loop;
end $mig$;
