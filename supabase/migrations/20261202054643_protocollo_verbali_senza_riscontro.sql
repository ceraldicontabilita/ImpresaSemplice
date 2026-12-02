create or replace view public.protocollo_pratiche with (security_invoker=true) as
select 'verbali'::text area,v.numero::text chiave,'Verbale '||v.numero titolo,v.esito stato,
 v.data_notifica data_evento,v.importo_dovuto importo,v.pagato pagato,
 'Verbali · esito dei pagamenti collegati'::text fonte,
 case when coalesce(v.n_pagamenti,0)=0 then 'Prova di pagamento da ricercare' when v.esito like 'ritardo%' then 'Differenza da riscontrare' end verifica
from public.verbali_elenco v
union all select 'cartelle',c.numero_cartella,'Cartella '||c.numero_cartella,
 case when c.pagata then 'Chiusa' when c.rateizzata then 'Rateizzata' when c.residuo_portale>0 then 'Residuo indicato dal portale' else 'Da riscontrare' end,
 coalesce(c.data_portale,c.data_notifica),c.importo_cartella,coalesce(c.pagato_portale,c.importo_pagato),
 case when c.data_portale is not null then 'Dettaglio portale · sgravio '||coalesce(c.sgravio_portale,0)||' · residuo '||c.residuo_portale when c.ha_ricevuta then 'Ricevuta AdER' else 'Lettura della cartella' end,
 case when not c.ha_ricevuta then 'Ricevuta individuale da collegare, se disponibile' end from public.cartelle_stato c
union all select 'rate',r.protocollo||'/'||r.n,'Piano '||r.protocollo||' · rata '||r.n,r.stato,coalesce(r.pagata_il,r.scadenza),r.importo,r.importo_pagato,
 coalesce(r.via,'Piano di rateizzazione'),case when r.stato='da_associare' then 'Riscontro della rata da associare' end from public.riscossione_rate r
union all select 'f24',f.id::text,concat('F24 ',f.protocollo),f.fonte,f.data_versamento,f.saldo,null::numeric,f.fonte,
 case when f.documento_id is null then 'Originale da collegare' end from public.f24 f
union all select 'tributi',jsonb_build_array(t.sezione,t.codice,t.anno,t.mese)::text,
 concat_ws(' · ',t.sezione,t.codice,t.anno,t.mese),t.stato,null::date,t.dovuto,t.pagato,
 concat_ws(' · ',nullif(t.fonte_stato,'mancante'),t.fonte_dovuto,case when t.estratto_presente then 'Estratto versamenti' end,case when t.f24_presente then 'F24 presente' end),
 case when t.stato in ('Scaduto da verificare','Non trovato in archivio') then t.stato when t.fonte_stato='mancante' and not coalesce(t.f24_presente,false) and not coalesce(t.estratto_presente,false) then 'Fonte da verificare' end from public.tributi_fascicolo t
union all select 'pagamenti',p.id::text,coalesce(nullif(p.riferimento,''),'Prima nota '||p.id::text),p.esito,p.data,p.importo,null::numeric,p.fonte,
 case when not exists(select from public.prima_nota_prove v where v.prima_nota_id=p.id and v.valido) and p.movimento_id is null then 'Prova documentale da collegare' end
 from public.prima_nota p where p.annullato_il is null and p.importo<0
union all select 'posta',p.message_id,coalesce(nullif(p.oggetto,''),'Messaggio acquisito'),p.stato,p.data::date,null::numeric,null::numeric,'Posta acquisita',
 case when p.n_allegati>0 and not exists(select from public.posta_allegati a where a.message_id=p.message_id and a.cestinato_il is null) then 'Allegati da recuperare' end from public.posta_messaggi p;

