SET LOCAL search_path TO public, pg_catalog;

CREATE FUNCTION public.fattura_lotti_descrizione_eurouova(p_descrizione text)
RETURNS jsonb
LANGUAGE sql IMMUTABLE PARALLEL SAFE
SET search_path TO ''
AS $funzione$
  WITH riferimento AS (
    SELECT regexp_match(p_descrizione,
      '\mCOD[[:space:]]+AZ[[:space:]]+([0-3][[:space:]]+IT[[:space:]]+[0-9]{3}[[:space:]]+[A-Z]{2}[[:space:]]+[0-9]{3})[[:space:]]+L[[:space:]]*,[[:space:]]+([0-9]{1,2}\.[0-9]{1,2}(?:\.[0-9]{2,4})?)[[:space:]]*$',
      'i') AS gruppi
  )
  SELECT CASE WHEN gruppi IS NULL THEN '[]'::jsonb ELSE jsonb_build_array(jsonb_build_object(
    'codice', regexp_replace(gruppi[1], '[[:space:]]+', ' ', 'g') || ' · L, ' || gruppi[2],
    'tipo', 'RIFERIMENTO_DESCRIZIONE_XML',
    'codice_azienda', regexp_replace(gruppi[1], '[[:space:]]+', ' ', 'g'),
    'data_riferimento_originale', gruppi[2]
  )) END
  FROM riferimento
$funzione$;

ALTER TABLE public.fatture_righe ADD COLUMN lotti_pdf jsonb NOT NULL DEFAULT '[]'::jsonb;
COMMENT ON COLUMN public.fatture_righe.lotti_pdf IS
  'Lotti verificati su una copia PDF collegata alla fattura; comprende impronta, pagina e scadenza solo quando esplicita.';

CREATE FUNCTION public.lotto_fornitore_con_pdf(p_xml jsonb, p_descrizione text, p_pdf jsonb)
RETURNS text
LANGUAGE sql IMMUTABLE PARALLEL SAFE
SET search_path TO ''
AS $funzione$
  SELECT coalesce(
    public.lotto_fornitore_da_riga(p_xml, p_descrizione),
    public.lotto_fornitore_da_riga(p_pdf, NULL::text)
  )
$funzione$;

CREATE OR REPLACE FUNCTION public.fattura_lotti_da_xml(p_linea xml, p_paese text, p_piva text)
 RETURNS jsonb
 LANGUAGE sql
 IMMUTABLE PARALLEL SAFE
 SET search_path TO ''
AS $function$
  SELECT coalesce(
    nullif(public.fattura_lotti_da_xml(p_linea), '[]'::jsonb),
    CASE
      WHEN p_paese = 'IT' AND p_piva = '07832841212' THEN
        public.fattura_lotti_descrizione_eurouova(
          (xpath('/*/' || public.xp('Descrizione') || '/text()', p_linea))[1]::text
        )
      WHEN p_paese = 'IT' AND p_piva = '06523851217' THEN
      public.fattura_lotti_descrizione_cozzolino(
        (xpath('/*/' || public.xp('Descrizione') || '/text()', p_linea))[1]::text
      )
    END,
    '[]'::jsonb
  )
$function$;

CREATE OR REPLACE VIEW public.magazzino_lotti WITH (security_invoker = true) AS
SELECT fr.id AS riga_id,
    f.id AS fattura_id,
    f.numero,
    f.data AS data_fattura,
    s.id AS soggetto_id,
    COALESCE(f.denominazione_fornitore_xml, s.denominazione) AS fornitore,
    btrim(regexp_replace(fr.descrizione, '\s+'::text, ' '::text, 'g'::text)) AS descrizione,
    nn.id AS nome_nostro_id,
    nn.nome AS nome_nostro,
    public.lotto_fornitore_con_pdf(fr.lotti_xml, fr.descrizione, fr.lotti_pdf) AS lotto_fornitore,
    (((f.numero || ' · '::text) || to_char(f.data::timestamp with time zone, 'DD/MM/YYYY'::text)) || ' · '::text) || COALESCE(f.denominazione_fornitore_xml, s.denominazione) AS lotto,
    fr.quantita AS carico,
    e.u AS unita,
    COALESCE(m.scaricato, 0::numeric) AS scaricato,
    fr.quantita - COALESCE(m.scaricato, 0::numeric) AS giacenza,
    (lotto_base_documentata(fr.descrizione, e.u, 'pezzi'::text,
        CASE
            WHEN af.stato_conversione = 'documentata'::text AND af.unita_conversione = e.u THEN jsonb_strip_nulls(jsonb_build_object('massa', af.massa_per_unita_g, 'volume', af.volume_per_unita_ml, 'pezzi', af.pezzi_per_unita))
            ELSE NULL::jsonb
        END) ->> 'base'::text)::numeric AS pezzi_per_unita,
    (fr.quantita - COALESCE(m.scaricato, 0::numeric)) * ((lotto_base_documentata(fr.descrizione, e.u, 'pezzi'::text,
        CASE
            WHEN af.stato_conversione = 'documentata'::text AND af.unita_conversione = e.u THEN jsonb_strip_nulls(jsonb_build_object('massa', af.massa_per_unita_g, 'volume', af.volume_per_unita_ml, 'pezzi', af.pezzi_per_unita))
            ELSE NULL::jsonb
        END) ->> 'base'::text)::numeric) AS pezzi_giacenza,
        CASE
            WHEN af.stato_conversione = 'documentata'::text AND af.unita_conversione = e.u THEN jsonb_strip_nulls(jsonb_build_object('massa', af.massa_per_unita_g, 'volume', af.volume_per_unita_ml, 'pezzi', af.pezzi_per_unita))
            ELSE NULL::jsonb
        END AS conversione_documentata,
    CASE WHEN public.lotto_fornitore_da_riga(fr.lotti_xml, fr.descrizione) IS NOT NULL THEN 'XML'::text
         WHEN fr.lotti_pdf <> '[]'::jsonb THEN 'PDF'::text END AS lotto_fonte,
    fr.lotti_pdf AS lotti_pdf
   FROM fatture_righe fr
     CROSS JOIN LATERAL ( SELECT unita_dedotta(fr.descrizione, fr.unita_misura, fr.quantita) AS u) e
     JOIN fatture f ON f.id = fr.fattura_id
     JOIN soggetti s ON s.id = f.soggetto_id
     JOIN lotti_fornitori lf ON lf.soggetto_id = f.soggetto_id AND lf.stato = 'merce'::text
     LEFT JOIN fornitori_anagrafica fa ON fa.soggetto_id = f.soggetto_id
     LEFT JOIN articoli_fornitore af ON af.soggetto_id = f.soggetto_id AND af.chiave = lotti_chiave(fr.descrizione)
     LEFT JOIN nomi_nostri nn ON nn.id = af.nome_nostro_id
     LEFT JOIN ( SELECT magazzino_movimenti.riga_id,
            sum(
                CASE
                    WHEN magazzino_movimenti.tipo = 'storno'::text THEN - magazzino_movimenti.quantita
                    ELSE magazzino_movimenti.quantita
                END) AS scaricato
           FROM magazzino_movimenti
          GROUP BY magazzino_movimenti.riga_id) m ON m.riga_id = fr.id
  WHERE f.verso = 'ricevuta'::text AND f.data >= '2026-09-01'::date AND NOT COALESCE(f.nota_credito, false) AND COALESCE(fr.prezzo_totale, 0::numeric) <> 0::numeric AND COALESCE(fr.quantita, 0::numeric) > 0::numeric AND COALESCE(af.stato, 'da_associare'::text) <> 'escluso'::text AND COALESCE(fa.escluso_magazzino, false) = false;

