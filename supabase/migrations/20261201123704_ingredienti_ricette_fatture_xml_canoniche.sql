create or replace view public.ricette_elenco
with (security_invoker = true) as
SELECT r.id,
    r.nome,
    r.base_id,
    r.dosi_base,
    r.porzioni,
    r.peso_pezzo_g,
    r.bagna_pezzo_g,
    r.extra_per,
    r.semilavorato,
    r.nascosta,
    r.fonte,
    r.aggiornata_il,
    b.nome AS base_nome,
    ( SELECT count(*) AS count
           FROM ricette_ingredienti i
          WHERE i.ricetta_id = r.id) AS ingredienti,
    ( SELECT jsonb_agg(jsonb_build_object('testo', i.testo, 'nome', n.nome, 'nome_nostro_id', i.nome_nostro_id, 'q', i.quantita, 'u', i.unita) ORDER BY i.ordine) AS jsonb_agg
           FROM ricette_ingredienti i
             LEFT JOIN nomi_nostri n ON n.id = i.nome_nostro_id
          WHERE i.ricetta_id = r.id) AS righe,
    p.id AS prodotto_id,
    p.codice AS prodotto_codice,
    r.foto_url,
    p.prezzo_banco,
    p.prezzo_tavolo,
    p.visibilita AS menu_visibilita,
    r.web_dati -> 'ricettario_unico'::text AS catalogo
   FROM ricette r
     LEFT JOIN ricette b ON b.id = r.base_id
     LEFT JOIN prodotti p ON p.ricetta_id = r.id;

-- Recupera le righe XML associate al canonico, anche prima dell'apertura di magazzino.
create or replace function public.ricetta_fatture_ingrediente(p_nome uuid)
returns table (riga_id bigint, fattura_id uuid, numero text, data_fattura date,
  fornitore text, descrizione text, quantita numeric, unita_misura text)
language sql stable set search_path to ''
as $funzione$
  select fr.id, f.id, f.numero, f.data,
         coalesce(nullif(btrim(f.denominazione_fornitore_xml),''),s.denominazione),
         fr.descrizione, fr.quantita, fr.unita_misura
  from public.articoli_fornitore a
  join public.fatture f on f.soggetto_id=a.soggetto_id
  join public.fatture_righe fr on fr.fattura_id=f.id and public.lotti_chiave(fr.descrizione)=a.chiave
  join public.soggetti s on s.id=a.soggetto_id
  where public.ammesso() and a.stato='associato' and a.nome_nostro_id=p_nome
    and f.verso='ricevuta' and f.data>=date '2026-01-01'
    and not coalesce(f.nota_credito,false)
    and coalesce(fr.prezzo_totale,0)>0 and coalesce(fr.quantita,0)>0
  order by f.data desc, f.id desc, fr.id desc
  limit 16
$funzione$;

