-- 0565: posta a parole chiave costruita (0560-0564). Il titolare ha risposto alle domande 1 e 2 (elenco ampio su tutte le sezioni; allegati sempre scaricati, letti e giudicati).
-- Resta una domanda: il testo dei messaggi resta nel database (visibile solo agli utenti ammessi)?
update public.promemoria_titolare
set dettaglio = 'La posta a parole chiave è attiva (pagina «Posta da leggere»): cerca da qualunque mittente le parole di tutte le sezioni, salva oggetto e testo, scarica sempre gli allegati in «00 DA LEGGERE» e li giudica dal contenuto letto (da elaborare / da cestinare). Una domanda ancora aperta: il testo dei messaggi resta nel database del gestionale, visibile solo agli utenti ammessi. Va bene? (Se no, si salva solo oggetto e mittente.)'
where argomento = 'Posta: parole chiave da cercare, leggere e salvare' and stato = 'aperto';
