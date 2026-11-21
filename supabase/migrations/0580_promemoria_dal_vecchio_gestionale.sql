-- 0580: domande per il titolare emerse dalla lettura del vecchio gestionale (docs/logiche_vecchio/00_INDICE_E_MANCANZE.md, sezione 7).
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select date '2026-11-22', v.a, v.d from (values
 ('Vecchio gestionale: serve il libro giornale in partita doppia?', 'Il vecchio aveva Libro giornale, Verifica bilancio e Chiusura esercizio in partita doppia. Il nuovo ha solo i bilanci dello studio letti dai PDF. Ti serve il giornale tenuto qui, oppure basta il bilancio dello studio?'),
 ('Vecchio gestionale: ferie e ROL', 'I giorni di ferie e le ore di ROL vanno presi solo dall''ultimo cedolino, oppure vuoi anche il calcolo (26 giorni, 72 ore ROL, 32 ore ex festività)?'),
 ('Vecchio gestionale: responsabile turni', 'Il vecchio gestionale aveva i turni con regole di rotazione e nomi fissi. Ti serve il responsabile dei turni? Quali regole valgono oggi?'),
 ('B&B: QR ospite, quanto si addebita e termine asporto', 'Il QR ospite deve addebitare la somma dei prezzi banco scelti (come il vecchio) oppure l''importo del menu (come il nuovo)? L''asporto si ordina entro le 14:00 del giorno prima, come nel vecchio?'),
 ('Vecchio gestionale: pacchetto mensile per il commercialista', 'Nel vecchio c''era l''invio mensile dei documenti al commercialista, ma non è mai stato inviato. Ti interessa averlo?')
) as v(a, d)
where not exists (select 1 from public.promemoria_titolare p where p.argomento = v.a);
