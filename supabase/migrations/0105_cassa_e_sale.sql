-- Menu › Cassa e sale (regole del vecchio gestionale, §8 e routes ordini/sale):
--  • vendita al banco = prezzo BANCO del prodotto del Menu, sostituito sempre dal database; senza prezzo banco la vendita è bloccata con avviso, mai un prezzo di ripiego;
--  • ordini di una sala = prezzo TAVOLO (mai copiato dal banco); sala con ordini non abilitati = rifiutato; coperto a parte per sala;
--  • stato: nuovo → in corso → pronto → completato; annullato solo con motivo; ogni cambio di stato resta nello storico; nulla si cancella;
--  • stesso comando (request_id) = stessa risposta, nessun doppione; il prezzo di ogni riga resta quello del momento;
--  • gli ordini sono operativi: lo scontrino fiscale lo emette il registratore telematico, non questa pagina.
create table if not exists public.menu_sale (
  id uuid primary key default gen_random_uuid(),
  nome text not null check (btrim(nome) <> ''),
  ordini_abilitati boolean not null default true,
  coperto_attivo boolean not null default false,
  coperto_importo numeric(8,2) not null default 0 check (coperto_importo >= 0),
  creato_il timestamptz not null default now(),
  aggiornato_il timestamptz not null default now()
);
create unique index if not exists menu_sale_nome_unico on public.menu_sale (lower(btrim(nome)));

create table if not exists public.menu_ordini (
  id bigserial primary key,
  request_id uuid unique,
  numero_giorno integer not null,
  giorno date not null default ((now() at time zone 'Europe/Rome')::date),
  fonte text not null default 'cassa' check (fonte in ('cassa','cliente')),
  sala_id uuid references public.menu_sale (id),
  tavolo text,
  cliente text,
  nota text,
  coperti integer check (coperti is null or coperti >= 0),
  stato text not null default 'nuovo' check (stato in ('nuovo','in_corso','pronto','completato','annullato')),
  pagato boolean not null default false,
  metodo_pagamento text check (metodo_pagamento in ('contanti','pos','satispay','paypal','altro')),
  totale numeric(12,2) not null check (totale >= 0),
  annullato_motivo text,
  creato_il timestamptz not null default now(),
  aggiornato_il timestamptz not null default now(),
  check ((stato = 'annullato') = (annullato_motivo is not null)),
  check (not pagato or metodo_pagamento is not null)
);
create index if not exists menu_ordini_giorno on public.menu_ordini (giorno, stato);

create table if not exists public.menu_ordini_righe (
  id bigserial primary key,
  ordine_id bigint not null references public.menu_ordini (id),
  prodotto_id bigint references public.prodotti (id),
  nome text not null,
  prezzo numeric(10,2) not null check (prezzo >= 0),
  quantita integer not null check (quantita > 0),
  nota text
);
create index if not exists menu_ordini_righe_ordine on public.menu_ordini_righe (ordine_id);

create table if not exists public.menu_ordini_storico (
  id bigserial primary key,
  ordine_id bigint not null references public.menu_ordini (id),
  da text,
  a text not null,
  motivo text,
  utente text,
  creato_il timestamptz not null default now()
);

alter table public.menu_sale enable row level security;
alter table public.menu_ordini enable row level security;
alter table public.menu_ordini_righe enable row level security;
alter table public.menu_ordini_storico enable row level security;
create policy lettura_ammessi on public.menu_sale for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.menu_ordini for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.menu_ordini_righe for select to authenticated using (public.ammesso());
create policy lettura_ammessi on public.menu_ordini_storico for select to authenticated using (public.ammesso());
revoke all on public.menu_sale, public.menu_ordini, public.menu_ordini_righe, public.menu_ordini_storico from anon;
grant select on public.menu_sale, public.menu_ordini, public.menu_ordini_righe, public.menu_ordini_storico to authenticated;

