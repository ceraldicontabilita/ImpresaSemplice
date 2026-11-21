-- 0582: Coerenza POS, correzione del giorno chiuso col giorno dopo (errore trovato leggendo il vecchio gestionale, docs/logiche_vecchio/04_riconciliazione_b.md §1.E, e confermato dal titolare 21/11/2026).
-- Errore: se il registratore chiude due giorni insieme, l'XML del giorno di chiusura contiene l'elettronico di entrambi i giorni, ma il POS confrontato era solo quello del giorno di chiusura:
--   l'XML risultava quasi sempre «più alto del POS» (coerente) anche quando mancava incasso. Il POS dei giorni coperti ora si somma al giorno di chiusura (colonna pos_giorni_uniti).
-- Regola come nel vecchio: un giorno senza elettronico e con POS > 0 è «chiuso col giorno dopo» solo se il PRIMO giorno con corrispettivo nei 2 giorni successivi ha elettronico > 0 (un corrispettivo di soli contanti interrompe la catena).
create or replace view public.coerenza_pos_giornaliera with (security_invoker = true) as
 WITH parametri AS (
         SELECT ( SELECT max(movimenti_banca.data_contabile) AS max FROM movimenti_banca) AS banca_fino, 0.50 AS tolleranza
        ), xml AS (
         SELECT c.data, round(sum(c.pagato_elettronico), 2) AS xml_elettronico, round(sum(c.venduto), 2) AS venduto
           FROM corrispettivi c GROUP BY c.data
        ), pos AS (
         SELECT i.data,
            round(sum(CASE WHEN (i.circuito = 'NUMIA'::text) THEN i.importo ELSE (0)::numeric END), 2) AS numia,
            round(sum(CASE WHEN (i.circuito = 'SUMUP'::text) THEN i.importo ELSE (0)::numeric END), 2) AS sumup,
            round(sum(CASE WHEN (i.circuito = 'NEXI'::text) THEN i.importo ELSE (0)::numeric END), 2) AS nexi,
            round(sum(CASE WHEN (i.circuito = 'PAGOBANCOMAT'::text) THEN i.importo ELSE (0)::numeric END), 2) AS pagobancomat
           FROM ( SELECT incassi_pos_giornalieri.data, incassi_pos_giornalieri.circuito, incassi_pos_giornalieri.importo FROM incassi_pos_giornalieri
                UNION ALL
                 SELECT incassi_pos_storici.data, incassi_pos_storici.circuito, incassi_pos_storici.importo FROM incassi_pos_storici) i
          GROUP BY i.data
        ), giorni AS (
         SELECT xml.data FROM xml UNION SELECT pos.data FROM pos
        ), unito AS (
         SELECT g.data,
            COALESCE(x.xml_elettronico, (0)::numeric) AS xml_elettronico,
            COALESCE(x.venduto, (0)::numeric) AS venduto,
            COALESCE(p.numia, (0)::numeric) AS numia,
            COALESCE(p.sumup, (0)::numeric) AS sumup,
            COALESCE(p.nexi, (0)::numeric) AS nexi,
            COALESCE(p.pagobancomat, (0)::numeric) AS pagobancomat,
            round((((COALESCE(p.numia, (0)::numeric) + COALESCE(p.sumup, (0)::numeric)) + COALESCE(p.nexi, (0)::numeric)) + COALESCE(p.pagobancomat, (0)::numeric)), 2) AS pos_totale,
            (g.data <= pa.banca_fino) AS banca_letta,
            pa.tolleranza,
            ( SELECT y.data FROM ( SELECT x2.data, x2.xml_elettronico FROM xml x2 WHERE x2.data > g.data AND x2.data <= (g.data + 2) ORDER BY x2.data LIMIT 1) y
               WHERE y.xml_elettronico > 0) AS chiusa_il
           FROM (((giorni g CROSS JOIN parametri pa) LEFT JOIN xml x ON ((x.data = g.data))) LEFT JOIN pos p ON ((p.data = g.data)))
        ), uniti AS (
         SELECT u1.chiusa_il AS data, round(sum(u1.pos_totale), 2) AS pos_uniti
           FROM unito u1
          WHERE u1.xml_elettronico = 0 AND u1.pos_totale > 0 AND u1.chiusa_il IS NOT NULL
          GROUP BY u1.chiusa_il
        ), esiti AS (
         SELECT u.data, u.xml_elettronico, u.venduto, u.numia, u.sumup, u.nexi, u.pagobancomat,
            round(u.pos_totale + COALESCE(w.pos_uniti, 0), 2) AS pos_totale,
            COALESCE(w.pos_uniti, 0) AS pos_giorni_uniti,
            u.banca_letta, u.tolleranza, u.chiusa_il,
            round((u.xml_elettronico - (u.pos_totale + COALESCE(w.pos_uniti, 0))), 2) AS differenza,
                CASE
                    WHEN (NOT u.banca_letta) THEN 'fonte_bancaria_mancante'::text
                    WHEN ((u.xml_elettronico = (0)::numeric) AND (u.pos_totale > (0)::numeric) AND (u.chiusa_il IS NOT NULL)) THEN 'chiusa_col_giorno_dopo'::text
                    WHEN ((u.xml_elettronico = (0)::numeric) AND (u.pos_totale > (0)::numeric)) THEN 'pos_senza_xml'::text
                    WHEN ((u.xml_elettronico > (0)::numeric) AND ((u.pos_totale + COALESCE(w.pos_uniti, 0)) = (0)::numeric)) THEN 'da_verificare'::text
                    WHEN (abs((u.xml_elettronico - (u.pos_totale + COALESCE(w.pos_uniti, 0)))) <= 0.05) THEN 'quadra'::text
                    WHEN ((u.xml_elettronico - (u.pos_totale + COALESCE(w.pos_uniti, 0))) >= (- u.tolleranza)) THEN 'coerente_xml_sopra'::text
                    ELSE 'da_verificare'::text
                END AS esito
           FROM unito u LEFT JOIN uniti w ON w.data = u.data
        )
 SELECT data, xml_elettronico, venduto, numia, sumup, pos_totale, differenza, esito,
        CASE esito
            WHEN 'quadra'::text THEN 'XML e POS quadrano al centesimo'::text
            WHEN 'coerente_xml_sopra'::text THEN 'XML più alto del POS entro tolleranza: coerente'::text
            WHEN 'da_verificare'::text THEN
            CASE
                WHEN (xml_elettronico = (0)::numeric) THEN 'POS presente ma nessun elettronico nell''XML'::text
                WHEN (pos_totale = (0)::numeric) THEN 'Elettronico nell''XML senza accrediti POS'::text
                ELSE 'XML più basso del POS oltre tolleranza: pagamenti carta non coperti dallo scontrino'::text
            END
            WHEN 'pos_senza_xml'::text THEN 'POS del giorno, XML non ancora arrivato'::text
            WHEN 'chiusa_col_giorno_dopo'::text THEN 'POS coperto dalla chiusura RT del giorno successivo'::text
            WHEN 'fonte_bancaria_mancante'::text THEN 'Estratto bancario non ancora letto per questo giorno'::text
            ELSE NULL::text
        END AS motivo,
        nexi, pagobancomat, pos_giorni_uniti
   FROM esiti e;

