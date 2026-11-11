-- Cartella ImpresaSemplice su Drive (del titolare, condivisa in modifica al gestionale).
-- Un file si sposta li' solo DOPO essere entrato nel database (letto o conservato).
-- Niente si cancella: le copie vanno in «Copie da eliminare» e le cancella il titolare.
-- Stato finale delle migrazioni ordinamento_drive_impresasemplice, drive_da_spostare_tentativi,
-- cartelle_del_titolare (applicate su Supabase il 2026-11-11).

insert into public.impostazioni(chiave, valore) values
 ('radice_impresasemplice', '1rRWeRQnrHSiu1hVFtFCF_Jn_hVa1iw1G'),
 ('cartella_da_leggere', '1txK2Iwzk3M5ViYXKs6IrV8LVPWjaApzb'),
 ('email_titolare_drive', 'ceraldicontabilita@gmail.com')
on conflict (chiave) do update set valore = excluded.valore;

-- Cartelle create dal titolare (una cartella che manca la crea il gestionale e la condivide al titolare).
create table public.cartelle_drive (
  percorso text primary key,
  drive_id text not null unique,
  creata_il timestamptz not null default now()
);
alter table public.cartelle_drive enable row level security;
insert into public.cartelle_drive(percorso, drive_id) values
 ('', '1rRWeRQnrHSiu1hVFtFCF_Jn_hVa1iw1G'),
 ('00 DA LEGGERE', '1txK2Iwzk3M5ViYXKs6IrV8LVPWjaApzb'),
 ('Fatture ricevute', '1IGgCbyAM6MyUMnzdvW8PkGh5zM7ZBzp8'),
 ('Fatture emesse', '1rlmmsC_8xjQH2pNldngzYBbLVu286Zoj'),
 ('Corrispettivi', '1gcnQDxxzyOAoXGgJho23KPIcQ_fXW6VV'),
 ('Estratti conto', '1AIp_84Cky4u7rbBY4JGdqMbs8sLCpMIZ'),
 ('Conservati da classificare', '1gYlU1XqxAzxmHlzIB0-AM3OCsupGWXWU'),
 ('Copie da eliminare', '1D5JFET24u0d4K71pjFAR0NTTOqBj5LgH'),
 ('Fatture ricevute/2019','15Q8ehlG4FsYI8YGQecIJjv9BEnGHXOfs'), ('Fatture ricevute/2020','190HIT-7DL1bhgd36ehTdR5lpYZqnSXfZ'),
 ('Fatture ricevute/2021','1ZREZK8_wdFgsrwiMSOqH9cTWNsdRRJtY'), ('Fatture ricevute/2022','1L2CmK6of6vzV52D0QBtvoVtWAxlq4LBH'),
 ('Fatture ricevute/2023','1QXnYUPFhYnYwepRYTHutK0SrPOIwdXaB'), ('Fatture ricevute/2024','1l4-we9TkzMdubeJECWVsqxJzgp9tQssX'),
 ('Fatture ricevute/2025','1g7vBp49bJ9rSPnz6cYc3Ea3ZD9YfsCjb'), ('Fatture ricevute/2026','18JTB5Rj-L16EFdM2B_vdK8tZ4Ec4ThAj'),
 ('Fatture emesse/2019','1FNMxPeQCmGBZ0qkcA-TqGsquNKS0gSLw'), ('Fatture emesse/2020','11JeXF433wrXUMI5ujEwQ7uPpY86x-wgW'),
 ('Fatture emesse/2021','1p3o3hMGiXLHJuItmUwlnewX1Snqg9LMU'), ('Fatture emesse/2022','1lytEeSeT9-63jcfvPtveDkFXqf1KqC-r'),
 ('Fatture emesse/2023','14cFUAIOITxRREpAA8yYFXYZyhDHg_zLP'), ('Fatture emesse/2024','1ElBmmYH0BPIatZ3GKrHXIsN0bZd_BzW4'),
 ('Fatture emesse/2025','1I8jJcL245fZestRRdNWZp8CpFNf_jfGS'), ('Fatture emesse/2026','1HORX-DT4Yn3PUTJin9dY_P4jBD_dreLn'),
 ('Corrispettivi/2023','1O8Cazx26Tvb57w2UJYpGA_TxS0KuJEWP'), ('Corrispettivi/2024','172kAoUhdRbLiKwHagzUI6wksDCbA8Hlf'),
 ('Corrispettivi/2025','1NKNrXSbQMlcLNXZIwM1I1UFfcI9y_AqA'), ('Corrispettivi/2026','1QFVJMpKIKZdtXduIKBuCffhZfNoBnIVZ'),
 ('Conservati da classificare/XML','15RhDLoLPX-hUU1CZ2YsKNJNKgGMqhVGX'), ('Conservati da classificare/PDF','1qY9uk4dZEAzpsTuAOdW1GFTjCBqCV_ZJ'),
 ('Conservati da classificare/Estratti che non quadrano','1QTOssPbXRW57iKC3D07H-LRTd4dUNl10'),
 ('Conservati da classificare/Corrispettivi non letti','1jpygitAAP5TySSc7XPL3FzMGHR8vP5Hv'),
 ('Copie da eliminare/Copie identiche','1-T47-QqHlsJ8wCw0J_Ilj1pERVO6Cpsq'),
 ('Copie da eliminare/Stesso documento, file diverso','1WO4hwvVCCQZtFjMMcwAG95kWgFrJViCK'),
 ('Estratti conto/Banco BPM 5462','1HOype1w8Ef5QzcsLLT0AeKZp-6Lc4ygh'), ('Estratti conto/Banco BPM 5627','1D3-F-_eoONXy2J_lRpoQUUctmeFXf5rG'),
 ('Estratti conto/BNL 3192','1je9wOoJBKqTWPoJzMnzKzIQeOSRaCf7E');

