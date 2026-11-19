-- Pagina Tributi: contano come pagati anche gli F24 pagati allo sportello (titolare, 19/11/2026)
-- Prima la vista tributi_dovuto_versato contava solo le quietanze dell'Agenzia (dal 2020 in poi):
-- gli F24 pagati in banca dal 2004 al 2019 («F24 allo sportello, copia per chi versa») non contavano.
-- Ora il blocco «uniche» prende:
--   1) le quietanze, come prima (una per protocollo e righe uguali);
--   2) gli F24 allo sportello della società, non personali e non segnati in f24_copie, uno solo per
--      stesso giorno + stesso saldo + stessi totali + stessi importi delle righe (le stampe dello stesso F24
--      a volte hanno un codice o un anno letto in modo diverso: per questo non si confrontano i codici);
--      si salta se c'è già una quietanza con stesso giorno, saldo, totali e importi.
-- La rata nelle righe allo sportello è scritta «00 / 03 2006» (con gli spazi): l'espressione ora la legge.
-- Già applicato sul database (migrazioni tributi_pagati_anche_sportello, _2, _3).
-- Fotografia della vista prima della modifica, per il confronto: tabella _prova_tdv_prima (senza permessi di lettura
-- per gli utenti). Non serve più: la può togliere il titolare.

create table if not exists public._prova_tdv_prima as select * from public.tributi_dovuto_versato;
alter table public._prova_tdv_prima enable row level security;

do $do$
declare v_def text; v_new text; v_uniche text;
begin
  select pg_get_viewdef('public.tributi_dovuto_versato'::regclass) into v_def;
  if v_def like '%stessi_importi%' then return; end if;
  v_uniche := $u$uniche AS (
         SELECT x.id, x.protocollo, x.data_versamento
           FROM ( SELECT f.id, f.protocollo, f.data_versamento,
                    row_number() OVER (PARTITION BY f.protocollo, s.firma ORDER BY f.modello, f.id) AS copia
                   FROM (f24 f
                     CROSS JOIN LATERAL ( SELECT COALESCE(string_agg(concat_ws('|'::text, r.sezione, r.ente, r.codice, r.riferimento, (r.debito)::text, (r.credito)::text), ';'::text ORDER BY r.riga), ''::text) AS firma
                           FROM f24_righe r
                          WHERE (r.f24_id = f.id)) s)
                  WHERE ((f.fonte ~~ 'quietanza%'::text) AND ((f.codice_fiscale IS NULL) OR (f.codice_fiscale = ( SELECT azienda.cf FROM azienda))))) x
          WHERE (x.copia = 1)
        UNION ALL
         SELECT y.id, y.protocollo, y.data_versamento
           FROM ( SELECT f.id, f.protocollo, f.data_versamento, f.saldo, f.totale_debito, f.totale_credito, n.stessi_importi,
                    row_number() OVER (PARTITION BY f.data_versamento, f.saldo, f.totale_debito, f.totale_credito, n.stessi_importi ORDER BY (f.protocollo ~~ 'SPORTELLO%'::text), f.creato_il, f.id) AS copia
                   FROM (f24 f
                     CROSS JOIN LATERAL ( SELECT COALESCE(string_agg(concat_ws('|'::text, (r.debito)::text, (r.credito)::text), ';'::text ORDER BY r.debito, r.credito), ''::text) AS stessi_importi
                           FROM f24_righe r
                          WHERE (r.f24_id = f.id)) n)
                  WHERE ((f.fonte ~~ 'F24 allo sportello%'::text) AND (NOT f.personale)
                    AND ((f.codice_fiscale IS NULL) OR (f.codice_fiscale = ( SELECT azienda.cf FROM azienda)))
                    AND (NOT (EXISTS ( SELECT 1 FROM f24_copie c WHERE (c.f24_id = f.id)))))) y
          WHERE ((y.copia = 1) AND (NOT (EXISTS ( SELECT 1
                   FROM f24 q
                  WHERE ((q.fonte ~~ 'quietanza%'::text) AND (q.data_versamento = y.data_versamento) AND (q.saldo = y.saldo)
                    AND (q.totale_debito = y.totale_debito) AND (q.totale_credito = y.totale_credito)
                    AND (( SELECT COALESCE(string_agg(concat_ws('|'::text, (r.debito)::text, (r.credito)::text), ';'::text ORDER BY r.debito, r.credito), ''::text)
                           FROM f24_righe r WHERE (r.f24_id = q.id)) = y.stessi_importi))))))
        ), righe AS ($u$;
  v_new := regexp_replace(v_def, 'uniche AS \(.*?\), righe AS \(', replace(v_uniche, '\', '\\'));
  if v_new = v_def then raise exception 'tributi_dovuto_versato: blocco uniche non trovato'; end if;
  v_new := replace(v_new, $r$'(\d{2})/(\d{2}) \d{4}$'$r$, $r$'(\d{2}) ?/ ?(\d{2}) \d{4}$'$r$);
  execute 'create or replace view public.tributi_dovuto_versato with (security_invoker = true) as ' || v_new;
end
$do$;
