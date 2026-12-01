-- Missioni e permessi nello stesso prospetto presenze, senza riscrivere le presenze.
alter table public.presenze_invii add column if not exists riepilogo jsonb;

create or replace function public.presenze_riepilogo_mese(p_mese date)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  v_m date := date_trunc('month', p_mese)::date;
  v_a date := (date_trunc('month', p_mese) + interval '1 month - 1 day')::date;
  v_pres jsonb; v_miss jsonb; v_perm jsonb; v_rich jsonb; v_conf jsonb;
  v_testo text; v_blocco text; v_ha boolean;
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
  v_ha := jsonb_array_length(v_pres)+jsonb_array_length(v_miss)+jsonb_array_length(v_perm)+jsonb_array_length(v_rich)>0;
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
  if not v_ha then v_testo:=''; end if;
  return jsonb_build_object('versione',1,'mese',v_m,'testo',v_testo,'missioni',v_miss,
    'permessi',v_perm,'richieste',v_rich,'presenze',v_pres,'conflitti',v_conf,'ha_dati',v_ha);
end $$;
grant execute on function public.presenze_riepilogo_mese(date) to authenticated;

-- Conserva la firma storica: anche i client già aperti salvano la fotografia canonica.
create or replace function public.presenze_invio_registra(p_mese date,p_canale text default null,p_nota text default null)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_id bigint; v_m date:=date_trunc('month',p_mese)::date; v_mancano text; v_riepilogo jsonb;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_mese is null then raise exception 'mese obbligatorio'; end if;
  if v_m>=date '2026-11-01' then
    perform public.permessi_proponi(v_m);
    select string_agg(d.nominativo,', ' order by d.nominativo) into v_mancano
      from public.permessi_mensili pm join public.dipendenti d on d.id=pm.dipendente_id
      where pm.mese=v_m and pm.ore_confermate is null;
    if v_mancano is not null then raise exception 'Il foglio non si chiude: mancano i permessi di %',v_mancano; end if;
  end if;
  v_riepilogo:=public.presenze_riepilogo_mese(v_m);
  if not (v_riepilogo->>'ha_dati')::boolean then raise exception 'Nessun dato da comunicare nel mese'; end if;
  insert into public.presenze_invii(mese,canale,nota,riepilogo)
    values(v_m,nullif(btrim(p_canale),''),nullif(btrim(p_nota),''),v_riepilogo) returning id into v_id;
  return v_id;
end $$;

-- Nessun overload: confronta il testo visualizzato con la stessa fotografia registrata.
-- Un cambiamento intervenuto durante la conferma annulla l'intera registrazione.
create or replace function public.presenze_invio_con_riepilogo(p_mese date,p_canale text,p_testo_atteso text)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_id bigint; v_testo text;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_testo_atteso is null then raise exception 'Riapri il riepilogo prima di registrare l''invio'; end if;
  v_id:=public.presenze_invio_registra(p_mese,p_canale,null);
  select riepilogo->>'testo' into v_testo from public.presenze_invii where id=v_id;
  if v_testo is distinct from p_testo_atteso then
    raise exception 'I dati sono cambiati: ricarica il riepilogo e verifica il testo prima di segnare l''invio';
  end if;
  return v_id;
end $$;
grant execute on function public.presenze_invio_con_riepilogo(date,text,text) to authenticated;

insert into public.fonti_dati(chiave,gruppo,dato,arriva_da,si_legge_da,lavori,tabelle,viste,pagine,associazione)
values('presenze-missioni-consulente','Personale','Missioni, presenze e permessi nel riepilogo per il consulente',
 'Missioni e presenze registrate dal titolare; richieste approvate; ore mensili confermate',
 'Dati operativi originali, senza inventare ore lavorate o rimborsi liquidati',
 array['presenze_riepilogo_mese','presenze_invio_registra','presenze_invio_con_riepilogo'],
 'missioni, presenze, richieste_assenza, permessi_mensili, dipendenti, presenze_invii',null,
 '#/s11/missioni; #/s11/presenze',
 'Identità tramite dipendente_id; sovrapposizione inclusiva con il mese. Le missioni non sovrascrivono presenze. Gli invii conservano una fotografia JSON; annullamenti e rettifiche restano distinguibili. Ore mensili e richieste non si sommano automaticamente.')
on conflict(chiave) do update set gruppo=excluded.gruppo,dato=excluded.dato,arriva_da=excluded.arriva_da,
 si_legge_da=excluded.si_legge_da,lavori=excluded.lavori,tabelle=excluded.tabelle,viste=excluded.viste,
 pagine=excluded.pagine,associazione=excluded.associazione,aggiornato_il=now();
