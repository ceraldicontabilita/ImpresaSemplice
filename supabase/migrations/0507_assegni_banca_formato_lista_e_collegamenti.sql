-- 0507: la lista movimenti BPM scaricata dall'home banking (20/11/2026) scrive gli assegni così: «prelievo assegno - dm 03069 cra: … num: 0208770013»,
-- diverso dagli estratti («VOSTRO ASSEGNO N. 0208…»). La vista assegni_banca li riconosceva solo nella forma dell'estratto: ora legge anche la forma della lista.
-- Poi: assegno 0208770013 rilevato dalla banca; fatture collegate ai movimenti certi della lista (regola del titolare 20/11/2026: la lista è ufficiale):
--  • Cilatte 506 (1.384,72 €) ↔ assegno 0208770013 del 18/11/2026 (movimento 13454), risposta del titolare «assegno»;
--  • Perfetti Van Melle 0926346416 (226,59 €) ↔ addebito SDD B2B Perfetti Van Melle del 16/11/2026 (movimento 13439), stesso importo al centesimo e stesso fornitore.
-- Nessun drop, nessuna cancellazione.
create or replace view public.assegni_banca as
 WITH m AS (
         SELECT b.id AS movimento_id,
            b.data_contabile AS data,
            abs(b.importo) AS importo,
            b.descrizione,
            COALESCE((regexp_match(b.descrizione, 'ASSEGNO\s+N\.?\s*(\d+)', 'i'))[1],
                     (regexp_match(b.descrizione, 'prelievo\s+assegno.*num:\s*(\d+)', 'i'))[1]) AS numero
           FROM movimenti_banca b
          WHERE b.importo < 0 AND (b.descrizione ~* 'ASSEGNO\s+N\.?\s*\d+' OR b.descrizione ~* 'prelievo\s+assegno.*num:\s*\d+')
        ), c AS (
         SELECT m.movimento_id,
            m.data,
            m.importo,
            m.descrizione,
            m.numero,
            (( SELECT count(*) AS count
                   FROM m m2
                  WHERE m2.numero = m.numero))::integer AS volte,
            COALESCE(( SELECT sum(k.importo) AS sum
                   FROM banca_collegamenti k
                  WHERE k.movimento_id = m.movimento_id AND k.annullato_il IS NULL), 0::numeric) AS collegato,
            ( SELECT string_agg(f.numero, ', ' ORDER BY f.data) AS string_agg
                   FROM banca_collegamenti k
                     JOIN fatture f ON f.id = k.fattura_id
                  WHERE k.movimento_id = m.movimento_id AND k.annullato_il IS NULL) AS fatture,
            ( SELECT string_agg(s.denominazione || ' · fatt. ' || f.numero, '; ' ORDER BY f.data) AS string_agg
                   FROM banca_collegamenti k
                     JOIN fatture f ON f.id = k.fattura_id
                     JOIN soggetti s ON s.id = f.soggetto_id
                  WHERE k.movimento_id = m.movimento_id AND k.annullato_il IS NULL) AS fatture_fornitori
           FROM m
        )
 SELECT c.movimento_id,
    c.data,
    c.numero,
    c.importo,
    c.descrizione,
    c.volte,
    c.collegato,
    c.fatture,
    a.id AS assegno_id,
    a.beneficiario,
    a.importo AS importo_registrato,
        CASE
            WHEN c.volte > 1 THEN 'duplicato'
            WHEN a.importo IS NOT NULL AND a.importo <> c.importo THEN 'importo_diverso'
            WHEN c.collegato >= (c.importo - 0.005) THEN 'riconciliato'
            WHEN c.collegato > 0 THEN 'collegato_in_parte'
            WHEN a.id IS NULL THEN 'non_registrato'
            ELSE 'registrato_da_collegare'
        END AS stato,
    c.fatture_fornitori
   FROM c
     LEFT JOIN assegni a ON a.numero = c.numero;

select set_config('request.jwt.claims','{"role":"service_role"}', true);
select public.assegni_rileva_da_banca();

insert into public.banca_collegamenti (fonte, movimento_id, data_pagamento, fattura_id, importo, esito, motivo)
select 'banca', 13454, date '2026-11-18', '0bc35c02-fcd9-40eb-9d0c-c279ff0e3b7c', 1384.72, 'titolare',
  'risposta del titolare 20/11/2026: fattura Cilatte 506 pagata con assegno n. 0208770013 (addebito del 18/11/2026, valuta 14/11), visto nella lista movimenti BPM 5462 del 20/11/2026'
where not exists (select 1 from public.banca_collegamenti b where b.annullato_il is null and (b.movimento_id = 13454 or b.fattura_id = '0bc35c02-fcd9-40eb-9d0c-c279ff0e3b7c'));

insert into public.banca_collegamenti (fonte, movimento_id, data_pagamento, fattura_id, importo, esito, motivo)
select 'banca', m.id, m.data_contabile, c.id, c.dovuto, 'automatico',
  'addebito SDD B2B di Perfetti Van Melle del 16/11/2026, stesso importo (226,59 €) della fattura 0926346416, visto nella lista movimenti BPM 5462 del 20/11/2026'
from public.fatture_pagamento_controllo c
join public.movimenti_banca m on m.id = 13439 and m.importo = -c.dovuto
where c.id = (select f.id from public.fatture f join public.soggetti s on s.id = f.soggetto_id where f.numero = '0926346416' and s.denominazione ilike 'Perfetti Van Melle%' limit 1)
  and not exists (select 1 from public.banca_collegamenti b where b.annullato_il is null and (b.movimento_id = m.id or b.fattura_id = c.id));
