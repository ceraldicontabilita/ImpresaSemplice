-- 0392: modelli F24 dello studio e copie Entratel: tre difetti di lettura corretti (19/11/2026).
-- Già applicato sul database il 19/11/2026 (migrazioni f24_sportello_sezione_ici, f24_modelli_rata_a_due_cifre, f24_modelli_inps_periodo_attaccato, f24_modelli_tributi_locali_caselle); questo file le conserva.
-- Si può rieseguire: ogni blocco si applica solo se la correzione non c'è già. Nessuna parola di cancellazione.
-- Risultato misurato: modelli F24 con «non letto» da 60 a 24 documenti; f24 (versamenti) da 897 a 955; f24_modelli aumentati.

-- 1) «SEZIONE ICI ED ALTRI TRIBUTI LOCALI» non era riconosciuta: le righe dei tributi locali finivano in REGIONI.
do $do$ declare s text; a text; b text; begin
  s := pg_get_functiondef('public.carica_f24_sportello(uuid)'::regprocedure);
  a := $q$elsif x ~ '^SEZIONE IMU' then v_sez := 'TRIB.LOCALI'$q$;
  b := $q$elsif x ~ '^SEZIONE (IMU|ICI)' then v_sez := 'TRIB.LOCALI'$q$;
  if position(a in s) > 0 then execute replace(s, a, b); end if;
end $do$;
-- Righe già salvate nella sezione sbagliata: si correggono, non si cancellano.
update public.f24_righe set sezione = 'TRIB.LOCALI', ente = 'F839',
       codice = coalesce(substring(testo from '^REGIONI F 8 3 9 (\d{4}|[A-Z]{4}) '), codice)
 where sezione = 'REGIONI' and testo ~ '^REGIONI F 8 3 9 ';

-- 2) Modelli dello studio: il mese di riferimento è scritto con 2 cifre («1001 03 2022»), non con 4 («0003»).
do $do$ declare s text; a text; b text; c text; e text; f text; g text; begin
  s := pg_get_functiondef('public.analizza_f24_modello(text)'::regprocedure);
  a := $q$(?: (\d{4}))? ((?:19|20)\d{2})$$q$;
  b := $q$(?: (\d{4}|\d{2}))? ((?:19|20)\d{2})$$q$;
  c := $q$if v_rata ~ '^00(0[1-9]|1[0-2])$' then v_mese := substr(v_rata, 3)::int; end if;$q$;
  e := $q$if v_rata ~ '^00(0[1-9]|1[0-2])$' then v_mese := substr(v_rata, 3)::int; elsif v_rata ~ '^(0[1-9]|1[0-2])$' then v_mese := v_rata::int; end if;$q$;
  f := $q$substr(v_rata, 1, 2) || '/' || substr(v_rata, 3, 2)$q$;
  g := $q$case when length(v_rata) = 2 then v_rata else substr(v_rata, 1, 2) || '/' || substr(v_rata, 3, 2) end$q$;
  if position(a in s) > 0 and position(c in s) > 0 and position(f in s) > 0 then execute replace(replace(replace(s, a, b), c, e), f, g); end if;
end $do$;

-- 3) Sezione INPS: il periodo è scritto attaccato («092022» = 09/2022).
do $do$ declare s text; a text; b text; begin
  s := pg_get_functiondef('public.analizza_f24_modello(text)'::regprocedure);
  a := $q$(\d{2}) ((?:19|20)\d{2})(?: (\d{2}) ((?:19|20)\d{2}))?$'$q$;
  b := $q$(\d{2}) ?((?:19|20)\d{2})(?: (\d{2}) ?((?:19|20)\d{2}))?$'$q$;
  if position(a in s) > 0 then execute replace(s, a, b); end if;
end $do$;

-- 4) Tributi locali: dopo il codice del Comune ci sono caselle («X» = saldo, «1» o «21» = numero immobili) prima del codice tributo.
do $do$ declare s text; a text; b text; begin
  s := pg_get_functiondef('public.analizza_f24_modello(text)'::regprocedure);
  a := $q$elsif v_sez = 'TRIB.LOCALI' then$q$;
  b := $q$elsif v_sez = 'TRIB.LOCALI' then
      v_id := regexp_replace(v_id, '^([A-Z] ?\d ?\d ?\d) (?:[A-Z] )?(?:\d{1,3} )?(?=[0-9A-Z]{4}(?: |$))', '\1 ');$q$;
  if position(a in s) > 0 and position(b in s) = 0 then execute replace(s, a, b); end if;
end $do$;
