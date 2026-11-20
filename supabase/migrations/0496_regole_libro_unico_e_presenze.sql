-- 0496: due regole nuove del motore di riconoscimento (20/11/2026): Libro unico del lavoro (foglio paga e presenze del mese) e foglio presenze con timbrature.
-- Servono a dare il tipo ai 44 fogli del Libro unico e al foglio presenze letti dal contenuto il 20/11/2026 (categorie già messe con la 0471): prima prendevano il ripiego «prospetto o elenco del personale».
-- Nessun drop, nessuna cancellazione.
insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, periodo_re, nota)
select 'Personale - prospetti paghe', 10, '^LIBRO UNICO DEL LAVORO DL\. 112/2008', 'Libro unico del lavoro: foglio paga e presenze del mese', 'BOLLO ISTITUTO 24 ([A-Z]+ [0-9]{4})',
       'regola del 20/11/2026: letto il testo di 44 fogli (cedolino con presenze di un dipendente)'
where not exists (select 1 from public.regole_riconoscimento r where r.categoria = 'Personale - prospetti paghe' and r.sottotipo = 'Libro unico del lavoro: foglio paga e presenze del mese');
insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, nota)
select 'Personale - presenze', 10, 'GIORNO ORE GIUSTIFICATIVI TIMBRATURE', 'foglio presenze con timbrature del mese',
       'regola del 20/11/2026: foglio presenze con le timbrature di un dipendente'
where not exists (select 1 from public.regole_riconoscimento r where r.categoria = 'Personale - presenze' and r.sottotipo = 'foglio presenze con timbrature del mese');
