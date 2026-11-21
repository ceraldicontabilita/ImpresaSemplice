-- 0590: Prima nota banca: l'assegno incassato mostra numero, fornitore/beneficiario, fatture e foto (richiesta del titolare, 21/11/2026):
-- «se non mi ricordo di chi è un assegno, clicco dalla Prima nota banca il numero e leggo il fornitore».
-- Il legame è quello già registrato (assegni.movimento_id = movimento dell'estratto). Colonne nuove in fondo: assegno_numero, assegno_id, assegno_beneficiario, assegno_fatture, assegno_foto, assegno_stato.
create or replace view public.prima_nota_banca_libro with (security_invoker = true) as
select q.*, ar.numero as assegno_numero, ar.id as assegno_id, coalesce(ar.beneficiario, ar.fornitore) as assegno_beneficiario,
       coalesce(ar.fatture, ar.fatture_banca) as assegno_fatture, ar.foto_fronte as assegno_foto, ar.stato_ciclo as assegno_stato
from (
 WITH ap AS (
         SELECT e.saldo_iniziale AS v
           FROM estratti e
          WHERE (e.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738'::uuid)
          ORDER BY e.data_inizio
         LIMIT 1
        ), m AS (
         SELECT mb.id, mb.data_contabile AS data, mb.importo, mb.descrizione, e.data_inizio, mb.riga
           FROM (movimenti_banca mb JOIN estratti e ON ((e.id = mb.estratto_id)))
          WHERE (mb.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738'::uuid)
        )
 SELECT row_number() OVER (ORDER BY data, data_inizio, riga, id) AS seq,
    id AS movimento_id,
    data,
    "left"(descrizione, 160) AS descrizione,
    ( SELECT string_agg(DISTINCT s.denominazione, ' / '::text) AS string_agg
           FROM ((banca_collegamenti b JOIN fatture f ON ((f.id = b.fattura_id))) JOIN soggetti s ON ((s.id = f.soggetto_id)))
          WHERE ((b.movimento_id = m.id) AND (b.annullato_il IS NULL))) AS fornitore,
    ( SELECT string_agg(DISTINCT f.numero, ', '::text) AS string_agg
           FROM (banca_collegamenti b JOIN fatture f ON ((f.id = b.fattura_id)))
          WHERE ((b.movimento_id = m.id) AND (b.annullato_il IS NULL))) AS fatture,
    GREATEST(importo, (0)::numeric) AS entrata,
    GREATEST((- importo), (0)::numeric) AS uscita,
    ((( SELECT ap.v FROM ap) + sum(importo) OVER (ORDER BY data, data_inizio, riga, id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)))::numeric(14,2) AS saldo
   FROM m
) q
left join public.assegni_registro ar on ar.movimento_id = q.movimento_id;
alter view public.prima_nota_banca_libro set (security_invoker = true);
