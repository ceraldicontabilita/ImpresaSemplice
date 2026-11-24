-- 0628: domanda al titolare: codice fiscale della Legione Carabinieri Campania (promemoria 115). Vedi 0627.
insert into public.promemoria_titolare (id, da_riproporre_il, argomento, dettaglio, stato)
select 115, date '2026-11-23', 'Legione Carabinieri Campania: codice fiscale per metterla in anagrafica',
 'Le 2 fatture emesse alla «Arma dei Carabinieri - LEGIONE CC CAMPANIA - SERV. AMM.VO - NAPOLI (Cont. Ord.)» (FPA 1/22 del 02/11/2022, 351,36 €, e FPA 1/24 del 18/01/2024, 350,00 €) non hanno partita IVA né codice fiscale nei dati letti. L''anagrafica richiede almeno uno dei due, quindi il cliente non è stato creato e le 2 fatture restano senza collegamento. Mi serve il codice fiscale (o il codice univoco) della Legione, oppure l''XML di una delle due fatture da cui leggerlo. Gli altri 14 clienti mancanti sono stati creati dall''XML (denominazione e partita IVA).',
 'aperto'
where not exists (select 1 from public.promemoria_titolare where id = 115);
