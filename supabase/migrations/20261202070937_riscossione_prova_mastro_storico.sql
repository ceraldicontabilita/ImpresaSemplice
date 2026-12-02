insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota)
values ('riscossione_rate','riscontro_contabile_documento_id','documenti','id','chiave esterna','Mastro storico collegato alla rata')
on conflict do nothing;
alter table public.riscossione_rate
  add column if not exists riscontro_contabile_documento_id uuid references public.documenti(id),
  add column if not exists riscontro_contabile_data date,
  add column if not exists riscontro_contabile_importo numeric(12,2);

create or replace view public.protocollo_pratiche with (security_invoker=true) as
 SELECT 'verbali'::text AS area,
    v.numero AS chiave,
    'Verbale '::text || v.numero AS titolo,
    v.esito AS stato,
    v.data_notifica AS data_evento,
    v.importo_dovuto AS importo,
    v.pagato,
    'Verbali · esito dei pagamenti collegati'::text AS fonte,
        CASE
            WHEN COALESCE(v.n_pagamenti, 0::bigint) = 0 THEN 'Prova di pagamento da ricercare'::text
            WHEN v.esito ~~ 'ritardo%'::text THEN 'Differenza da riscontrare'::text
            ELSE NULL::text
        END AS verifica
   FROM verbali_elenco v
UNION ALL
 SELECT 'cartelle'::text AS area,
    c.numero_cartella AS chiave,
    'Cartella '::text || c.numero_cartella AS titolo,
        CASE
            WHEN c.pagata THEN 'Chiusa'::text
            WHEN c.rateizzata THEN 'Rateizzata'::text
            WHEN c.residuo_portale > 0::numeric THEN 'Residuo indicato dal portale'::text
            ELSE 'Da riscontrare'::text
        END AS stato,
    COALESCE(c.data_portale, c.data_notifica) AS data_evento,
    c.importo_cartella AS importo,
    COALESCE(c.pagato_portale, c.importo_pagato) AS pagato,
        CASE
            WHEN c.data_portale IS NOT NULL THEN (('Dettaglio portale · sgravio '::text || COALESCE(c.sgravio_portale, 0::numeric)) || ' · residuo '::text) || c.residuo_portale
            WHEN c.ha_ricevuta THEN 'Ricevuta AdER'::text
            ELSE 'Lettura della cartella'::text
        END AS fonte,
        CASE
            WHEN NOT c.ha_ricevuta THEN 'Ricevuta individuale da collegare, se disponibile'::text
            ELSE NULL::text
        END AS verifica
   FROM cartelle_stato c
UNION ALL
 SELECT 'rate'::text AS area,
    (r.protocollo || '/'::text) || r.n AS chiave,
    (('Piano '::text || r.protocollo) || ' · rata '::text) || r.n AS titolo,
    r.stato,
    COALESCE(r.pagata_il, r.scadenza) AS data_evento,
    r.importo,
    r.importo_pagato AS pagato,
    COALESCE(r.via, CASE WHEN r.riscontro_contabile_documento_id IS NOT NULL THEN 'Mastri contabili storici' END, 'Piano di rateizzazione') AS fonte,
        CASE
            WHEN r.stato = 'da_associare' AND r.riscontro_contabile_documento_id IS NOT NULL THEN
                CASE WHEN r.riscontro_contabile_importo = r.importo THEN 'Importo riscontrato nei mastri. Cercare ricevuta o estratto per conferma.'
                     ELSE 'Quota capitale riscontrata nei mastri. Cercare ricevuta o estratto per l’intera rata.' END
            WHEN r.stato = 'da_associare' THEN 'Riscontro della rata da associare'
            ELSE NULL::text
        END AS verifica
   FROM riscossione_rate r
