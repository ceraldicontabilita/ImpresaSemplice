-- 0567: lista dei mittenti da scartare dalla posta a parole chiave (titolare, 21/11/2026: «crea una lista dei mittenti da scartare e la ricerca si accorcia»).
-- Un indirizzo intero (noreply@sito.it) oppure un dominio (sito.it). La ricerca Gmail li esclude (-from:...). Un mittente non si cancella: si spegne (attivo = false).
create table if not exists public.posta_mittenti_scartati (
  id bigserial primary key,
  mittente text not null unique,
  motivo text,
  attivo boolean not null default true,
  creato_il timestamptz not null default now()
);
alter table public.posta_mittenti_scartati enable row level security;
create policy lettura_ammessi on public.posta_mittenti_scartati for select to authenticated using ((select public.ammesso()));
create policy scarti_scrittura on public.posta_mittenti_scartati for insert to authenticated with check ((select public.ammesso()));
create policy scarti_modifica on public.posta_mittenti_scartati for update to authenticated using ((select public.ammesso())) with check ((select public.ammesso()));
grant select, insert, update on public.posta_mittenti_scartati to authenticated;
grant usage on sequence public.posta_mittenti_scartati_id_seq to authenticated;
