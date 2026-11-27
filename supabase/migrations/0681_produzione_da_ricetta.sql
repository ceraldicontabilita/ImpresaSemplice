-- Le RPC pubbliche leggono con i permessi della sessione. Solo la conferma scrive.
create schema if not exists lotti_interno;
grant usage on schema lotti_interno to authenticated;

-- Il fattore moltiplica le quantità scritte nella scheda. I pezzi servono per gli extra per pezzo.
create or replace function lotti_interno.distinta(ric uuid, fattore numeric, pezzi numeric, percorso uuid[] default '{}')
returns setof jsonb language plpgsql stable security invoker set search_path='' as $$
declare r public.ricette%rowtype; b record; scala numeric; g_pezzo numeric; n_pezzi numeric;
begin
  if ric=any(percorso) or cardinality(percorso)>=12 then raise exception 'Collegamento circolare o troppo profondo tra le ricette'; end if;
  select * into strict r from public.ricette where id=ric;
  if r.base_id is not null then
    select * into strict b from public.ricette where id=r.base_id;
    -- La variante è una dose della base anche quando produce pezzi più piccoli.
    scala:=fattore*coalesce(nullif(r.dosi_base,0),1)/coalesce(nullif(b.dosi_base,0),1);
    return query select * from lotti_interno.distinta(b.id,scala,pezzi,percorso||ric);
  elsif r.nome ilike '%(variante di:%' then
    return next jsonb_build_object('testo','Base della variante da collegare','anomalia','senza_nome');
  end if;
  for b in select i.*,nn.nome,nn.illimitato from public.ricette_ingredienti i
      left join public.nomi_nostri nn on nn.id=i.nome_nostro_id where i.ricetta_id=ric order by i.ordine,i.id loop
    scala:=case when r.base_id is not null and r.extra_per='pezzo' then pezzi else fattore end;
    return next jsonb_build_object('id',b.id,'testo',b.testo,'nome_id',b.nome_nostro_id,'nome',b.nome,
      'unita',b.unita,'q',b.quantita*scala,'illimitato',b.illimitato);
  end loop;
  for b in select l.quantita,l.unita,s.* from public.ricette_basi l join public.ricette s on s.id=l.base_id
      where l.ricetta_id=ric order by s.id loop
    if b.unita='dose' then
      scala:=fattore*b.quantita/coalesce(nullif(b.dosi_base,0),1);
      n_pezzi:=scala*b.dosi_base*b.porzioni;
    elsif b.unita in ('g/pezzo','g','kg') and b.peso_pezzo_g>0 and b.porzioni>0 then
      g_pezzo:=case b.unita when 'g/pezzo' then pezzi when 'kg' then fattore*1000 else fattore end*b.quantita;
      n_pezzi:=g_pezzo/b.peso_pezzo_g;
      scala:=n_pezzi/b.porzioni/coalesce(nullif(b.dosi_base,0),1);
    else
      return next jsonb_build_object('testo',b.nome||' · resa della preparazione da completare','anomalia','non_convertibile',
        'q',case when b.unita='g/pezzo' then b.quantita*pezzi end,'unita',case when b.unita='g/pezzo' then 'g' end);
      continue;
    end if;
    return query select * from lotti_interno.distinta(b.id,scala,n_pezzi,percorso||ric);
  end loop;
end $$;

create or replace function public.produzione_piano(p_ricetta uuid,p_quantita numeric,p_unita text,p_modalita text,p_data date,
    p_dosi_misurate numeric,p_scelte jsonb) returns jsonb
language plpgsql stable security invoker set search_path='' as $$
declare r public.ricette%rowtype; dosi numeric; pezzi numeric; f numeric; ing record; l record; sc jsonb;
  righe jsonb:='[]'; opzioni jsonb; prelievi jsonb; prenotati jsonb:='{}'; q numeric; disp numeric; resto numeric;
  cap numeric; prendi numeric; pref bigint; esito text; candidato boolean; base numeric; chiave text; piano jsonb; oggi date:=(now() at time zone 'Europe/Rome')::date;
begin
  if not public.ammesso() then raise exception 'Accesso non consentito'; end if;
  if p_quantita is null or p_quantita<=0 or p_quantita<>round(p_quantita,3) or p_unita is null or p_unita not in ('kg','pz')
      or p_unita='pz' and p_quantita<>trunc(p_quantita) then raise exception 'Controlla quantità e unità della produzione'; end if;
  if p_modalita is null or p_modalita not in ('frigo','congelatore','abbattitore','ambiente') or p_data is null then raise exception 'Indica conservazione e data'; end if;
  if jsonb_typeof(p_scelte) is distinct from 'object' then raise exception 'Scelte ingredienti non valide'; end if;
  select * into strict r from public.ricette where id=p_ricetta and not nascosta;
  if p_dosi_misurate is not null then
    if p_dosi_misurate<=0 or p_dosi_misurate>100000 then raise exception 'Indica le dosi effettivamente lavorate'; end if;
    dosi:=p_dosi_misurate/coalesce(nullif(r.dosi_base,0),1);
  else
    dosi:=public.produzione_dosi(p_ricetta,p_quantita,p_unita);
  end if;
  pezzi:=case when p_unita='pz' then p_quantita when r.peso_pezzo_g>0 then p_quantita*1000/r.peso_pezzo_g else dosi*r.dosi_base*r.porzioni end;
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
      for l in select m.*,public.lotto_base(m.descrizione,m.unita,ing.fam) conv from public.magazzino_lotti m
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
  if exists(select 1 from jsonb_object_keys(p_scelte) k where not exists(select 1 from jsonb_array_elements(righe) x where x->>'chiave'=k)) then raise exception 'La ricetta è cambiata. Riapri l’anteprima'; end if;
  piano:=jsonb_build_object('dosi',dosi,'ingredienti',righe,'scadenza',public.produzione_scadenza(righe,p_data));
  return piano||jsonb_build_object('impronta',md5(piano::text));
