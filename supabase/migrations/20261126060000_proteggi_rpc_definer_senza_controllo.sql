-- Impedisce l'invocazione anonima/non autorizzata di RPC SECURITY DEFINER
-- che leggono dati interni o aggiornano contabilità, inventario e fascicoli.
-- Mantiene i flussi con utente ammesso, service_role e chiamate interne senza JWT
-- (per esempio pg_cron). Non cambia i permessi o le funzioni pubbliche a token.

DO $migration$
DECLARE
  v_oid oid;
  v_signature text;
  v_definition text;
  v_body_start integer;
  v_begin_offset integer;
  v_begin_position integer;
  v_signatures constant text[] := ARRAY[
    'public.albero_controllo()',
    'public.dipendente_id_da_nome(text)',
    'public.drive_copie_prepara()',
    'public.drive_inventario_dopo_copie()',
    'public.drive_inventario_giro()',
    'public.drive_inventario_rifai()',
    'public.fatture_cassa_da_metodo()',
    'public.reg_aggiorna_fascicoli()',
    'public.riscossione_leggi_piani()',
    'public.soggetto_id_cliente(text, text)'
  ];
BEGIN
  FOREACH v_signature IN ARRAY v_signatures LOOP
    v_oid := to_regprocedure(v_signature);
    IF v_oid IS NULL THEN
      RAISE EXCEPTION 'Funzione mancante: %', v_signature;
    END IF;

    v_definition := pg_get_functiondef(v_oid);
    v_body_start := strpos(v_definition, 'AS $function$');
    IF v_body_start = 0 THEN
      RAISE EXCEPTION 'Corpo PL/pgSQL non riconosciuto: %', v_signature;
    END IF;

    v_body_start := v_body_start + length('AS $function$');
    v_begin_offset := strpos(lower(substr(v_definition, v_body_start)), 'begin');
    IF v_begin_offset = 0 THEN
      RAISE EXCEPTION 'Blocco BEGIN non trovato: %', v_signature;
    END IF;
    v_begin_position := v_body_start + v_begin_offset - 1;

    v_definition :=
      left(v_definition, v_begin_position + length('begin') - 1)
      || E'\n  IF auth.role() IS NOT NULL\n     AND auth.role() <> ''service_role''\n     AND NOT public.ammesso() THEN\n    RAISE EXCEPTION ''accesso non consentito'';\n  END IF;\n'
      || substr(v_definition, v_begin_position + length('begin'));

    EXECUTE v_definition;
  END LOOP;

  FOREACH v_signature IN ARRAY v_signatures LOOP
    v_oid := to_regprocedure(v_signature);
    IF pg_get_functiondef(v_oid) NOT ILIKE '%auth.role()%service_role%public.ammesso()%accesso non consentito%' THEN
      RAISE EXCEPTION 'Verifica protezione fallita: %', v_signature;
    END IF;
  END LOOP;
END
$migration$;
