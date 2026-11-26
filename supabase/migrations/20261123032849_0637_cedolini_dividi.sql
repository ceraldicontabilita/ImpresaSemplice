insert into public.albero_tabelle(tabella, ramo, ruolo, nota)
values ('documenti_parti', 'Documenti e Drive', 'legame', 'un PDF con più dipendenti diviso in un PDF per dipendente e mese (cedolini-dividi)')
on conflict (tabella) do nothing;
insert into public.albero_relazioni(da_tabella, da_colonna, a_tabella, a_colonna, protezione, nota) values
  ('documenti_parti', 'documento_id', 'documenti', 'id', 'chiave esterna', 'il PDF originale con più dipendenti'),
  ('documenti_parti', 'parte_id', 'documenti', 'id', 'chiave esterna', 'il PDF di un solo dipendente ricavato dall''originale')
on conflict do nothing;

create table if not exists public.documenti_parti (
  id bigint generated always as identity primary key,
  documento_id uuid not null references public.documenti(id),
  parte_id uuid not null references public.documenti(id),
  pagine int[] not null,
  creato_il timestamptz not null default now(),
  unique (documento_id, parte_id)
);
alter table public.documenti_parti enable row level security;
comment on table public.documenti_parti is 'PDF originale con più dipendenti -> PDF di un dipendente (pagine dell''originale, da 1). Scrive cedolini-dividi.';

create or replace view public.cedolini_da_dividere with (security_invoker = true) as
select d.id as documento_id, p.drive_id, d.nome_file, length(t.testo) as lunghezza
from public.documenti d
join public.documenti_testo t on t.documento_id = d.id
join lateral (select drive_id from public.documenti_posizioni x where x.documento_id = d.id order by x.drive_id limit 1) p on true
where left(t.testo, 400) ~* 'LIBRO UNICO DEL LAVORO|BOLLO ISTITUTO|Autorizzazione numerazione unitaria'
  and t.testo !~ 'ZUCCHETTI'
  and coalesce(d.esito_lettura, '') <> 'scartato'
  and coalesce(d.motivo, '') not like 'diviso in %'
  and coalesce(d.motivo, '') not like 'non diviso:%'
  and not exists (select 1 from public.cedolini c where c.documento_id = d.id)
  and not exists (select 1 from public.documenti_parti q where q.documento_id = d.id)
  and (select count(distinct x[1]) from regexp_matches(t.testo, '([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])', 'g') x) > 1;

insert into public.fonti_dati (chiave, gruppo, dato, arriva_da, cartella_drive, si_legge_da, lavori, tabelle, viste, pagine, associazione, aggiornato_il)
values ('cedolini_divisi', 'Personale', 'Cedolini ricavati dai PDF con più dipendenti',
  'PDF di cedolini con più dipendenti (Libro Unico dei consulenti fino al 2022) già nel gestionale',
  '00 DA LEGGERE (poi 05 Personale/Cedolini paga storici o Cedolini/…)',
  'Contenuto: il testo letto si divide alle intestazioni di pagina; un solo codice fiscale per pagina; pagine raggruppate per codice fiscale e periodo; numero di pagine controllato sul PDF. Mai il nome del file.',
  array['cedolini-dividi'], 'documenti_parti, documenti, documenti_testo, documenti_posizioni, cedolini', 'cedolini_da_dividere',
  'Portale del dipendente (Cedolini), Anagrafica › fascicolo',
  'documenti_parti.documento_id = originale, parte_id = PDF del dipendente; cedolini.documento_id = parte_id; il dipendente per codice fiscale (cedolini)', now())
on conflict (chiave) do update set arriva_da = excluded.arriva_da, cartella_drive = excluded.cartella_drive, si_legge_da = excluded.si_legge_da,
  lavori = excluded.lavori, tabelle = excluded.tabelle, viste = excluded.viste, associazione = excluded.associazione, aggiornato_il = now();
