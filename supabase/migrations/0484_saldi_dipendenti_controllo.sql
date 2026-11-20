-- 0484: controllo dei saldi dipendenti del 20/11/2026 e risposta del titolare su Antonietta (non pagata). Solo promemoria, nessuna scrittura sui dati. Nessun drop, nessuna cancellazione.
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-27', 'Saldi dipendenti: controllo del 20/11/2026 (Antonietta non pagata, residui vecchi)',
$t$Controllo dei saldi del partitario stipendi (pagato meno cedolini, esclusi i rimborsi ai soci):
- Ogni cedolino da aprile a ottobre 2026 risulta pagato per intero il mese dopo; gennaio-marzo pagati a rate. Il ciclo del 2026 è a posto.
- Pocci: a fine 2025 gli erano dovuti 1.071,00 € (arretrati); il bonifico del 06/11 li ha pagati: saldo zero. Tralasciato come deciso.
- Iazzetta: la paga di luglio (1.380,00 €) era stata pagata con bonifico bancario del 06/08/2026 (ricevuta Banco BPM): scritto nel partitario, saldo zero.
- Antonietta: 10 cedolini 2026 (11.525,00 €) senza pagamenti; risposta del titolare: NON è stata pagata. Resta un debito di 19.721,00 € dal 2024 (nessuna scrittura).
- Residui vecchi costanti (pagato in più dei cedolini da prima di novembre 2025): Moscato +11.235,38 €, Taiano +9.689,40 €, Capezzuto +8.927,67 €, Parisi +8.011,00 €, Vespa +6.734,60 €, Russo +2.598,83 €, Lesina +2.030,00 €, Guarino +1.117,86 €, Carotenuto +776,00 €, Murolo +244,17 €; Sankapala −755,00 € (da avere). Non sono errori del 2026: vengono da pagamenti degli anni 2023-2025 (arretrati, liquidazioni, acconti). Da guardare quando serve.$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Saldi dipendenti: controllo del 20/11/2026%');
