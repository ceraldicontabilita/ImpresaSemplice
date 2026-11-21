-- 0559: domande per il titolare sulla posta (21/11/2026). Dettagli in docs/POSTA_PAROLE_CHIAVE.md. Nulla è ancora costruito.
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select date '2026-11-22', 'Posta: parole chiave da cercare, leggere e salvare',
       'Il tirocinio di Murolo era nella posta ma il sistema non lo sapeva: oggi legge solo i mittenti attendibili e solo gli allegati PDF e XML, non il testo delle mail. Proposta in docs/POSTA_PAROLE_CHIAVE.md: regole a parole chiave nel database (non un nuovo script), con testo salvato, allegati scaricati ed elenco «Posta da leggere». Domande: 1) l''elenco di partenza va bene? 2) per quali parole vuoi anche gli allegati? 3) il testo delle mail può restare nel database?'
where not exists (select 1 from public.promemoria_titolare where argomento = 'Posta: parole chiave da cercare, leggere e salvare');
