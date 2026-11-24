-- 0631 (22/11/2026): la cartella del PC del titolare «Nuova cartella» (sincronizzata con Drive)
-- è stata riordinata per tipologia letta dal CONTENUTO (impronta sha256 = documenti.sha256 -> censimento_contenuto,
-- oppure testo letto). L'indice che dice quale tipologia sta in quale cartella è nella cartella stessa,
-- sottocartella _INDICE_CENSIMENTO. Qui si scrive la fonte, come chiede la regola «ogni dato ha la sua fonte scritta».
insert into fonti_dati (chiave, gruppo, dato, arriva_da, cartella_drive, si_legge_da, lavori, tabelle, viste, pagine, associazione, aggiornato_il)
values (
  'cartella_locale_riordinata',
  'Documenti e Drive',
  'Indice della cartella del PC riordinata per tipologia',
  'Cartella del PC del titolare «Nuova cartella» (sincronizzata con Google Drive): 194.420 file censiti il 22/11/2026, 53.953 contenuti diversi, 137.035 copie identiche spostate in «99 Copie da eliminare/Copie identiche/» con il percorso di prima.',
  'stesse cartelle di cartelle_drive (01 Fatture/…, 03 Banca e pagamenti/…, 04 Tributi e contributi/…, 05 Personale/…, 99 Copie da eliminare/Copie identiche) più 00 DA LEGGERE/Scansioni senza testo, 90 Da classificare/Fogli e documenti, 90 Da classificare/Pagine web salvate, Lavoro sul gestionale/Programmi; indice in _INDICE_CENSIMENTO',
  'Contenuto: impronta sha256 del file uguale a documenti.sha256 (cartella da censimento_contenuto); per i file sconosciuti testo letto (pdftotext, XML anche dentro .p7m, email, Office) con le regole di classifica_testo e cartella_di_categoria più regole sul testo (fatture XML, estratti conto, cedolini, F24, 770). Mai il nome del file. Immagini, video e file senza testo: restano dove erano, segnati da leggere.',
  array[]::text[],
  'nessuna (file _INDICE_CENSIMENTO/indice_file.tsv, copie_identiche.tsv, da_leggere.tsv, cartelle.tsv, piano.tsv)',
  'nessuna',
  'nessuna',
  'Un file della cartella si lega a un documento del gestionale per impronta: indice_file.tsv.impronta_sha256 = documenti.sha256. Procedura e regole: docs/RIORDINO_CARTELLA_LOCALE.md.',
  now()
)
on conflict (chiave) do update set
  arriva_da = excluded.arriva_da, cartella_drive = excluded.cartella_drive, si_legge_da = excluded.si_legge_da,
  tabelle = excluded.tabelle, associazione = excluded.associazione, aggiornato_il = now();