CREATE OR REPLACE VIEW public.produzioni_origini WITH (security_invoker = true) AS
SELECT m.produzione_id,
    p.lotto_codice,
    p.data_produzione,
    p.stato,
    r.nome AS ricetta,
    m.riga_id,
    f.numero AS fattura,
    f.data AS data_fattura,
    COALESCE(f.denominazione_fornitore_xml, s.denominazione) AS fornitore,
    btrim(regexp_replace(fr.descrizione, '\s+'::text, ' '::text, 'g'::text)) AS descrizione,
    public.lotto_fornitore_con_pdf(fr.lotti_xml, fr.descrizione, fr.lotti_pdf) AS lotto_fornitore,
    sum(
        CASE
            WHEN m.tipo = 'storno'::text THEN - m.quantita
            ELSE m.quantita
        END) AS quantita,
    max(m.unita) AS unita
   FROM magazzino_movimenti m
     JOIN produzioni p ON p.id = m.produzione_id
     JOIN ricette r ON r.id = p.ricetta_id
     JOIN fatture_righe fr ON fr.id = m.riga_id
     JOIN fatture f ON f.id = fr.fattura_id
     JOIN soggetti s ON s.id = f.soggetto_id
  WHERE m.produzione_id IS NOT NULL
  GROUP BY m.produzione_id, p.lotto_codice, p.data_produzione, p.stato, r.nome, m.riga_id, f.numero, f.data, s.denominazione, f.denominazione_fornitore_xml, fr.descrizione, fr.lotti_xml, fr.lotti_pdf;

DO $test$
BEGIN
  IF (public.fattura_lotti_descrizione_eurouova('UOVA CAT.PESO L COD AZ 3 IT  004 CE 001 L, 25.11.2026') -> 0 ->> 'codice')
       IS DISTINCT FROM '3 IT 004 CE 001 · L, 25.11.2026'
     OR (public.fattura_lotti_descrizione_eurouova('UOVA COD AZ 3 IT 004 CE 001 L, 20.11.206') -> 0 ->> 'data_riferimento_originale')
       IS DISTINCT FROM '20.11.206'
     OR public.fattura_lotti_descrizione_eurouova('UOVA CAT.PESO L') IS DISTINCT FROM '[]'::jsonb
     OR public.lotto_fornitore_con_pdf('[]'::jsonb, 'Uova', '[{"codice":"E213"}]'::jsonb) IS DISTINCT FROM 'E213'
     OR public.lotto_fornitore_con_pdf('[{"codice":"X123"}]'::jsonb, 'Uova', '[{"codice":"E213"}]'::jsonb) IS DISTINCT FROM 'X123'
  THEN
    RAISE EXCEPTION 'Lettura riferimenti Eurouova o fonte PDF non valida';
  END IF;
END
$test$;

WITH riferimenti AS MATERIALIZED (
  SELECT fr.id, public.fattura_lotti_descrizione_eurouova(fr.descrizione) AS lotti
    FROM public.fatture_righe fr
    JOIN public.fatture f ON f.id = fr.fattura_id
    JOIN public.soggetti s ON s.id = f.soggetto_id
   WHERE s.paese = 'IT' AND s.partita_iva = '07832841212'
     AND f.verso = 'ricevuta' AND f.data >= DATE '2026-09-01'
     AND fr.lotti_xml = '[]'::jsonb
)
UPDATE public.fatture_righe fr SET lotti_xml = r.lotti
  FROM riferimenti r
 WHERE fr.id = r.id AND r.lotti <> '[]'::jsonb AND fr.lotti_xml = '[]'::jsonb;
