create or replace view public.tributi_elenco_stati with (security_invoker = true) as
with doc as (
  select d.*,
   case when d.adesione_definizione_agevolata like 'SI%' then 'Rottamazione (definizione agevolata)'
        when d.nota like '%Presenza rateizzazione: SI%'
          or exists (select 1 from public.riscossione_rateizzi z where left(d.numero_documento,17) = any(z.cartelle::text[])) then 'Pagato con dilazione (rateizzazione)'
        when d.tipo_documento='Avviso di addebito' then 'Pagato con avviso di addebito INPS'
        else 'Pagato con cartella esattoriale' end as modalita
  from public.riscossione_portale_documenti d),
ca as (
  select a.*, doc.modalita, doc.tipo_documento
  from public.tributi_cartelle_abbinamenti a join doc on doc.numero_documento=a.numero_cartella),
fa as (
  select codice, anno, mese,
    (array_agg(esito order by array_position(array['non_dovuto_da_dichiarazione','rettificato_da_dichiarazione','pagato_trovato_in_cassetto','pagato_in_ritardo','pagato_con_altro_codice','pagato_con_altro_anno','pagato_con_altro_periodo','pagato_secondo_dichiarazione','differenza_arrotondamento','pagato_importo_diverso','pagato_parziale_differenza','dovuto_non_determinato','dovuto_provvisorio_non_confermato','abbinamento_debole','non_trovato'], esito)))[1] esito,
    string_agg(distinct protocollo, ' | ') protocolli, max(data_versamento) data_vers,
    string_agg(distinct concat_ws(' – ', criterio, nota, 'fonte: '||fonte_prova), ' | ') nota,
    bool_or(da_confermare) da_confermare
  from public.tributi_f24_abbinamenti group by 1,2,3),
base as (
  select t.codice, t.descrizione_codice descrizione, t.sezione, t.anno, t.mese, t.scadenza,
    t.dovuto, t.pagato, t.compensato, t.residuo, t.stato_archivio, t.ultimo_versamento data_pagamento,
    ca.numero_cartella, ca.esito esito_cartella, ca.modalita, ca.da_confermare cart_da_conf,
    fa.esito esito_f24, fa.protocolli, fa.data_vers, fa.nota nota_f24, fa.da_confermare f24_da_conf,
    array_to_string(t.protocolli, ' | ') protocolli_archivio
  from public.tributi_pagina t
  left join ca on ca.codice=t.codice and ca.anno=t.anno and ca.mese is not distinct from t.mese and ca.fonte_tributo='tributi_pagina'
  left join fa on fa.codice=t.codice and fa.anno=t.anno and fa.mese is not distinct from t.mese)
select codice, descrizione, sezione, anno, mese, scadenza, dovuto, pagato, compensato, residuo,
  case
    when esito_cartella='pagato_con_cartella' then modalita
    when esito_cartella='chiuso_con_cartella_pagato_o_sgravato' then 'Chiuso con cartella (pagato o sgravato)'
    when esito_cartella='sgravato_tributo_gia_pagato' then 'Sgravato (tributo già pagato)'
    when esito_f24='non_dovuto_da_dichiarazione' then 'Non dovuto (azzerato dalla dichiarazione)'
    when esito_f24='rettificato_da_dichiarazione' then 'Pagato (dovuto ridotto dalla dichiarazione)'
    when esito_f24='pagato_trovato_in_cassetto' then 'Pagato (trovato nel Cassetto)'
    when esito_f24='pagato_in_ritardo' then 'Pagato in ritardo'
    when esito_f24 in ('pagato_con_altro_anno','pagato_con_altro_codice','pagato_con_altro_periodo','abbinamento_debole','pagato_parziale_differenza','pagato_importo_diverso') then 'Pagato con F24 diverso (da confermare)'
    when esito_f24='pagato_secondo_dichiarazione' then 'Pagato secondo dichiarazione (quietanza da trovare)'
    when esito_f24='differenza_arrotondamento' then 'Pagato (differenza di arrotondamento)'
    when esito_f24='dovuto_non_determinato' then 'Dovuto non determinato (non è un debito)'
    when esito_f24='dovuto_provvisorio_non_confermato' then 'Dovuto provvisorio non confermato'
    when stato_archivio='Pagato (quietanza)' then 'Pagato'
    when stato_archivio='Pagato in ritardo' then 'Pagato in ritardo'
    when stato_archivio='Pagato con ravvedimento' then 'Ravveduto'
    when stato_archivio='Credito in compensazione' then 'Credito in compensazione'
    when stato_archivio='Da pagare' and scadenza >= current_date then 'Da pagare (non scaduto)'
    else 'Pagamento non trovato' end as categoria,
  stato_archivio,
  coalesce(data_vers, data_pagamento) data_pagamento,
  numero_cartella,
  coalesce(protocolli, protocolli_archivio) protocolli_f24,
  coalesce(cart_da_conf, f24_da_conf, false) da_confermare,
  concat_ws(' | ',
    case when esito_cartella='iscritto_a_ruolo_ma_pagato_in_archivio' then 'Iscritto a ruolo nella cartella '||numero_cartella||' ma pagato in archivio: da contestare' end,
    case when esito_cartella='iscritto_a_ruolo_ma_pagato_in_archivio' and modalita like '%dilazione%' then 'cartella in dilazione' end,
    nota_f24) nota,
  'registro tributi' fonte