create or replace function public.sala_salva(p_id uuid, p_nome text, p_abilitata boolean, p_coperto_attivo boolean, p_coperto_importo numeric) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_id uuid := p_id;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if btrim(coalesce(p_nome, '')) = '' then raise exception 'il nome della sala non può essere vuoto'; end if;
  if coalesce(p_coperto_importo, 0) < 0 then raise exception 'il coperto non può essere negativo'; end if;
  if v_id is null then
    insert into public.menu_sale (nome, ordini_abilitati, coperto_attivo, coperto_importo)
    values (btrim(p_nome), coalesce(p_abilitata, true), coalesce(p_coperto_attivo, false), coalesce(p_coperto_importo, 0)) returning id into v_id;
  else
    update public.menu_sale set nome = btrim(p_nome), ordini_abilitati = coalesce(p_abilitata, true), coperto_attivo = coalesce(p_coperto_attivo, false),
      coperto_importo = coalesce(p_coperto_importo, 0), aggiornato_il = now() where id = v_id;
    if not found then raise exception 'sala inesistente'; end if;
  end if;
  return v_id;
end $$;

-- p_righe: [{"prodotto_id": 12, "quantita": 2, "nota": "senza zucchero"}]. Il prezzo non si accetta dal client: si legge dal Menu.
create or replace function public.ordine_crea(p_righe jsonb, p_sala uuid default null, p_tavolo text default null, p_cliente text default null,
  p_nota text default null, p_coperti integer default null, p_pagato boolean default false, p_metodo text default null, p_request uuid default null, p_fonte text default 'cassa')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare r jsonb; p public.prodotti%rowtype; s public.menu_sale%rowtype; v_id bigint; v_num integer; v_tot numeric := 0; v_prezzo numeric; v_q integer; v_giorno date := (now() at time zone 'Europe/Rome')::date;
  v_senza text[] := array[]::text[]; v_righe jsonb := '[]'::jsonb; v_esistente bigint;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_righe is null or jsonb_typeof(p_righe) <> 'array' or jsonb_array_length(p_righe) = 0 then raise exception 'l''ordine deve contenere almeno un prodotto'; end if;
  if p_request is not null then
    select id into v_esistente from public.menu_ordini where request_id = p_request;
    if v_esistente is not null then return jsonb_build_object('id', v_esistente, 'gia_creato', true); end if;
  end if;
  if p_pagato and coalesce(p_metodo, '') not in ('contanti','pos','satispay','paypal','altro') then raise exception 'indica come ha pagato'; end if;
  if p_sala is not null then
    select * into s from public.menu_sale where id = p_sala;
    if not found then raise exception 'sala inesistente'; end if;
    if not s.ordini_abilitati then raise exception 'gli ordini non sono abilitati per la sala «%»', s.nome; end if;
  end if;
  for r in select * from jsonb_array_elements(p_righe) loop
    v_q := (r->>'quantita')::integer;
    if v_q is null or v_q <= 0 then raise exception 'la quantità di ogni riga deve essere positiva'; end if;
    select * into p from public.prodotti where id = (r->>'prodotto_id')::bigint;
    if not found then raise exception 'prodotto inesistente'; end if;
    if p.visibilita = 'esaurito' then raise exception 'prodotto esaurito: %', p.nome; end if;
    v_prezzo := case when p_sala is null then p.prezzo_banco else p.prezzo_tavolo end;
    if v_prezzo is null then v_senza := array_append(v_senza, p.nome); continue; end if;
    v_tot := v_tot + v_prezzo * v_q;
    v_righe := v_righe || jsonb_build_object('prodotto_id', p.id, 'nome', p.nome, 'prezzo', v_prezzo, 'quantita', v_q, 'nota', nullif(btrim(r->>'nota'), ''));
  end loop;
  if cardinality(v_senza) > 0 then
    raise exception 'Vendita % bloccata: manca il prezzo % di %. Impostalo nel prodotto (non si usa l''altro prezzo).', case when p_sala is null then 'al banco' else 'in sala' end, case when p_sala is null then 'banco' else 'tavolo' end, array_to_string(v_senza, ', ');
  end if;
  if p_sala is not null and s.coperto_attivo and coalesce(p_coperti, 0) > 0 and s.coperto_importo > 0 then
    v_tot := v_tot + s.coperto_importo * p_coperti;
    v_righe := v_righe || jsonb_build_object('prodotto_id', null, 'nome', 'Coperto', 'prezzo', s.coperto_importo, 'quantita', p_coperti, 'nota', null);
  end if;
  perform pg_advisory_xact_lock(hashtext('menu_ordini_' || v_giorno::text));
  select coalesce(max(numero_giorno), 0) + 1 into v_num from public.menu_ordini where giorno = v_giorno;
  insert into public.menu_ordini (request_id, numero_giorno, giorno, fonte, sala_id, tavolo, cliente, nota, coperti, pagato, metodo_pagamento, totale)
  values (p_request, v_num, v_giorno, case when p_fonte = 'cliente' then 'cliente' else 'cassa' end, p_sala, nullif(btrim(p_tavolo), ''), nullif(btrim(p_cliente), ''), nullif(btrim(p_nota), ''),
          p_coperti, coalesce(p_pagato, false), case when p_pagato then p_metodo else null end, v_tot) returning id into v_id;
  insert into public.menu_ordini_righe (ordine_id, prodotto_id, nome, prezzo, quantita, nota)
  select v_id, (x->>'prodotto_id')::bigint, x->>'nome', (x->>'prezzo')::numeric, (x->>'quantita')::integer, x->>'nota' from jsonb_array_elements(v_righe) x;
  insert into public.menu_ordini_storico (ordine_id, da, a, utente) values (v_id, null, 'nuovo', coalesce(auth.jwt()->>'email', 'sistema'));
  return jsonb_build_object('id', v_id, 'numero_giorno', v_num, 'totale', v_tot, 'gia_creato', false);
