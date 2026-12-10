-- Note per mese: il titolare spiega un mese (chiuso, mancano le chiusure, altro) e la spiegazione resta nel gestionale.
insert into public.albero_tabelle(tabella, ramo, ruolo, nota) values ('mesi_note', 'Corrispettivi', 'dati', 'Spiegazioni del titolare per mese: chiuso, mancano le chiusure, altro. Persistono e si leggono in Analitiche.') on conflict (tabella) do nothing;
create table if not exists public.mesi_note (
  mese text primary key check (mese ~ '^\d{4}-\d{2}$'),
  stato text not null check (stato in ('chiuso','mancano_chiusure','altro')),
  nota text,
  aggiornato_il timestamptz not null default now(),
  aggiornato_da text
);
alter table public.mesi_note enable row level security;
drop policy if exists lettura_ammessi on public.mesi_note;
create policy lettura_ammessi on public.mesi_note for select to authenticated using (public.ammesso());
grant select on public.mesi_note to authenticated;
create or replace function public.mese_nota_salva(p_mese text, p_stato text, p_nota text)
returns void language plpgsql security definer set search_path = '' as $f$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  if p_stato is null or p_stato = '' then
    delete from public.mesi_note where mese = p_mese;
  else
    insert into public.mesi_note(mese, stato, nota, aggiornato_il, aggiornato_da)
    values (p_mese, p_stato, nullif(btrim(p_nota), ''), now(), auth.jwt()->>'email')
    on conflict (mese) do update set stato = excluded.stato, nota = excluded.nota, aggiornato_il = now(), aggiornato_da = excluded.aggiornato_da;
  end if;
end $f$;
grant execute on function public.mese_nota_salva(text, text, text) to authenticated;
