-- SOLO DATABASE LOCALE VUOTO (es. PGlite), MAI produzione.
-- Eseguire prima la sezione PREPARAZIONE, poi fix-presenze.sql, poi VERIFICHE.
-- I CREATE TABLE senza IF NOT EXISTS impediscono l'esecuzione su tabelle esistenti.
-- Tutte le persone e le missioni seguenti sono dati sintetici.
create role authenticated;
create table public.dipendenti(id uuid primary key,nominativo text not null,attivo boolean default false);
create table public.presenze(id bigint generated always as identity primary key,dipendente_id uuid references public.dipendenti,data date,voce text,nota text);
create table public.missioni(id bigint primary key,dipendente_id uuid references public.dipendenti,dal date,al date,destinazione text,stato text,motivo text,spese numeric,nota text);
create table public.permessi_mensili(dipendente_id uuid references public.dipendenti,mese date,ore_confermate numeric);
create table public.richieste_assenza(id bigint primary key,dipendente_id uuid references public.dipendenti,dal date,al date,tipo text,stato text,ore numeric,motivo text);
create table public.presenze_invii(id bigint generated always as identity primary key,mese date,canale text,nota text,inviato_il timestamptz default clock_timestamp());
create table public.fonti_dati(chiave text primary key,gruppo text,dato text,arriva_da text,si_legge_da text,lavori text[],tabelle text,viste text,pagine text,associazione text,aggiornato_il timestamptz);
create function public.ammesso() returns boolean language sql stable as $$ select coalesce(current_setting('test.ammesso',true),'no')='si' $$;
create function public.permessi_proponi(date) returns integer language sql as $$ select 0 $$;

-- APPLICARE FIX QUI

select set_config('test.ammesso','si',false);
insert into public.dipendenti(id,nominativo) values
 ('00000000-0000-0000-0000-000000000001','PERSONA TEST UNO'),
 ('00000000-0000-0000-0000-000000000002','PERSONA TEST DUE');
insert into public.missioni values
 (1,'00000000-0000-0000-0000-000000000001','2026-11-30','2026-12-02','Roma','conclusa','Fiera',120.50,'Nota missione'),
 (2,'00000000-0000-0000-0000-000000000001','2026-12-02','2026-12-03','Milano','programmata',null,null,null),
 (3,'00000000-0000-0000-0000-000000000001','2026-12-01','2026-12-03','Torino','annullata',null,0,null),
 (4,'00000000-0000-0000-0000-000000000002','2026-11-30','2026-11-30','Napoli','conclusa',null,null,null),
 (5,'00000000-0000-0000-0000-000000000002','2027-01-01','2027-01-02','Napoli','programmata',null,null,null);
insert into public.presenze(dipendente_id,data,voce,nota) values
 ('00000000-0000-0000-0000-000000000001','2026-12-01','ferie','Già approvate'),
 ('00000000-0000-0000-0000-000000000001','2026-12-04','presente','Nota da comunicare');
insert into public.permessi_mensili values
 ('00000000-0000-0000-0000-000000000001','2026-12-01',6),
 ('00000000-0000-0000-0000-000000000002','2026-12-01',0);
insert into public.richieste_assenza values
 (1,'00000000-0000-0000-0000-000000000001','2026-11-30','2026-12-01','permesso','approvata',2,'Visita'),
 (2,'00000000-0000-0000-0000-000000000002','2026-12-01','2026-12-01','permesso','in attesa',3,null);

