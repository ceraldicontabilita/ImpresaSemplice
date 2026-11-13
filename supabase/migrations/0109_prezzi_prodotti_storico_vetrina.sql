-- Prezzi dei prodotti modificabili da qualunque pagina del gestionale con un solo scrittore (Menu, Lotti, Cassa, Carta, Offerte usano la stessa funzione).
-- Regole del vecchio gestionale: due prezzi distinti (banco e tavolo); un prezzo non deciso resta non deciso (vuoto), mai copiato dall'altro e mai zero;
-- ogni modifica resta nello storico (prima, dopo, chi, quando); la conferma si legge dal database dopo il salvataggio.
create table if not exists public.prodotti_prezzi_storico (
  id bigserial primary key,
  prodotto_id bigint not null references public.prodotti (id),
  banco_prima numeric(10,2),
  banco_dopo numeric(10,2),
  tavolo_prima numeric(10,2),
  tavolo_dopo numeric(10,2),
  utente text,
  creato_il timestamptz not null default now()
);
create index if not exists prodotti_prezzi_storico_prodotto on public.prodotti_prezzi_storico (prodotto_id, creato_il desc);
alter table public.prodotti_prezzi_storico enable row level security;
create policy lettura_ammessi on public.prodotti_prezzi_storico for select to authenticated using (public.ammesso());
revoke all on public.prodotti_prezzi_storico from anon;
grant select on public.prodotti_prezzi_storico to authenticated;

-- p_banco / p_tavolo: null o 0 = prezzo non deciso (vuoto). Si salvano solo i prezzi che cambiano.
create or replace function public.prodotto_prezzi_salva(p_id bigint, p_banco numeric, p_tavolo numeric) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare p public.prodotti%rowtype; v_b numeric; v_t numeric;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  v_b := case when p_banco is null or p_banco = 0 then null else p_banco end;
  v_t := case when p_tavolo is null or p_tavolo = 0 then null else p_tavolo end;
  if (v_b is not null and (v_b < 0 or v_b > 10000 or v_b <> round(v_b, 2))) or (v_t is not null and (v_t < 0 or v_t > 10000 or v_t <> round(v_t, 2))) then
    raise exception 'prezzo non valido: da 0,01 a 10.000 euro, al centesimo';
  end if;
  select * into p from public.prodotti where id = p_id for update;
  if not found then raise exception 'prodotto inesistente'; end if;
  if p.prezzo_banco is not distinct from v_b and p.prezzo_tavolo is not distinct from v_t then
    return jsonb_build_object('id', p.id, 'prezzo_banco', p.prezzo_banco, 'prezzo_tavolo', p.prezzo_tavolo, 'modificato', false);
  end if;
  update public.prodotti set prezzo_banco = v_b, prezzo_tavolo = v_t, aggiornato_il = now() where id = p_id;
  insert into public.prodotti_prezzi_storico (prodotto_id, banco_prima, banco_dopo, tavolo_prima, tavolo_dopo, utente)
  values (p_id, p.prezzo_banco, v_b, p.prezzo_tavolo, v_t, coalesce(auth.jwt()->>'email', 'sistema'));
  return jsonb_build_object('id', p_id, 'prezzo_banco', v_b, 'prezzo_tavolo', v_t, 'modificato', true);
end $$;
revoke all on function public.prodotto_prezzi_salva(bigint, numeric, numeric) from public, anon;
grant execute on function public.prodotto_prezzi_salva(bigint, numeric, numeric) to authenticated;

-- Vetrina del Menu (Lotti › «In menu»): per ogni prodotto cosa manca, con un testo per ogni problema.
create or replace view public.menu_vetrina with (security_invoker = true) as
  select p.id, p.codice, p.nome, p.origine, c.nome as categoria, p.prezzo_banco, p.prezzo_tavolo, p.visibilita, p.bb,
         (p.prezzo_banco is null and p.prezzo_tavolo is null) as senza_prezzo,
         (p.prezzo_banco is not null and p.prezzo_tavolo is null) as manca_tavolo,
         (p.prezzo_banco is null and p.prezzo_tavolo is not null) as manca_banco,
         (p.descrizione is null or btrim(p.descrizione) = '') as senza_descrizione,
         (p.foto_url is null or btrim(p.foto_url) = '') as senza_foto,
         not p.allergeni_confermati as allergeni_da_confermare,
         p.aggiornato_il
  from public.prodotti p left join public.menu_categorie c on c.id = p.categoria_id;
grant select on public.menu_vetrina to authenticated;
revoke all on public.menu_vetrina from anon;
