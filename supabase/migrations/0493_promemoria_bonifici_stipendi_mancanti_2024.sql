-- 0493: bonifici degli stipendi mancanti nel 2023-2024 (20/11/2026). Domanda del titolare: «nel database non risultano i cedolini e pagamenti?».
-- Risposta dai dati: cedolini e bonifici ci sono; i bonifici mancano dove nessun estratto che abbiamo li mostra. Estratti del secondo conto BPM (5627) e della BNL (3192) finiscono a dicembre 2023;
-- da gennaio 2024 c'è solo il conto BPM 5462. Mesi con molti meno bonifici che cedolini: settembre 2023 (5 bonifici, 13 cedolini), gennaio 2024 (2 bonifici su 1 persona, 11 cedolini).
-- Risposta del titolare sul conto da cui sono usciti gli stipendi di dicembre 2023: «non lo so». Solo promemoria, nessuna scrittura sui dati. Nessun drop, nessuna cancellazione.
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-27', 'Stipendi: bonifici mancanti nel 2023-2024 (20/11/2026)',
$t$I cedolini e i bonifici sono nel database. I bonifici mancano dove nessun estratto che abbiamo li mostra: gli estratti del secondo conto BPM (5627) e della BNL (3192) finiscono a dicembre 2023; da gennaio 2024 c'è solo il conto BPM 5462.
Mesi con molti meno bonifici che cedolini: settembre 2023 (5 bonifici contro 13 cedolini) e gennaio 2024 (2 bonifici, di una sola persona, contro 11 cedolini: gli stipendi di dicembre 2023). Il titolare non sa da quale conto siano usciti.
Capezzuto: nessun cedolino e nessun bonifico da dicembre 2023 ad agosto 2024 (nove mesi): rapporto interrotto? Resta scoperto il cedolino di novembre 2023 (977,07 €) e 152 € di ottobre 2023.
Cosa serve: l'estratto del conto 5627 (anche di chiusura) e della BNL 3192 per il 2024, in «00 DA LEGGERE»; oppure sapere se si è pagato in contanti o con assegni.$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Stipendi: bonifici mancanti nel 2023-2024%');
