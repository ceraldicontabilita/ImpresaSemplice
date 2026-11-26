-- Confezioni Acquaviva documentate: separa il peso del cartone dal peso del singolo pezzo.
-- Fonte: listino Acquaviva 2026 e codici prodotto riportati negli XML delle fatture.
ALTER TABLE public.articoli_fornitore
  ADD COLUMN massa_per_unita_g numeric,
  ADD COLUMN pezzi_per_unita numeric,
  ADD COLUMN volume_per_unita_ml numeric,
  ADD COLUMN unita_conversione text,
  ADD COLUMN stato_conversione text NOT NULL DEFAULT 'da_verificare',
  ADD COLUMN fonte_conversione text,
  ADD COLUMN codici_articolo jsonb NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE public.fatture_righe
  ADD COLUMN codici_articolo jsonb NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE public.articoli_fornitore
  ADD CONSTRAINT articoli_fornitore_codici_articolo_array CHECK (jsonb_typeof(codici_articolo) = 'array'),
  ADD CONSTRAINT articoli_fornitore_conversione_stato_check CHECK (stato_conversione IN ('da_verificare','documentata')),
  ADD CONSTRAINT articoli_fornitore_conversioni_positive_check CHECK (
    (massa_per_unita_g IS NULL OR massa_per_unita_g > 0) AND
    (pezzi_per_unita IS NULL OR pezzi_per_unita > 0) AND
    (volume_per_unita_ml IS NULL OR volume_per_unita_ml > 0)
  );

ALTER TABLE public.fatture_righe
  ADD CONSTRAINT fatture_righe_codici_articolo_array CHECK (jsonb_typeof(codici_articolo) = 'array');

-- Conversioni di confezione ricavate dal listino. Non si deducono pezzi/cartone
-- quando il listino riporta solo un intervallo di peso del singolo pezzo.
UPDATE public.articoli_fornitore af
SET unita_conversione = 'CF',
    massa_per_unita_g = v.massa_g,
    pezzi_per_unita = v.pezzi,
    stato_conversione = 'documentata',
    fonte_conversione = v.fonte,
    codici_articolo = jsonb_build_array(jsonb_build_object('tipo', v.tipo_codice, 'valore', v.codice))
FROM (VALUES
  ('CIAMBELLA MINI ZUCCHERATA G. 22/25', 2640::numeric, 120::numeric,
   'CI0012-1', 'Custom', 'Listino Dolciaria Acquaviva 2026: 120 pezzi da 22 g (2.640 g per confezione); XML fattura 924260.',
   '1aPnA_Su4szoz6XnwDnQ-ncvSw9Z8I1eh'),
  ('CODA D''ARAGOSTA MIG.GR.28/30', 7000::numeric, NULL::numeric,
   'K20014', 'Custom', 'Listino Dolciaria Acquaviva 2026: confezione da 7 kg; XML fattura 924775. Pezzi per confezione non dedotti.',
   '1aPnA_Su4szoz6XnwDnQ-ncvSw9Z8I1eh'),
  ('TAPPI GRANDI G 55/60', 6000::numeric, NULL::numeric,
   'TA0033', 'Custom', 'Listino Dolciaria Acquaviva 2026: confezione da 6 kg; XML fattura 924775. Pezzi per confezione non dedotti.',
   '1aPnA_Su4szoz6XnwDnQ-ncvSw9Z8I1eh'),
  ('TAPPI MIGNON PER SFOGLIATE GR.20', 4000::numeric, NULL::numeric,
   'TA0026', 'Custom', 'Listino Dolciaria Acquaviva 2026: confezione da 4 kg; XML fattura 924775. Pezzi per confezione non dedotti.',
   '1aPnA_Su4szoz6XnwDnQ-ncvSw9Z8I1eh')
) AS v(chiave, massa_g, pezzi, codice, tipo_codice, fonte, listino_id),
public.soggetti s
WHERE s.id = af.soggetto_id
  AND s.denominazione = 'Dolciaria Acquaviva S.p.A.'
  AND af.chiave = v.chiave;

-- Conserva i codici letti dagli XML sulle righe storiche, abbinate per fornitore,
-- numero fattura e descrizione della riga, non tramite ID generati.
UPDATE public.fatture_righe fr
SET codici_articolo = jsonb_build_array(jsonb_build_object('tipo', v.tipo_codice, 'valore', v.codice))
FROM public.fatture f, public.soggetti s,
     (VALUES
       ('924260', 'CIAMBELLA MINI ZUCCHERATA g. 22/25', 'CI0012-1', 'Custom'),
       ('924775', 'CODA D''ARAGOSTA MIG.GR.28/30', 'K20014', 'Custom'),
       ('924775', 'TAPPI  GRANDI  G 55/60', 'TA0033', 'Custom'),
       ('924775', 'TAPPI MIGNON PER SFOGLIATE GR.20', 'TA0026', 'Custom')
     ) AS v(numero, descrizione, codice, tipo_codice)
