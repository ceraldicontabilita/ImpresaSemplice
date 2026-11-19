-- Promemoria 81: i 4 F24 della TARI 2015 da scaricare dal Cassetto fiscale (titolare, 19/11/2026).
-- Solo dati, già applicato sul database.
insert into public.promemoria_titolare (argomento, dettaglio, stato, da_riproporre_il)
select 'Da scaricare dal Cassetto fiscale: i 4 F24 della TARI 2015 (19/11/2026)',
 'I 4 F24 delle rate ordinarie TARI 2015 non sono in archivio e non sono nella posta (cercato in Gmail tra settembre 2015 e maggio 2016: niente). Il gestionale non può entrare nel Cassetto fiscale: servono SPID o CIE del titolare. Come fare: Agenzia delle Entrate › area riservata › Cassetto fiscale › Versamenti › Modello F24; cercare gli anni 2015 e 2016; aprire il dettaglio di questi versamenti e salvare il PDF: circa 03/11/2015 = 581,00; circa 05/01/2016 = 578,00; circa 08/03/2016 = 578,00; circa 20/04/2016 = 578,00 (le date sono quelle di registrazione in contabilità: il pagamento può essere di qualche giorno prima). Poi caricare i 4 PDF su Drive nella cartella «00 DA LEGGERE»: il gestionale li legge da solo e la pagina Tributi mostrerà la TARI 2015 completa (oggi mostra 911,00 su 3.226,00). Non è urgente: per il Comune il 2015 è in regola (PEC del 29/04/2025).',
 'aperto', current_date + 7
where not exists (select 1 from public.promemoria_titolare where argomento like 'Da scaricare dal Cassetto fiscale: i 4 F24 della TARI 2015%');
