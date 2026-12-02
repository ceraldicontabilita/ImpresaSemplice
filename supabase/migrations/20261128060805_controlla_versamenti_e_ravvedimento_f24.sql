-- Scadenze e importi del ravvedimento ordinario sugli F24 aziendali.
create or replace function public.f24_giorno_utile(p_data date)
returns date language sql immutable set search_path to '' as $$
  with anno as (select extract(year from p_data)::int as y),
  parti as (select y,y%19 as a,y/100 as b,y%100 as c from anno),
  luna as (select *, (19*a+b-b/4-(b-(b+8)/25+1)/3+15)%30 as h from parti),
  settimana as (select *, (32+2*(b%4)+2*(c/4)-h-(c%4))%7 as l from luna),
  pasqua as (select y,h+l-7*((a+11*h+22*l)/451)+114 as k from settimana)
  select min(g)
  from pasqua cross join generate_series(0,4) n
  cross join lateral (select p_data+n as g) d
  where extract(isodow from g)<6 and g<>make_date(y,k/31,k%31+1)+1
    and to_char(g,'MM-DD') not in ('01-01','01-06','04-25','05-01','06-02','08-15','11-01','12-08','12-25','12-26')
$$;

create or replace function public.f24_ravvedimento_verifica(
  p_capitale numeric, p_scadenza date, p_versamento date, p_perfezionamento date,
  p_termine date, p_termine_successivo date)
returns table (fascia text, percentuale numeric, sanzione numeric, interessi numeric)
language sql stable set search_path to '' as $$
  with giorni as (
    select p_versamento-p_scadenza as ritardo, p_perfezionamento-p_scadenza as regolarizzazione,
      case when p_scadenza < date '2024-09-01' then 30::numeric else 25::numeric end base
    where p_capitale>0 and p_versamento>p_scadenza and p_perfezionamento>=p_versamento
      and p_scadenza>=date '2016-01-01'
  ), aliquota as (
    select
      case when regolarizzazione<=14 then 'Sprint (entro 14 giorni)'
        when regolarizzazione<=30 then 'Breve (entro 30 giorni)'
        when regolarizzazione<=90 then 'Entro 90 giorni'
        when p_perfezionamento<=p_termine then 'Entro la dichiarazione annuale'
        when p_termine is null then 'Termine dichiarativo da documentare'
        when base=25 then 'Oltre la dichiarazione annuale'
        when p_termine_successivo is null then 'Termine successivo da documentare'
        when p_perfezionamento<=p_termine_successivo then 'Entro la dichiarazione successiva'
        else 'Oltre la dichiarazione successiva' end fascia,
      (case when ritardo<=14 then base/2*ritardo/15
            when ritardo<=90 then base/2 else base end) /
      (case when regolarizzazione<=30 then 10 when regolarizzazione<=90 then 9
        when p_perfezionamento<=p_termine then 8
        when p_termine is null then null
        when base=25 or p_perfezionamento<=p_termine_successivo then 7
        when p_termine_successivo is not null then 6 end) perc
    from giorni
  )
  select a.fascia,round(a.perc,6),round(p_capitale*a.perc/100,2),
    (select case when count(t.anno)=count(*) then
      round(sum(p_capitale*t.tasso_perc *
        (least(p_versamento,make_date(y,12,31))-greatest(p_scadenza,make_date(y,1,1)-1)))/36500,2)
      end
     from generate_series(extract(year from p_scadenza)::int,extract(year from p_versamento)::int) y
     left join public.f24_tassi_interessi t on t.anno=y
     where least(p_versamento,make_date(y,12,31))>greatest(p_scadenza,make_date(y,1,1)-1))
  from aliquota a
$$;

