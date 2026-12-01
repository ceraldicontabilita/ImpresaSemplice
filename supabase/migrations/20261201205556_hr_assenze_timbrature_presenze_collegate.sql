-- Collegamenti HR: nuova migrazione; nessuna modifica alle migrazioni già applicate.
insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota)
values ('presenze','richiesta_assenza_id','richieste_assenza','id','chiave esterna','Provenienza della causale: revoca ripristina soltanto le celle ancora collegate') on conflict do nothing;
alter table public.presenze add column if not exists richiesta_assenza_id bigint references public.richieste_assenza(id);
alter table public.presenze add column if not exists ore_lavorate numeric;
alter table public.presenze add column if not exists timbrature_verifica jsonb;
alter table public.presenze add column if not exists ore_confermate_il timestamptz;
alter table public.richieste_assenza add column if not exists presenze_prima jsonb;
alter table public.richieste_assenza add column if not exists revocata_il timestamptz;
alter table public.richieste_assenza add column if not exists revoca_motivo text;

create or replace function public.presenza_imposta(p_dip uuid,p_data date,p_voce text,p_nota text default null)
returns void language plpgsql security definer set search_path='' as $$
begin
 if not public.ammesso() then raise exception 'accesso non consentito'; end if;
 if p_dip is null or p_data is null then raise exception 'persona e data obbligatorie'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_dip::text,0));
 if exists(select 1 from public.presenze where dipendente_id=p_dip and data=p_data and richiesta_assenza_id is not null) then
 raise exception 'La causale deriva da una richiesta approvata: revocala in Ferie e permessi prima di correggere il giorno'; end if;
 if nullif(btrim(p_voce),'') is not null and p_voce<>'presente' and exists(select 1 from public.richieste_assenza where dipendente_id=p_dip and stato='approvata' and ore is not null and p_data between dal and al) then raise exception 'Richiesta oraria approvata nel giorno: revocarla prima di inserire una assenza giornaliera'; end if;
 if nullif(btrim(p_voce),'') is not null and p_voce<>'presente' and exists(select 1 from public.turni where dipendente_id=p_dip and data=p_data and tipo_id is not null) then raise exception 'Turno programmato il %: correggere prima il turno',p_data; end if;
 insert into public.presenze(dipendente_id,data,voce,nota) values(p_dip,p_data,nullif(btrim(p_voce),''),nullif(btrim(p_nota),''))
 on conflict(dipendente_id,data) do update set voce=excluded.voce,nota=excluded.nota,aggiornato_il=now(),
 ore_lavorate=null,ore_confermate_il=null;
end $$;

