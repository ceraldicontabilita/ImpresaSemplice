-- 0659: le 1.254 «Scansioni senza testo» sono in una cartella di Drive chiamata «da eliminare», ma non sono state
-- LETTE come immagine: per la regola del titolare (19/11/2026) il file resta dov'è e si segna «da leggere».
-- Si scrive solo la nota nel censimento (nessun file spostato, nessun cambio di categoria, niente cancellato).
-- Quando un file viene letto, lo si classifica dal contenuto (come in 0617) e la nota si sostituisce.
update public.censimento_contenuto
   set nota = 'scansione senza testo: DA LEGGERE come immagine (non eliminare prima della lettura)'
 where tipo_contenuto = 'Da eliminare - Scansioni senza testo'
   and approvato_il is null
   and coalesce(nota, '') = '';
