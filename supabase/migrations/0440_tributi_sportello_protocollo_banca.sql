-- Pagina Tributi: F24 allo sportello con protocolli di banca diversi sono pagamenti diversi (titolare, 19/11/2026)
-- Difetto della 0433: tre F24 pagati lo stesso giorno con gli stessi importi (rate 1, 2 e 3 della TARI 2017,
-- 463,00 ciascuna, protocolli di banca diversi) venivano contati una volta sola.
-- Regola nuova nel blocco «uniche»:
--   * un F24 con il protocollo vero della banca conta sempre (uno per protocollo);
--   * una copia senza protocollo («SPORTELLO data abi cab saldo») si salta se c'è un F24 con il protocollo
--     della banca con stesso giorno, saldo, totali e importi; se ci sono solo copie senza protocollo ne conta una.
-- Controllo: la TARI 2017 passa da 2.214,00 a 3.140,00, che è la cifra che il Comune di Napoli scrive di aver
-- incassato nel suo avviso del 02/11/2018. Nessun'altra riga cambia.
-- Già applicato sul database (migrazione tributi_sportello_protocollo_banca). Promemoria 76 già inserito.

do $do$
declare v_def text; v_new text; v_uniche text;
begin
  select pg_get_viewdef('public.tributi_dovuto_versato'::regclass) into v_def;
  if v_def like '%protocollo_banca%' then return; end if;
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
                    (f.protocollo !~~ 'SPORTELLO%'::text) AS protocollo_banca,
                    row_number() OVER (PARTITION BY f.data_versamento, f.saldo, f.totale_debito, f.totale_credito, n.stessi_importi,
                        (CASE WHEN (f.protocollo ~~ 'SPORTELLO%'::text) THEN ''::text ELSE f.protocollo END) ORDER BY f.modello, f.creato_il, f.id) AS copia,
                    bool_or((f.protocollo !~~ 'SPORTELLO%'::text)) OVER (PARTITION BY f.data_versamento, f.saldo, f.totale_debito, f.totale_credito, n.stessi_importi) AS gruppo_con_banca
                   FROM (f24 f
                     CROSS JOIN LATERAL ( SELECT COALESCE(string_agg(concat_ws('|'::text, (r.debito)::text, (r.credito)::text), ';'::text ORDER BY r.debito, r.credito), ''::text) AS stessi_importi
                           FROM f24_righe r
                          WHERE (r.f24_id = f.id)) n)
                  WHERE ((f.fonte ~~ 'F24 allo sportello%'::text) AND (NOT f.personale)
                    AND ((f.codice_fiscale IS NULL) OR (f.codice_fiscale = ( SELECT azienda.cf FROM azienda)))
                    AND (NOT (EXISTS ( SELECT 1 FROM f24_copie c WHERE (c.f24_id = f.id)))))) y
          WHERE ((y.copia = 1) AND (y.protocollo_banca OR (NOT y.gruppo_con_banca)) AND (NOT (EXISTS ( SELECT 1
                   FROM f24 q
                  WHERE ((q.fonte ~~ 'quietanza%'::text) AND (q.data_versamento = y.data_versamento) AND (q.saldo = y.saldo)
                    AND (q.totale_debito = y.totale_debito) AND (q.totale_credito = y.totale_credito)
                    AND (( SELECT COALESCE(string_agg(concat_ws('|'::text, (r.debito)::text, (r.credito)::text), ';'::text ORDER BY r.debito, r.credito), ''::text)
                           FROM f24_righe r WHERE (r.f24_id = q.id)) = y.stessi_importi))))))
        ), righe AS ($u$;
  v_new := regexp_replace(v_def, 'uniche AS \(.*?\), righe AS \(', replace(v_uniche, '\', '\\'));
  if v_new = v_def then raise exception 'tributi_dovuto_versato: blocco uniche non trovato'; end if;
  execute 'create or replace view public.tributi_dovuto_versato with (security_invoker = true) as ' || v_new;
end
$do$;

insert into public.promemoria_titolare (argomento, dettaglio, stato, da_riproporre_il)
select 'TARI 2014-2018 Comune di Napoli: i 5 F24 ricevuti dal Comune a luglio 2019 (5.811,00 euro) sono stati pagati? (19/11/2026)',
 'Vedi docs/PROMEMORIA_APERTI.md, promemoria 76 (testo completo già sul database).', 'aperto', current_date + 1
where not exists (select 1 from public.promemoria_titolare where argomento like 'TARI 2014-2018 Comune di Napoli: i 5 F24%');
