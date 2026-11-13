-- Lotti › Etichette (regole del vecchio gestionale, «Ricette e produzione»): la stampa riguarda solo produzioni registrate ed è distinta dalla ristampa;
-- le produzioni destinate «Al banco» non generano etichette; un'etichetta conserva la quantità prodotta. Ogni stampa si registra (chi, quando, quante copie).
create table if not exists public.etichette_stampe (
  id            bigserial primary key,
  produzione_id bigint not null references public.produzioni (id),
  tipo          text not null check (tipo in ('stampa','ristampa')),
  copie         integer not null check (copie between 1 and 100),
  operatore     text,
  stampata_il   timestamptz not null default now()
);
create index if not exists etichette_stampe_produzione on public.etichette_stampe (produzione_id);
alter table public.etichette_stampe enable row level security;
create policy lettura_ammessi on public.etichette_stampe for select to authenticated using (public.ammesso());
revoke all on public.etichette_stampe from anon;
grant select on public.etichette_stampe to authenticated;

create or replace function public.etichetta_registra(p_produzione bigint, p_copie integer default 1) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_p public.produzioni; v_tipo text; v_id bigint;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_copie is null or p_copie < 1 or p_copie > 100 then raise exception 'le copie vanno da 1 a 100'; end if;
  select * into v_p from public.produzioni where id = p_produzione;
  if not found then raise exception 'produzione inesistente'; end if;
  if v_p.stato <> 'registrata' then raise exception 'la produzione è annullata: nessuna etichetta'; end if;
  if v_p.destinazione = 'banco' then raise exception 'la destinazione «Al banco» non ha etichetta'; end if;
  v_tipo := case when exists (select 1 from public.etichette_stampe where produzione_id = p_produzione) then 'ristampa' else 'stampa' end;
  insert into public.etichette_stampe (produzione_id, tipo, copie, operatore)
  values (p_produzione, v_tipo, p_copie, coalesce(auth.jwt()->>'email', 'sistema')) returning id into v_id;
  return jsonb_build_object('id', v_id, 'tipo', v_tipo, 'lotto', v_p.lotto_codice);
end $$;
revoke all on function public.etichetta_registra(bigint, integer) from public, anon;
grant execute on function public.etichetta_registra(bigint, integer) to authenticated;