-- Sinonimi verificati nell'elenco del titolare e nelle descrizioni delle ricette.
lock table public.ricette, public.ricette_ingredienti in share row exclusive mode;
with input(vecchio, canonico, descrizione) as (values
  ('Sale fino','sale','^(sale( fino)?|pasta frolla sale|sale fino italkali da kg 1x12)$'),
  ('Zucchero semolato','Zucchero','^(zucchero( semolato| per crema)?|pasta frolla zucchero)$'),
  ('Latte intero','Latte','^latte( intero)?$'),
  ('Grana padano','formaggio grana padano','^1 8 grana padano dop mc$'),
  ('Lievito','Lievito di birra','^lievito di birra( fresco)?$'),
  ('Lievito','Lievito chimico','^(baking|lievito per dolci|lievito chimico|lievito in polvere per dolci)$'),
  (null,'Pangrattato integrale','^dc pangrattato integrale g 400$')
), corrispondenze as (
  select i.id, i.ricetta_id, nuovo.id canonico_id, nuovo.nome, vecchio.nome precedente
  from public.ricette_ingredienti i
  join public.ricette r on r.id=i.ricetta_id
  left join public.nomi_nostri vecchio on vecchio.id=i.nome_nostro_id
  join input x on x.vecchio is not distinct from vecchio.nome and public.chiave_nome(i.testo) ~ x.descrizione
  join public.nomi_nostri nuovo on nuovo.nome=x.canonico
  where not r.nascosta and coalesce(r.web_dati#>>'{ricettario_unico,consultazione}','false') <> 'true'
), schede as (
  select distinct ricetta_id from corrispondenze
), backup as (
  insert into public.ricettario_backup (ricetta_id,motivo,dati)
  select r.id,'Collegamento ingredienti all’elenco XML del 01/12/2026',
    jsonb_build_object('ricetta',to_jsonb(r),
      'ingredienti',coalesce((select jsonb_agg(to_jsonb(i) order by i.ordine,i.id)
                             from public.ricette_ingredienti i where i.ricetta_id=r.id),'[]'::jsonb),
      'basi',coalesce((select jsonb_agg(to_jsonb(b)) from public.ricette_basi b
                       where b.ricetta_id=r.id),'[]'::jsonb))
  from schede s join public.ricette r on r.id=s.ricetta_id
), ingredienti as (
  update public.ricette_ingredienti i
  set nome_nostro_id=c.canonico_id, nome_proposto=c.nome
  from corrispondenze c where i.id=c.id
  returning i.ricetta_id
)
update public.ricette r set aggiornata_il=now()
where r.id in (select ricetta_id from ingredienti);

-- Il riferimento in fattura individua un articolo di pepe nero già presente, ancora da decidere.
with merce as (
  select a.id,a.soggetto_id,a.chiave,n.id canonico_id
  from public.articoli_fornitore a
  join public.soggetti s on s.id=a.soggetto_id
  join public.lotti_fornitori f on f.soggetto_id=s.id and f.stato='merce'
  join public.nomi_nostri n on n.nome='Pepe'
  where s.paese='IT' and regexp_replace(s.partita_iva,'^IT','','i')='06356400637'
    and a.chiave=public.lotti_chiave('PEZZELLA KG.1 PEPE NERO MACINATO')
    and a.ultima_data>=date '2026-01-01' and a.stato='da_associare'
), decisione as (
  insert into public.lotti_decisioni_import
    (soggetto_id,chiave,descrizione_xml,nome_nostro_id,fonte,attiva)
  select soggetto_id,chiave,'PEZZELLA KG.1 PEPE NERO MACINATO',canonico_id,'XML V1079624 del 18/11/2026',true from merce
  on conflict (soggetto_id,chiave) do nothing
  returning soggetto_id,chiave,nome_nostro_id
)
update public.articoli_fornitore a
set nome_nostro_id=d.nome_nostro_id,stato='associato',deciso_da='XML V1079624 del 18/11/2026',deciso_il=now()
from decisione d where a.soggetto_id=d.soggetto_id and a.chiave=d.chiave and a.stato='da_associare';

-- Il peso unitario si ricava dalla descrizione della specifica riga XML e si applica alla sua unità.
with fonti(piva, descrizione, unita, massa, fattura, giorno) as (values
  ('06356400637','PEZZELLA KG.1 PEPE NERO MACINATO','BS',1000,'V1079624',date '2026-11-18'),
  ('07489941216','SLX GRANA PAD.CUBETTI GR.150','PZ',150,'26566525100020@13398',date '2026-11-03')
)
update public.articoli_fornitore a
set massa_per_unita_g=x.massa, unita_conversione=x.unita, stato_conversione='documentata',
    fonte_conversione='Descrizione della riga XML, fattura '||x.fattura||' del '||to_char(x.giorno,'DD/MM/YYYY')
from fonti x join public.soggetti s on s.paese='IT' and regexp_replace(s.partita_iva,'^IT','','i')=x.piva
where a.soggetto_id=s.id and a.chiave=public.lotti_chiave(x.descrizione)
  and a.stato='associato' and a.stato_conversione='da_verificare'
  and a.unita_misura=x.unita and a.massa_per_unita_g is null
  and exists (select 1 from public.fatture f join public.fatture_righe fr on fr.fattura_id=f.id
    where f.soggetto_id=s.id and f.numero=x.fattura and f.data=x.giorno and f.verso='ricevuta'
      and fr.unita_misura=x.unita and public.lotti_chiave(fr.descrizione)=a.chiave);

CREATE OR REPLACE FUNCTION public.produzione_piano(p_ricetta uuid, p_quantita numeric, p_unita text, p_modalita text, p_data date, p_dosi_misurate numeric, p_scelte jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare r public.ricette%rowtype; dosi numeric; pezzi numeric; f numeric; apparecchio text; ing record; l record; sc jsonb;
  righe jsonb:='[]'; opzioni jsonb; prelievi jsonb; prenotati jsonb:='{}'; q numeric; disp numeric; resto numeric;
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
    dal:=null; lotti_precedenti:=false;
    if esito='scaricato' then
      dal:=(oggi-case when ing.nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then interval '1 month' else interval '3 months' end)::date;
      resto:=q; tolleranza:=0.0005;
      for l in select m.*,coalesce(public.lotto_base_documentata(m.descrizione,m.unita,ing.fam,m.conversione_documentata),
          lotti_interno.fattore_lotto(m.descrizione,m.unita,ing.fam,m.nome_nostro_id)) conv from public.magazzino_lotti m
        where m.nome_nostro_id=ing.nome_id and m.giacenza>0
        and m.data_fattura between dal and least(oggi,p_data)
        order by (m.riga_id=pref) desc nulls last,m.data_fattura,m.riga_id loop
        f:=(l.conv->>'base')::numeric;
        if l.conv->>'famiglia' is distinct from ing.fam or coalesce(f,0)<=0 then continue; end if;
        cap:=trunc(l.giacenza-coalesce((prenotati->>l.riga_id::text)::numeric,0),3);
        if cap<=0 then continue; end if;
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
      'lotti',opzioni,'prelievi',prelievi,'dal',dal,'lotti_precedenti',lotti_precedenti);
  end loop;
  if jsonb_array_length(righe)=0 then raise exception 'La ricetta non contiene ingredienti'; end if;
  if exists(select 1 from jsonb_object_keys(p_scelte - '__conservazione') k where not exists(select 1 from jsonb_array_elements(righe) x where x->>'chiave'=k)) then raise exception 'La ricetta è cambiata. Riapri l’anteprima'; end if;
  piano:=jsonb_build_object('dosi',dosi,'ingredienti',righe,'scadenza',public.produzione_scadenza(righe,p_data));
  if apparecchio is not null then piano:=piano||jsonb_build_object('apparecchio',apparecchio::integer); end if;
  return piano||jsonb_build_object('impronta',md5(piano::text));
end $function$;

CREATE OR REPLACE FUNCTION lotti_interno.conferma(p_request uuid, p_ricetta uuid, p_quantita numeric, p_unita text, p_destinazione text, p_modalita text, p_data date, p_dosi_misurate numeric, p_scelte jsonb, p_impronta text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare piano jsonb; fatto public.produzioni%rowtype; id_nuovo bigint; codice text; seq integer; x jsonb; m jsonb; chiave uuid; nome_ricetta text;
begin
  if not public.ammesso() then raise exception 'Accesso non consentito'; end if;
  if p_request is null or p_destinazione is null or p_destinazione not in ('banco','riserve','standard') then raise exception 'Indica la destinazione e riprova'; end if;
  perform pg_advisory_xact_lock(hashtext(p_request::text));
  select * into fatto from public.produzioni where request_id=p_request;
  if found then
    if (fatto.ricetta_id,fatto.quantita,fatto.unita,fatto.destinazione,fatto.modalita,fatto.data_produzione) is distinct from
      (p_ricetta,p_quantita,p_unita,p_destinazione,p_modalita,p_data) or fatto.web_dati->>'storageEquipment' is distinct from p_scelte->>'__conservazione' then raise exception 'Il comando appartiene a una produzione diversa'; end if;
    return jsonb_build_object('esito','gia_registrata','lotto',fatto.lotto_codice,'id',fatto.id);
  end if;
  perform pg_advisory_xact_lock(hashtext('produzione_'||p_data::text));
  -- Anche i prelievi manuali, gli storni e i client precedenti scrivono su questa tabella.
  lock table public.magazzino_movimenti in share row exclusive mode;
  piano:=public.produzione_piano(p_ricetta,p_quantita,p_unita,p_modalita,p_data,p_dosi_misurate,p_scelte);
  if p_impronta is not null and p_impronta is distinct from piano->>'impronta' then raise exception 'Giacenze, ingredienti o lotti cambiati. Ricalcola e verifica la nuova anteprima'; end if;
  select coalesce(max(substring(lotto_codice from '-([0-9]+)$')::integer),0)+1 into seq from public.produzioni where data_produzione=p_data;
  codice:='P'||to_char(p_data,'YYMMDD')||'-'||lpad(seq::text,greatest(length(seq::text),3),'0');
  select coalesce(web_dati #>> '{ricettario_unico,nome}',nome) into strict nome_ricetta from public.ricette where id=p_ricetta;
  insert into public.produzioni(request_id,ricetta_id,quantita,unita,dosi,destinazione,modalita,data_produzione,scadenza,scadenza_stato,lotto_codice,operatore,web_dati)
  values(p_request,p_ricetta,p_quantita,p_unita,(piano->>'dosi')::numeric,p_destinazione,p_modalita,p_data,(piano#>>'{scadenza,scadenza}')::date,
    piano#>>'{scadenza,stato}',codice,coalesce(auth.jwt()->>'email','sistema'),
    jsonb_strip_nulls(jsonb_build_object('product',nome_ricetta,'productionUnit',p_unita,'productionQuantity',p_quantita,'storageEquipment',piano->'apparecchio'))) returning id into id_nuovo;
  for x in select value from jsonb_array_elements(piano->'ingredienti') loop
    chiave:=md5(p_request::text||'/'||(x->>'chiave'))::uuid;
    for m in select value from jsonb_array_elements(x->'prelievi') loop
      insert into public.magazzino_movimenti(riga_id,tipo,quantita,unita,metodo,origine,chiave,operatore,produzione_id)
      values((m->>'riga')::bigint,'scarico',(m->>'quantita')::numeric,m->>'unita',
        case when p_scelte->(x->>'chiave')->>'lotto' is null then 'fifo' else 'manuale' end,
        'Produzione '||codice,chiave,coalesce(auth.jwt()->>'email','sistema'),id_nuovo);
    end loop;
    insert into public.produzioni_ingredienti(produzione_id,testo,nome_nostro_id,richiesto_base,famiglia,esito,scaricato_quantita,scaricato_unita)
    values(id_nuovo,x->>'testo',(x->>'nome_nostro_id')::uuid,(x->>'richiesto_base')::numeric,x->>'famiglia',x->>'esito',
      case when x->>'esito'='scaricato' then
        (select sum((movimento->>'base')::numeric) from jsonb_array_elements(x->'prelievi') movimento)
      end,
      case when x->>'esito'='scaricato' then case x->>'famiglia' when 'massa' then 'g' when 'volume' then 'ml' else 'pz' end end);
  end loop;
  return jsonb_build_object('esito','registrata','id',id_nuovo,'lotto',codice,'scadenza',piano->'scadenza');
end $function$;
