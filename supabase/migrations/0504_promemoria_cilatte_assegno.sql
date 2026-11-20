-- 0504: promemoria «Fornitori: 24 fatture con pagamento «misto» da decidere»: Cilatte 506 pagata con assegno (risposta del titolare 20/11/2026). Solo testo. Nessun drop, nessuna cancellazione.
update public.promemoria_titolare
set dettaglio = dettaglio || E'\n\nAGGIORNAMENTO del 20/11/2026 (Cilatte): fattura 506 del 31/10/2026 (1.384,72 €) pagata con ASSEGNO (risposta del titolare). Il titolare manda l''estratto conto tra poco: con quello si trova il movimento dell''assegno e si collega la fattura. Fino ad allora resta «misto da decidere».'
where argomento like 'Fornitori: 24 fatture con pagamento «misto» da decidere%' and dettaglio not like '%AGGIORNAMENTO del 20/11/2026 (Cilatte)%';
