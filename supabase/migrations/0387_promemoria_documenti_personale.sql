-- 0387: promemoria per il titolare sui 337 documenti «Personale» senza persona (19/11/2026).
-- Già inserito sul database il 19/11/2026; questo file lo conserva. Si può rieseguire senza duplicati. Nessuna parola di cancellazione.
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select '2026-11-26', 'Documenti del personale senza persona: 337 file, 36 persone non in anagrafica (19/11/2026)', $d$Ho letto dentro i PDF i 337 documenti «Personale» non ancora legati a una persona. Risultato:
1) 82 file (certificazioni uniche, comunicazioni obbligatorie, contratti, dimissioni, dichiarazioni) riguardano 36 persone con codice fiscale che NON sono in anagrafica: ex dipendenti (per esempio dimissioni di Sapio Vincenzo del 2018). Una sola è nella vecchia tabella dipendenti. Per legarli devo creare la scheda di queste persone dai loro documenti (nome e codice fiscale scritti nei PDF). Posso farlo? Sì = le creo come «non più in servizio» e lego i file.
2) 192 «prospetti paghe»: 76 hanno in testa «FERRANTINI FULVIO» (è il nome di chi stampa, lo studio) e «PROSPETTO CONTABILE» della ditta: non sono cedolini di una persona. 116 non hanno intestazione leggibile. Non li sposto: restano da leggere.
3) 3 bilanci depositati (2004, 2006, 2008) sono finiti nella categoria «Personale - contratti»; 32 fogli presenze, 14 curriculum, 6 TFR, 2 formazione senza codice fiscale nel testo: da leggere uno a uno.$d$
where not exists (select 1 from public.promemoria_titolare where argomento like 'Documenti del personale senza persona%');