create or replace function public.richiesta_assenza_decidi(p_id bigint,p_approva boolean,p_nota text default null)
returns integer language plpgsql security definer set search_path='' as $$
declare r public.richieste_assenza%rowtype; g date; p public.presenze%rowtype; n integer:=0; prima jsonb:='[]';
begin
 if not public.ammesso() then raise exception 'accesso non consentito'; end if;
 select * into r from public.richieste_assenza where id=p_id;
 if not found then raise exception 'richiesta non trovata'; end if;
 perform pg_advisory_xact_lock(hashtextextended(r.dipendente_id::text,0));
 select * into r from public.richieste_assenza where id=p_id for update;
 if r.stato<>'in attesa' or p_approva is null then raise exception 'richiesta già decisa o decisione mancante'; end if;
 if p_approva then
  if r.ore is not null and (r.ore::text in ('NaN','Infinity','-Infinity') or r.ore<=0 or r.ore>24*(r.al-r.dal+1) or r.tipo not in ('permesso','permesso non retribuito','ROL')) then raise exception 'Ore non valide per questa causale'; end if;
  if exists(select 1 from public.richieste_assenza a where a.dipendente_id=r.dipendente_id and a.id<>r.id and a.stato='approvata' and a.dal<=r.al and a.al>=r.dal and (a.ore is null or r.ore is null)) then raise exception 'Esiste già una richiesta approvata sovrapposta'; end if;
  for g in select generate_series(r.dal::timestamp,r.al::timestamp,interval '1 day')::date loop
   select * into p from public.presenze where dipendente_id=r.dipendente_id and data=g;
   if p.voce in ('riposo settimanale','chiuso','festività non lavorata') then continue; end if;
   if nullif(p.voce,'') is not null and p.voce<>'presente' then raise exception 'Conflitto il %: causale % già presente; nessun giorno modificato',g,p.voce; end if;
   if r.ore is null then
    if p.ore_confermate_il is not null and p.ore_lavorate is not null then raise exception 'Ore timbrate già confermate il %: correggere prima le presenze',g; end if;
    if exists(select 1 from public.turni where dipendente_id=r.dipendente_id and data=g and tipo_id is not null) then raise exception 'Turno programmato il %: correggere prima il turno',g; end if;
    prima:=prima||jsonb_build_array(jsonb_build_object('data',g,'voce',p.voce,'nota',p.nota));
    perform public.presenza_imposta(r.dipendente_id,g,r.tipo,concat_ws(' · ',nullif(p.nota,''),'richiesta n. '||r.id));
    update public.presenze set richiesta_assenza_id=r.id where dipendente_id=r.dipendente_id and data=g;
    n:=n+1;
   end if;
  end loop;
  if r.ore is null and n=0 then raise exception 'Nessun giorno lavorativo disponibile nel periodo'; end if;
 end if;
 update public.richieste_assenza set stato=case when p_approva then 'approvata' else 'rifiutata' end,
 deciso_il=now(),nota_decisione=nullif(btrim(p_nota),''),presenze_prima=case when p_approva then prima else null end where id=p_id;
 return n;
end $$;

create or replace function public.richiesta_assenza_revoca(p_id bigint,p_motivo text)
returns integer language plpgsql security definer set search_path='' as $$
declare r public.richieste_assenza%rowtype; x jsonb; n integer:=0; c integer;
begin
 if not public.ammesso() then raise exception 'accesso non consentito'; end if;
 if nullif(btrim(p_motivo),'') is null then raise exception 'Motivo della revoca obbligatorio'; end if;
 select * into r from public.richieste_assenza where id=p_id;
 if not found then raise exception 'richiesta non trovata'; end if;
 perform pg_advisory_xact_lock(hashtextextended(r.dipendente_id::text,0));
 select * into r from public.richieste_assenza where id=p_id for update;
 if r.stato<>'approvata' then raise exception 'Si revocano soltanto richieste approvate'; end if;
 if r.presenze_prima is null and r.ore is null then raise exception 'Richiesta precedente al collegamento: verificare e correggere le presenze con assistenza prima della revoca'; end if;
 for x in select value from jsonb_array_elements(coalesce(r.presenze_prima,'[]')) loop
  update public.presenze set voce=x->>'voce',nota=x->>'nota',richiesta_assenza_id=null,aggiornato_il=now()
   where dipendente_id=r.dipendente_id and data=(x->>'data')::date and richiesta_assenza_id=r.id;
  get diagnostics c=row_count; n:=n+c;
 end loop;
 update public.richieste_assenza set stato='annullata',revocata_il=now(),revoca_motivo=btrim(p_motivo),deciso_il=now() where id=p_id;
 return n;
end $$;
grant execute on function public.richiesta_assenza_revoca(bigint,text) to authenticated;

