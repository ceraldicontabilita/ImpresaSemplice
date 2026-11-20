-- 0492: risposte del titolare sui cedolini senza pagamento (20/11/2026): Liuzza 2025, Valerio e Vincenzo ago-ott 2026 e Antonietta NON pagati. Solo promemoria, nessuna scrittura sui dati. Nessun drop, nessuna cancellazione.
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-27', 'Salari: cedolini senza pagamento dopo i collegamenti (20/11/2026)',
$t$Dopo il collegamento dei cedolini ai bonifici (scheda «Cedolini e bonifici», da dicembre 2022): 582 cedolini pagati, 26 pagati in parte (15.077 € da pagare), 46 senza pagamento (46.999 €). Risposte del titolare:
- Marina Liuzza: i 11 cedolini del 2025 (febbraio-dicembre, 9.932 €) NON sono stati pagati: debito aperto, nessuna scrittura.
- Valerio e Vincenzo Ceraldi: gli stipendi di agosto-ottobre 2026 (circa 9.000 € e 3.150 €) NON sono stati pagati (i bonifici da 1.500 € sono rimborsi di finanziamento): debito della società verso i soci, nessuna scrittura.
- Antonietta Ceraldi: non pagata (19.721 € dal 2024).
Restano da guardare, nella scheda, i «pagati in parte» e i bonifici senza cedolino (44 bonifici, 52.300 €, e 35 in parte, 24.678 €): per esempio Capezzuto, Parisi, Vespa, Carotenuto e Moscato.$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Salari: cedolini senza pagamento dopo i collegamenti%');
