update public.censimento_contenuto
   set nota = 'scansione senza testo: DA LEGGERE come immagine (non eliminare prima della lettura)'
 where tipo_contenuto = 'Da eliminare - Scansioni senza testo'
   and approvato_il is null
   and coalesce(nota, '') = '';
