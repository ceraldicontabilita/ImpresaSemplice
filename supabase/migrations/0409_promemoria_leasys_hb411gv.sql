-- 0409: domande per il titolare sulla riconciliazione Leasys HB411GV (19/11/2026).
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-26', 'Leasys HB411GV: fatture e pagamenti da confermare (19/11/2026)',
$t$Ho confrontato i pagamenti a Leasys con le fatture della targa HB411GV (scheda «Contratti e offerte», migrazione 0408).
Bonifici: 3.875,81 (09/03), 360,03 (17/04), 5.545,67 (17/07) = 9.781,51 €. Fatture della targa trovate: 17, totale 11.685,00 € (10 canoni da 1.119,48 + 7 piccole). Le causali dei bonifici citano 11 fatture della targa (7.038,28 €): pagato 7.037,38 €, mancano 0,90 €. Dei 3.875,81 del 09/03 solo 1.131,68 sono della HB411GV: il resto paga fatture vecchie e della Stelvio GG782PN (2.744,13 €).
Domande:
1) L'addebito automatico del 02/11/2026 (1.131,68 €) paga un canone più 12,20 €? La banca non lo dice: l'ho registrato ma non attribuito.
2) Canone di settembre 2026: non c'è nessuna fattura nell'archivio. Va chiesta a Leasys?
3) Fattura 202512038938 del 22/12/2025 (2.130,63 €, canone) e residuo 89,10 € della 202511784332: non so di quale targa siano. Va chiesta a Leasys la distinzione?
4) Senza pagamento nell'archivio: canoni di agosto, ottobre, novembre (3 x 1.119,48) e fattura 156,60 € del 13/10. Sono davvero da pagare?
5) 4 fatture XML dei canoni (luglio, agosto, ottobre, novembre) stanno nella categoria «Da eliminare - Fatture XML doppie» ma non risultano nelle fatture: non sono doppie di niente. Le lascio dove sono finché non dici di spostarle.$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Leasys HB411GV: fatture e pagamenti da confermare%');