-- Coppie consecutive, tempo reale trascorso (anche cambio ora legale), giorno italiano dell'entrata.
create or replace function public.timbrature_presenze_mese(p_mese date)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare m date:=date_trunc('month',p_mese)::date; a date:=(date_trunc('month',p_mese)+interval '1 month')::date; risultato jsonb;
begin
 if not public.ammesso() then raise exception 'accesso non consentito'; end if;
 if p_mese is null then raise exception 'mese obbligatorio'; end if;
 with ev as (
 select t.*,lead(to_jsonb(t)) over w prossimo,lag(tipo) over w precedente,
 lag(momento) over w precedente_ora
 from public.timbrature t where not annullata
 and momento>=((m-2)::timestamp at time zone 'Europe/Rome') and momento<((a+2)::timestamp at time zone 'Europe/Rome')
 window w as(partition by dipendente_id order by momento,id)
 ), segmenti as (
 select dipendente_id,(momento at time zone 'Europe/Rome')::date giorno,
 jsonb_build_object('evento',to_jsonb(ev)-'prossimo'-'precedente'-'precedente_ora','successivo',prossimo) prova,
 case when tipo='entrata' and (precedente is distinct from 'entrata' or momento>precedente_ora+interval '24 hours') and prossimo->>'tipo'='uscita' and (prossimo->>'momento')::timestamptz>momento
 and (prossimo->>'momento')::timestamptz<=momento+interval '24 hours'
 then extract(epoch from ((prossimo->>'momento')::timestamptz-momento)) else null end secondi,
 (fuori_raggio or coalesce((prossimo->>'fuori_raggio')::boolean,false)) fuori
 from ev where tipo='entrata' or (tipo='uscita' and (precedente is distinct from 'entrata' or momento<=precedente_ora or momento>precedente_ora+interval '24 hours'))
 ), aggregati as (
 select dipendente_id,giorno,jsonb_agg(prova order by prova#>>'{evento,momento}',(prova#>>'{evento,id}')::bigint) prova,
 count(*) filter(where secondi is null) anomalie,round(sum(secondi)/3600,4) ore,bool_or(fuori) fuori
 from segmenti where giorno>=m and giorno<a group by dipendente_id,giorno
 ), giorni as (
 select dipendente_id,giorno from aggregati union select dipendente_id,data from public.presenze where data>=m and data<a and timbrature_verifica is not null
 ), righe as (
 select g.dipendente_id,g.giorno,d.nominativo,coalesce(ag.prova,'[]') prova,
 coalesce(ag.anomalie,1) anomalie,ag.ore,coalesce(ag.fuori,false) fuori,
 coalesce(nullif(p.voce,''),'presente')<>'presente' conflitto,
 p.timbrature_verifica is not null salvata,
 p.ore_confermate_il is not null and p.ore_lavorate=ag.ore and p.timbrature_verifica=coalesce(ag.prova,'[]') and coalesce(ag.anomalie,1)=0 and coalesce(nullif(p.voce,''),'presente')='presente' confermata
 from giorni g join public.dipendenti d on d.id=g.dipendente_id
 left join aggregati ag on ag.dipendente_id=g.dipendente_id and ag.giorno=g.giorno
 left join public.presenze p on p.dipendente_id=g.dipendente_id and p.data=g.giorno
 ) select coalesce(jsonb_agg(jsonb_build_object('dipendente_id',dipendente_id,'nominativo',nominativo,'data',giorno,
 'ore_rilevate',case when anomalie=0 then ore end,'anomalie',anomalie,'fuori_raggio',fuori,'conflitto',conflitto,'prova',prova,
 'confermata',coalesce(confermata,false),'da_rivedere',salvata and not coalesce(confermata,false),
 'ore_confermate',case when confermata then ore end) order by nominativo,dipendente_id,giorno),'[]') into risultato from righe;
 return risultato;
end $$;
grant execute on function public.timbrature_presenze_mese(date) to authenticated;

create or replace function public.timbrature_conferma_presenza(p_dip uuid,p_data date,p_prova_attesa jsonb,p_nota text default null)
returns void language plpgsql security definer set search_path='' as $$
declare r jsonb;
begin
 if not public.ammesso() then raise exception 'accesso non consentito'; end if;
 if p_dip is null or p_data is null then raise exception 'persona e data obbligatorie'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_dip::text,0));
 -- Stabilizza gli eventi mentre si salva la prova: scritture concorrenti attendono la fine della transazione.
 lock table public.timbrature in share mode;
 select x into r from jsonb_array_elements(public.timbrature_presenze_mese(p_data)) x where x->>'dipendente_id'=p_dip::text and x->>'data'=p_data::text;
 if r is null or r->'prova' is distinct from p_prova_attesa then raise exception 'Timbrature cambiate: ricaricare e verificare'; end if;
 if (r->>'anomalie')::int>0 or (r->>'conflitto')::boolean or (r->>'ore_rilevate')::numeric is null then raise exception 'Timbrature incomplete o in conflitto con una causale: correggere prima della conferma'; end if;
 if (r->>'fuori_raggio')::boolean and nullif(btrim(p_nota),'') is null then raise exception 'Motivare la conferma delle timbrature fuori raggio'; end if;
 insert into public.presenze(dipendente_id,data,voce,nota,ore_lavorate,timbrature_verifica,ore_confermate_il)
 values(p_dip,p_data,'presente',nullif(btrim(p_nota),''),(r->>'ore_rilevate')::numeric,r->'prova',now())
 on conflict(dipendente_id,data) do update set voce='presente',nota=concat_ws(' · ',nullif(public.presenze.nota,''),nullif(btrim(p_nota),'')),
 ore_lavorate=excluded.ore_lavorate,timbrature_verifica=excluded.timbrature_verifica,ore_confermate_il=now(),aggiornato_il=now();
