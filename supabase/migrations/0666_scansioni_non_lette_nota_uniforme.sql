-- 0666: le note «NON LETTO 23/11/2026: …» (21 righe, scritte senza il prefisso) hanno lo stesso prefisso delle altre: «letto come immagine 23/11/2026: NON LETTO: …».
update public.censimento_contenuto
   set nota = 'letto come immagine 23/11/2026: NON LETTO:' || substring(nota from length('NON LETTO 23/11/2026:') + 1)
 where tipo_contenuto = 'Da eliminare - Scansioni senza testo' and nota like 'NON LETTO 23/11/2026:%' and approvato_il is null;
