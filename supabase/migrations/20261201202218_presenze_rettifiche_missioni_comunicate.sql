-- Rettifiche comunicabili e stabili anche se una missione esce interamente dal mese.
create or replace function public.presenze_riepilogo_mese(p_mese date)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  v_m date := date_trunc('month', p_mese)::date;
  v_a date := (date_trunc('month', p_mese) + interval '1 month - 1 day')::date;
  v_pres jsonb; v_miss jsonb; v_perm jsonb; v_rich jsonb; v_conf jsonb;
  v_testo text; v_blocco text; v_ha boolean; v_correnti boolean;
  v_precedente jsonb; v_non_presenti jsonb; v_vuoto boolean;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_mese is null then raise exception 'mese obbligatorio'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('dipendente_id',p.dipendente_id,
      'nominativo',d.nominativo,'data',p.data,'voce',p.voce,'nota',p.nota)
      order by d.nominativo,p.dipendente_id,p.data,p.id),'[]'::jsonb)
    into v_pres from public.presenze p join public.dipendenti d on d.id=p.dipendente_id
    where p.data between v_m and v_a
      and ((nullif(p.voce,'') is not null and p.voce<>'presente') or nullif(btrim(p.nota),'') is not null);
  select coalesce(jsonb_agg(jsonb_build_object('id',m.id,'dipendente_id',m.dipendente_id,
      'nominativo',d.nominativo,'dal',m.dal,'al',m.al,'dal_mese',greatest(m.dal,v_m),
      'al_mese',least(m.al,v_a),'destinazione',m.destinazione,'stato',m.stato,
      'motivo',m.motivo,'spese',m.spese,'nota',m.nota) order by d.nominativo,m.dal,m.id),'[]'::jsonb)
    into v_miss from public.missioni m join public.dipendenti d on d.id=m.dipendente_id
    where m.dal<=v_a and m.al>=v_m;
  select coalesce(jsonb_agg(jsonb_build_object('dipendente_id',p.dipendente_id,
      'nominativo',d.nominativo,'mese',p.mese,'ore_confermate',p.ore_confermate)
      order by d.nominativo,p.dipendente_id),'[]'::jsonb)
    into v_perm from public.permessi_mensili p join public.dipendenti d on d.id=p.dipendente_id
    where p.mese=v_m and p.ore_confermate is not null;
  select coalesce(jsonb_agg(jsonb_build_object('id',r.id,'dipendente_id',r.dipendente_id,
      'nominativo',d.nominativo,'tipo',r.tipo,'dal',r.dal,'al',r.al,
      'dal_mese',greatest(r.dal,v_m),'al_mese',least(r.al,v_a),'ore',r.ore,'motivo',r.motivo)
      order by d.nominativo,r.dal,r.id),'[]'::jsonb)
    into v_rich from public.richieste_assenza r join public.dipendenti d on d.id=r.dipendente_id
    where r.stato='approvata' and r.dal<=v_a and r.al>=v_m and r.ore is not null;
  with giorni as (
    select m.id,m.dipendente_id,d.nominativo,g::date as giorno
    from public.missioni m join public.dipendenti d on d.id=m.dipendente_id
    cross join lateral generate_series(greatest(m.dal,v_m)::timestamp,least(m.al,v_a)::timestamp,interval '1 day') g
    where m.stato<>'annullata' and m.dal<=v_a and m.al>=v_m
  ), conflitti as (
    select g.dipendente_id,g.nominativo,g.giorno,'presenza_incompatibile'::text as tipo,
      jsonb_build_array(g.id) as missioni,p.voce as dettaglio
    from giorni g join public.presenze p on p.dipendente_id=g.dipendente_id and p.data=g.giorno
    where nullif(p.voce,'') is not null and p.voce<>'presente'
    union all
    select g.dipendente_id,g.nominativo,g.giorno,'missioni_sovrapposte',jsonb_agg(g.id order by g.id),
      'Più missioni nello stesso giorno: verificare gli orari'::text
    from giorni g group by g.dipendente_id,g.nominativo,g.giorno having count(*)>1
  )
  select coalesce(jsonb_agg(jsonb_build_object('dipendente_id',dipendente_id,'nominativo',nominativo,
      'data',giorno,'tipo',tipo,'missioni',missioni,'dettaglio',dettaglio)
      order by nominativo,dipendente_id,giorno,tipo,missioni::text),'[]'::jsonb) into v_conf from conflitti;
  -- La rettifica deve essere comunicabile anche quando l'ultimo dato esce dal mese.
  -- Il carry-forward evita di cambiare di nuovo il testo subito dopo averlo registrato.
  select i.riepilogo into v_precedente from public.presenze_invii i
    where i.mese=v_m and i.riepilogo is not null
    order by i.inviato_il desc,i.id desc limit 1;
  with precedenti as (
    select x,0 as priorita from jsonb_array_elements(
      case when jsonb_typeof(v_precedente->'missioni')='array' then v_precedente->'missioni' else '[]'::jsonb end) x
    union all
    select x,1 from jsonb_array_elements(
      case when jsonb_typeof(v_precedente->'missioni_non_presenti')='array' then v_precedente->'missioni_non_presenti' else '[]'::jsonb end) x
  ), uniche as (
    select distinct on (x->>'id') x from precedenti
    where x->>'id' is not null
      and not exists(select 1 from jsonb_array_elements(v_miss) m where m->>'id'=x->>'id')
    order by x->>'id',priorita
  )
  select coalesce(jsonb_agg(x order by x->>'nominativo',x->>'dal',x->>'id'),'[]'::jsonb)
    into v_non_presenti from uniche;
  v_correnti := jsonb_array_length(v_pres)+jsonb_array_length(v_miss)+jsonb_array_length(v_perm)+jsonb_array_length(v_rich)>0;
  v_vuoto := not v_correnti and v_precedente is not null
    and (coalesce((v_precedente->>'ha_dati')::boolean,false)
      or coalesce((v_precedente->>'rettifica_vuoto')::boolean,false));
  v_ha := v_correnti or jsonb_array_length(v_non_presenti)>0 or v_vuoto;
  v_testo := 'Presenze ' || to_char(v_m,'MM/YYYY') || ' - Ceraldi Group';
  select string_agg((x->>'nominativo') || ' - ' || to_char((x->>'data')::date,'DD/MM/YYYY') || ': ' ||
      coalesce(nullif(x->>'voce',''),'nota') || case when nullif(btrim(x->>'nota'),'') is not null then ' - ' || (x->>'nota') else '' end,E'\n' order by n)
    into v_blocco from jsonb_array_elements(v_pres) with ordinality t(x,n);
  if v_blocco is not null then v_testo:=v_testo||E'\n\nPRESENZE E NOTE\n'||v_blocco; end if;
  select string_agg((x->>'nominativo') || ' - missione n. ' || (x->>'id') || ' [' || upper(x->>'stato') || '] - ' || (x->>'destinazione') ||
      ' - periodo completo ' || to_char((x->>'dal')::date,'DD/MM/YYYY') || ' - ' || to_char((x->>'al')::date,'DD/MM/YYYY') ||
      '; giorni nel mese ' || to_char((x->>'dal_mese')::date,'DD/MM/YYYY') || ' - ' || to_char((x->>'al_mese')::date,'DD/MM/YYYY') ||
      case when nullif(btrim(x->>'motivo'),'') is not null then '; motivo: ' || (x->>'motivo') else '' end ||
      case when x->>'spese' is not null then '; spese dichiarate EUR ' || replace(x->>'spese','.',',') || ' (intera missione, non liquidate; non sommare di nuovo nei mesi successivi)' else '; spese non indicate' end ||
      case when nullif(btrim(x->>'nota'),'') is not null then '; nota: ' || (x->>'nota') else '' end,E'\n' order by n)
    into v_blocco from jsonb_array_elements(v_miss) with ordinality t(x,n);
  if v_blocco is not null then v_testo:=v_testo||E'\n\nMISSIONI\nProgrammata = da confermare come svolta; conclusa = dichiarata conclusa; annullata = non conteggiare. Le missioni non attestano ore lavorate né liquidano rimborsi.\n'||v_blocco; end if;
  select string_agg((x->>'nominativo') || ': ' || replace(x->>'ore_confermate','.',',') || ' ore confermate',E'\n' order by n)
    into v_blocco from jsonb_array_elements(v_perm) with ordinality t(x,n);
  if v_blocco is not null then v_testo:=v_testo||E'\n\nPERMESSI MENSILI CONFERMATI\nTotale mensile separato: non sommare automaticamente alle richieste o alle voci giornaliere.\n'||v_blocco; end if;
  select string_agg((x->>'nominativo') || ' - richiesta n. ' || (x->>'id') || ' - ' || (x->>'tipo') || ': ' || replace(x->>'ore','.',',') ||
      ' ore dichiarate per il periodo completo ' || to_char((x->>'dal')::date,'DD/MM/YYYY') || ' - ' || to_char((x->>'al')::date,'DD/MM/YYYY') ||
      '; nel mese ' || to_char((x->>'dal_mese')::date,'DD/MM/YYYY') || ' - ' || to_char((x->>'al_mese')::date,'DD/MM/YYYY') ||
      case when nullif(btrim(x->>'motivo'),'') is not null then '; motivo: ' || (x->>'motivo') else '' end,E'\n' order by n)
    into v_blocco from jsonb_array_elements(v_rich) with ordinality t(x,n);
  if v_blocco is not null then v_testo:=v_testo||E'\n\nRICHIESTE ORARIE APPROVATE\nDettaglio delle richieste, non un ulteriore totale da sommare. Nessuna ripartizione delle ore fra mesi è presunta.\n'||v_blocco; end if;
  select string_agg((x->>'nominativo') || ' - ' || to_char((x->>'data')::date,'DD/MM/YYYY') || ' - ' || (x->>'dettaglio') || '; missioni ' || (x->'missioni')::text,E'\n' order by n)
    into v_blocco from jsonb_array_elements(v_conf) with ordinality t(x,n);
  if v_blocco is not null then v_testo:=v_testo||E'\n\nDA VERIFICARE PRIMA DEL CALCOLO PAGHE\n'||v_blocco; end if;
  select string_agg(coalesce(x->>'nominativo','Persona del precedente invio') || ' - missione n. ' || (x->>'id') ||
      ' non più nel mese rispetto al precedente invio; periodo precedentemente comunicato ' ||
      to_char((x->>'dal')::date,'DD/MM/YYYY') || ' - ' || to_char((x->>'al')::date,'DD/MM/YYYY') ||
      '; giorni precedentemente indicati nel mese ' || to_char((x->>'dal_mese')::date,'DD/MM/YYYY') ||
      ' - ' || to_char((x->>'al_mese')::date,'DD/MM/YYYY') || '; destinazione precedente: ' || coalesce(x->>'destinazione','non indicata'),E'\n' order by n)
    into v_blocco from jsonb_array_elements(v_non_presenti) with ordinality t(x,n);
  if v_blocco is not null then v_testo:=v_testo||E'\n\nRETTIFICHE DELLE MISSIONI COMUNICATE\nLe righe seguenti identificano informazioni precedenti da rettificare per questo mese; non attestano una cancellazione o un annullamento della missione.\n'||v_blocco; end if;
  if v_vuoto then v_testo:=v_testo||E'\n\nRETTIFICA DEL PROSPETTO\nNon risultano più dati correnti da comunicare per questo mese, rispetto al prospetto precedentemente registrato. Questa rettifica sostituisce le informazioni precedenti; non certifica assenze, ore lavorate o importi pari a zero.'; end if;
  if not v_ha then v_testo:=''; end if;
  return jsonb_build_object('versione',2,'mese',v_m,'testo',v_testo,'missioni',v_miss,
    'permessi',v_perm,'richieste',v_rich,'presenze',v_pres,'conflitti',v_conf,'missioni_non_presenti',v_non_presenti,'rettifica_vuoto',v_vuoto,'ha_dati',v_ha);
end $$;
grant execute on function public.presenze_riepilogo_mese(date) to authenticated;

update public.fonti_dati set associazione=associazione || ' Le missioni non più presenti nel mese rispetto agli invii precedenti rimangono nel riepilogo come rettifiche, senza attestare cancellazioni; anche un prospetto diventato vuoto è comunicabile.', aggiornato_il=now()
where chiave='presenze-missioni-consulente' and associazione not like '%Le missioni non più presenti nel mese%';