end $$;

create or replace function lotti_interno.conferma(p_request uuid,p_ricetta uuid,p_quantita numeric,p_unita text,p_destinazione text,
    p_modalita text,p_data date,p_dosi_misurate numeric,p_scelte jsonb,p_impronta text)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare piano jsonb; fatto public.produzioni%rowtype; id_nuovo bigint; codice text; seq integer; x jsonb; m jsonb; chiave uuid;
begin
  if not public.ammesso() then raise exception 'Accesso non consentito'; end if;
  if p_request is null or p_destinazione is null or p_destinazione not in ('banco','riserve','standard') then raise exception 'Indica la destinazione e riprova'; end if;
  perform pg_advisory_xact_lock(hashtext(p_request::text));
  select * into fatto from public.produzioni where request_id=p_request;
  if found then
    if (fatto.ricetta_id,fatto.quantita,fatto.unita,fatto.destinazione,fatto.modalita,fatto.data_produzione) is distinct from
      (p_ricetta,p_quantita,p_unita,p_destinazione,p_modalita,p_data) then raise exception 'Il comando appartiene a una produzione diversa'; end if;
    return jsonb_build_object('esito','gia_registrata','lotto',fatto.lotto_codice,'id',fatto.id);
  end if;
  perform pg_advisory_xact_lock(hashtext('produzione_'||p_data::text));
  -- Anche i prelievi manuali, gli storni e i client precedenti scrivono su questa tabella.
  lock table public.magazzino_movimenti in share row exclusive mode;
  piano:=public.produzione_piano(p_ricetta,p_quantita,p_unita,p_modalita,p_data,p_dosi_misurate,p_scelte);
  if p_impronta is not null and p_impronta is distinct from piano->>'impronta' then raise exception 'Giacenze, ingredienti o lotti cambiati. Ricalcola e verifica la nuova anteprima'; end if;
  select coalesce(max(substring(lotto_codice from '-([0-9]+)$')::integer),0)+1 into seq from public.produzioni where data_produzione=p_data;
  codice:='P'||to_char(p_data,'YYMMDD')||'-'||lpad(seq::text,greatest(length(seq::text),3),'0');
  insert into public.produzioni(request_id,ricetta_id,quantita,unita,dosi,destinazione,modalita,data_produzione,scadenza,scadenza_stato,lotto_codice,operatore)
  values(p_request,p_ricetta,p_quantita,p_unita,(piano->>'dosi')::numeric,p_destinazione,p_modalita,p_data,(piano#>>'{scadenza,scadenza}')::date,
    piano#>>'{scadenza,stato}',codice,coalesce(auth.jwt()->>'email','sistema')) returning id into id_nuovo;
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
end $$;

create or replace function public.produzione_conferma_piano(p_request uuid,p_ricetta uuid,p_quantita numeric,p_unita text,p_destinazione text,
    p_modalita text,p_data date,p_dosi_misurate numeric,p_scelte jsonb,p_impronta text)
returns jsonb language plpgsql security invoker set search_path='' as $$
begin
  if nullif(p_impronta,'') is null then raise exception 'Calcola prima l’anteprima'; end if;
  return lotti_interno.conferma(p_request,p_ricetta,p_quantita,p_unita,p_destinazione,p_modalita,p_data,p_dosi_misurate,p_scelte,p_impronta);
end $$;
-- I vecchi client continuano a usare la stessa firma e lo stesso motore.
create or replace function public.produzione_anteprima(p_ricetta uuid,p_quantita numeric,p_unita text,p_modalita text,p_data date default null)
returns jsonb language sql stable security invoker set search_path='' as $$
  select public.produzione_piano(p_ricetta,p_quantita,p_unita,p_modalita,coalesce(p_data,(now() at time zone 'Europe/Rome')::date),null,'{}')
$$;
create or replace function public.produzione_registra(p_request uuid,p_ricetta uuid,p_quantita numeric,p_unita text,p_destinazione text,p_modalita text,p_data date default null)
returns jsonb language sql security invoker set search_path='' as $$
  select lotti_interno.conferma(p_request,p_ricetta,p_quantita,p_unita,p_destinazione,p_modalita,coalesce(p_data,(now() at time zone 'Europe/Rome')::date),null,'{}',null)
$$;
