create view public.protocollo_pratiche with (security_invoker=true) as
select 'verbali'::text area,v.numero::text chiave,'Verbale '||v.numero titolo,v.esito stato,
 v.data_notifica data_evento,v.importo_dovuto importo,v.pagato pagato,
 'Verbali · esito dei pagamenti collegati'::text fonte,
 case when v.n_pagamenti=0 then 'Prova di pagamento da ricercare' when v.esito like 'ritardo%' then 'Differenza da riscontrare' end verifica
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
revoke all on public.protocollo_pratiche from public,anon;
grant select on public.protocollo_pratiche to authenticated;
create function public.protocollo_prove_pratica(p_area text,p_chiave text)
returns table(etichetta text,documento uuid,evento text) language plpgsql stable security invoker set search_path='' as $$
begin
 if not public.ammesso() then raise exception 'Accesso non consentito'; end if;
 if p_area='verbali' then
 return query select 'Atto',v.documento_id,concat_ws(' · ',v.ente,v.data_notifica::text) from public.verbali_elenco v where v.numero=p_chiave
 union all select case when p.fonte='PagoPA' then 'Ricevuta PagoPA' else 'Prova bancaria' end,p.documento_id,concat_ws(' · ',p.fonte,p.data_pagamento::text,p.importo::text) from public.verbali_pagamenti p where p.numero=p_chiave
 union all select 'Posta pertinente',null::uuid,concat_ws(' · ',m.data::text,m.oggetto,m.stato) from public.verbali_pec_adempimenti m where m.numero_collegato=p_chiave;
 elsif p_area='cartelle' then
 return query select case l.sottotipo when 'cartella_pagamento' then 'Atto' when 'avviso_addebito_inps' then 'Avviso di addebito' when 'ricevuta_pagamento_ader' then 'Ricevuta AdER' when 'comunicazione_sgravio' then 'Sgravio' when 'dettaglio_cartella' then 'Dettaglio portale' else replace(l.sottotipo,'_',' ') end,l.documento_id,concat_ws(' · ',l.data_atto::text,l.ente_creditore) from public.letture_riscossione l where l.numero_atto=p_chiave;
 elsif p_area='rate' then
 return query select 'Piano',p.documento_id,concat_ws(' · ',p.data_accoglimento::text,p.ente) from public.riscossione_rateizzi p where p.protocollo=split_part(p_chiave,'/',1)
 union all select 'Ricevuta',r.ricevuta_documento_id,concat_ws(' · ',r.via,r.pagata_il::text,r.importo_pagato::text) from public.riscossione_rate r where r.protocollo||'/'||r.n=p_chiave and r.ricevuta_documento_id is not null
 union all select case when f.fonte ilike 'quietanza%' then 'Quietanza F24' else 'Modello F24' end,f.documento_id,f.fonte from public.riscossione_rate r join public.f24 f on f.id=r.f24_id where r.protocollo||'/'||r.n=p_chiave
 union all select 'Addebito bancario',e.documento_id,concat_ws(' · ',b.data_contabile::text,b.importo::text) from public.riscossione_rate r join public.movimenti_banca b on b.id=r.movimento_id left join public.estratti e on e.id=b.estratto_id where r.protocollo||'/'||r.n=p_chiave;
 elsif p_area in ('f24','tributi') then
 return query with scelti as (select f.* from public.f24 f where p_area='f24' and f.id::text=p_chiave or p_area='tributi' and exists(select from public.f24_righe r where r.f24_id=f.id and jsonb_build_array(r.sezione,r.codice,r.anno,r.mese)::text=p_chiave))
 select case when f.fonte ilike 'quietanza%' then 'Quietanza F24' else 'Modello F24' end,f.documento_id,concat_ws(' · ',f.fonte,f.data_versamento::text,f.protocollo) from scelti f
 union all select 'Prova dal cassetto fiscale',p.documento_id,p.scaricato_il::text from public.f24_prova_cassetto p join scelti f on p.f24_id=f.id;
 elsif p_area='pagamenti' then
 return query select coalesce(v.tipo,'Prova di prima nota'),v.documento_id,'Prova valida' from public.prima_nota_prove v where v.prima_nota_id::text=p_chiave and v.valido
 union all select 'Estratto bancario',e.documento_id,b.data_contabile::text from public.prima_nota p join public.movimenti_banca b on b.id=p.movimento_id join public.estratti e on e.id=b.estratto_id where p.id::text=p_chiave;
 elsif p_area='posta' then
 return query select 'Allegato',d.id,a.nome from public.posta_allegati a left join public.documenti d on d.sha256=a.sha256 where a.message_id=p_chiave and a.cestinato_il is null;
 end if;
end $$;
revoke all on function public.protocollo_prove_pratica(text,text) from public,anon;
grant execute on function public.protocollo_prove_pratica(text,text) to authenticated;