UNION ALL
 SELECT 'f24'::text AS area,
    f.id::text AS chiave,
    concat('F24 ', f.protocollo) AS titolo,
    f.fonte AS stato,
    f.data_versamento AS data_evento,
    f.saldo AS importo,
    NULL::numeric AS pagato,
    f.fonte,
        CASE
            WHEN f.documento_id IS NULL THEN 'Originale da collegare'::text
            ELSE NULL::text
        END AS verifica
   FROM f24 f
UNION ALL
 SELECT 'tributi'::text AS area,
    jsonb_build_array(t.sezione, t.codice, t.anno, t.mese)::text AS chiave,
    concat_ws(' · '::text, t.sezione, t.codice, t.anno, t.mese) AS titolo,
    t.stato,
    NULL::date AS data_evento,
    t.dovuto AS importo,
    t.pagato,
    concat_ws(' · '::text, NULLIF(t.fonte_stato, 'mancante'::text), t.fonte_dovuto,
        CASE
            WHEN t.estratto_presente THEN 'Estratto versamenti'::text
            ELSE NULL::text
        END,
        CASE
            WHEN t.f24_presente THEN 'F24 presente'::text
            ELSE NULL::text
        END) AS fonte,
        CASE
            WHEN t.stato = ANY (ARRAY['Scaduto da verificare'::text, 'Non trovato in archivio'::text]) THEN t.stato
            WHEN t.fonte_stato = 'mancante'::text AND NOT COALESCE(t.f24_presente, false) AND NOT COALESCE(t.estratto_presente, false) THEN 'Fonte da verificare'::text
            ELSE NULL::text
        END AS verifica
   FROM tributi_fascicolo t
UNION ALL
 SELECT 'pagamenti'::text AS area,
    p.id::text AS chiave,
    COALESCE(NULLIF(p.riferimento, ''::text), 'Prima nota '::text || p.id::text) AS titolo,
    p.esito AS stato,
    p.data AS data_evento,
    p.importo,
    NULL::numeric AS pagato,
    p.fonte,
        CASE
            WHEN NOT (EXISTS ( SELECT
               FROM prima_nota_prove v
              WHERE v.prima_nota_id = p.id AND v.valido)) AND p.movimento_id IS NULL THEN 'Prova documentale da collegare'::text
            ELSE NULL::text
        END AS verifica
   FROM prima_nota p
  WHERE p.annullato_il IS NULL AND p.importo < 0::numeric
UNION ALL
 SELECT 'posta'::text AS area,
    p.message_id AS chiave,
    COALESCE(NULLIF(p.oggetto, ''::text), 'Messaggio acquisito'::text) AS titolo,
    p.stato,
    p.data::date AS data_evento,
    NULL::numeric AS importo,
    NULL::numeric AS pagato,
    'Posta acquisita'::text AS fonte,
        CASE
            WHEN p.n_allegati > 0 AND NOT (EXISTS ( SELECT
               FROM posta_allegati a
              WHERE a.message_id = p.message_id AND a.cestinato_il IS NULL)) THEN 'Allegati da recuperare'::text
            ELSE NULL::text
        END AS verifica
   FROM posta_messaggi p;

CREATE OR REPLACE FUNCTION public.protocollo_prove_pratica(p_area text, p_chiave text)
 RETURNS TABLE(etichetta text, documento uuid, evento text)
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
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
 union all select 'Addebito bancario',e.documento_id,concat_ws(' · ',b.data_contabile::text,b.importo::text) from public.riscossione_rate r join public.movimenti_banca b on b.id=r.movimento_id left join public.estratti e on e.id=b.estratto_id where r.protocollo||'/'||r.n=p_chiave
 union all select 'Mastro contabile',r.riscontro_contabile_documento_id,
   concat_ws(' · ',r.riscontro_contabile_data::text,r.riscontro_contabile_importo::text||' €',
     case when r.riscontro_contabile_importo = r.importo then 'importo della rata registrato nei mastri' else 'capitale registrato nei mastri' end)
 from public.riscossione_rate r where r.protocollo||'/'||r.n=p_chiave and r.riscontro_contabile_documento_id is not null;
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
end $function$;
