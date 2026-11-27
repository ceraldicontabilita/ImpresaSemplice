-- 0620: copie doppie su Drive da mettere nel cestino, tenendo la copia collegata (titolare 22/11/2026: «cestina le copie doppie tenendo quella collegata»).
-- La copia collegata è la prima posizione del documento (documenti_posizioni, id più basso): è quella che le pagine aprono
-- (tutte le viste *_elenco usano «order by id limit 1»). Le altre posizioni dello stesso documento con lo stesso md5 sono copie doppie.
-- Si escludono le copie senza md5 o con md5 diverso, e quelle usate da altre tabelle (ricette, posta, p7m, rapporti, paghe, cedolini storici, cartelle da togliere).
-- La funzione del server «drive-copie» le mette nel cestino a gruppi, controllando in diretta su Drive; non cancella mai per sempre.
-- Nel database non si cancella niente: le righe di documenti_posizioni restano (nessuna vista le usa oltre la prima).
insert into public.albero_tabelle(tabella, ramo, ruolo, nota) values
  ('drive_copie_da_cestinare', 'Documenti e Drive', 'dati', 'Copie doppie su Drive (stesso md5) messe in coda per il cestino; la copia collegata resta')
on conflict (tabella) do nothing;
insert into public.albero_relazioni(da_tabella, da_colonna, a_tabella, a_colonna, protezione) values
  ('drive_copie_da_cestinare', 'documento_id', 'documenti', 'id', 'chiave esterna'),
  ('drive_copie_da_cestinare', 'drive_id', null, null, 'id esterno: non è un legame'),
  ('drive_copie_da_cestinare', 'tenuta_drive_id', null, null, 'id esterno: non è un legame')
on conflict do nothing;

create table if not exists public.drive_copie_da_cestinare (
  drive_id text primary key,
  documento_id uuid not null references public.documenti(id),
  tenuta_drive_id text not null,
  md5 text not null,
  creato_il timestamptz not null default now(),
  controllato_il timestamptz,
  cestinato_il timestamptz,
  esito text
);
alter table public.drive_copie_da_cestinare enable row level security;
create policy lettura_ammessi on public.drive_copie_da_cestinare for select using ((select public.ammesso()));
grant select on public.drive_copie_da_cestinare to authenticated;

create or replace function public.drive_copie_prepara() returns integer
language plpgsql security definer set search_path = public as $fn$
declare n integer;
begin
  with alt as (
    select drive_id from public.ricette_immagini where drive_id is not null
    union select drive_id from public.posta_allegati where drive_id is not null
    union select drive_id from public.p7m_estratti where drive_id is not null
    union select drive_id from public.rapporto_eventi where drive_id is not null
    union select prova_drive_id from public.paghe_pagamenti where prova_drive_id is not null
    union select file_drive_id from public.cedolini_storici_drive where file_drive_id is not null
    union select drive_id from public.cartelle_da_togliere),
  k as (select distinct on (documento_id) documento_id, id as kid, drive_id as kdrive, md5 as kmd5
          from public.documenti_posizioni order by documento_id, id)
  insert into public.drive_copie_da_cestinare(drive_id, documento_id, tenuta_drive_id, md5)
  select p.drive_id, p.documento_id, k.kdrive, p.md5
    from public.documenti_posizioni p join k on k.documento_id = p.documento_id and p.id <> k.kid
   where p.md5 is not null and p.md5 = k.kmd5 and p.drive_id <> k.kdrive
     and p.drive_id not in (select drive_id from alt)
     and not exists (select 1 from k k2 where k2.kdrive = p.drive_id)
  on conflict (drive_id) do nothing;
  get diagnostics n = row_count;
  return n;
end $fn$;

create or replace view public.drive_copie_stato with (security_invoker = true) as
select coalesce(esito, case when cestinato_il is not null then 'nel cestino' else 'in coda' end) as esito, count(*) as copie
  from public.drive_copie_da_cestinare group by 1;
grant select on public.drive_copie_stato to authenticated;

insert into public.fonti_dati(chiave, gruppo, dato, arriva_da, cartella_drive, si_legge_da, lavori, tabelle, viste, pagine, associazione)
values ('drive_copie_doppie', 'Documenti e Drive', 'Copie doppie su Drive',
  'Posizioni dello stesso documento (documenti_posizioni) con lo stesso md5: la prima è la copia collegata, le altre sono copie doppie.',
  'tutte (solo copie identiche)',
  'Contenuto: md5 uguale in database e, in diretta, su Drive (funzione drive-copie). Mai il nome del file.',
  array['drive-copie-cestina'],
  'drive_copie_da_cestinare, documenti_posizioni',
  'drive_copie_stato',
  'nessuna (stato in drive_copie_stato)',
  'La copia che resta è la posizione con id più basso del documento, quella che le pagine aprono. Una copia si cestina solo se la copia che resta esiste ancora su Drive con lo stesso md5.')
on conflict (chiave) do update set arriva_da = excluded.arriva_da, si_legge_da = excluded.si_legge_da, tabelle = excluded.tabelle,
  viste = excluded.viste, pagine = excluded.pagine, associazione = excluded.associazione, aggiornato_il = now();
