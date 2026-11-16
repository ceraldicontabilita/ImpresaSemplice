-- 0236: netti letti guardando come immagine i 51 PDF «senza testo» della cartella Drive «Cedolini paga storici» (tabella cedolini_storici_drive, migrazione 0234).
-- Niente è stato calcolato a mano: dove la casella NETTO BUSTA è vuota (Valerio ago 2022, Dias set 2022) il netto resta vuoto e c'è solo una nota.
-- (1) netti che mancavano
update public.cedolini_storici_drive set netto = 970.00, nota = coalesce(nota||' | ','') || '[0236] tirocinio, letto sull''immagine del PDF' where id in (323, 324, 487, 297, 336, 325) and netto is null;
update public.cedolini_storici_drive set netto = 722.00, nota = coalesce(nota||' | ','') || '[0236] letto sull''immagine del PDF (lordo 1.035,50)' where id = 209 and netto is null;
update public.cedolini_storici_drive set netto = 0.00, nota = coalesce(nota||' | ','') || '[0236] cedolino della quattordicesima vuoto: nessuna competenza' where id = 296 and netto is null;
update public.cedolini_storici_drive set nota = coalesce(nota||' | ','') || '[0236] casella NETTO BUSTA vuota; in ARR. ATTUALE è stampato 34,04; le trattenute (acconto 1.000) superano le competenze: da controllare, netto non registrato' where id = 313 and netto is null;
update public.cedolini_storici_drive set nota = coalesce(nota||' | ','') || '[0236] casella NETTO BUSTA vuota; in ARR. ATTUALE è stampato 26,99; le trattenute (acconto 991,40) superano le competenze: da controllare, netto non registrato' where id = 339 and netto is null;
-- (2) buste che non c'erano
insert into public.cedolini_storici_drive (dipendente, anno, mese, tipo, netto, file_drive_id, copie, nota, stato_confronto, dipendente_nuovo) values
 ('CERALDI VINCENZO', 2022, 10, 'mensile', 3582.00, '1Hbqi2kdey1N8dzTlDIa-Pe2_c9wa1inq', 1, '[0236] libro unico di ottobre 2022 del titolare (mese e nome letti dentro il PDF); lordo 5.768,76', 'nuovo', false),
 ('LUBRANO DI DIEGO CRISTIAN', 2022, 12, 'mensile', 303.00, null, 1, '[0236] netto 303: trattenuti 800 di acconto e un conguaglio fiscale; lordo (totale competenze) 1.033,73', 'nuovo', false),
 ('MAURO MARIANO', 2018, 12, 'fine rapporto', 3504.00, null, 1, '[0236] solo il foglio del TFR, cessazione 27/12/2018 (indennità lorda 4.567,39); manca la busta mensile di dicembre', 'nuovo', false),
 ('PARISI ANTONIO', 2021, 7, 'quattordicesima', 339.00, null, 1, '[0236] mese retribuito scritto nel PDF: luglio 2021, stessi importi della quattordicesima di settembre 2021 (netto 339, lordo 486,10): da verificare se doppia stampa', 'nuovo', false),
 ('SOLLA VINCENZO', 2022, 9, 'mensile', 970.00, null, 2, '[0236] tirocinio, letto sull''immagine del PDF', 'nuovo', false),
 ('SOLLA VINCENZO', 2022, 10, 'fine rapporto', 610.00, null, 2, '[0236] tirocinio, cessazione 19/10/2022, mensile parziale, una sola pagina', 'nuovo', false);
-- (3) letture diverse dal valore già presente: non cambio il valore, lo scrivo nella nota
update public.cedolini_storici_drive set nota = coalesce(nota||' | ','') || '[0236] il PDF letto sull''immagine (mese retribuito maggio 2022) dice netto 1.215,00 (lordo 1.453,56): da verificare' where id = 327;
update public.cedolini_storici_drive set nota = coalesce(nota||' | ','') || '[0236] il PDF letto sull''immagine dice netto 1.100,00 (indennità art.31 DL 50/22 di 200 fuori dal lordo): da verificare' where id = 212;
