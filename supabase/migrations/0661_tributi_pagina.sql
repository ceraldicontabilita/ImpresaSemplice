-- 0661 (tappa 2 della riprogettazione, 23/11/2026): la pagina Tributi legge UNA sola vista, `tributi_pagina`.
-- Prima la pagina leggeva quattro fonti (tributi_dovuto_versato, tributi_fascicolo, codici_tributo, cartelle_righe_tributi) e le univa nel telefono.
-- Ora l'unione sta qui: stesse regole di prima, scritte una volta sola.
--   fasc              = riga di tributi_fascicolo dello stesso tributo (sezione, codice, natura, anno, mese), come oggetto;
--   cartella          = riga di cartella esattoriale abbinata: stesso anno, codice dentro i codici F24 della riga, importo uguale al residuo
--                       (solo tributi con residuo > 0); ogni riga di cartella si usa una volta sola, nell'ordine sezione, codice, anno, mese;
--   stato             = «In cartella» / «Chiuso con cartella» se c'è la cartella, altrimenti lo stato di prima; stato_archivio = lo stato di prima;
--   descrizione_codice= etichetta del titolare, altrimenti descrizione dell'Agenzia, da codici_tributo (la pagina la scrive in minuscolo con le sigle).
-- Nessuna colonna `*_id` nuova, nessuna tabella nuova: solo una vista (security_invoker: valgono le regole di accesso delle tabelle).
create or replace view public.tributi_pagina with (security_invoker = true) as
with t as (
  select v.*, row_number() over (order by v.sezione, v.codice, v.anno, v.mese) as ord
    from public.tributi_dovuto_versato v
), cand as (
  select t.ord, t.anno, t.codice, round(t.residuo, 2) as imp
    from t where t.natura = 'tributo' and t.residuo is not null and t.residuo > 0
), rt as (
  select cand.*, row_number() over (partition by cand.anno, cand.codice, cand.imp order by cand.ord) as k from cand
), rc as (
  select c.numero_cartella, c.riga, c.anno, cod.cod, round(c.importo, 2) as imp,
         row_number() over (partition by c.anno, cod.cod, round(c.importo, 2) order by c.numero_cartella, c.riga) as k
    from public.cartelle_righe_tributi c, lateral unnest(c.codici_f24) as cod(cod)
   where c.codici_f24 is not null
), abb as (
  select rt.ord, rc.numero_cartella, rc.riga
    from rt join rc on rc.anno = rt.anno and rc.cod = rt.codice and rc.imp = rt.imp and rc.k = rt.k
)
select t.sezione,
       t.codice,
       t.natura,
       t.anno,
       t.mese,
       t.periodo_dedotto,
       t.scadenza,
       t.dovuto,
       t.fonte_dovuto,
       t.dovuto_mancante,
       t.righi_770,
       t.versato_dichiarato,
       t.interessi_dichiarati,
       t.data_dichiarata,
       t.pagato,
       t.compensato,
       t.quietanze,
       t.protocolli,
       t.primo_versamento,
       t.ultimo_versamento,
       t.residuo,
       t.ravvedimento,
       t.ravvedimento_fonte,
       t.sanzione,
       t.codici_sanzione,
       t.interessi_calcolati,
       t.interessi_cumulati,
       t.scarto,
       t.anomalia,
       t.dovuto_provvisorio,
       t.modelli,
       t.modello_importi,
       t.dovuto_modello,
       t.modello_diverso_dal_770,
       t.stato as stato_archivio,
       case when c.numero_cartella is null then t.stato
            when c.pagata then 'Chiuso con cartella' else 'In cartella' end as stato,
       to_jsonb(f) as fasc,
       to_jsonb(c) as cartella,
       (select coalesce(nullif(btrim(ct.etichetta), ''), nullif(btrim(ct.descrizione_ade), ''))
          from public.codici_tributo ct
         where ct.codice = t.codice and coalesce(nullif(btrim(ct.etichetta), ''), nullif(btrim(ct.descrizione_ade), '')) is not null
         order by (ct.tipo = 'codice_tributo') desc limit 1) as descrizione_codice
  from t
  left join public.tributi_fascicolo f on f.sezione is not distinct from t.sezione and f.codice is not distinct from t.codice
       and f.natura is not distinct from t.natura and f.anno is not distinct from t.anno and f.mese is not distinct from t.mese
  left join abb on abb.ord = t.ord
  left join public.cartelle_righe_tributi c on c.numero_cartella = abb.numero_cartella and c.riga = abb.riga;
