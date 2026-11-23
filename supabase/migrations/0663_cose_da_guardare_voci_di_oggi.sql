-- 0663 (tappa 3, 23/11/2026): «Cose da guardare» è l'unica pagina di partenza. Si aggiungono qui le voci della vecchia pagina «Da fare» (Oggi) e di «Le stanze»:
-- fatture senza pagamento, controllo di ogni mattina (3 tipi), carte personali, carrello, lavagna, banco, magazzino, schede tecniche, dipendenti senza PIN.
-- Stesse viste e stessi testi di prima; nessun dato nuovo.
do $$
declare f text; marcatore text := E'  select coalesce(jsonb_agg(jsonb_build_object(''etichetta'', e, ''quanti'', q) order by o), ''[]''::jsonb) into v_trib';
        nuove text := $voci$
  -- Voci della vecchia pagina «Da fare» (Oggi), ora tutte qui: una sola pagina di partenza (tappa 3, 23/11/2026)
  select count(*), coalesce(sum(importo), 0) into n, x from public.fatture_da_pagare;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'fatture_senza_pagamento', 'gravita', 'rosso', 'quanti', n, 'titolo', n || case when n = 1 then ' fattura del 2026 senza pagamento registrato' else ' fatture del 2026 senza pagamento registrato' end, 'dettaglio', 'importo ' || translate(to_char(x, 'FM999G999G990D00'), ',.', '.,') || ' €', 'pagina', 's3/pagare'); end if;
  select count(*), coalesce(sum(residuo), 0) into n, x from public.controllo_mattina where tipo = 'ancora_da_pagare';
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'fatture_ancora_da_pagare', 'gravita', 'rosso', 'quanti', n, 'titolo', n || case when n = 1 then ' fattura ancora da pagare o da chiarire' else ' fatture ancora da pagare o da chiarire' end, 'dettaglio', 'residuo ' || translate(to_char(x, 'FM999G999G990D00'), ',.', '.,') || ' €', 'pagina', 's3/collegare'); end if;
  select count(*), coalesce(sum(residuo), 0) into n, x from public.controllo_mattina where tipo = 'addebito_diretto_in_ritardo';
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'addebiti_in_ritardo', 'gravita', 'rosso', 'quanti', n, 'titolo', n || ' addebiti diretti non arrivati dopo oltre 45 giorni dalla fattura', 'dettaglio', 'residuo ' || translate(to_char(x, 'FM999G999G990D00'), ',.', '.,') || ' €: da controllare in banca', 'pagina', 's3/collegare'); end if;
  select count(*), coalesce(sum(residuo), 0) into n, x from public.controllo_mattina where tipo = 'addebito_diretto_atteso';
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'addebiti_attesi', 'gravita', 'info', 'quanti', n, 'titolo', n || ' addebiti diretti non ancora scaduti', 'dettaglio', 'residuo ' || translate(to_char(x, 'FM999G999G990D00'), ',.', '.,') || ' €: si aspetta l''addebito in banca', 'pagina', 's3/collegare'); end if;
  select count(*), coalesce(sum(da_rimborsare), 0) into n, x from public.carte_personali_riepilogo where da_rimborsare > 0.004;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'carte_da_rimborsare', 'gravita', 'giallo', 'quanti', n, 'titolo', 'Da rimborsare con carte personali: ' || translate(to_char(x, 'FM999G999G990D00'), ',.', '.,') || ' €', 'dettaglio', 'registra il rimborso dalla cassa', 'pagina', 's3/cartepers'); end if;
  select count(*), count(*) filter (where automatica) into n, t_auto from public.ordini_carrello where ordine_id is null and rimossa_il is null;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'carrello_da_confermare', 'gravita', 'giallo', 'quanti', n, 'titolo', n || case when n = 1 then ' riga nel carrello da confermare' else ' righe nel carrello da confermare' end, 'dettaglio', t_auto || ' prodotti sotto scorta', 'pagina', 's14/ordini'); end if;
  select count(*) into n from public.lavagna_magazzino where stato = 'da_prendere';
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'lavagna_da_prendere', 'gravita', 'giallo', 'quanti', n, 'titolo', n || case when n = 1 then ' prodotto sulla lavagna da prendere dal magazzino' else ' prodotti sulla lavagna da prendere dal magazzino' end, 'dettaglio', 'dalla lavagna del magazzino', 'pagina', 's14/lavagna'); end if;
  select count(*) into n from public.banco_giornata_elenco where not coalesce(chiuso, false) and data in ((now() at time zone 'Europe/Rome')::date, (now() at time zone 'Europe/Rome')::date - 1);
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'banco_senza_venduti', 'gravita', 'giallo', 'quanti', n, 'titolo', n || case when n = 1 then ' prodotto mandato al banco senza i venduti registrati' else ' prodotti mandati al banco senza i venduti registrati' end, 'dettaglio', 'oggi e ieri', 'pagina', 's3/cassa'); end if;
  select count(*) into n from public.magazzino_articoli where prima_data is not null and ((now() at time zone 'Europe/Rome')::date - prima_data) > 30;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'magazzino_lotti_vecchi', 'gravita', 'giallo', 'quanti', n, 'titolo', n || case when n = 1 then ' articolo in magazzino con il lotto più vecchio oltre 30 giorni' else ' articoli in magazzino con il lotto più vecchio oltre 30 giorni' end, 'dettaglio', 'controlla scadenze e rotazione', 'pagina', 's14/magazzino'); end if;
  select count(*) into n from public.schede_tecniche_mancanti;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'schede_mancanti', 'gravita', 'giallo', 'quanti', n, 'titolo', n || case when n = 1 then ' prodotto usato nelle ricette senza scheda tecnica confermata' else ' prodotti usati nelle ricette senza scheda tecnica confermata' end, 'dettaglio', 'inseriscila o confermala dalle schede tecniche', 'pagina', 's14/associa'); end if;
  select count(*) into n from public.magazzino_articoli where nome_nostro_id is null;
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'magazzino_senza_nome', 'gravita', 'info', 'quanti', n, 'titolo', n || case when n = 1 then ' articolo in magazzino senza nome nostro' else ' articoli in magazzino senza nome nostro' end, 'dettaglio', 'si associa dal dizionario', 'pagina', 's14/associa'); end if;
  select count(*) into n from public.dipendenti_elenco where attivo and not coalesce(pin_impostato, false);
  if n > 0 then v_voci := v_voci || jsonb_build_object('chiave', 'dipendenti_senza_pin', 'gravita', 'info', 'quanti', n, 'titolo', n || case when n = 1 then ' dipendente attivo senza PIN per il tablet' else ' dipendenti attivi senza PIN per il tablet' end, 'dettaglio', 'imposta il PIN dall''anagrafica', 'pagina', 's11/anagrafica'); end if;
$voci$;
begin
  f := pg_get_functiondef('privato.cose_da_guardare_interna()'::regprocedure);
  if position(marcatore in f) = 0 then raise exception 'marcatore non trovato'; end if;
  f := replace(f, marcatore, nuove || E'\n\n' || marcatore);
  f := replace(f, 'n integer; x numeric; t text;', 'n integer; x numeric; t text; t_auto integer;');
  if f !~ 'fatture_senza_pagamento' or f !~ 't_auto integer' then raise exception 'funzione non modificata'; end if;
  execute f;
end $$;