from base
union all
select ca.codice, null, ca.sezione, ca.anno, ca.mese, null, ca.importo_tributo, null, null, null,
  case ca.esito when 'pagato_con_cartella' then ca.modalita
    when 'chiuso_con_cartella_pagato_o_sgravato' then 'Chiuso con cartella (pagato o sgravato)'
    when 'sgravato_tributo_gia_pagato' then 'Sgravato (tributo già pagato)'
    else 'Pagato' end,
  null, null, ca.numero_cartella, null, ca.da_confermare,
  case when ca.esito='iscritto_a_ruolo_ma_pagato_in_archivio' then 'Iscritto a ruolo ma pagato in archivio: da contestare' end,
  case ca.fonte_tributo when 'iva_liquidazioni_versamenti' then 'liquidazioni IVA' else 'cartella' end
from ca where ca.fonte_tributo<>'tributi_pagina' or not exists (select 1 from public.tributi_pagina t where t.codice=ca.codice and t.anno=ca.anno and t.mese is not distinct from ca.mese)
union all
select r.codice, 'Rata avviso bonario (tributi d''origine non indicati sull''F24)', r.sezione,
  nullif(regexp_replace(r.anno_riferimento,'\D','','g'),'')::int, null, null, r.debito, r.debito, null, 0,
  'Pagato con avviso bonario', null, f.data_versamento, null, r.protocollo, false, null, 'Cassetto fiscale F24'
from public.cassetto_f24_righe r join public.cassetto_f24_versamenti f using (protocollo)
where r.codice ~ '^90[0-9][0-9]$' and r.debito>0
union all
select case when d.tipo_documento='Avviso di addebito' then 'AVVISO INPS' else 'CARTELLA' end,
  d.ente_creditore || ' – dettaglio tributi non letto', null, extract(year from d.data_notifica)::int, null, null,
  d.carico_affidato, d.gia_pagato, null, d.residuo_al_netto_sospeso,
  case when d.sezione_portale='da_saldare' and coalesce(d.residuo_al_netto_sospeso,0)>0 then 'Pagamento non trovato (cartella da saldare)'
       when d.modalita like 'Rottamazione%' then d.modalita
       when d.gia_pagato=0 and d.sgravio>0 then 'Sgravato (cartella annullata)'
       when d.sezione_portale='da_saldare' then 'Sospeso (cartella da saldare, residuo sospeso)'
       else d.modalita end,
  null, null, d.numero_documento, null, false,
  concat_ws(' | ', 'sgravio '||d.sgravio, 'stralcio/definizione '||d.stralcio_definizione), 'portale Riscossione'
from doc d where not exists (select 1 from public.tributi_cartelle_abbinamenti a where a.numero_cartella=d.numero_documento);
