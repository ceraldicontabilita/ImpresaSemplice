-- 0457: domanda per il titolare sui 18 «Altri verbali» senza pagamento (20/11/2026).
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-27', 'Altri verbali: 18 senza pagamento, cosa sono (20/11/2026)',
$t$Ho guardato i 20 «Altri verbali» senza pagamento. 2 erano pagati (due bonifici da 18,20 € del 18/12/2023, GE911SC): corretti. Restano 18:
A) 6 verbali dell'AZIENDA senza nessun pagamento in banca (la banca copre dal 2017):
- ZL20170174004, FS135MG, 12/01/2020: 78,10 € entro 5 giorni, 103,00 € entro 60;
- ZL20172144464 e ZL20172303090, GA304TA, 2020: 69,10 / 94,00 € ciascuno;
- BB19140301282, GA308TA, 17/05/2021: 40,40 / 53,00 € (il sollecito del 29/07/2021 chiede 97,50 €);
- S792714 (39,30 / 51,90 €) e S792724 (131,00 / 182,90 €), GE911SC, 18/03/2022, eccesso di velocità a Minturno (Polizia Municipale). Per S792724 c'è anche l'obbligo di comunicare i dati del conducente: se omesso, sanzione da 291 a 1.166 €.
Somma degli importi entro 60 giorni: 578,80 €. Possono essere stati pagati in altro modo (bollettino postale, autista) oppure essere finiti a ruolo.
B) 5 solleciti intestati ad Antonietta Ceraldi senza targa (A18110589028, BB17140281085, ZL18173182511, ZL18173182544 del 2018; B23120785247 del 2023: 32,50 - 190,50 €): auto personale o dell'azienda?
C) 4 sanzioni al bar (ASIA Napoli o Comune): 22990066075 del 12/03/2024, VV/24990108761 del 24/03/2026, 26990000054 e VV/26990000054 del 24/04/2026. Contestate con PEC o in autotutela dall'avvocato; nessuna risposta nei documenti.
D) B24120182248, targa FC540LS, avviso PagoPA di 55,00 € scaduto il 07/03/2025, intestato a Valerio Ceraldi: la targa non è tra i noleggi né tra i veicoli personali.
E) 2 su DW203YV (veicolo personale): non riguardano l'azienda.
Domande: (1) i 6 verbali dell'azienda li hai pagati in altro modo? (2) per S792724 i dati del conducente sono stati comunicati? (3) i solleciti di Antonietta e l'auto FC540LS sono personali? (4) ASIA ha risposto alle contestazioni?$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Altri verbali: 18 senza pagamento%');
