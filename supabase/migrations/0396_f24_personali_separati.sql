-- 0396: F24 intestati a persone separati dalle pagine dell'azienda (19/11/2026).
-- Titolare: «Sì, separali dalle pagine dell'azienda» (Michele e Antonietta Ceraldi). Già applicato sul database il 19/11/2026; questo file lo conserva.
-- Si può rieseguire. Nessuna riga cancellata: si segnano con personale = true e le viste dell'azienda le escludono. Nessuna parola di cancellazione.
-- Risultato: 8 versamenti e 53 modelli personali (50 Michele + 3 Antonietta) fuori dalle pagine; restano all'azienda 973 versamenti e 341 modelli.
create table if not exists public.f24_intestatari_personali (
  codice_fiscale text primary key, nome text not null, nota text, creato_il timestamptz not null default now()
);
alter table public.f24_intestatari_personali enable row level security;
do $p$ begin
  if not exists (select 1 from pg_policy where polrelid = 'public.f24_intestatari_personali'::regclass and polname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.f24_intestatari_personali for select using ((select public.ammesso()));
  end if;
end $p$;
insert into public.f24_intestatari_personali (codice_fiscale, nome, nota) values
  ('CRLMHL50R01F352F', 'CERALDI MICHELE', 'Titolare ok 19/11/2026: le sue cose vanno nei dati personali'),
  ('CRLNNT75M55F352C', 'CERALDI ANTONIETTA', 'Titolare ok 19/11/2026: F24 personali separati dall''azienda')
on conflict (codice_fiscale) do nothing;
alter table public.f24 add column if not exists personale boolean not null default false;
alter table public.f24_modelli add column if not exists personale boolean not null default false;
update public.f24 set personale = true where personale = false and codice_fiscale in (select codice_fiscale from public.f24_intestatari_personali);
update public.f24_modelli set personale = true where personale = false and codice_fiscale in (select codice_fiscale from public.f24_intestatari_personali);
create or replace function public.f24_segna_personale() returns trigger language plpgsql set search_path = '' as $f$
begin
  if new.codice_fiscale is not null and exists (select 1 from public.f24_intestatari_personali p where p.codice_fiscale = new.codice_fiscale) then new.personale := true; end if;
  return new;
end $f$;
drop trigger if exists f24_segna_personale on public.f24;
create trigger f24_segna_personale before insert on public.f24 for each row execute function public.f24_segna_personale();
drop trigger if exists f24_segna_personale on public.f24_modelli;
create trigger f24_segna_personale before insert on public.f24_modelli for each row execute function public.f24_segna_personale();
create or replace view public.f24_unici with (security_invoker = true) as
 select id, documento_id, protocollo, data_versamento, saldo, totale_debito, totale_credito, abi, cab, codice_fiscale, fonte, creato_il, modello, impronta
   from public.f24 f where not f.personale and not exists (select 1 from public.f24_copie c where c.f24_id = f.id);
create or replace view public.f24_righe_uniche with (security_invoker = true) as
 select r.f24_id, r.riga, r.sezione, r.ente, r.codice, r.riferimento, r.mese, r.anno, r.debito, r.credito, r.testo
   from public.f24_righe r where not exists (select 1 from public.f24_copie c where c.f24_id = r.f24_id) and not exists (select 1 from public.f24 f where f.id = r.f24_id and f.personale);
create or replace view public.f24_per_codice with (security_invoker = true) as
 select (extract(year from f.data_versamento))::integer as anno_versamento, r.sezione, r.codice, r.anno as anno_riferimento, count(*) as righe, sum(r.debito) as versato, sum(r.credito) as compensato
   from public.f24 f join public.f24_righe r on r.f24_id = f.id where not f.personale
  group by (extract(year from f.data_versamento))::integer, r.sezione, r.codice, r.anno;
create or replace view public.tributi_quietanze_per_codice with (security_invoker = true) as
 select r.codice, r.anno as anno_riferimento, r.sezione, count(distinct f.id) as quietanze, count(*) as righe, sum(r.debito) as versato, sum(r.credito) as compensato
   from public.f24 f join public.f24_righe r on r.f24_id = f.id where f.fonte like 'quietanza%' and not f.personale
  group by r.codice, r.anno, r.sezione;
create or replace view public.f24_cassetto_versamenti_riscontro with (security_invoker = true) as
 select v.indice, (v.totale_debito - v.totale_credito) as saldo_calcolato, f.data_versamento as data_archivio, f.protocollo as protocollo_archivio
   from public.f24_cassetto_versamenti v left join public.f24 f on extract(year from f.data_versamento) = (v.anno_acquisizione)::numeric and f.saldo = (v.totale_debito - v.totale_credito) and not f.personale;
create or replace view public.f24_elenco with (security_invoker = true) as
 select f.id, f.data_versamento, f.protocollo, f.modello, f.saldo, f.totale_debito, f.totale_credito, f.abi, f.cab,
        case when f.fonte like 'F24 allo sportello%' then 'sportello' else 'telematico' end as canale,
        (select count(*) from public.f24_righe r where r.f24_id = f.id) as righe,
        (select string_agg(distinct r.sezione, ', ') from public.f24_righe r where r.f24_id = f.id) as sezioni,
        d.nome_file,
        (select p.drive_id from public.documenti_posizioni p where p.documento_id = f.documento_id order by p.id limit 1) as drive_id
   from public.f24 f join public.documenti d on d.id = f.documento_id where not f.personale;
