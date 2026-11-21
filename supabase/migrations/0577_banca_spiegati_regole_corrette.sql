-- 0577: correzioni S2 e S3 dell'audit (docs/AUDIT_FUNZIONI_VECCHIO_NUOVO.md, 2.9; 21/11/2026), vista banca_movimenti_spiegati.
-- S2: «incasso POS» cercava nexi e sumup ovunque: 45 uscite (11 addebiti della carta Nexi, 15.651,58 €; commissioni Numia) e 2 giroconti da SumUp (33.000 €) finivano tra gli incassi.
--     Ora: «incasso POS» solo per le ENTRATE e non per i giroconti; l'addebito «SPESA CON CARTA DI CREDITO NEXI» è «carta di credito» (da riscontrare con l'estratto Nexi);
--     «COMMISSIONI … NUMIA …» sono «commissioni e spese»; «GIROCONTO» è «giroconto» (SumUp → BPM).
-- S3: «commissioni e spese» cercava «bollo» e «canone» da soli (poteva prendere un canone di locazione o un bollo auto): ora «imposta di bollo» e «canone» solo se seguito da conto, internet banking o banca.
-- Le altre regole (fattura, prima nota, F24, PayPal, stipendi, regole imparate) non cambiano. Nessun dato cambia: cambia solo la spiegazione mostrata.
create or replace view public.banca_movimenti_spiegati with (security_invoker = true) as
 SELECT id,
    data_contabile,
    importo,
    descrizione,
        CASE
            WHEN (EXISTS ( SELECT 1
               FROM banca_collegamenti b
              WHERE ((b.movimento_id = m.id) AND (b.annullato_il IS NULL)))) THEN 'fattura'::text
            WHEN (EXISTS ( SELECT 1
               FROM prima_nota p
              WHERE ((p.movimento_id = m.id) AND (p.annullato_il IS NULL)))) THEN 'prima nota'::text
            WHEN (EXISTS ( SELECT 1
               FROM f24 f
              WHERE ((m.importo = (- (f.totale_debito - f.totale_credito))) AND (m.descrizione ~~* (('%DATA INCASSO '::text || to_char((f.data_versamento)::timestamp with time zone, 'DD/MM/YYYY'::text)) || '%'::text))))) THEN 'F24'::text
            WHEN (EXISTS ( SELECT 1
               FROM paypal_movimenti p
              WHERE (p.movimento_banca_id = m.id))) THEN 'PayPal'::text
            WHEN (descrizione ~* 'giroconto'::text) THEN 'giroconto'::text
            WHEN (descrizione ~* 'carta di credito nexi'::text) THEN 'carta di credito'::text
            WHEN (descrizione ~* '^commissioni'::text) THEN 'commissioni e spese'::text
            WHEN ((importo > 0) AND (descrizione ~* 'sumup|numia|nexi|incasso pos|accredito pos'::text)) THEN 'incasso POS'::text
            WHEN (descrizione ~* 'comm\.|commissioni|imposta di bollo|canone (conto|c/c|internet|banca)|competenze|spese tenuta|spese di'::text) THEN 'commissioni e spese'::text
            WHEN (descrizione ~* 'stipend'::text) THEN 'stipendi'::text
            ELSE ( SELECT r.categoria
               FROM banca_regole r
              WHERE ((r.annullata_il IS NULL) AND (m.descrizione ~* r.pattern))
              ORDER BY r.id
             LIMIT 1)
        END AS spiegazione
   FROM movimenti_banca m
  WHERE (data_contabile >= '2026-01-01'::date);
alter view public.banca_movimenti_spiegati set (security_invoker = true);
grant select on public.banca_movimenti_spiegati to authenticated;
