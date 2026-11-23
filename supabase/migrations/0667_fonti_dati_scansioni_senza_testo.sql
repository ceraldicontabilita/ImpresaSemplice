-- 0667: la fonte «PDF senza testo (scansioni)» si scrive in fonti_dati (tappa 4, 23/11/2026).
insert into public.fonti_dati (chiave, gruppo, dato, arriva_da, cartella_drive, si_legge_da, lavori, tabelle, viste, pagine, associazione)
values ('scansioni_senza_testo', 'Documenti e Drive', 'PDF senza testo (scansioni)',
  'PDF che sono solo immagini (posta, scanner, vecchio Drive): il testo non si estrae.',
  '99 Copie da eliminare/Scansioni senza testo (la svuota solo il titolare; nessun file è stato spostato o cancellato)',
  'Come immagine, con l''OCR del connettore Drive, a lotti (23/11/2026: 1.254 letti, 117 non leggibili). Il tipo si decide dal contenuto, mai dal nome.',
  '{}', 'documenti, censimento_contenuto (nota per documento)', 'censimento_confronto', 'Archivio',
  'Una nota per file in censimento_contenuto.nota: tipo; data; soggetto; numero e importo. I file «NON LETTO» (vuoti o non trovati su Drive) restano da guardare a mano. Nessun estratto bancario dei trimestri mancanti BNL 3192 tra le scansioni.')
on conflict (chiave) do update set dato = excluded.dato, arriva_da = excluded.arriva_da, cartella_drive = excluded.cartella_drive, si_legge_da = excluded.si_legge_da, tabelle = excluded.tabelle, viste = excluded.viste, pagine = excluded.pagine, associazione = excluded.associazione, aggiornato_il = now();
