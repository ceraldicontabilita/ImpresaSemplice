-- Estensione del piano condiviso: litri, resa misurata e apparecchio.
CREATE OR REPLACE FUNCTION public.produzione_piano(p_ricetta uuid, p_quantita numeric, p_unita text, p_modalita text, p_data date, p_dosi_misurate numeric, p_scelte jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare r public.ricette%rowtype; dosi numeric; pezzi numeric; f numeric; apparecchio text; ing record; l record; sc jsonb;
  righe jsonb:='[]'; opzioni jsonb; prelievi jsonb; prenotati jsonb:='{}'; q numeric; disp numeric; resto numeric;
  cap numeric; prendi numeric; pref bigint; esito text; candidato boolean; base numeric; chiave text; piano jsonb; oggi date:=(now() at time zone 'Europe/Rome')::date;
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
    if esito='scaricato' then
      resto:=q;
      for l in select m.*,lotti_interno.fattore_lotto(m.descrizione,m.unita,ing.fam,m.nome_nostro_id) conv from public.magazzino_lotti m
        where m.nome_nostro_id=ing.nome_id and m.giacenza>0
        and m.data_fattura between (oggi-case when ing.nome ~* '(uov|latt|ricott|panna|mascarpone|yogurt|burro|formagg)' then interval '1 month' else interval '3 months' end)::date and least(oggi,p_data)
        order by (m.riga_id=pref) desc nulls last,m.data_fattura,m.riga_id loop
        f:=(l.conv->>'base')::numeric;
        if l.conv->>'famiglia' is distinct from ing.fam or coalesce(f,0)<=0 then continue; end if;
        cap:=l.giacenza-coalesce((prenotati->>l.riga_id::text)::numeric,0);
        if cap<=0 then continue; end if;
        opzioni:=opzioni||jsonb_build_object('riga',l.riga_id,'fattura',l.numero,'data',l.data_fattura,
          'fornitore',l.fornitore,'descrizione',l.descrizione,'lotto',l.lotto_fornitore,'disponibile',cap*f);
        disp:=disp+cap*f;
        if pref=l.riga_id then candidato:=true; end if;
        if resto<=0 then continue; end if;
        prendi:=least(cap,round(resto/f,3));
        if prendi<=0 then continue; end if;
        base:=prendi*f;
        prelievi:=prelievi||jsonb_build_object('riga',l.riga_id,'quantita',prendi,'unita',l.unita,'base',base);
        resto:=resto-base;
      end loop;
      if pref is not null and not candidato then raise exception 'Il lotto scelto per % non è più disponibile. Ricalcola.',ing.testo; end if;
      if disp<q then esito:='insufficiente';
      elsif abs(resto)>0.0005 or jsonb_array_length(prelievi)=0 then esito:='non_convertibile'; end if;
      if esito='scaricato' then
        for l in select x from jsonb_array_elements(prelievi) x loop
          prenotati:=jsonb_set(prenotati,array[l.x->>'riga'],to_jsonb(coalesce((prenotati->>(l.x->>'riga'))::numeric,0)+(l.x->>'quantita')::numeric));
        end loop;
      else prelievi:='[]'; end if;
    end if;
    righe:=righe||jsonb_build_object('chiave',chiave,'testo',ing.testo,'nome_nostro_id',ing.nome_id,'nome_nostro',ing.nome,
      'previsto_base',ing.richiesto,'richiesto_base',q,'famiglia',ing.fam,'disponibile_base',disp,'esito',esito,'modificabile',ing.stato='scaricato',
      'giorni',(select giorni from public.conservazione_durate where nome_nostro_id=ing.nome_id and modalita=p_modalita),
      'lotti',opzioni,'prelievi',prelievi);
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
      case when x->>'esito'='scaricato' then (x->>'richiesto_base')::numeric end,
      case when x->>'esito'='scaricato' then case x->>'famiglia' when 'massa' then 'g' when 'volume' then 'ml' else 'pz' end end);
  end loop;
  return jsonb_build_object('esito','registrata','id',id_nuovo,'lotto',codice,'scadenza',piano->'scadenza');
end $function$;