end $$;
grant execute on function public.timbrature_conferma_presenza(uuid,date,jsonb,text) to authenticated;

-- Trigger comune anche per copia settimana: nessun canale può sovrascrivere una indisponibilità.
create or replace function public.hr_turno_disponibile()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.tipo_id is not null then
  perform pg_advisory_xact_lock(hashtextextended(new.dipendente_id::text,0));
  if exists(select 1 from public.presenze where dipendente_id=new.dipendente_id and data=new.data and nullif(voce,'') is not null and voce<>'presente')
   or exists(select 1 from public.richieste_assenza where dipendente_id=new.dipendente_id and stato='approvata' and ore is null and new.data between dal and al)
  then raise exception 'Turno in conflitto con assenza/riposo il %: correggere prima la causale',new.data; end if;
 end if;
 return new;
end $$;
create trigger hr_turno_disponibile before insert or update on public.turni for each row execute function public.hr_turno_disponibile();

-- Rettifiche comunicabili e stabili anche se una missione esce interamente dal mese.
create or replace function public.presenze_riepilogo_mese(p_mese date)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  v_m date := date_trunc('month', p_mese)::date;
  v_a date := (date_trunc('month', p_mese) + interval '1 month - 1 day')::date;
  v_pres jsonb; v_miss jsonb; v_perm jsonb; v_rich jsonb; v_conf jsonb;
  v_testo text; v_blocco text; v_ha boolean; v_correnti boolean;
  v_timb jsonb; v_revoche jsonb; v_precedente jsonb; v_non_presenti jsonb; v_vuoto boolean;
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
  v_timb:=public.timbrature_presenze_mese(v_m);
  select coalesce(jsonb_agg(jsonb_build_object('id',r.id,'dipendente_id',r.dipendente_id,'nominativo',d.nominativo,
    'tipo',r.tipo,'dal',r.dal,'al',r.al,'ore',r.ore,'motivo',r.revoca_motivo) order by d.nominativo,r.dal,r.id),'[]')
    into v_revoche from public.richieste_assenza r join public.dipendenti d on d.id=r.dipendente_id
    where r.revocata_il is not null and r.dal<=v_a and r.al>=v_m;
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
  v_correnti := jsonb_array_length(v_pres)+jsonb_array_length(v_miss)+jsonb_array_length(v_perm)+jsonb_array_length(v_rich)+jsonb_array_length(v_timb)+jsonb_array_length(v_revoche)>0;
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
  select string_agg((x->>'nominativo') || ' - ' || to_char((x->>'data')::date,'DD/MM/YYYY') || ': ' ||
    case when (x->>'confermata')::boolean then (x->>'ore_confermate') || ' ore lavorate confermate da timbrature'
    when (x->>'da_rivedere')::boolean then 'RETTIFICA: conferma precedente non più valida, ore escluse dal calcolo'
    else 'DA VERIFICARE: ore non confermate, escluse dal calcolo' end ||
    case when (x->>'anomalie')::int>0 then '; sequenza incompleta o non valida' else '' end ||
    case when (x->>'conflitto')::boolean then '; causale giornaliera incompatibile' else '' end ||
    case when (x->>'fuori_raggio')::boolean then '; timbrature fuori raggio' else '' end,E'\n' order by n)
    into v_blocco from jsonb_array_elements(v_timb) with ordinality t(x,n);
  if v_blocco is not null then v_testo:=v_testo||E'\n\nORE DA TIMBRATURE\nIntervalli effettivi entrata/uscita, attribuiti al giorno italiano di entrata anche se terminano il giorno successivo. Non determinano da soli straordinari, maggiorazioni o ore contrattuali.\n'||v_blocco; end if;
  select string_agg((x->>'nominativo') || ' - richiesta n. ' || (x->>'id') || ' REVOCATA - ' || (x->>'tipo') ||
    ' dal ' || (x->>'dal') || ' al ' || (x->>'al') || '; motivo: ' || (x->>'motivo'),E'\n' order by n)
    into v_blocco from jsonb_array_elements(v_revoche) with ordinality t(x,n);
  if v_blocco is not null then v_testo:=v_testo||E'\n\nASSENZE REVOCATE - RETTIFICARE QUANTO GIA COMUNICATO\n'||v_blocco; end if;
  select string_agg(coalesce(x->>'nominativo','Persona del precedente invio') || ' - missione n. ' || (x->>'id') ||
      ' non più nel mese rispetto al precedente invio; periodo precedentemente comunicato ' ||
      to_char((x->>'dal')::date,'DD/MM/YYYY') || ' - ' || to_char((x->>'al')::date,'DD/MM/YYYY') ||
      '; giorni precedentemente indicati nel mese ' || to_char((x->>'dal_mese')::date,'DD/MM/YYYY') ||
      ' - ' || to_char((x->>'al_mese')::date,'DD/MM/YYYY') || '; destinazione precedente: ' || coalesce(x->>'destinazione','non indicata'),E'\n' order by n)
    into v_blocco from jsonb_array_elements(v_non_presenti) with ordinality t(x,n);
  if v_blocco is not null then v_testo:=v_testo||E'\n\nRETTIFICHE DELLE MISSIONI COMUNICATE\nLe righe seguenti identificano informazioni precedenti da rettificare per questo mese; non attestano una cancellazione o un annullamento della missione.\n'||v_blocco; end if;
  if v_vuoto then v_testo:=v_testo||E'\n\nRETTIFICA DEL PROSPETTO\nNon risultano più dati correnti da comunicare per questo mese, rispetto al prospetto precedentemente registrato. Questa rettifica sostituisce le informazioni precedenti; non certifica assenze, ore lavorate o importi pari a zero.'; end if;
  if not v_ha then v_testo:=''; end if;
  return jsonb_build_object('versione',3,'mese',v_m,'testo',v_testo,'missioni',v_miss,
    'timbrature',v_timb,'assenze_revocate',v_revoche,'permessi',v_perm,'richieste',v_rich,'presenze',v_pres,'conflitti',v_conf,'missioni_non_presenti',v_non_presenti,'rettifica_vuoto',v_vuoto,'ha_dati',v_ha);
end $$;
grant execute on function public.presenze_riepilogo_mese(date) to authenticated;

insert into public.fonti_dati(chiave,gruppo,dato,arriva_da,si_legge_da,lavori,tabelle,viste,pagine,associazione,aggiornato_il)
values ('hr-assenze-timbrature-presenze','Collaboratori e paghe','Causali approvate e ore effettive revisionate','Richieste del titolare/portale e timbrature','presenze_riepilogo_mese; timbrature_presenze_mese',array['richiesta_assenza_decidi','richiesta_assenza_revoca','timbrature_conferma_presenza'],'richieste_assenza, timbrature, presenze, turni, presenze_invii','','Ferie e permessi; Timbrature; Foglio presenze; Invii al consulente','Causali giornaliere con FK e ripristino alla revoca. Richieste orarie separate senza ore inventate. Ore da coppie consecutive confermate con prova; modifiche successive invalidano la conferma nel riepilogo. Snapshot invio e rettifiche preservati.',now())
on conflict(chiave) do update set associazione=excluded.associazione,aggiornato_il=now();
