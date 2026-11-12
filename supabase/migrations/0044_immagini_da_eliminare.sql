-- Immagini (JPEG, PNG, TIFF…) su tutto il Drive visto dal gestionale: vanno in «Copie da eliminare/Immagini»
-- (decisione del titolare, 12/11/2026). Il gestionale non le cancella e non le legge: le sposta e le elenca qui.
-- Prima il gestionale vedeva solo PDF e XML. Controllato prima: nessuna pagina usa immagini su Drive
-- (prodotti.foto_url è vuoto). Un giro completo del Drive, poi uno all'ora per le immagini nuove.
create table public.drive_immagini (
  drive_id text primary key,
  nome text,
  mime text,
  dimensione bigint,
  parent_id text,              -- la cartella dove stava prima dello spostamento
  visto_il timestamptz not null default now(),
  spostato_in text,
  spostato_il timestamptz,
  errore text
);
alter table public.drive_immagini enable row level security;
create policy lettura_ammessi on public.drive_immagini for select to authenticated using ((select public.ammesso()));
revoke all on public.drive_immagini from anon;
revoke insert, update, delete, truncate on public.drive_immagini from authenticated;
grant select on public.drive_immagini to authenticated;

select cron.schedule('ordina-immagini', '*/2 * * * *', $$select public.avvia_ordina('immagini', 1)
  where exists (select 1 from public.impostazioni where chiave = 'drive_immagini_token')
     or not exists (select 1 from public.impostazioni where chiave = 'drive_immagini_ultimo_giro' and valore::timestamptz > now() - interval '1 hour')$$);
