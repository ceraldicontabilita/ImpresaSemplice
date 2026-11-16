-- 0237: note dopo le risposte del titolare del 16/11/2026.
-- Mauro dicembre 2018: la busta mensile manca perché probabilmente a dicembre non ha lavorato.
update public.cedolini_storici_drive set nota = replace(nota, 'manca la busta mensile di dicembre', 'busta mensile di dicembre assente: il titolare dice che probabilmente a dicembre non ha lavorato') where dipendente = 'MAURO MARIANO' and anno = 2018 and mese = 12;
-- Iriwara agosto 2022: l'acconto di 500 trattenuto in busta è il bonifico del 05/09/2022 (movimento 5425), lo stesso giorno 500 anche agli altri 7 dipendenti.
update public.partitario_stipendi set nota = coalesce(nota,'') || ' [0237] Acconto di 500 pagato il 05/09/2022 (stesso giorno 500 anche ad altri 7 dipendenti); è l''acconto trattenuto nella busta di agosto 2022 (netto 434).' where id in (select partitario_id from public.pagamenti_riferimenti where movimento_id = 5425) and coalesce(nota,'') not like '%[0237]%';
