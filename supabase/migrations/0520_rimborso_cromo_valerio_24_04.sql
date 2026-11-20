-- 0520: rimborso a Valerio della fattura Cromo ET2070 (424,56 €, pagata il 20/03/2026 con la sua carta personale).
-- Regola del titolare (20/11/2026): la data del rimborso è il giorno dopo il pagamento (21/03/2026) se in cassa c'è disponibilità, altrimenti il primo giorno successivo in cui c'è.
-- Disponibilità di cassa del giorno = contanti dei corrispettivi (corrispettivi.pagato_contanti) + uscite della Prima nota cassa − contanti versati in banca (BPM «vers. contanti»), dal 01/01/2026;
-- il saldo è sotto 424,56 € fino al 23/04/2026 (−316,05 €) e il 24/04/2026 è 523,20 €: dopo il rimborso restano 98,64 €. Data scelta: 24/04/2026.
-- La funzione registra l'uscita in Prima nota cassa (categoria «rimborso carte personali») e la aggancia al pagamento: la fattura risulta rimborsata. Nessun drop, nessuna cancellazione.
select public.rimborso_carte_personali_registra('Valerio Ceraldi', date '2026-04-24', 424.56, 'Cromo ET2070: pagata il 20/03/2026 con la carta personale; data = primo giorno con disponibilità di cassa dopo il pagamento (regola del titolare 20/11/2026)');
