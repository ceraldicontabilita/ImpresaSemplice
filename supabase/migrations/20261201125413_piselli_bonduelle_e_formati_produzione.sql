-- F.lli Fiorentino 039P: la fattura conta i singoli vasi, non il cartone da 12.
-- La ricetta usa il peso dei piselli sgocciolati, 375 g per vaso.
update public.articoli_fornitore a
set massa_per_unita_g=375,
    unita_conversione='PZ',
    stato_conversione='documentata',
    fonte_conversione='F.lli Fiorentino, XML 1/13894 del 24/11/2026, codice 039P, unità PZ. Bonduelle Extra Fini GR.580: 530 g netti, 375 g sgocciolati per vaso. https://www.spesasicura.com/product/details/53875 e https://cibosanoitalia.it/wp-content/uploads/2025/11/catalogo-prodotti.pdf#page=94'
from public.soggetti s, public.nomi_nostri n
where s.id=a.soggetto_id and n.id=a.nome_nostro_id
  and s.paese='IT' and regexp_replace(s.partita_iva,'^IT','','i')='01637290634'
  and a.chiave=public.lotti_chiave('PISELLI BONDUELLE GR.580X12')
  and a.stato='associato' and n.nome='Piselli'
  and a.unita_misura='PZ' and a.stato_conversione='da_verificare'
  and exists (
    select 1 from public.fatture f
    join public.fatture_righe r on r.fattura_id=f.id
    where f.soggetto_id=a.soggetto_id and f.numero='1/13894' and f.data=date '2026-11-24'
      and r.unita_misura='PZ' and public.lotti_chiave(r.descrizione)=a.chiave
      and r.codici_articolo @> '[{"valore":"039P"}]'::jsonb
  );

