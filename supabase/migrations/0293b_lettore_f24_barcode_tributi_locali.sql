-- 0293b: il lettore F24 con codice a barre legge anche le righe dei tributi locali con codici ente di 2-4 caratteri e il formato «X | X | X | X | n | importo».
-- Applicata sul database il 17/11/2026 da un'altra chat; salvata qui il 18/11/2026 dal testo registrato in schema_migrations.
-- Nota: il file 0293 del deposito (scritto dall'altra sessione) contiene già questa correzione; questo file resta per avere nel deposito gli stessi
-- passi registrati sul database e si può rieseguire senza effetti (la sostituzione non trova più il vecchio testo e ricrea la stessa funzione).
do $mig$
declare d text;
begin
  d := pg_get_functiondef('public.f24_barcode_leggi(text)'::regprocedure);
  d := replace(d, $a$'^IMU/TRIB\.LOCALI (\w{4}) (\w{4}) (?:- \| - \| - \| - \| \d+ \| [0-9.,]+ )?(?:(\d{4}) )?(\d{4}) '$a$,
                  $b$'^IMU/TRIB\.LOCALI (\w{2,4}) (\w{4}) (?:[X-] \| [X-] \| [X-] \| [X-] \| \d+ \| \d+[.,]\d{2} )?(?:(\d{4}) )?(\d{4}) '$b$);
  execute d;
end $mig$;
