-- Un solo accesso agli allegati per ciascun messaggio della pagina.
CREATE INDEX IF NOT EXISTS posta_allegati_messaggio_giudizio
  ON public.posta_allegati (message_id, giudizio);

CREATE OR REPLACE VIEW public.posta_da_leggere WITH (security_invoker = true) AS
SELECT m.message_id, m.data, m.mittente, m.oggetto, m.aree, m.regole,
       m.stato, m.n_allegati, left(m.testo, 600) AS anteprima, m.collegato_a, m.nota,
       a.allegati_da_elaborare, a.allegati_da_cestinare, a.allegati_da_valutare
FROM public.posta_messaggi m
CROSS JOIN LATERAL (
  SELECT count(*) FILTER (WHERE giudizio = 'da_elaborare') AS allegati_da_elaborare,
         count(*) FILTER (WHERE giudizio = 'da_cestinare') AS allegati_da_cestinare,
         count(*) FILTER (WHERE giudizio = 'da_valutare') AS allegati_da_valutare
  FROM public.posta_allegati
  WHERE message_id = m.message_id
) a;