-- Nell'anteprima identifica le giacenze che hanno un formato di acquisto ancora da convertire.
CREATE OR REPLACE FUNCTION public.produzione_piano(p_ricetta uuid, p_quantita numeric, p_unita text, p_modalita text, p_data date, p_dosi_misurate numeric, p_scelte jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare r public.ricette%rowtype; dosi numeric; pezzi numeric; f numeric; apparecchio text; ing record; l record; sc jsonb;
  righe jsonb:='[]'; opzioni jsonb; prelievi jsonb; formati_da_verificare jsonb; prenotati jsonb:='{}'; q numeric; disp numeric; resto numeric;
  dal date; lotti_precedenti boolean; tolleranza numeric; cap numeric; prendi numeric; pref bigint; esito text; candidato boolean; base numeric; chiave text; piano jsonb; oggi date:=(now() at time zone 'Europe/Rome')::date;
begin
  if not public.ammesso() then raise exception 'Accesso non consentito'; end if;
  if p_quantita is null or p_quantita<=0 or p_quantita<>round(p_quantita,3) or p_unita is null or p_unita not in ('kg','pz','l')
      or p_unita='pz' and p_quantita<>trunc(p_quantita) then raise exception 'Controlla quantità e unità della produzione'; end if;
  if p_modalita is null or p_modalita not in ('frigo','congelatore','abbattitore','ambiente') or p_data is null then raise exception 'Indica conservazione e data'; end if;
  if jsonb_typeof(p_scelte) is distinct from 'object' then raise exception 'Scelte ingredienti non valide'; end if;
  apparecchio:=p_scelte->>'__conservazione';
  if p_scelte ? '__conservazione' and (p_modalita not in ('frigo','congelatore') or coalesce(apparecchio,'') !~ '^(10|[1-9])$') then
    raise exception 'Scegli un frigo o un congelatore da 1 a 10';
  end if;
  select * into strict r from public.ricette where id=p_ricetta and not nascosta and coalesce(web_dati #>> '{ricettario_unico,consultazione}','false') <> 'true';
  if p_unita='l' and p_dosi_misurate is null then raise exception 'Indica la resa misurata in litri di una dose'; end if;
  if p_dosi_misurate is not null then
    if p_dosi_misurate<=0 or p_dosi_misurate>100000 then raise exception 'Indica le dosi effettivamente lavorate'; end if;
    dosi:=p_dosi_misurate/coalesce(nullif(r.dosi_base,0),1);
  else
    dosi:=public.produzione_dosi(p_ricetta,p_quantita,p_unita);
  end if;
  pezzi:=case when p_unita='pz' then p_quantita when p_unita='kg' and r.peso_pezzo_g>0 then p_quantita*1000/r.peso_pezzo_g else dosi*r.dosi_base*r.porzioni end;
  for ing in
    with v as (select x,public.unita_famiglia(x->>'unita') fam,public.unita_fattore(x->>'unita') fat
      from lotti_interno.distinta(r.id,dosi,pezzi) x),
    z as (select *,case when x->>'anomalia' is not null then x->>'anomalia'
      when (x->>'illimitato')::boolean or (x->>'nome_id' is null and x->>'testo' ~* '^\s*(acqua(\s+(tiepida|fredda|calda|bollente|fresca|del rubinetto|di rubinetto|q\.?b\.?))*|ghiaccio)\s*$') then 'saltato'
      when (x->>'q')::numeric is null or (x->>'q')::numeric<=0 then 'senza_quantita'
      when nullif(trim(x->>'unita'),'') is null then 'nessuna_unita'
      when fam is null or fat is null then 'non_convertibile'
      when x->>'nome_id' is null then 'senza_nome' else 'scaricato' end stato from v)
    select coalesce(x->>'nome_id',x->>'id',x->>'testo') identita,(x->>'nome_id')::uuid nome_id,
      max(x->>'nome') nome,string_agg(distinct x->>'testo',' + ' order by x->>'testo') testo,fam,stato,
      round(sum((x->>'q')::numeric*fat),3) richiesto,min((x->>'id')::bigint) primo
      from z group by 1,2,fam,stato order by primo nulls last,identita,fam,stato
  loop
    chiave:=ing.identita||'/'||coalesce(ing.fam,'-')||'/'||ing.stato;
    sc:=p_scelte->chiave; esito:=ing.stato; pref:=(sc->>'lotto')::bigint;
    q:=coalesce((sc->>'quantita')::numeric,ing.richiesto); disp:=0; prelievi:='[]'; opzioni:='[]'; candidato:=false;
    if sc is not null and (esito<>'scaricato' or q is null or q<=0 or q<>round(q,3)) then raise exception 'Quantità effettiva non valida per %',ing.testo; end if;
    dal:=null; lotti_precedenti:=false; formati_da_verificare:='[]';
    if esito='scaricato' then
      dal:=(oggi-case when ing.nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then interval '1 month' else interval '3 months' end)::date;
      resto:=q; tolleranza:=0.0005;
      for l in select m.*,coalesce(public.lotto_base_documentata(m.descrizione,m.unita,ing.fam,m.conversione_documentata),
          lotti_interno.fattore_lotto(m.descrizione,m.unita,ing.fam,m.nome_nostro_id)) conv from public.magazzino_lotti m
        where m.nome_nostro_id=ing.nome_id and m.giacenza>0
        and m.data_fattura between dal and least(oggi,p_data)
        order by (m.riga_id=pref) desc nulls last,m.data_fattura,m.riga_id loop
        cap:=trunc(l.giacenza-coalesce((prenotati->>l.riga_id::text)::numeric,0),3);
        if cap<=0 then continue; end if;
        f:=(l.conv->>'base')::numeric;
        if l.conv->>'famiglia' is distinct from ing.fam or coalesce(f,0)<=0 then
          if jsonb_array_length(formati_da_verificare)<3 then
            formati_da_verificare:=formati_da_verificare||jsonb_build_object(
              'descrizione',l.descrizione,'unita',l.unita,'fornitore',l.fornitore,'fattura',l.numero,'data',l.data_fattura);
          end if;
          continue;
        end if;
        opzioni:=opzioni||jsonb_build_object('riga',l.riga_id,'fattura',l.numero,'data',l.data_fattura,
          'fornitore',l.fornitore,'descrizione',l.descrizione,'lotto',l.lotto_fornitore,'disponibile',cap*f);
        disp:=disp+cap*f;
        if pref=l.riga_id then candidato:=true; end if;
        if resto<=tolleranza then continue; end if;
        prendi:=least(cap,round(resto/f,3));
        if prendi<=0 then continue; end if;
        -- La quantità di fattura nei movimenti ha tre decimali. Per un peso
        -- documentato si accetta solo l'approssimazione della singola scrittura.
        tolleranza:=case when ing.fam in ('massa','volume') and l.conversione_documentata ? ing.fam
                              and prendi=round(resto/f,3)
                         then greatest(0.0005,least(0.5,f/2000)) else 0.0005 end;
        base:=prendi*f;
        prelievi:=prelievi||jsonb_build_object('riga',l.riga_id,'quantita',prendi,'unita',l.unita,'base',base);
        resto:=resto-base;
      end loop;
      if pref is not null and not candidato then raise exception 'Il lotto scelto per % non è più disponibile. Ricalcola.',ing.testo; end if;
      if disp<q then
        esito:='insufficiente';
        select exists(select 1 from public.magazzino_lotti m where m.nome_nostro_id=ing.nome_id and m.giacenza>0 and m.data_fattura<dal) into lotti_precedenti;
      elsif abs(resto)>tolleranza or jsonb_array_length(prelievi)=0 then esito:='non_convertibile'; end if;
      if esito='scaricato' then
        for l in select x from jsonb_array_elements(prelievi) x loop
          prenotati:=jsonb_set(prenotati,array[l.x->>'riga'],to_jsonb(coalesce((prenotati->>(l.x->>'riga'))::numeric,0)+(l.x->>'quantita')::numeric));
        end loop;
      else prelievi:='[]'; end if;
    end if;
    righe:=righe||jsonb_build_object('chiave',chiave,'testo',ing.testo,'nome_nostro_id',ing.nome_id,'nome_nostro',ing.nome,
      'previsto_base',ing.richiesto,'richiesto_base',q,'famiglia',ing.fam,'disponibile_base',disp,'esito',esito,'modificabile',ing.stato='scaricato',
      'giorni',(select giorni from public.conservazione_durate where nome_nostro_id=ing.nome_id and modalita=p_modalita),
      'lotti',opzioni,'prelievi',prelievi,'dal',dal,'lotti_precedenti',lotti_precedenti)
      ||case when esito='insufficiente' and jsonb_array_length(formati_da_verificare)>0
        then jsonb_build_object('formati_da_verificare',formati_da_verificare) else '{}'::jsonb end;
  end loop;
  if jsonb_array_length(righe)=0 then raise exception 'La ricetta non contiene ingredienti'; end if;
  if exists(select 1 from jsonb_object_keys(p_scelte - '__conservazione') k where not exists(select 1 from jsonb_array_elements(righe) x where x->>'chiave'=k)) then raise exception 'La ricetta è cambiata. Riapri l’anteprima'; end if;
  piano:=jsonb_build_object('dosi',dosi,'ingredienti',righe,'scadenza',public.produzione_scadenza(righe,p_data));
  if apparecchio is not null then piano:=piano||jsonb_build_object('apparecchio',apparecchio::integer); end if;
  return piano||jsonb_build_object('impronta',md5(piano::text));
end $function$;
