-- 0497: altre due regole del motore di riconoscimento (20/11/2026), per 8 documenti arrivati il 19/11/2026 letti dal contenuto:
-- 5 Certificazioni uniche (lavoro dipendente, anni 2015, 2017, 2023-2025) e 3 dichiarazioni UNICO società di capitali (periodi d'imposta 2003, 2011, 2012). Si usano i nomi di tipo già in uso.
-- Nessun drop, nessuna cancellazione.
insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, nota)
select 'Personale - certificazioni uniche', 20, 'COMMI 6-ter e 6-quater', 'certificazione unica (CU): lavoro dipendente', 'regola del 20/11/2026: testo «CERTIFICAZIONE DI CUI ALL''ART. 4, COMMI 6-ter e 6-quater»'
where not exists (select 1 from public.regole_riconoscimento r where r.categoria = 'Personale - certificazioni uniche' and r.pattern = 'COMMI 6-ter e 6-quater');
insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, nota)
select 'Dichiarazioni fiscali', 60, 'SOCIET. DI CAPITALI', 'dichiarazione Redditi/UNICO società di capitali (copia dal cassetto fiscale)', 'regola del 20/11/2026: testo «SOCIETÀ DI CAPITALI», periodo d''imposta e codice fiscale della società'
where not exists (select 1 from public.regole_riconoscimento r where r.categoria = 'Dichiarazioni fiscali' and r.pattern = 'SOCIET. DI CAPITALI');
