-- 0372: Calcola F24, viste di stima e di confronto (19/11/2026).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Nessuna parola di cancellazione.
-- Codici verificati sui dati (cedolini di settembre 2026 contro l'F24 del 16/10/2026 e di giugno 2025 contro l'F24 del 16/07/2025: importi identici):
--   1001 = ritenute IRPEF (F03020) + ritenute a tassazione autonoma (F06020); 1075 = imposta sostitutiva (F03325);
--   3802 = addizionale regionale (F09110); 3848 = addizionale comunale (F09130); 3847 = acconto addizionale comunale (F09140).
-- I contributi INPS (DM10) non si stimano: nel cedolino c'è solo la quota del lavoratore (IVS e FIS).
-- Le ritenute del mese M si versano con l'F24 che scade il 16 del mese M+1.
create or replace view public.calcola_f24_stime with (security_invoker = true) as
select c.anno, c.mese, x.codice, sum(x.importo) as importo, count(*) filter (where x.importo is not null and x.importo <> 0) as persone
  from public.cedolini_voci v join public.cedolini c on c.id = v.cedolino_id
  cross join lateral (values
    ('1001', coalesce(v.ritenute_irpef, 0) + coalesce(v.ritenute_tass_aut, 0)),
    ('1075', v.imposta_sost), ('3802', v.add_regionale), ('3848', v.add_comunale), ('3847', v.acconto_add_comunale),
    ('INPS lavoratore', coalesce(v.contributo_ivs, 0) + coalesce(v.fis, 0))) as x(codice, importo)
 group by c.anno, c.mese, x.codice;

-- F24 del consulente: per ogni mese di scadenza e codice vale il modello più recente, con l'importo maggiore a parità di scadenza (regola del titolare); le pagine dello stesso PDF si sommano.
-- importi_modelli = gli importi di tutti i modelli di quel mese e codice (per vedere se la stima coincide con un altro modello, per esempio quello pagato).
create or replace view public.calcola_f24_modelli with (security_invoker = true) as
with d as (
  select mo.documento_id, mo.scadenza, r.codice, sum(r.debito) as importo
    from public.f24_modelli mo join public.f24_modelli_righe r on r.modello_id = mo.id
   where mo.codice_fiscale = '04523831214' and r.codice in ('1001', '1075', '3802', '3847', '3848') and r.debito > 0 and mo.scadenza is not null
   group by mo.documento_id, mo.scadenza, r.codice
), t as (
  select d.*, array_agg(d.importo) over (partition by date_trunc('month', d.scadenza), d.codice) as tutti
    from d
)
select distinct on (date_trunc('month', t.scadenza), t.codice)
       date_trunc('month', t.scadenza)::date as mese_scadenza, t.scadenza, t.codice, t.importo, t.documento_id,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = t.documento_id order by x.id limit 1) as drive_id,
       t.tutti as importi_modelli
  from t order by date_trunc('month', t.scadenza), t.codice, t.scadenza desc, t.importo desc;