WHERE f.id = fr.fattura_id
  AND s.id = f.soggetto_id
  AND s.denominazione = 'Dolciaria Acquaviva S.p.A.'
  AND f.numero = v.numero
  AND fr.descrizione = v.descrizione;

-- Il peso di 22 g è quello del pezzo; resta distinto dai 2.640 g della confezione.
INSERT INTO public.nomi_nostri_conversioni(nome_nostro_id, g_per_pezzo, nota, stato)
SELECT af.nome_nostro_id, 22, 'Peso del singolo pezzo documentato dal listino Acquaviva 2026 (codice CI0012-1); confezione: 120 x 22 g.',
       'confermato'
FROM public.articoli_fornitore af
JOIN public.soggetti s ON s.id = af.soggetto_id
WHERE s.denominazione = 'Dolciaria Acquaviva S.p.A.'
  AND af.chiave = 'CIAMBELLA MINI ZUCCHERATA G. 22/25'
  AND af.nome_nostro_id IS NOT NULL
ON CONFLICT (nome_nostro_id) DO UPDATE
SET g_per_pezzo = EXCLUDED.g_per_pezzo,
    nota = EXCLUDED.nota,
    stato = EXCLUDED.stato;

CREATE OR REPLACE VIEW public.ordini_prezzi_ultimi
WITH (security_invoker = true)
AS
SELECT x.soggetto_id,
       x.chiave,
       x.descrizione,
       x.unita,
       x.prezzo_unitario,
       x.data_fattura,
       x.fattura,
       x.nome_nostro_id,
       coalesce(
         CASE WHEN x.stato_conversione = 'documentata'
                    AND x.unita_conversione = x.unita
                    AND x.massa_per_unita_g > 0
              THEN round(x.prezzo_unitario / x.massa_per_unita_g * 1000, 4)
         END,
         (c.j ->> 'valore')::numeric
       ) AS prezzo_confronto,
       CASE WHEN x.stato_conversione = 'documentata'
                  AND x.unita_conversione = x.unita
                  AND x.massa_per_unita_g > 0
            THEN '€/kg'
            ELSE c.j ->> 'unita'
       END AS unita_confronto
FROM (
  SELECT DISTINCT ON (f.soggetto_id, public.lotti_chiave(fr.descrizione))
         f.soggetto_id,
         public.lotti_chiave(fr.descrizione) AS chiave,
         public.nome_senza_lotto(btrim(regexp_replace(fr.descrizione, '\\s+', ' ', 'g'))) AS descrizione,
         public.unita_dedotta(fr.descrizione, fr.unita_misura, fr.quantita) AS unita,
         fr.prezzo_unitario,
         f.data AS data_fattura,
         f.numero AS fattura,
         (SELECT af.nome_nostro_id FROM public.articoli_fornitore af
          WHERE af.soggetto_id = f.soggetto_id
            AND af.chiave = public.lotti_chiave(fr.descrizione)) AS nome_nostro_id,
         (SELECT af.unita_conversione FROM public.articoli_fornitore af
          WHERE af.soggetto_id = f.soggetto_id
            AND af.chiave = public.lotti_chiave(fr.descrizione)) AS unita_conversione,
         (SELECT af.massa_per_unita_g FROM public.articoli_fornitore af
          WHERE af.soggetto_id = f.soggetto_id
            AND af.chiave = public.lotti_chiave(fr.descrizione)) AS massa_per_unita_g,
         (SELECT af.stato_conversione FROM public.articoli_fornitore af
          WHERE af.soggetto_id = f.soggetto_id
            AND af.chiave = public.lotti_chiave(fr.descrizione)) AS stato_conversione
  FROM public.fatture_righe fr
  JOIN public.fatture f ON f.id = fr.fattura_id
  WHERE f.verso = 'ricevuta'
    AND f.data >= DATE '2025-01-01'
    AND NOT coalesce(f.nota_credito, false)
    AND coalesce(fr.prezzo_unitario, 0) > 0
    AND public.lotti_chiave(fr.descrizione) IS NOT NULL
  ORDER BY f.soggetto_id, public.lotti_chiave(fr.descrizione), f.data DESC, fr.id DESC
) x
CROSS JOIN LATERAL (SELECT public.prezzo_confronto(x.descrizione, x.unita, x.prezzo_unitario) AS j) c;
