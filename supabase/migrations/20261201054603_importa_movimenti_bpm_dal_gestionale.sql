-- L'anteprima e la conferma usano lo stesso controllo del conto e del saldo.
-- Il portale passa i dati riletti dal PDF. La funzione resta riservata al server.
create function public.movimenti_bpm_portale(
  p_iban text, p_dal date, p_al date, p_saldo numeric, p_righe jsonb,
  p_sha text, p_nome text, p_dimensione integer, p_attesi integer
) returns jsonb
language plpgsql
security invoker
set search_path = ''
as $funzione$
declare
  conto uuid;
  chiusura date;
  saldo_base numeric;
  ultima_data date;
  totale integer;
  nuovi integer;
  netto numeric;
  estratti_precedenti boolean;
  gia_presenti_non_riletti boolean;
  anteprima jsonb;
  risultato jsonb;
  documento uuid;
  risposta jsonb;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Accesso non consentito';
  end if;
  if p_sha is null or p_sha !~ '^[a-f0-9]{64}$' or p_iban !~ '^IT[0-9]{2}[A-Z]05034[A-Z0-9]{17}$'
     or p_dal is null or p_al is null or p_dal > p_al or p_saldo is null
     or p_dimensione is null or p_dimensione not between 1 and 5000000 or jsonb_typeof(p_righe) is distinct from 'array' then
    return jsonb_build_object('stato','da_verificare','messaggio','Dati del PDF incompleti o conto non Banco BPM.');
  end if;
  totale := jsonb_array_length(p_righe);
  if totale not between 1 and 4000 or exists (
    select 1 from jsonb_to_recordset(p_righe) as r(dc date, dv date, imp numeric, descr text)
    where r.dc is null or r.dc not between p_dal and p_al or r.dv is null or r.imp is null
       or r.imp <> round(r.imp, 2) or abs(r.imp) >= 10000000000 or length(trim(coalesce(r.descr, ''))) not between 1 and 2000
  ) then
    return jsonb_build_object('stato','da_verificare','messaggio','La lista contiene righe incomplete o fuori periodo.');
  end if;
  select c.id into conto from public.conti c where upper(regexp_replace(c.iban,'\s','','g')) = p_iban;
  if conto is null then
    return jsonb_build_object('stato','da_verificare','messaggio','Il conto indicato nel PDF non è censito in ImpresaSemplice.');
  end if;
  perform pg_advisory_xact_lock(hashtext('movimenti_bpm_portale'), hashtext(conto::text));
  if exists (select 1 from public.documenti d where d.sha256=p_sha and d.tipo='estratto_conto') then
    return jsonb_build_object('stato','gia_importato','messaggio', 'PDF già elaborato: ' || totale || ' movimenti letti, nessun duplicato.');
  end if;

  select e.data_fine,e.saldo_finale into chiusura,saldo_base from public.estratti e
  where e.conto_id=conto and not e.provvisorio and e.sostituito_il is null and e.data_fine<=p_al
  order by e.data_fine desc, e.id limit 1;
  if saldo_base is null then
    return jsonb_build_object('stato','da_verificare','messaggio','Manca un saldo precedente da cui iniziare il controllo.');
  end if;
  select greatest(chiusura,max(m.data_contabile)),
         coalesce(sum(m.importo) filter (where m.data_contabile>chiusura and m.data_contabile<=p_al),0)
    into ultima_data, netto from public.movimenti_banca m where m.conto_id=conto;
  saldo_base := saldo_base + netto;

  -- Lo storico può contenere più movimenti con lo stesso importo nello stesso giorno.
  with file as (
    select (x->>'dc')::date dc,(x->>'dv')::date dv,(x->>'imp')::numeric imp,x->>'descr' descr,
           row_number() over (partition by (x->>'dc')::date,(x->>'imp')::numeric order by nr) occorrenza
    from jsonb_array_elements(p_righe) with ordinality as r(x,nr)
  ), esistenti as (
    select m.data_contabile dc,m.importo imp,count(*) n
    from public.movimenti_banca m where m.conto_id=conto and m.data_contabile between p_dal and p_al
    group by m.data_contabile,m.importo
  ), scoperte as (
    select f.dc,f.dv,f.imp,f.descr from file f left join esistenti e using(dc,imp)
    where f.occorrenza > coalesce(e.n,0)
  ), somma as (
    select count(*) n,coalesce(sum(s.imp),0) netto,coalesce(bool_or(s.dc<=chiusura),false) prima_della_chiusura from scoperte s
  )
  select somma.n,somma.netto,somma.prima_della_chiusura,
         (select coalesce(jsonb_agg(to_jsonb(r)), '[]'::jsonb) from (select * from scoperte order by dc desc, dv desc limit 100) r)
         , exists (select 1 from esistenti e where e.n>(select count(*) from file f where f.dc=e.dc and f.imp=e.imp))
    into nuovi,netto,estratti_precedenti,anteprima,gia_presenti_non_riletti from somma;

  if gia_presenti_non_riletti then
    return jsonb_build_object('stato','da_verificare','messaggio','Nel PDF mancano movimenti già presenti per lo stesso periodo. Controlla che il filtro banca sia «Tutti».');
  end if;
  if estratti_precedenti or (nuovi>0 and (p_al<ultima_data or p_dal>ultima_data+1))
     or exists (select 1 from public.estratti e where e.conto_id=conto and not e.provvisorio and e.sostituito_il is null and e.data_fine>p_al) then
    return jsonb_build_object('stato','da_verificare','messaggio',
      'Scarica la lista con «Tutti» a partire dal ' || to_char(ultima_data,'DD/MM/YYYY') || ' e fino all’ultima data disponibile.');
  end if;

  risposta := jsonb_build_object('stato','pronto','conto',right(p_iban,4),'dal',p_dal,'al',p_al,'saldo_pdf',p_saldo,
    'saldo_calcolato',saldo_base+netto,'nuovi',nuovi,'esistenti',totale-nuovi,'netto',netto,'righe',anteprima,'sha',p_sha);
  if saldo_base+netto<>p_saldo then
    return risposta || jsonb_build_object('stato','da_verificare','messaggio','Il saldo calcolato non coincide con il PDF. Scarica una lista completa dal primo giorno ancora da verificare.');
  end if;
  if p_attesi is null then return risposta; end if;
  if p_attesi is distinct from nuovi then
    return risposta || jsonb_build_object('stato','da_verificare','messaggio','Sono arrivati altri movimenti. Leggi nuovamente il PDF.');
  end if;
  if not exists (select 1 from storage.objects o where o.bucket_id='archivio-originali' and o.name='altri/'||p_sha||'.pdf') then
    raise exception 'Originale mancante';
  end if;

  if nuovi>0 then
    risultato := public.movimenti_online_carica(p_nome,p_sha,p_righe,conto,p_saldo);
    if risultato->>'esito' is distinct from 'caricato' or (risultato->>'nuovi')::integer is distinct from nuovi then
      raise exception 'Lettura e registrazione non coincidono';
    end if;
    update public.documenti d set mime='application/pdf', dimensione=p_dimensione, sottotipo='lista_movimenti_bpm'
    where d.sha256=p_sha and d.tipo='estratto_conto' returning d.id into strict documento;
  else
    insert into public.documenti(sha256,tipo,nome_file,mime,dimensione,letto_il,esito_lettura,sottotipo)
    values(p_sha,'estratto_conto',p_nome,'application/pdf',p_dimensione,now(),'letto','lista_movimenti_bpm')
    returning id into documento;
  end if;
  return risposta || jsonb_build_object('stato','importato','documento_id',documento);
end
$funzione$;

grant execute on function public.movimenti_bpm_portale(text,date,date,numeric,jsonb,text,text,integer,integer) to service_role;

insert into public.fonti_dati(chiave,gruppo,dato,arriva_da,si_legge_da,lavori,tabelle,viste,pagine,associazione)
values ('movimenti_bpm_portale','Banca','Liste movimenti Banco BPM','Caricamento diretto in Estratti',
        'PDF Saldo e movimenti C/C - On line. Originale in Archivio originali.',
        array[]::text[],'documenti, estratti, movimenti_banca','estratti_documenti, prima_nota_banca_libro',
        'Estratti, Prima nota, Da collegare','Conto dall’IBAN. Data contabile, importo e occorrenze. Saldo verificato prima della scrittura.')
on conflict (chiave) do nothing;
