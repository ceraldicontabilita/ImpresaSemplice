-- 0394: ultimi 24 modelli F24 non letti, letti uno per uno (19/11/2026, richiesta del titolare).
-- Già applicato sul database il 19/11/2026 (migrazioni f24_modelli_importi_attaccati_generale, f24_modelli_etichette_e_rata_doppia, f24_modelli_rata_doppia_su_riga,
-- f24_modelli_decimali_a_cifre_sparse, f24_modelli_tributi_locali_piu_caselle, f24_sportello_data_con_etichetta, f24_sportello_saldo_finale_variante_2006,
-- f24_ultimi_modelli_motivi_e_promemoria, f24_motivi_ripetuti_dopo_riletture); questo file le conserva. Ogni blocco si applica solo se la correzione non c'è già. Nessuna parola di cancellazione.
-- Risultato misurato: modelli «non letti» da 24 a 0; f24 (versamenti) da 955 a 981; f24_modelli da 380 a 394; totali = saldo su tutte le righe.

-- analizza_f24_modello: sei varianti di stampa
do $do$ declare s text; r text[]; i int; begin
  s := pg_get_functiondef('public.analizza_f24_modello(text)'::regprocedure);
  r := array[
    -- 1) importi senza separatore dei decimali («3.35000,» = 3.350,00) in ogni PDF senza importi con la virgola
    $q$v_attaccati := p_testo ~ 'Da inviare Entratel';$q$, $q$v_attaccati := p_testo ~ 'Da inviare Entratel' or (p_testo !~ '\d,\d{2}(?!\d)' and p_testo ~ '\d{3}, ?,');$q$,
    -- 2) etichette di sezione maiuscole davanti alla riga («IMPOSTE DIRETTE – IVA 1701 02 2023 11 50»)
    $q$x := regexp_replace(x, '^(?:[a-z''./]+ +)+', '');$q$, $q$x := regexp_replace(x, '^(?:[a-z''./]+ +)+', '');
    x := regexp_replace(x, '^(?:IMPOSTE DIRETTE [–-] IVA|RITENUTE ALLA FONTE|ALTRI TRIBUTI ED INTERESSI) +', '');
    x := regexp_replace(x, '(?<![\d.,])(\d{2}) (\d{2}) ((?:19|20)\d{2})(?!\d)', '\1\2 \3');$q$,
    -- 3) importi con cifre decimali separate («446 6 1» = 446,61)
    $q$v_pag text; v_attaccati boolean;$q$, $q$v_pag text; v_attaccati boolean; v_sparse boolean;$q$,
    $q$-- etichetta «SALDO (I L)» stampata in coda a una riga tributo$q$, $q$if v_sparse then x := regexp_replace(x, '(?<![\d.,])(\d{1,3}(?:\.\d{3})*) (\d) (\d)(?!\d)', '\1,\2\3', 'g'); end if;
    -- etichetta «SALDO (I L)» stampata in coda a una riga tributo$q$,
    $q$for x in select s.riga$q$, $q$v_sparse := p_testo !~ '\d,\d{2}(?!\d)' and p_testo ~ '\d{2,3} \d \d \+ ';
  for x in select s.riga$q$,
    -- 4) tributi locali con più caselle spuntate («F 8 3 9 X X 1 3918 2019»)
    $q$(?:[A-Z] )?(?:\d{1,3} )?(?=[0-9A-Z]{4}(?: |$))$q$, $q$(?:[A-Z] ){0,3}(?:\d{1,3} )?(?=[0-9A-Z]{4}(?: |$))$q$
  ];
  i := 1;
  while i < array_length(r, 1) loop
    if position(r[i] in s) > 0 and position(r[i+1] in s) = 0 then s := replace(s, r[i], r[i+1]); end if;
    i := i + 2;
  end loop;
  execute s;
end $do$;