-- Cartelle create dal gestionale nella prova: vanno nel cestino solo quando sono vuote.
create table public.cartelle_da_togliere (drive_id text primary key, motivo text, tolta_il timestamptz);
alter table public.cartelle_da_togliere enable row level security;

alter table public.drive_file add column spostato_in text, add column spostato_il timestamptz,
  add column errore_spostamento text, add column tentativi_spostamento integer not null default 0;
alter table public.drive_pdf add column spostato_in text, add column spostato_il timestamptz,
  add column errore_spostamento text, add column tentativi_spostamento integer not null default 0;

-- Altri file messi in 00 DA LEGGERE (immagini, fogli...): registrati, restano li' finche' non c'e' un lettore.
create table public.drive_altri (
  drive_id text primary key,
  nome text not null,
  mime text,
  dimensione bigint,
  visto_il timestamptz not null default now()
);
alter table public.drive_altri enable row level security;
create policy lettura_ammessi on public.drive_altri for select to authenticated using ((select public.ammesso()));
revoke insert, update, delete, truncate on public.drive_altri from anon, authenticated;

-- Dove va ogni file gia' entrato nel database.
create view public.drive_da_spostare as
with f as (
  select 'xml' as coda, drive_id, nome, esito, tentativi_spostamento from public.drive_file
  where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
  union all
  select 'pdf', drive_id, nome, esito, tentativi_spostamento from public.drive_pdf
  where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
), d as (
  select f.*, doc.id as documento_id, doc.tipo, doc.esito_lettura,
         (select min(p2.id) from public.documenti_posizioni p2 where p2.documento_id = doc.id) = p.id as originale
  from f
  join public.documenti_posizioni p on p.drive_id = f.drive_id
  join public.documenti doc on doc.id = p.documento_id
)
select coda, drive_id, nome, documento_id,
  case
    when esito in ('copia', 'gia_presente') or not originale then 'Copie da eliminare/Copie identiche'
    when esito_lettura = 'scartato' then 'Copie da eliminare/Stesso documento, file diverso'
    when esito_lettura = 'letto' and tipo = 'fattura_xml' then
      (select case when min(fa.verso) = 'emessa' then 'Fatture emesse/' else 'Fatture ricevute/' end || extract(year from min(fa.data))::int
       from public.fatture fa where fa.documento_id = d.documento_id)
    when esito_lettura = 'letto' and tipo = 'corrispettivo_xml' then
      (select 'Corrispettivi/' || extract(year from c.data)::int from public.corrispettivi c where c.documento_id = d.documento_id)
    when esito_lettura = 'letto' and tipo = 'estratto_conto' then
      (select 'Estratti conto/' || min(co.banca) || ' ' || right(min(co.iban), 4)
       from public.estratti e join public.conti co on co.id = e.conto_id where e.documento_id = d.documento_id)
    when esito_lettura = 'conservato' and tipo = 'estratto_conto' then 'Conservati da classificare/Estratti che non quadrano'
    when esito_lettura = 'conservato' and tipo = 'corrispettivo_xml' then 'Conservati da classificare/Corrispettivi non letti'
    when esito_lettura = 'conservato' and coda = 'xml' then 'Conservati da classificare/XML'
    when esito_lettura = 'conservato' then 'Conservati da classificare/PDF'
  end as destinazione,
  tentativi_spostamento
from d;
revoke all on public.drive_da_spostare from anon, authenticated;

create function public.avvia_ordina(p_azione text, p_limite integer default 60) returns bigint
language plpgsql security definer set search_path = ''
as $$
declare v_chiave text; v_id bigint;
begin
  select valore into strict v_chiave from public.impostazioni where chiave = 'chiave_giro';
  select net.http_post(
    url := 'https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/drive-ordina',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-chiave', v_chiave),
    body := jsonb_build_object('azione', p_azione, 'limite', p_limite),
    timeout_milliseconds := 120000
  ) into v_id;
  return v_id;
end $$;
revoke execute on function public.avvia_ordina(text, integer) from public, anon, authenticated;

-- Giri automatici.
select cron.schedule('ordina-sposta', '* * * * *',
  $$select public.avvia_ordina('sposta', 150) where exists (select 1 from public.drive_da_spostare)$$);
select cron.schedule('ordina-nuovi', '*/5 * * * *', $$select public.avvia_ordina('nuovi', 1)$$);
select cron.schedule('ordina-pulizia', '17 * * * *',
  $$select public.avvia_ordina('togli_cartelle', 1) where exists (select 1 from public.cartelle_da_togliere where tolta_il is null)$$);
