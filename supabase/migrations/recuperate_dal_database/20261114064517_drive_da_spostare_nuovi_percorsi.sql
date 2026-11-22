-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114064517): applicata ma non salvata nel repository quando fu eseguita.
CREATE OR REPLACE VIEW public.drive_da_spostare AS
 WITH azienda AS (
         SELECT f24.codice_fiscale AS cf
           FROM f24
          WHERE ((f24.fonte ~~ 'quietanza%'::text) AND (f24.codice_fiscale IS NOT NULL))
          GROUP BY f24.codice_fiscale
          ORDER BY (count(*)) DESC
         LIMIT 1
        ), f AS (
         SELECT 'xml'::text AS coda,
            drive_file.drive_id,
            drive_file.nome,
            drive_file.esito,
            drive_file.tentativi_spostamento,
            drive_file.spostato_il,
            drive_file.spostato_in,
            drive_file.titolo
           FROM drive_file
          WHERE ((drive_file.stato = 'fatto'::text) AND (drive_file.spostato_il IS NULL) AND (drive_file.tentativi_spostamento < 3))
        UNION ALL
         SELECT 'pdf'::text AS text,
            x.drive_id,
            x.nome,
            x.esito,
            x.tentativi_spostamento,
            x.spostato_il,
            x.spostato_in,
            x.titolo
           FROM drive_pdf x
          WHERE ((x.stato = 'fatto'::text) AND (x.tentativi_spostamento < 3) AND ((x.spostato_il IS NULL) OR (x.titolo IS NOT NULL) OR (x.drive_id IN ( SELECT p.drive_id
                   FROM (documenti_posizioni p
                     JOIN documenti doc ON ((doc.id = p.documento_id)))
                  WHERE ((doc.esito_lettura = 'conservato'::text) AND (titolo_anomalia(doc.motivo) IS NOT NULL))))))
        ), d AS (
         SELECT f.coda,
            f.drive_id,
            f.nome,
            f.esito,
            f.tentativi_spostamento,
            f.spostato_il,
            f.spostato_in,
            f.titolo AS titolo_messo,
            doc.id AS documento_id,
            doc.tipo,
            doc.esito_lettura,
            doc.categoria,
            doc.anno_riferimento,
            doc.motivo,
            (( SELECT min(p2.id) AS min
                   FROM documenti_posizioni p2
                  WHERE (p2.documento_id = doc.id)) = p.id) AS originale,
                CASE
                    WHEN (doc.esito_lettura = 'conservato'::text) THEN titolo_anomalia(doc.motivo)
                    ELSE NULL::text
                END AS anomalia
           FROM ((f
             JOIN documenti_posizioni p ON ((p.drive_id = f.drive_id)))
             JOIN documenti doc ON ((doc.id = p.documento_id)))
        ), dest AS (
         SELECT d.coda,
            d.drive_id,
            d.nome,
            d.documento_id,
            d.tentativi_spostamento,
            d.spostato_il,
                CASE
                    WHEN (d.spostato_il IS NOT NULL) THEN d.spostato_in
                    WHEN ((d.esito = ANY (ARRAY['copia'::text, 'gia_presente'::text])) OR (NOT d.originale)) THEN 'Copie da eliminare/Copie identiche'::text
                    WHEN (d.esito_lettura = 'scartato'::text) THEN 'Copie da eliminare/Stesso documento, file diverso'::text
                    WHEN ((d.esito_lettura = 'conservato'::text) AND (d.motivo ~ 'tipo: (metadatiFattura|FileMetadati)\)'::text)) THEN 'Copie da eliminare/File metadato'::text
                    WHEN ((d.esito_lettura = 'conservato'::text) AND (d.categoria = 'Copia di cortesia'::text)) THEN 'Copie da eliminare/Fatture di cortesia'::text
                    WHEN ((d.esito_lettura = 'conservato'::text) AND (d.categoria ~~ 'Da eliminare - %'::text)) THEN ('Copie da eliminare/'::text || substr(d.categoria, 16))
                    WHEN ((d.esito_lettura = 'conservato'::text) AND (d.categoria ~~ 'File personali - %'::text)) THEN ('File personali/'::text || substr(d.categoria, 18))
                    WHEN ((d.esito_lettura = 'letto'::text) AND (d.tipo = 'fattura_xml'::text)) THEN ( SELECT (
                            CASE
                                WHEN (min(fa.verso) = 'emessa'::text) THEN '01 Fatture/Emesse/'::text
                                ELSE '01 Fatture/Ricevute/'::text
                            END || (EXTRACT(year FROM min(fa.data)))::integer)
                       FROM fatture fa
                      WHERE (fa.documento_id = d.documento_id))
                    WHEN ((d.esito_lettura = 'letto'::text) AND (d.tipo = 'corrispettivo_xml'::text)) THEN ( SELECT ('02 Corrispettivi/'::text || (EXTRACT(year FROM c.data))::integer)
                       FROM corrispettivi c
                      WHERE (c.documento_id = d.documento_id))
                    WHEN ((d.esito_lettura = 'letto'::text) AND (d.tipo = 'estratto_conto'::text)) THEN ( SELECT ((('03 Banca e pagamenti/Estratti conto/'::text || min(co.banca)) || ' '::text) || "right"(min(co.iban), 4))
                       FROM (estratti e
                         JOIN conti co ON ((co.id = e.conto_id)))
                      WHERE (e.documento_id = d.documento_id))
                    WHEN ((d.esito_lettura = 'letto'::text) AND (d.tipo = 'f24'::text) AND (d.categoria = 'F24 - modelli'::text) AND (NOT (EXISTS ( SELECT 1
                       FROM f24_modelli m
                      WHERE ((m.documento_id = d.documento_id) AND (m.codice_fiscale = ( SELECT azienda.cf
                               FROM azienda))))))) THEN ('File personali/F24 modelli/'::text || COALESCE((d.anno_riferimento)::text, 'senza anno'::text))
                    WHEN ((d.esito_lettura = 'letto'::text) AND (d.tipo = 'f24'::text) AND (d.categoria = 'F24 - modelli'::text)) THEN ('04 Tributi e contributi/F24/Modelli/'::text || COALESCE((d.anno_riferimento)::text, 'senza anno'::text))
                    WHEN ((d.esito_lettura = 'letto'::text) AND (d.tipo = 'f24'::text) AND (EXISTS ( SELECT 1
                       FROM f24 x
                      WHERE ((x.documento_id = d.documento_id) AND (x.codice_fiscale <> ( SELECT azienda.cf
                               FROM azienda)))))) THEN ( SELECT ('File personali/F24 quietanze/'::text || (EXTRACT(year FROM min(x.data_versamento)))::integer)
                       FROM f24 x
                      WHERE (x.documento_id = d.documento_id))
                    WHEN ((d.esito_lettura = 'letto'::text) AND (d.tipo = 'f24'::text)) THEN ( SELECT ('04 Tributi e contributi/F24/Quietanze/'::text || (EXTRACT(year FROM min(x.data_versamento)))::integer)
                       FROM f24 x
                      WHERE (x.documento_id = d.documento_id))
                    WHEN ((d.esito_lettura = 'letto'::text) AND (d.tipo = 'cedolino'::text)) THEN ( SELECT ('05 Personale/Cedolini/' || CASE WHEN min(c.formato) = 'Zucchetti' THEN 'Formato 1' ELSE 'Formato 2' END || '/' || min(c.anno))
                       FROM cedolini c
                      WHERE (c.documento_id = d.documento_id))
                    WHEN ((d.esito_lettura = 'letto'::text) AND (d.tipo = 'dichiarazione_770'::text)) THEN ('04 Tributi e contributi/Dichiarazioni/770/'::text || d.anno_riferimento)
                    WHEN (d.tipo = 'cedolino_pregresso'::text) THEN '05 Personale/Cedolini paga storici'::text
                    WHEN ((d.esito_lettura = 'conservato'::text) AND (d.tipo = 'estratto_conto'::text)) THEN 'Conservati da classificare/Estratti che non quadrano'::text
                    WHEN ((d.esito_lettura = 'conservato'::text) AND (d.tipo = 'corrispettivo_xml'::text)) THEN 'Conservati da classificare/Corrispettivi non letti'::text
                    WHEN ((d.esito_lettura = 'conservato'::text) AND (d.coda = 'xml'::text)) THEN 'Conservati da classificare/XML'::text
                    WHEN ((d.esito_lettura = 'conservato'::text) AND (d.categoria = 'altro'::text)) THEN 'Conservati da classificare/PDF'::text
                    WHEN ((d.esito_lettura = 'conservato'::text) AND (d.categoria ~~ 'Personale - %'::text)) THEN ('05 Personale/' || upper(substr(d.categoria, 13, 1)) || substr(d.categoria, 14))
                    WHEN ((d.esito_lettura = 'conservato'::text) AND (d.categoria IS NOT NULL)) THEN
                        CASE d.categoria
                            WHEN 'Banca - bonifici e contabili' THEN '03 Banca e pagamenti/Bonifici e contabili'
                            WHEN 'Banca - conto anticipi' THEN '03 Banca e pagamenti/Conto anticipi'
                            WHEN 'Banca - liste movimenti' THEN '03 Banca e pagamenti/Liste movimenti'
                            WHEN 'Carte di credito' THEN '03 Banca e pagamenti/Carte di credito'
                            WHEN 'Finanziamenti e mutui' THEN '03 Banca e pagamenti/Finanziamenti e mutui'
                            WHEN 'PagoPA' THEN '03 Banca e pagamenti/PagoPA'
                            WHEN 'POS e pagamenti elettronici' THEN '03 Banca e pagamenti/POS e pagamenti elettronici'
                            WHEN 'Fatture estere' THEN '01 Fatture/Estere/' || COALESCE(d.anno_riferimento::text, 'senza anno')
                            WHEN 'F24' THEN '04 Tributi e contributi/Varie'
                            WHEN 'F24 - ricevute Entratel' THEN '04 Tributi e contributi/F24/Ricevute Entratel'
                            WHEN 'F24 - elenchi del Cassetto fiscale' THEN '04 Tributi e contributi/F24/Elenchi Cassetto fiscale'
                            WHEN 'INPS DM10' THEN '04 Tributi e contributi/INPS/DM10/' || COALESCE(d.anno_riferimento::text, 'senza anno')
                            WHEN 'INPS - comunicazioni' THEN '04 Tributi e contributi/INPS/Comunicazioni'
                            WHEN 'INPS - dilazioni' THEN '04 Tributi e contributi/INPS/Dilazioni'
                            WHEN 'INPS - regolarità contributiva' THEN '04 Tributi e contributi/INPS/Regolarità contributiva'
                            WHEN 'Riscossione e cartelle' THEN '04 Tributi e contributi/Riscossione e cartelle/' || COALESCE(d.anno_riferimento::text, 'senza anno')
                            WHEN 'Verbali e sanzioni' THEN '04 Tributi e contributi/Verbali e sanzioni'
                            WHEN 'Avvisi bonari e comunicazioni AdE' THEN '04 Tributi e contributi/Avvisi bonari e AdE'
                            WHEN 'Dichiarazioni fiscali' THEN '04 Tributi e contributi/Dichiarazioni/Altre dichiarazioni'
                            ELSE 'Documenti/' || d.categoria || COALESCE('/' || d.anno_riferimento::text, '')
                        END
                    ELSE NULL::text
                END AS destinazione,
                CASE
                    WHEN ((d.coda = 'pdf'::text) AND d.originale AND (NOT (d.esito = ANY (ARRAY['copia'::text, 'gia_presente'::text]))) AND ((COALESCE((d.anomalia || ' - '::text), ''::text) || d.nome) <> COALESCE(d.titolo_messo, d.nome))) THEN (COALESCE((d.anomalia || ' - '::text), ''::text) || d.nome)
                    ELSE NULL::text
                END AS titolo
           FROM d
        )
 SELECT coda,
    drive_id,
    nome,
    documento_id,
    destinazione,
    tentativi_spostamento,
    titolo
   FROM dest
  WHERE (((spostato_il IS NULL) AND (destinazione IS NOT NULL)) OR (titolo IS NOT NULL));