-- carica_f24_sportello: data con etichetta «cod. ABI CAB» e saldo finale con scritte in mezzo (copie 2004-2006)
do $do$ declare s text; begin
  s := pg_get_functiondef('public.carica_f24_sportello(uuid)'::regprocedure);
  if position($q$(?: cod\. ABI CAB)?\n'$q$ in s) = 0 then
    s := replace(s, $q$'\n((?:\d ){7}\d) (\d{5}) (\d{5})\n'$q$, $q$'\n((?:\d ){7}\d) (\d{5}) (\d{5})(?: cod\. ABI CAB)?\n'$q$);
  end if;
  if position($q$SALDO FINALE[\s\S]{0,150}?EURO$q$ in s) = 0 then
    s := replace(s, $q$public.importo_it(substring(t from 'SALDO FINALE\s*\n(?:EURO )?\+?\s*\n?([\d.]+,\d{2})')));$q$,
      $q$public.importo_it(substring(t from 'SALDO FINALE\s*\n(?:EURO )?\+?\s*\n?([\d.]+,\d{2})')),
    public.importo_it(substring(t from 'SALDO FINALE[\s\S]{0,150}?EURO\s*\n[^\n]*?(\d[\d.]*,\d{2})')));$q$);
  end if;
  execute s;
end $do$;

-- Motivi corretti dopo la lettura: documenti che non sono modelli dell'azienda
update public.documenti set motivo = 'non è un F24: avviso di liquidazione dell''Agenzia delle Entrate (Direzione provinciale di Salerno) intestato a Ceraldi Antonietta, con modelli F24 allegati: documento personale (letto il 19/11/2026)'
 where nome_file like '%TEX20233T00338100000120%' and (motivo like 'F24 non letto%' or motivo like 'Modello F24 non letto%');
update public.documenti set motivo = 'F24 «versamenti con elementi identificativi» (ELIDE), tributo 1501, anno 2017, importo e saldo 672,00, intestato a Ceraldi Michele: personale, non caricato tra i modelli dell''azienda (letto il 19/11/2026)'
 where nome_file = 'CERALDI F24ELIDE - RICEVUTO IL 19-04-2017.pdf' and motivo like 'Modello F24 non letto%';
update public.documenti set motivo = 'F24 «versamenti con elementi identificativi» (ELIDE), tributo 1501, anno 2022, importo e saldo 672,00 (3 copie), intestato a Ceraldi Michele: personale, non caricato tra i modelli dell''azienda (letto il 19/11/2026)'
 where nome_file = '2022-04-14_info@studioalabiso.com_Elaborato da Gestione modello F24.pdf' and motivo like 'Modello F24 non letto%';
update public.documenti set motivo = 'modulo F24 semplificato in bianco: nessun tributo e nessun importo (letto il 19/11/2026)'
 where nome_file = 'modelloF24semplificato.pdf' and (motivo like 'F24 non letto%' or motivo like 'F24 semplificato non letto%');
update public.documenti set motivo = 'F24 semplificato IMU 2014 (3 righe, saldo 714,00) nella categoria «Da eliminare - F24 pregressi»: non letto di proposito (letto il 19/11/2026)'
 where nome_file = 'F24 2014.pdf' and (motivo like 'F24 non letto%' or motivo like 'F24 semplificato non letto%');
update public.documenti set motivo = 'non è un F24: avviso del Comune di Napoli (TARI/IMU) con i modelli F24 allegati (letto il 19/11/2026)'
 where nome_file ~ 'WF8392' and motivo like 'F24 non letto%';
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select '2026-11-26', 'F24 personali dentro i dati dell''azienda: Michele Ceraldi e Antonietta Ceraldi (19/11/2026)', $d$Leggendo i modelli F24 ho trovato F24 intestati a persone, non alla ditta: 8 versamenti e 50 modelli a nome di Ceraldi Michele (codice fiscale CRLMHL50R01F352F, per lo più IMU) e 3 modelli a nome di Ceraldi Antonietta. Sono nelle tabelle F24 dell'azienda insieme a quelli di Ceraldi Group (854 versamenti). Hai detto che le cose di Michele vanno nella cartella dei dati personali. Domanda: li tolgo dai totali e dalle pagine F24 dell'azienda (restano nel database, segnati come personali)? Sì = li separo; No = restano dove sono.
Altri 3 file letti e lasciati fuori: due F24 ELIDE di Michele (1501, 672,00 nel 2017 e nel 2022) e due avvisi di liquidazione dell'Agenzia delle Entrate a nome di Antonietta.$d$
where not exists (select 1 from public.promemoria_titolare where argomento like 'F24 personali dentro i dati dell''azienda%');
