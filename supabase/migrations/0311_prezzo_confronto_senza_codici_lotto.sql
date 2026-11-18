-- 0311: i codici di lotto nelle descrizioni delle fatture (frutta e verdura: «L.242FR120009», «L 4301 293», «L.027-003659-0000799»,
-- «L.FATT.1945», «L26168») non vengono più letti come litri dal calcolo del prezzo di confronto (causa dei prezzi di 0,0002-0,03 €/l).
-- Funzione descr_senza_lotto(testo): toglie «L» seguita da 4 o più cifre, da cifre con - / +, da cifre e lettera (non X: «L.1X12» resta), o da «FATT».
-- I volumi veri («L.25», «CL.70», «LT.1», «L.1X12») restano. prezzo_confronto() la usa prima di leggere la descrizione.
-- Effetto sui dati del 18/11/2026: 75 righe cambiate, 31 con prezzi assurdi o mancanti. Il controllo sotto 0,05 €/l della vista dei costi resta come rete di sicurezza.
-- Nessuna parola di cancellazione.

create or replace function public.descr_senza_lotto(p_descr text) returns text language sql immutable set search_path = '' as $$
  select btrim(regexp_replace(coalesce(p_descr, ''), '\mL\.? ?(\d{4,}\S*|\d{1,3}[-/+]\S+|\d+[A-WYZ]\S*|FATT\S*)', '', 'gi'))
$$;

do $mig$
declare d text;
begin
  d := pg_get_functiondef('public.prezzo_confronto(text, text, numeric)'::regprocedure);
  if position('descr_senza_lotto' in d) = 0 then
    d := replace(d, E'begin\n  if p_prezzo is null', E'begin\n  p_descr := public.descr_senza_lotto(p_descr);\n  if p_prezzo is null');
    if position('descr_senza_lotto' in d) = 0 then raise exception 'punto di inserimento non trovato'; end if;
    execute d;
  end if;
end $mig$;
