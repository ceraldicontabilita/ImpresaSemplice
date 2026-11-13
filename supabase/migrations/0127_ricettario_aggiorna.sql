-- Aggiornamento delle ricette importate dal Ricettario con il salvataggio del 13/11/2026 (35 ricette modificate dal titolare).
-- Prima di sostituire gli ingredienti di una ricetta si salva una copia in ricettario_backup (ricetta, ingredienti e sotto-ricette); si tocca solo
-- una ricetta di origine «ricettario» che nessuna produzione ha ancora usato. Il file con i dati è stato pubblicato per pochi minuti e rimosso.
create table if not exists public.ricettario_backup (
  id         bigserial primary key,
  ricetta_id uuid not null,
  salvato_il timestamptz not null default now(),
  motivo     text not null,
  dati       jsonb not null
);
alter table public.ricettario_backup enable row level security;
create policy lettura_ammessi on public.ricettario_backup for select to authenticated using (public.ammesso());
revoke all on public.ricettario_backup from anon;
grant select on public.ricettario_backup to authenticated;
-- La funzione ricettario_aggiorna(jsonb) è nel database (stessa struttura di ricettario_importa, con backup e sostituzione degli ingredienti importati).