-- Il riepilogo mensile non deve contare due volte il POS dei giorni coperti (resta nella riga di chiusura) né la loro «differenza».
create or replace function public.controllo_mensile() returns jsonb
 language sql stable set search_path to 'public' as $function$
  select coalesce(jsonb_agg(x order by x->>'mese'), '[]'::jsonb) from (
    select jsonb_build_object(
      'mese', m.mese,
      'venduto_corrispettivi', coalesce((select sum(c.venduto) from corrispettivi c where to_char(c.data, 'YYYY-MM') = m.mese), 0),
      'pos_totale', coalesce((select sum(p.pos_totale - p.pos_giorni_uniti) from coerenza_pos_giornaliera p where to_char(p.data, 'YYYY-MM') = m.mese), 0),
      'differenza_pos', coalesce((select sum(p.differenza) from coerenza_pos_giornaliera p where to_char(p.data, 'YYYY-MM') = m.mese and p.esito <> 'chiusa_col_giorno_dopo'), 0),
      'banca_entrate', coalesce((select sum(b.importo) from movimenti_banca b where to_char(b.data_contabile, 'YYYY-MM') = m.mese and b.importo > 0), 0),
      'banca_uscite', coalesce((select -sum(b.importo) from movimenti_banca b where to_char(b.data_contabile, 'YYYY-MM') = m.mese and b.importo < 0), 0)
    ) x
    from (select distinct to_char(d, 'YYYY-MM') mese from generate_series(date '2026-01-01', current_date, interval '1 month') d) m
  ) t;
$function$;