end $$;

create or replace function public.ordine_stato(p_id bigint, p_stato text, p_motivo text default null) returns text
language plpgsql security definer set search_path = '' as $$
declare o public.menu_ordini%rowtype; ok boolean;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  select * into o from public.menu_ordini where id = p_id for update;
  if not found then raise exception 'ordine inesistente'; end if;
  if p_stato not in ('in_corso','pronto','completato','annullato') then raise exception 'stato non valido'; end if;
  if o.stato = p_stato then return o.stato; end if;
  ok := (o.stato = 'nuovo' and p_stato in ('in_corso','pronto','completato','annullato'))
     or (o.stato = 'in_corso' and p_stato in ('pronto','completato','annullato'))
     or (o.stato = 'pronto' and p_stato in ('completato','annullato'));
  if not ok then raise exception 'da «%» non si passa a «%»', o.stato, p_stato; end if;
  if p_stato = 'annullato' and btrim(coalesce(p_motivo, '')) = '' then raise exception 'serve il motivo dell''annullamento'; end if;
  update public.menu_ordini set stato = p_stato, annullato_motivo = case when p_stato = 'annullato' then btrim(p_motivo) else null end, aggiornato_il = now() where id = p_id;
  insert into public.menu_ordini_storico (ordine_id, da, a, motivo, utente) values (p_id, o.stato, p_stato, nullif(btrim(p_motivo), ''), coalesce(auth.jwt()->>'email', 'sistema'));
  return p_stato;
end $$;

create or replace function public.ordine_pagamento(p_id bigint, p_pagato boolean, p_metodo text default null) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_pagato and coalesce(p_metodo, '') not in ('contanti','pos','satispay','paypal','altro') then raise exception 'indica come ha pagato'; end if;
  update public.menu_ordini set pagato = coalesce(p_pagato, false), metodo_pagamento = case when p_pagato then p_metodo else null end, aggiornato_il = now()
   where id = p_id and stato <> 'annullato';
  if not found then raise exception 'ordine inesistente o annullato'; end if;
end $$;

revoke all on function public.sala_salva(uuid, text, boolean, boolean, numeric),
  public.ordine_crea(jsonb, uuid, text, text, text, integer, boolean, text, uuid, text),
  public.ordine_stato(bigint, text, text), public.ordine_pagamento(bigint, boolean, text) from public, anon;
grant execute on function public.sala_salva(uuid, text, boolean, boolean, numeric),
  public.ordine_crea(jsonb, uuid, text, text, text, integer, boolean, text, uuid, text),
  public.ordine_stato(bigint, text, text), public.ordine_pagamento(bigint, boolean, text) to authenticated;
