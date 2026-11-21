-- 0585: quadratura dei corrispettivi come il vecchio gestionale (docs/logiche_vecchio/05_fatture_prima_nota_dashboard.md §4; voce 3 dell'ordine di costruzione), su richiesta del titolare (21/11/2026).
-- 1) Contanti effettivi: quando l'RT lascia gli annulli/resi DENTRO i pagamenti (pagato − venduto = annulli lordi + resi lordi, al centesimo: nel 2026 quattro giorni, 320,70 €),
--    lo scontrino annullato non è denaro in cassa: contanti = venduto − POS − ticket − non riscosso (cioè pagato_contanti − annulli e resi lordi).
--    Cassa, saldo di cassa e totali mensili usano i contanti effettivi.
-- 2) Gravità della giornata: ok / annulli / bassa (differenza sotto 50 €, giallo) / alta (50 € o più, rosso) / errore (pagamenti oltre il venduto) / non_verificabile.
-- 3) Giorni senza corrispettivo con incasso POS (informativo, non è un errore: manca il file dell'RT da caricare).
create or replace function public.contanti_effettivi(c public.corrispettivi) returns numeric language sql stable as $$
  select case when x.lordi > 0
               and abs((coalesce(c.pagato_contanti, 0) + coalesce(c.pagato_elettronico, 0) + coalesce(c.pagato_ticket, 0) + coalesce(c.non_riscosso, 0) + coalesce(c.sconto_a_pagare, 0)) - c.venduto - x.lordi) < 0.005
              then coalesce(c.pagato_contanti, 0) - x.lordi
              else c.pagato_contanti end
  from (select round(coalesce(sum((coalesce(i.annulli, 0) + coalesce(i.resi, 0)) * (1 + coalesce(i.aliquota_iva, 0) / 100)), 0), 2) as lordi
          from public.corrispettivi_iva i where i.corrispettivo_id = c.id) x
$$;

create or replace view public.corrispettivi_elenco with (security_invoker = true) as
select q.*,
       case when q.controllo = 'torna con annulli e resi' then round(q.pagato_contanti - (coalesce(q.annulli_lordi, 0) + coalesce(q.resi_lordi, 0)), 2) else q.pagato_contanti end as contanti_effettivi,
       case q.controllo
         when 'torna' then 'ok'
         when 'torna con annulli e resi' then 'annulli'
         when 'venduto oltre i pagamenti' then case when abs(q.venduto - q.pagato) >= 50 then 'alta' else 'bassa' end
         when 'pagamenti oltre il venduto' then 'errore'
         else 'non_verificabile' end as gravita
from (
 WITH iva AS (
         SELECT corrispettivi_iva.corrispettivo_id,
            round(sum((COALESCE(corrispettivi_iva.annulli, (0)::numeric) * ((1)::numeric + (COALESCE(corrispettivi_iva.aliquota_iva, (0)::numeric) / (100)::numeric)))), 2) AS annulli_lordi,
            round(sum((COALESCE(corrispettivi_iva.resi, (0)::numeric) * ((1)::numeric + (COALESCE(corrispettivi_iva.aliquota_iva, (0)::numeric) / (100)::numeric)))), 2) AS resi_lordi
           FROM corrispettivi_iva
          GROUP BY corrispettivi_iva.corrispettivo_id
        ), c AS (
         SELECT c_1.id, c_1.documento_id, c_1.dispositivo, c_1.progressivo, c_1.rilevato_il, c_1.data, c_1.trasmesso_il, c_1.documenti_commerciali, c_1.venduto, c_1.imposta,
            c_1.pagato_contanti, c_1.pagato_elettronico, c_1.pagato_ticket, c_1.numero_ticket, c_1.non_riscosso, c_1.sconto_a_pagare, c_1.resi, c_1.annulli, c_1.altri_totali, c_1.creato_il,
            i.annulli_lordi, i.resi_lordi,
            ((((COALESCE(c_1.pagato_contanti, (0)::numeric) + COALESCE(c_1.pagato_elettronico, (0)::numeric)) + COALESCE(c_1.pagato_ticket, (0)::numeric)) + COALESCE(c_1.non_riscosso, (0)::numeric)) + COALESCE(c_1.sconto_a_pagare, (0)::numeric)) AS pagato,
            ( SELECT p.drive_id FROM documenti_posizioni p WHERE (p.documento_id = c_1.documento_id) ORDER BY p.id LIMIT 1) AS drive_id
           FROM (corrispettivi c_1 LEFT JOIN iva i ON ((i.corrispettivo_id = c_1.id)))
        )
 SELECT id, data, progressivo, dispositivo, rilevato_il, documenti_commerciali, venduto, imposta, pagato_contanti, pagato_elettronico, pagato_ticket, non_riscosso, sconto_a_pagare,
    annulli_lordi, resi_lordi, pagato, (venduto - pagato) AS differenza,
        CASE
            WHEN (venduto IS NULL) THEN 'non leggibile'::text
            WHEN (venduto = pagato) THEN 'torna'::text
            WHEN (((pagato - venduto) = (COALESCE(annulli_lordi, (0)::numeric) + COALESCE(resi_lordi, (0)::numeric))) AND ((COALESCE(annulli_lordi, (0)::numeric) + COALESCE(resi_lordi, (0)::numeric)) > (0)::numeric)) THEN 'torna con annulli e resi'::text
            WHEN (venduto > pagato) THEN 'venduto oltre i pagamenti'::text
            ELSE 'pagamenti oltre il venduto'::text
        END AS controllo,
    (data < '2026-01-01'::date) AS storico,
    drive_id
   FROM c
) q;
alter view public.corrispettivi_elenco set (security_invoker = true);

create or replace view public.corrispettivi_mesi with (security_invoker = true) as
 SELECT to_char((data)::timestamp with time zone, 'YYYY-MM'::text) AS mese,
    count(*) AS chiusure,
    count(DISTINCT data) AS giorni,
    sum(venduto) AS venduto,
    sum(contanti_effettivi) AS contanti,
    sum(pagato_elettronico) AS elettronico,
    sum(pagato_ticket) AS ticket,
    sum(non_riscosso) AS non_riscosso,
    count(*) FILTER (WHERE (controllo <> ALL (ARRAY['torna'::text, 'torna con annulli e resi'::text]))) AS da_verificare,
    bool_and(storico) AS storico
   FROM corrispettivi_elenco
  GROUP BY (to_char((data)::timestamp with time zone, 'YYYY-MM'::text));
alter view public.corrispettivi_mesi set (security_invoker = true);

create or replace view public.prima_nota_cassa_libro with (security_invoker = true) as
 WITH ap AS (
         SELECT COALESCE(( SELECT r_1.importo FROM cassa_riporti r_1 WHERE ((r_1.anno = 2026) AND (r_1.annullato_il IS NULL))), (0)::numeric) AS v
        ), r AS (
         SELECT c.data, 1 AS ordine, 'corrispettivi'::text AS tipo, NULL::text AS fornitore, 'Corrispettivi contanti'::text AS dettaglio,
            sum(public.contanti_effettivi(c)) AS importo, (0)::bigint AS chiave, NULL::text AS nota, NULL::text AS esito
           FROM corrispettivi c
          WHERE (c.data >= '2026-01-01'::date)
          GROUP BY c.data
         HAVING (sum(public.contanti_effettivi(c)) <> (0)::numeric)
        UNION ALL
         SELECT p.data, 2, 'pagamento'::text, s.denominazione,
            (('Fattura '::text || COALESCE(f.numero, '–'::text)) || COALESCE((' · '::text || p.metodo), ''::text)),
            p.importo, p.id, p.nota, p.esito
           FROM ((prima_nota p LEFT JOIN fatture f ON ((f.id = p.fattura_id))) LEFT JOIN soggetti s ON ((s.id = f.soggetto_id)))
          WHERE ((p.registro = 'cassa'::text) AND (p.annullato_il IS NULL) AND (p.data >= '2026-01-01'::date))
        UNION ALL
         SELECT m.data_contabile, 3, 'versamento'::text, NULL::text, 'Versamento in banca'::text, (- m.importo), m.id, "left"(m.descrizione, 160) AS "left", NULL::text
           FROM movimenti_banca m
          WHERE ((m.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738'::uuid) AND (m.descrizione ~~* '%vers%contanti%'::text) AND (m.data_contabile >= '2026-01-01'::date))
        )
 SELECT row_number() OVER (ORDER BY data, ordine, chiave) AS seq, data, tipo, fornitore, dettaglio,
    GREATEST(importo, (0)::numeric) AS entrata,
    GREATEST((- importo), (0)::numeric) AS uscita,
    ((( SELECT ap.v FROM ap) + sum(importo) OVER (ORDER BY data, ordine, chiave ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)))::numeric(14,2) AS saldo,
    nota, esito
   FROM r;
alter view public.prima_nota_cassa_libro set (security_invoker = true);

create or replace view public.cassa_saldo_giornaliero with (security_invoker = true) as
 WITH giorni AS (
         SELECT (generate_series(('2026-01-01'::date)::timestamp with time zone, (CURRENT_DATE)::timestamp with time zone, '1 day'::interval))::date AS data
        ), inc AS (
         SELECT c.data, sum(public.contanti_effettivi(c)) AS v
           FROM corrispettivi c
          WHERE (c.data >= '2026-01-01'::date)
          GROUP BY c.data
        ), usc AS (
         SELECT p.data, sum(p.importo) AS v
           FROM prima_nota p
          WHERE ((p.registro = 'cassa'::text) AND (p.annullato_il IS NULL) AND (p.data >= '2026-01-01'::date))
          GROUP BY p.data
        ), ver AS (
         SELECT m.data_contabile AS data, sum(m.importo) AS v
           FROM movimenti_banca m
          WHERE ((m.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738'::uuid) AND (m.descrizione ~~* '%vers%contanti%'::text) AND (m.data_contabile >= '2026-01-01'::date))
          GROUP BY m.data_contabile
        ), base AS (
         SELECT g.data, COALESCE(i.v, (0)::numeric) AS contanti_incassati, COALESCE(u.v, (0)::numeric) AS movimenti_cassa, COALESCE(b_1.v, (0)::numeric) AS versato_in_banca
           FROM (((giorni g LEFT JOIN inc i ON ((i.data = g.data))) LEFT JOIN usc u ON ((u.data = g.data))) LEFT JOIN ver b_1 ON ((b_1.data = g.data)))
        )
 SELECT data,
    (contanti_incassati)::numeric(14,2) AS contanti_incassati,
    (movimenti_cassa)::numeric(14,2) AS movimenti_cassa,
    (versato_in_banca)::numeric(14,2) AS versato_in_banca,
    ((COALESCE(( SELECT r.importo FROM cassa_riporti r WHERE ((r.anno = 2026) AND (r.annullato_il IS NULL))), (0)::numeric) + sum(((contanti_incassati + movimenti_cassa) - versato_in_banca)) OVER (ORDER BY data)))::numeric(14,2) AS saldo
   FROM base b;
alter view public.cassa_saldo_giornaliero set (security_invoker = true);

-- Giorni senza corrispettivo con POS: gli stessi di Coerenza POS (esito `senza_corrispettivo`), esclusi i giorni coperti dalla chiusura del giorno dopo.
create or replace view public.corrispettivi_giorni_senza with (security_invoker = true) as
 select c.data, c.pos_totale, trim(both ', ' from concat_ws(', ', case when c.numia > 0 then 'Numia' end, case when c.sumup > 0 then 'SumUp' end, case when c.nexi > 0 then 'Nexi' end, case when c.pagobancomat > 0 then 'Pagobancomat' end)) as circuiti
 from public.coerenza_pos_giornaliera c
 where c.esito = 'senza_corrispettivo' and c.data >= date '2026-01-01';
alter view public.corrispettivi_giorni_senza set (security_invoker = true);
grant select on public.corrispettivi_giorni_senza to authenticated;
