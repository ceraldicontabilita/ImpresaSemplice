-- 0509: promemoria «Fornitori … «misto» da decidere»: dopo la lista movimenti BPM del 20/11/2026 (regola: la lista è ufficiale). Solo testo.
update public.promemoria_titolare
set dettaglio = dettaglio || E'\n\nAGGIORNAMENTO del 20/11/2026 (lista movimenti): Cilatte 506 chiusa, collegata all''assegno 0208770013 del 18/11/2026 (1.384,72 €). Siro 2/3293 (672,00) e 2/3362 (610,00): nella lista movimenti BPM 5462 fino al 18/11/2026 NON c''è nessun addebito di quell''importo né il nome Siro: risultano ancora da pagare (o pagate in contanti): dillo tu. Restano «misto da decidere» 20 fatture.'
where argomento like 'Fornitori: 24 fatture con pagamento «misto» da decidere%' and dettaglio not like '%AGGIORNAMENTO del 20/11/2026 (lista movimenti)%';