create or replace function public.f24_controllo_versamenti(p_anno integer default null, p_f24 uuid default null)
returns table (
  f24_id uuid, protocollo text, documento_id uuid, riga integer, sezione text, ente text,
  codice text, anno integer, mese integer, riferimento text, data_versamento date,
  debito numeric, credito numeric, prova text, categoria text, esito text, nota text,
  scadenza date, fonte_scadenza text, giorni integer, dichiarazione text, termine_dichiarazione date,
  fascia text, percentuale numeric, capitale numeric, sanzione_versata numeric, interessi_versati numeric,
  sanzione_attesa numeric, interessi_attesi numeric, mancante numeric, accessori jsonb
)
language sql stable set search_path to '' as $$
  with codici(categoria, sezione, codice, sanzione, interessi, dichiarazione) as (
    select 'ritenute','ERARIO',z,'8947',null::text,'770'
      from unnest(array['1001','1002','1004','1012','1013','1053']) z
    union all select 'ritenute','ERARIO',z,'8948',null,'770'
      from unnest(array['1038','1040']) z
    union all select 'ritenute','REGIONI',z,'8950',null,'770'
      from unnest(array['3802','3803']) z
    union all select 'ritenute','TRIB.LOCALI',z,'8952',null,'770'
      from unnest(array['3845','3846','3847','3848']) z
    union all select 'iva','ERARIO',z,'8904','1991','IVA'
      from unnest(array['6001','6002','6003','6004','6005','6006','6007','6008','6009','6010','6011','6012',
                        '6013','6031','6032','6033','6034','6035','6099','6494']) z
    union all select 'ires','ERARIO',z,'8918','1990','REDDITI SC' from unnest(array['2001','2002','2003']) z
    union all select 'irap','REGIONI',z,'8907','1993','IRAP' from unnest(array['3800','3812','3813']) z
  ), archivio as materialized (
    select f.*, coalesce(substring(f.protocollo from '^([0-9]{17})/[0-9]{6}$'),f.id::text) as protocollo_base
    from public.f24_unici f
    where public.ammesso()
  ), documenti as materialized (
    select f.id, f.protocollo, f.documento_id, f.data_versamento, f.saldo, f.protocollo_base,
      case when f.fonte ilike 'quietanza%' then 'Quietanza Agenzia delle Entrate'
           when exists(select 1 from public.f24_prova_cassetto c where c.f24_id=f.id)
             then 'Riscontro nel Cassetto fiscale'
           else 'Copia sportello · quietanza da verificare' end as prova
    from archivio f
    where (p_f24 is null or exists(select 1 from archivio scelto where scelto.id=p_f24
      and scelto.protocollo_base=f.protocollo_base and scelto.data_versamento=f.data_versamento)) and (p_anno is null
      or f.data_versamento>=make_date(p_anno,1,1) and f.data_versamento<make_date(p_anno+1,1,1))
  ), righe as materialized (
    select d.*,r.riga,r.sezione,r.ente,r.codice,r.anno,r.riferimento,r.debito,r.credito,
      coalesce(case when r.mese between 1 and 12 then r.mese end,
        case when r.sezione in ('REGIONI','TRIB.LOCALI')
          then ((regexp_match(r.riferimento, '00/(0[1-9]|1[0-2])[[:space:]]+[0-9]{4}$'))[1])::int end) as mese,
      c.categoria,c.sanzione,c.interessi,c.dichiarazione,
      case when r.codice in ('8901','8902','8904','8906','8907','8918','8947','8948','8949','8950','8951','8952','8953','8966','3852','3924')
           then 'sanzione'
           when r.codice in ('1989','1990','1991','1993','1994','1998','3851','3923') then 'interessi' end componente
    from documenti d
    join public.f24_righe r on r.f24_id=d.id
    left join codici c on c.sezione=r.sezione and c.codice=r.codice
  ), abbinamenti as materialized (
    select a.id,a.riga accessorio,c.id capitale_id,c.riga capitale,a.componente,a.codice,a.debito,
      count(*) over(partition by a.id,a.riga) alternative
    from righe a join righe c on c.protocollo_base=a.protocollo_base and c.data_versamento=a.data_versamento
      and (c.id=a.id or c.prova='Quietanza Agenzia delle Entrate' and a.prova='Quietanza Agenzia delle Entrate')
      and c.anno=a.anno and c.sezione=a.sezione and a.ente is not distinct from c.ente
      and ((c.categoria='ritenute' and a.mese is not null and c.mese=a.mese) or c.categoria<>'ritenute')
      and (a.codice=c.sanzione or a.codice=c.interessi
        or a.codice='8906' and a.data_versamento<date '2023-03-20' and c.categoria='ritenute')
    where a.componente is not null and a.debito>0 and c.debito>0
  ), accessori_per_capitale as (
    select capitale_id,capitale,
      coalesce(sum(debito) filter(where componente='sanzione' and alternative=1),0) sanzione_versata,
      coalesce(sum(debito) filter(where componente='interessi' and alternative=1),0) interessi_versati,
      bool_or(alternative>1) ambiguo,
      jsonb_agg(jsonb_build_object('codice',codice,'tipo',componente,'importo',debito,'riga',accessorio)
        order by accessorio) filter(where alternative=1) accessori
    from abbinamenti group by capitale_id,capitale
  ), fonti_770 as materialized (
    select trim(r.tributo) codice,r.anno,r.mese,sum(r.ritenute) capitale,
      count(distinct d.id) dichiarazioni
    from public.d770_righi r join public.d770_quadri q on q.id=r.quadro_id
    join public.dichiarazioni_770 d on d.id=q.dichiarazione_id
    where r.ritenute>0 and r.tributo is not null and q.quadro='ST'
      and (r.sospeso is null or r.sospeso=0) and coalesce(r.crediti,0)=0
      and r.anno=d.anno_imposta
      and trim(r.tributo) in ('1001','1002','1004','1012','1013','1038','1040','1053')
    group by trim(r.tributo),r.anno,r.mese
  ), fonti as (
    select r.*, coalesce(a.sanzione_versata,0) sanzione_versata,
      coalesce(a.interessi_versati,0) interessi_separati,coalesce(a.ambiguo,false) ambiguo,
      coalesce(a.accessori,'[]'::jsonb) accessori,
      case when r.sezione='ERARIO' and r.categoria='ritenute' and d.dichiarazioni=1 then d.capitale
           when m.capitale is not null then m.capitale
           when r.interessi is not null then r.debito end capitale,
      coalesce(s.scadenza,m.scadenza) scadenza,
      case when s.scadenza is not null then 'Scadenza ordinaria' when m.scadenza is not null then 'Delega del commercialista' end fonte_scadenza,
      exists(select 1 from righe z where z.id=r.id and z.codice='8966' and z.anno=r.anno and z.debito>0) sanzione_unica
    from righe r
    left join accessori_per_capitale a on a.capitale_id=r.id and a.capitale=r.riga
    left join fonti_770 d on r.anno=d.anno and r.mese=d.mese and r.codice=d.codice
    left join lateral (
      select min(mo.scadenza) scadenza,min(mr.debito) capitale
      from public.f24_modelli mo join public.f24_modelli_righe mr on mr.modello_id=mo.id
      where r.categoria is not null and r.anno is not null and mo.scadenza is not null
        and mo.scadenza<=r.data_versamento and mo.non_da_pagare is null and not mo.personale
        and mr.sezione=r.sezione and mr.codice=r.codice and mr.ente is not distinct from r.ente and mr.anno=r.anno
        and mr.debito>0 and mr.mese is not distinct from r.mese
        and not exists (
          select 1 from public.f24_modelli_righe al
          where al.modello_id=mo.id and al.codice in (r.sanzione,r.interessi,'8906','8966') and al.debito>0
        )
      having count(distinct (mo.scadenza,mr.debito))=1
    ) m on true
    left join lateral (
      select case
        when r.anno>=2022 and r.sezione='ERARIO' and r.codice in ('1001','1012','1040') and r.mese is not null
          and not (r.codice='1040' and r.anno>=2024 and coalesce(m.capitale,d.capitale,r.debito)<=100)
          then public.f24_giorno_utile(public.scadenza_ritenuta(r.mese,r.anno,r.codice))
        when r.anno>=2022 and r.categoria='iva' and r.codice between '6001' and '6012'
          and not (r.anno>=2024 and coalesce(m.capitale,r.debito)<=100)
          then public.f24_giorno_utile(public.scadenza_ritenuta(right(r.codice,2)::int,r.anno,r.codice))
      end scadenza
    ) s on true
  ), termini as (
    select f.*, t.termine, t2.successivo,
      case when f.categoria='ritenute' and f.capitale is not null then greatest(f.debito-f.capitale,0)
           when f.interessi is not null then f.interessi_separati end interessi_versati
    from fonti f
    left join lateral (select (extract(year from f.scadenza)::int+1) as anno) y on true
    left join lateral (select case when y.anno>=2024 and f.dichiarazione='IVA' then public.f24_giorno_utile(make_date(y.anno,4,30))
      when y.anno>=2024 and f.dichiarazione in ('770','REDDITI SC','IRAP') then public.termine_dichiarazione_770(y.anno) end termine) t on true
    left join lateral (select case when t.termine is not null and f.dichiarazione='IVA' then public.f24_giorno_utile(make_date(y.anno+1,4,30))
      when t.termine is not null then public.termine_dichiarazione_770(y.anno+1) end successivo) t2 on true
  ), esiti as (
    select t.*, c.fascia,c.percentuale,c.sanzione as sanzione_attesa,c.interessi as interessi_attesi,
      case
        when t.credito>0 and t.debito=0 then 'Credito in compensazione'
        when t.componente is not null and t.codice='8966' then 'Sanzione cumulativa da verificare'
        when t.componente is not null and exists(select 1 from abbinamenti b where b.id=t.id and b.accessorio=t.riga and b.alternative=1)
          then 'Accessorio associato'
        when t.componente is not null then 'Accessorio da associare'
        when t.prova like 'Copia sportello%' then 'Copia storica da verificare'
        when t.scadenza is null and t.sanzione_versata+t.interessi_separati>0
          then 'Ravvedimento rilevato · scadenza da verificare'
        when t.scadenza is null then 'Versato · scadenza da verificare'
        when t.data_versamento<=t.scadenza and t.sanzione_versata+t.interessi_separati>0
          then 'Scadenza o accessori da verificare'
        when t.data_versamento<=t.scadenza then 'Versato nei termini'
        when t.categoria is null then 'Versato in ritardo · regola specifica'
        when t.sanzione_unica or t.ambiguo then 'Ritardo · accessori da attribuire'
        when t.sanzione_versata+t.interessi_separati+coalesce(t.interessi_versati,0)=0
          then 'Ritardo · ravvedimento non riscontrato'
        when c.sanzione is null or c.interessi is null or t.interessi_versati is null
          then 'Ravvedimento rilevato · importo da verificare'
        when t.debito<t.capitale then 'Versamento parziale · da verificare'
        when t.sanzione_versata<c.sanzione or t.interessi_versati<c.interessi
          then 'Ravvedimento · differenza a debito'
        when t.sanzione_versata>c.sanzione or t.interessi_versati>c.interessi
          then 'Ravvedimento · differenza in eccesso'
        else 'Ravvedimento · importi corrispondenti' end esito
    from termini t
    left join lateral public.f24_ravvedimento_verifica(t.capitale,t.scadenza,t.data_versamento,t.data_versamento,t.termine,t.successivo) c
      on t.categoria is not null and t.componente is null and t.debito>0 and not t.sanzione_unica
  ), calcoli_di_gruppo as (
    select b.id,b.accessorio,max(b.codice) codice,max(b.debito) versato,
      sum(e.sanzione_attesa) atteso,
      bool_and(e.interessi_versati is not null and e.interessi_versati=e.interessi_attesi) interessi_verificati
    from abbinamenti b
    join esiti e on e.id=b.capitale_id and e.riga=b.capitale
    where b.alternative>1 and b.componente='sanzione'
      and not exists (
        select from abbinamenti doppio where doppio.capitale_id=b.capitale_id and doppio.capitale=b.capitale
          and doppio.componente='sanzione' and (doppio.id,doppio.accessorio)<>(b.id,b.accessorio)
      )
    group by b.id,b.accessorio
    having count(*)=max(b.alternative) and count(distinct e.codice)=count(*)
      and bool_and(e.categoria='ritenute' and e.capitale<=e.debito and e.sanzione_attesa is not null
        and e.prova='Quietanza Agenzia delle Entrate' and not e.sanzione_unica)
  ), esiti_di_gruppo as (
    select b.capitale_id,b.capitale,g.codice,g.versato,g.atteso,g.interessi_verificati
    from calcoli_di_gruppo g join abbinamenti b on b.id=g.id and b.accessorio=g.accessorio
  )
  select e.id,e.protocollo,e.documento_id,e.riga,e.sezione,e.ente,e.codice,e.anno,e.mese,e.riferimento,e.data_versamento,
    e.debito,e.credito,e.prova,coalesce(e.componente,e.categoria,'altra voce'),
    case when g.codice is not null and g.versato<g.atteso then 'Ravvedimento di gruppo · sanzione carente'
      when g.codice is not null and g.versato>g.atteso then 'Ravvedimento di gruppo · sanzione in eccesso'
      when g.codice is not null and g.interessi_verificati then 'Ravvedimento di gruppo · importi corrispondenti'
      when g.codice is not null then 'Ravvedimento di gruppo · interessi da verificare'
      when g0.codice is not null then 'Accessorio associato al gruppo'
      else e.esito end,
    case when g.codice is not null or g0.codice is not null then
      format('Sanzione comune %s: versati %s EUR, attesi %s EUR per i tributi collegati. Il totale riguarda il gruppo.',
        coalesce(g.codice,g0.codice),coalesce(g.versato,g0.versato),coalesce(g.atteso,g0.atteso))
      when e.sanzione_unica or e.codice='8966' then 'Sanzione unica per più ritenute: verifica del prospetto di calcolo.'
      when e.ambiguo then 'Un accessorio è compatibile con più tributi della delega.'
      when e.componente is not null and e.esito='Accessorio da associare' then 'Capitale assente o associazione ambigua nelle deleghe del protocollo.'
      when e.codice='1040' and e.anno>=2024 and e.scadenza is null and e.debito<=100
        then 'Verificare l’eventuale cumulo delle ritenute fino a 100 euro.'
      when e.esito like 'Ravvedimento · differenza%' or e.esito like 'Ritardo · ravvedimento%'
        then 'Confronto sulla singola quietanza. Verificare integrazioni su altre deleghe o atti intervenuti.'
      when e.esito like 'Ravvedimento rilevato%' then 'Controllare la base imponibile, il termine dichiarativo e gli eventuali tassi mancanti.'
    end,
    e.scadenza,e.fonte_scadenza,e.data_versamento-e.scadenza,e.dichiarazione,e.termine,
    e.fascia,e.percentuale,e.capitale,e.sanzione_versata,e.interessi_versati,e.sanzione_attesa,e.interessi_attesi,
    case when e.esito='Ravvedimento · differenza a debito'
      then greatest(e.sanzione_attesa-e.sanzione_versata,0)+greatest(e.interessi_attesi-e.interessi_versati,0) end,
    e.accessori
  from esiti e
  left join esiti_di_gruppo g on g.capitale_id=e.id and g.capitale=e.riga
  left join calcoli_di_gruppo g0 on g0.id=e.id and g0.accessorio=e.riga
  where p_f24 is null or e.id=p_f24
  order by e.data_versamento desc,e.id,e.riga
$$;

grant execute on function public.f24_controllo_versamenti(integer,uuid) to authenticated;
