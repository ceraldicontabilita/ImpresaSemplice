-- 0357: lettura e spostamento automatici dei PDF nuovi (19/11/2026, richiesta del titolare: «leggi e sposta i PDF»).
-- Percorso dei PDF che arrivano dalla posta in «00 DA LEGGERE»:
--   ordina-nuovi (ogni 5 minuti): trova i file nuovi in «00 DA LEGGERE» e li mette in coda;
--   giro-estratti: legge il testo di ogni PDF in coda (parte solo se ce n'è uno da leggere);
--   riconosci-documenti (ogni 5 minuti): dà la categoria ai documenti NUOVI (categoria vuota e mai guardati: non tocca quelli già classificati);
--   ordina-sposta (ogni minuto, solo se la coda «drive_da_spostare» non è vuota): sposta il file nella cartella della sua categoria.
-- Restano spenti: ordina-immagini, ordina-pulizia (cestino), leggi-cedolini, inventario-pdf, bb-* e gli altri.
-- Nessun file si cancella: le copie vanno in «Copie da eliminare». Nessuna parola di cancellazione.
do $$
declare j text;
begin
  foreach j in array array['ordina-nuovi','giro-estratti','riconosci-documenti','ordina-sposta']
  loop
    perform cron.alter_job((select jobid from cron.job where jobname = j), active := true);
  end loop;
end $$;