do $$
declare r jsonb; r2 jsonb; v_id bigint; n bigint; errore boolean:=false;
begin
  r:=public.presenze_riepilogo_mese('2026-12-15');
  if r->>'mese'<>'2026-12-01' or not (r->>'ha_dati')::boolean then raise exception 'normalizzazione mese'; end if;
  if jsonb_array_length(r->'missioni')<>3 then raise exception 'sovrapposizione inclusiva mese / tutte stati'; end if;
  if r#>>'{missioni,0,dal}'<>'2026-11-30' or r#>>'{missioni,0,dal_mese}'<>'2026-12-01' or r#>>'{missioni,0,al_mese}'<>'2026-12-02' then raise exception 'periodo completo / giorni nel mese'; end if;
  if (r#>>'{missioni,0,spese}')::numeric<>120.50 then raise exception 'spese alterate'; end if;
  if jsonb_array_length(r->'conflitti')<>2 then raise exception 'conflitto ferie e sovrapposizione; annullata esclusa'; end if;
  if not exists(select 1 from jsonb_array_elements(r->'conflitti') x where x->>'tipo'='missioni_sovrapposte' and x->'missioni'='[1,2]'::jsonb) then raise exception 'id conflitto missioni'; end if;
  if jsonb_array_length(r->'richieste')<>1 or (r#>>'{richieste,0,ore}')::numeric<>2 then raise exception 'richieste approvate / ore esatte'; end if;
  if jsonb_array_length(r->'permessi')<>2 then raise exception 'numero permessi mensili'; end if;
  if not exists(select 1 from jsonb_array_elements(r->'permessi') x where x->>'nominativo'='PERSONA TEST UNO' and (x->>'ore_confermate')::numeric=6)
    or not exists(select 1 from jsonb_array_elements(r->'permessi') x where x->>'nominativo'='PERSONA TEST DUE' and (x->>'ore_confermate')::numeric=0)
    then raise exception 'ore mensili e zero confermato'; end if;
  if position('Nota da comunicare' in r->>'testo')=0 or position('[ANNULLATA]' in r->>'testo')=0 or position('non liquidate' in r->>'testo')=0 then raise exception 'testo incompleto'; end if;
  if (select voce from public.presenze where data='2026-12-01')<>'ferie' then raise exception 'presenze sovrascritte'; end if;
  if public.presenze_riepilogo_mese('2026-12-01') is distinct from r then raise exception 'riepilogo non deterministico'; end if;
  r2:=public.presenze_riepilogo_mese('2026-10-01');
  if (r2->>'ha_dati')::boolean or r2->>'testo'<>'' then raise exception 'mese vuoto'; end if;
  v_id:=public.presenze_invio_con_riepilogo('2026-12-01','email',r->>'testo');
  if (select riepilogo from public.presenze_invii where id=v_id) is distinct from r then raise exception 'snapshot diverso'; end if;
  select count(*) into n from public.presenze_invii;
  begin
    perform public.presenze_invio_con_riepilogo('2026-12-01','email','testo obsoleto');
  exception when others then errore:=true; end;
  if not errore or (select count(*) from public.presenze_invii)<>n then raise exception 'anteprima vecchia non annulla invio'; end if;
  update public.missioni set destinazione='Destinazione modificata' where id=1;
  if (select riepilogo from public.presenze_invii where id=v_id) is distinct from r then raise exception 'snapshot storico mutato'; end if;
  r2:=public.presenze_riepilogo_mese('2026-12-01');
  if r2 is not distinct from r then raise exception 'rettifica non propagata'; end if;
  v_id:=public.presenze_invio_registra('2026-12-01','altro','nota storica');
  if (select riepilogo from public.presenze_invii where id=v_id) is distinct from r2 then raise exception 'client precedente senza snapshot'; end if;
  if (select nota from public.presenze_invii where id=v_id)<>'nota storica' then raise exception 'nota storica perduta'; end if;
end $$;

-- Controlli negativi: autorizzazione, mese nullo, permessi non confermati.
do $$
declare errore boolean; n bigint;
begin
  select count(*) into n from public.presenze_invii;
  update public.permessi_mensili set ore_confermate=null where dipendente_id='00000000-0000-0000-0000-000000000002';
  errore:=false;
  begin perform public.presenze_invio_registra('2026-12-01'); exception when others then errore:=true; end;
  if not errore or (select count(*) from public.presenze_invii)<>n then raise exception 'permessi mancanti non bloccano'; end if;
  errore:=false;
  begin perform public.presenze_riepilogo_mese(null); exception when others then errore:=true; end;
  if not errore then raise exception 'mese nullo accettato'; end if;
  perform set_config('test.ammesso','no',false);
  errore:=false;
  begin perform public.presenze_riepilogo_mese('2026-12-01'); exception when others then errore:=true; end;
  if not errore then raise exception 'lettura non autorizzata'; end if;
  errore:=false;
  begin perform public.presenze_invio_registra('2026-12-01'); exception when others then errore:=true; end;
  if not errore then raise exception 'invio non autorizzato'; end if;
  errore:=false;
  begin perform public.presenze_invio_con_riepilogo('2026-12-01','email','testo'); exception when others then errore:=true; end;
  if not errore then raise exception 'nuovo invio non autorizzato'; end if;
end $$;
select 'Missioni, conflitti, ore, snapshot e autorizzazioni: verificati' as esito;
