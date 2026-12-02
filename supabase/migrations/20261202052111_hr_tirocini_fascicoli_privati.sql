insert into public.albero_tabelle(tabella,ramo,ruolo) values ('hr_tirocini','Personale','dati'),('hr_tirocini_accessi','Personale','dati'),('hr_tirocini_allegati','Personale','legame');
insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione) values
 ('hr_tirocini','dipendente_id','dipendenti','id','chiave esterna'),
 ('hr_tirocini_allegati','tirocinio_id','hr_tirocini','id','chiave esterna'),
 ('hr_tirocini_allegati','documento_id','documenti','id','chiave esterna'),
 ('hr_tirocini_allegati','gmail_id',null,null,'id esterno: non è un legame');
create table public.hr_tirocini_accessi (email text primary key check(email=lower(email)));
alter table public.hr_tirocini_accessi enable row level security;
revoke all on public.hr_tirocini_accessi from public, anon, authenticated;
create function public.hr_tirocini_ammesso() returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.hr_tirocini_accessi where email=lower(auth.jwt()->>'email')) and auth.uid() is not null
$$;
revoke all on function public.hr_tirocini_ammesso() from public,anon;
grant execute on function public.hr_tirocini_ammesso() to authenticated;
create table public.hr_tirocini (
 id uuid primary key default gen_random_uuid(), dipendente_id uuid not null references public.dipendenti(id),
 inizio date not null, fine date, promotore text, tutor_azienda text, tutor_promotore text,
 unique(dipendente_id,inizio), check(fine is null or fine>=inizio)
);
create table public.hr_tirocini_allegati (
 id uuid primary key default gen_random_uuid(), tirocinio_id uuid not null references public.hr_tirocini(id),
 tipo text not null check(tipo in ('pfi','convenzione','protocollo','privacy_azienda','privacy_persona','unilav','pagina','registro','dossier','questionario')),
 nome text not null, bucket text not null, percorso text not null, documento_id uuid references public.documenti(id),
 gmail_id text check(gmail_id ~ '^[0-9a-f]{12,32}$'), stato text not null default 'da verificare' check(stato in ('da verificare','modello vuoto','precompilato','compilato')),
 firma text not null default 'da verificare' check(firma in ('da verificare','da firmare','firmato verificato','non richiesta')),
 unique(tirocinio_id,tipo,bucket,percorso),
 check((bucket='archivio-originali' and documento_id is not null and percorso ~ '^altri/[0-9a-f]{64}\.(pdf|docx)$') or
 (bucket='hr-tirocini' and percorso ~ '^[0-9a-f]{64}\.(pdf|docx)$'))
);
alter table public.hr_tirocini enable row level security;
alter table public.hr_tirocini_allegati enable row level security;
revoke all on public.hr_tirocini,public.hr_tirocini_allegati from public,anon,authenticated;
grant select,insert,update on public.hr_tirocini to authenticated;
grant select,insert,update(stato,firma) on public.hr_tirocini_allegati to authenticated;
create policy hr_tirocini_operativi on public.hr_tirocini to authenticated using ((select public.hr_tirocini_ammesso())) with check ((select public.hr_tirocini_ammesso()));
create policy hr_allegati_lettura on public.hr_tirocini_allegati for select to authenticated using ((select public.hr_tirocini_ammesso()));
create policy hr_allegati_stati on public.hr_tirocini_allegati for update to authenticated using ((select public.hr_tirocini_ammesso())) with check ((select public.hr_tirocini_ammesso()));
create policy hr_allegati_nuovi on public.hr_tirocini_allegati for insert to authenticated with check ((select public.hr_tirocini_ammesso()) and bucket='hr-tirocini' and exists(select 1 from storage.objects o where o.bucket_id=bucket and o.name=percorso));
create index hr_tirocini_originale on public.hr_tirocini_allegati(bucket,percorso);
create function public.hr_originale_riservato(b text,p text) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.hr_tirocini_allegati where bucket=b and percorso=p)
$$;
revoke all on function public.hr_originale_riservato(text,text) from public;
grant execute on function public.hr_originale_riservato(text,text) to authenticated,anon;
create policy hr_originali_riservati on storage.objects as restrictive for select to authenticated using (
 bucket_id <> 'archivio-originali' or not public.hr_originale_riservato(bucket_id,name) or (select public.hr_tirocini_ammesso()));
create policy hr_originali_anon on storage.objects as restrictive for select to anon using (bucket_id not in ('archivio-originali','hr-tirocini'));
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values ('hr-tirocini','hr-tirocini',false,20000000,array['application/pdf','application/vnd.openxmlformats-officedocument.wordprocessingml.document']);
create policy hr_storage_lettura on storage.objects for select to authenticated using (
 (select public.hr_tirocini_ammesso()) and (bucket_id='hr-tirocini' or (bucket_id='archivio-originali' and public.hr_originale_riservato(bucket_id,name))));
create policy hr_storage_inserimento on storage.objects for insert to authenticated with check ((select public.hr_tirocini_ammesso()) and bucket_id='hr-tirocini' and name ~ '^[0-9a-f]{64}\.(pdf|docx)$');
create function public.hr_tirocini_persone() returns table(id uuid,nominativo text) language sql stable security definer set search_path='' as $$
 select d.id,d.nominativo from public.dipendenti d where public.hr_tirocini_ammesso() order by d.nominativo
$$;
revoke all on function public.hr_tirocini_persone() from public,anon;
grant execute on function public.hr_tirocini_persone() to authenticated;
