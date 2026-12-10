-- cartelle_stato legge anche l'estratto analitico del portale AdE-Riscossione (riscossione_portale_documenti,
-- caricato l'08/12/2026). Prima leggeva solo i dettagli in PDF: 20 cartelle chiuse risultavano senza prova
-- anche se il portale le dà «saldati» con residuo 0. Il dettaglio in PDF, se c'è, resta la prima fonte.
create or replace view public.cartelle_stato as
 WITH base AS (
         SELECT l.numero_atto AS numero_cartella,
            max(l.ente_creditore) FILTER (WHERE l.sottotipo = ANY (ARRAY['cartella_pagamento'::text, 'avviso_addebito_inps'::text])) AS ente_creditore,
            max(l.importo_totale) FILTER (WHERE l.sottotipo = ANY (ARRAY['cartella_pagamento'::text, 'avviso_addebito_inps'::text])) AS importo_cartella,
            max(l.data_notifica) AS data_notifica,
            bool_or(l.sottotipo = 'ricevuta_pagamento_ader'::text) OR bool_or(l.importo_residuo = 0::numeric) AS chiusa_letture,
            max(l.data_atto) FILTER (WHERE l.sottotipo = 'ricevuta_pagamento_ader'::text) AS data_pagamento,
            max(l.importo_totale) FILTER (WHERE l.sottotipo = 'ricevuta_pagamento_ader'::text) AS importo_pagato,
            (array_agg(l.documento_id ORDER BY (l.sottotipo = ANY (ARRAY['cartella_pagamento'::text, 'avviso_addebito_inps'::text])) DESC, l.documento_id))[1] AS documento_id,
            bool_or(l.sottotipo = 'ricevuta_pagamento_ader'::text) AS ha_ricevuta
           FROM letture_riscossione l
          WHERE l.numero_atto IS NOT NULL
          GROUP BY l.numero_atto
         HAVING bool_or(l.sottotipo = ANY (ARRAY['cartella_pagamento'::text, 'avviso_addebito_inps'::text]))
        ), portale AS (
         SELECT DISTINCT ON (l.numero_atto) l.numero_atto,
            l.data_atto,
            importo_it((regexp_match(x.t, '(\d[\d.]*,\d{2}) Carico ?affidato'::text))[1]) AS carico,
            importo_it((regexp_match(x.t, '(\d[\d.]*,\d{2}) pagato Importo già'::text))[1]) AS pagato,
            importo_it((regexp_match(x.t, '(\d[\d.]*,\d{2}) Importo ?oggetto di sgravio'::text))[1]) AS sgravio,
            importo_it((regexp_match(x.t, '(\d[\d.]*,\d{2}) Totale residuo'::text))[1]) AS residuo,
            (regexp_match(x.t, '(Si|No) Rateiz'::text))[1] = 'Si'::text AS rateizzata
           FROM letture_riscossione l
             JOIN documenti_testo t ON t.documento_id = l.documento_id
             CROSS JOIN LATERAL ( SELECT regexp_replace(t.testo, '\s+'::text, ' '::text, 'g'::text) AS t) x
          WHERE l.sottotipo = 'dettaglio_cartella'::text AND l.numero_atto IS NOT NULL
          ORDER BY l.numero_atto, l.data_atto DESC NULLS LAST, l.documento_id
        ), unito AS (
         SELECT b.*,
            p.carico IS NOT NULL AND p.pagato IS NOT NULL AND p.sgravio IS NOT NULL AND p.residuo IS NOT NULL AS pdf_ok,
            p.pagato AS p_pagato, p.sgravio AS p_sgravio, p.residuo AS p_residuo, p.data_atto AS p_data, p.rateizzata AS p_rateizzata,
            p.carico AS p_carico,
            r.numero_documento IS NOT NULL AND r.residuo_carico IS NOT NULL AS est_ok,
            r.gia_pagato AS r_pagato, r.sgravio AS r_sgravio, r.residuo_carico AS r_residuo, r.importi_attualizzati_al AS r_data
           FROM base b
             LEFT JOIN portale p ON p.numero_atto = b.numero_cartella
             LEFT JOIN riscossione_portale_documenti r ON r.numero_documento = b.numero_cartella
        )
 SELECT u.numero_cartella,
    u.ente_creditore,
    u.importo_cartella,
    u.data_notifica,
    u.chiusa_letture
      OR COALESCE(u.pdf_ok AND (u.p_pagato + u.p_sgravio) >= u.p_carico, false)
      OR COALESCE(NOT u.pdf_ok AND u.est_ok AND u.r_residuo = 0::numeric, false) AS pagata,
    COALESCE(u.data_pagamento, cb.data_pagamento) AS data_pagamento,
    COALESCE(u.importo_pagato, cb.importo) AS importo_pagato,
    u.documento_id,
    u.ha_ricevuta,
    CASE WHEN u.pdf_ok THEN u.p_pagato WHEN u.est_ok THEN u.r_pagato ELSE NULL::numeric END AS pagato_portale,
    CASE WHEN u.pdf_ok THEN u.p_sgravio WHEN u.est_ok THEN u.r_sgravio ELSE NULL::numeric END AS sgravio_portale,
    CASE WHEN u.pdf_ok THEN u.p_residuo WHEN u.est_ok THEN u.r_residuo ELSE NULL::numeric END AS residuo_portale,
    CASE WHEN u.pdf_ok THEN u.p_data WHEN u.est_ok THEN u.r_data ELSE NULL::date END AS data_portale,
    CASE WHEN u.pdf_ok THEN u.p_rateizzata ELSE NULL::boolean END AS rateizzata
   FROM unito u
     LEFT JOIN LATERAL ( SELECT max(c.data_pagamento) AS data_pagamento,
            sum(c.importo) AS importo
           FROM cartelle_pagamenti_banca c
          WHERE c.numero_cartella = u.numero_cartella AND c.annullato_il IS NULL) cb ON true;
