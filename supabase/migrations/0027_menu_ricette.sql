-- Menu e ricette: un solo prodotto per Menu, Lotti, B&B e Cassa.
-- Dipende da 0025 (nomi_nostri). Il prodotto nasce da una ricetta (lo produciamo noi)
-- oppure direttamente dal Menu (bibite, caffè: non lo produciamo).

-- ── Ricette ──────────────────────────────────────────────────────────────
create table public.ricette (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  base_id uuid references public.ricette(id),          -- variante: parte da una ricetta base
  dosi_base numeric not null default 1,
  porzioni integer,                                     -- pezzi per dose, se scritti
  peso_pezzo_g numeric,
  bagna_pezzo_g numeric,
  extra_per text not null default 'dose' check (extra_per in ('dose', 'pezzo')),
  semilavorato boolean not null default false,          -- bagne, impasti, creme: mai nel Menu
  nascosta boolean not null default false,
  fonte text not null default 'ricettario',
  aggiornata_il timestamptz not null default now()
);
create table public.ricette_ingredienti (
  id bigint generated always as identity primary key,
  ricetta_id uuid not null references public.ricette(id) on delete cascade,
  ordine integer not null default 0,
  testo text not null,                                  -- come è scritto nella ricetta
  nome_nostro_id uuid references public.nomi_nostri(id),
  quantita numeric,                                     -- vuota = non scritta, mai zero inventato
  unita text
);
create table public.ricette_basi (
  ricetta_id uuid not null references public.ricette(id) on delete cascade,
  base_id uuid not null references public.ricette(id),
  quantita numeric,
  unita text,
  primary key (ricetta_id, base_id)
);
create index on public.ricette_ingredienti (ricetta_id);

-- Nome per il Menu: senza «(base)» e «(variante di …)».
create or replace function public.nome_da_menu(p text) returns text language sql immutable as $$
  select btrim(regexp_replace(regexp_replace(coalesce(p, ''), '\s*\(variante di[^)]*\)', '', 'i'), '\s*\(base\)', '', 'i'));
$$;

-- ── Menu ─────────────────────────────────────────────────────────────────
create table public.allergeni (
  codice text primary key,
  nome text not null,
  ordine integer not null
);
insert into public.allergeni (codice, nome, ordine) values
 ('glutine','Cereali con glutine',1),('crostacei','Crostacei',2),('uova','Uova',3),('pesce','Pesce',4),
 ('arachidi','Arachidi',5),('soia','Soia',6),('latte','Latte',7),('frutta_guscio','Frutta a guscio',8),
 ('sedano','Sedano',9),('senape','Senape',10),('sesamo','Sesamo',11),('solfiti','Solfiti',12),
 ('lupini','Lupini',13),('molluschi','Molluschi',14);

create table public.menu_categorie (
  id bigint generated always as identity primary key,
  nome text not null unique,
  ordine integer not null default 0,
  nascosta boolean not null default false,               -- es. primi piatti quando il cuoco è assente
  dalle time, alle time                                  -- vuoto = sempre
);

create table public.prodotti (
  id bigint generated always as identity primary key,
  codice text generated always as ('PRD-' || lpad(id::text, 6, '0')) stored unique,
  nome text not null,
  descrizione text,
  categoria_id bigint references public.menu_categorie(id),
  origine text not null check (origine in ('ricetta', 'diretto')),
  ricetta_id uuid unique references public.ricette(id),
  prezzo_banco numeric(10,2) check (prezzo_banco > 0),   -- vuoto = non deciso: banco bloccato
  prezzo_tavolo numeric(10,2) check (prezzo_tavolo > 0), -- vuoto = non deciso: nascosto ai clienti
  visibilita text not null default 'sempre' check (visibilita in ('sempre', 'orario', 'esaurito', 'stagione', 'nascosto')),
  dalle time, alle time,
  sala boolean not null default true,
  asporto boolean not null default true,
  bb boolean not null default false,                     -- vendibile nelle colazioni B&B
  allergeni text[],                                      -- null = non compilato, {} = confermato nessuno
  allergeni_confermati boolean not null default false,
  allergeni_fonte text,
  tracce text[],                                         -- null = non dichiarate
  foto_url text,
  creato_il timestamptz not null default now(),
  aggiornato_il timestamptz not null default now(),
  check ((origine = 'ricetta') = (ricetta_id is not null))
);

-- Allergeni proposti dagli ingredienti della ricetta (sempre da confermare).
create or replace function public.ricetta_allergeni_proposti(p_ricetta uuid) returns text[] language sql stable as $$
  with recursive albero(id) as (
    select p_ricetta
    union
    select x.id from albero a cross join lateral (
      select r.base_id from public.ricette r where r.id = a.id and r.base_id is not null
      union all select b.base_id from public.ricette_basi b where b.ricetta_id = a.id) x(id)
  ), testi as (
    select lower(i.testo || ' ' || coalesce(n.nome, '')) t
    from public.ricette_ingredienti i join albero a on a.id = i.ricetta_id
    left join public.nomi_nostri n on n.id = i.nome_nostro_id
  )
  select coalesce(array_agg(distinct c) filter (where c is not null), '{}') from testi, lateral (values
    (case when t ~ '\m(farin|semola|pane|pan |pangrattat|biscott|frolla|brioche|pasta )' then 'glutine' end),
    (case when t ~ '\m(uov|tuorl|albume|chiari)' then 'uova' end),
    (case when t ~ '\m(latte|burro|panna|ricotta|mascarpone|formagg|grana|provola|fior di latte|mozzarell)' then 'latte' end),
    (case when t ~ '\m(mandorl|nocciol|noci|pistacch|anacard)' then 'frutta_guscio' end),
    (case when t ~ '\m(sesamo)' then 'sesamo' end),
    (case when t ~ '\m(baccal|pesce|tonno|alici|salmone)' then 'pesce' end),
    (case when t ~ '\m(soia)' then 'soia' end),
    (case when t ~ '\m(arachid)' then 'arachidi' end),
    (case when t ~ '\m(sedano)' then 'sedano' end),
    (case when t ~ '\m(senape)' then 'senape' end),
    (case when t ~ '\m(vino|spumante)' then 'solfiti' end)
  ) v(c);
$$;

create view public.menu_prodotti_elenco with (security_invoker = true) as
select p.*, c.nome as categoria,
       r.nome as ricetta_nome,
       array_remove(array[
         case when p.prezzo_banco is null then 'prezzo banco' end,
         case when p.prezzo_tavolo is null then 'prezzo tavolo' end,
         case when p.allergeni is null or not p.allergeni_confermati then 'allergeni' end,
         case when p.categoria_id is null then 'categoria' end
       ], null) as da_completare,
       case when p.origine = 'ricetta' then public.ricetta_allergeni_proposti(p.ricetta_id) end as allergeni_proposti
from public.prodotti p
left join public.menu_categorie c on c.id = p.categoria_id
left join public.ricette r on r.id = p.ricetta_id;

create view public.ricette_elenco with (security_invoker = true) as
select r.*, b.nome as base_nome,
       (select count(*) from public.ricette_ingredienti i where i.ricetta_id = r.id) as ingredienti,
       (select jsonb_agg(jsonb_build_object('testo', i.testo, 'nome', n.nome, 'q', i.quantita, 'u', i.unita) order by i.ordine)
          from public.ricette_ingredienti i left join public.nomi_nostri n on n.id = i.nome_nostro_id where i.ricetta_id = r.id) as righe,
       p.id as prodotto_id, p.codice as prodotto_codice
from public.ricette r
left join public.ricette b on b.id = r.base_id
left join public.prodotti p on p.ricetta_id = r.id;

-- ── Comandi ──────────────────────────────────────────────────────────────
create or replace function public.menu_da_ricetta(p_ricetta uuid, p_categoria bigint default null)
returns bigint language plpgsql security definer set search_path = public as $$
declare v_id bigint; v_r public.ricette;
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  select * into v_r from public.ricette where id = p_ricetta;
  if not found then raise exception 'ricetta non trovata'; end if;
  if v_r.semilavorato then raise exception 'è una preparazione interna: non va nel Menu'; end if;
  select id into v_id from public.prodotti where ricetta_id = p_ricetta;
  if v_id is not null then return v_id; end if;
  insert into public.prodotti (nome, origine, ricetta_id, categoria_id)
  values (public.nome_da_menu(v_r.nome), 'ricetta', p_ricetta, p_categoria) returning id into v_id;
  return v_id;
end $$;

create or replace function public.menu_nuovo_diretto(p_nome text, p_categoria bigint default null)
returns bigint language plpgsql security definer set search_path = public as $$
declare v_id bigint;
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  if btrim(coalesce(p_nome, '')) = '' then raise exception 'nome mancante'; end if;
  insert into public.prodotti (nome, origine, categoria_id) values (btrim(p_nome), 'diretto', p_categoria) returning id into v_id;
  return v_id;
end $$;

-- Salva solo i campi presenti in p_campi; aggiornato_il letto prima evita di sovrascrivere un'altra modifica.
create or replace function public.menu_salva_prodotto(p_id bigint, p_letto timestamptz, p_campi jsonb)
returns timestamptz language plpgsql security definer set search_path = public as $$
declare v_ora timestamptz := now();
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  update public.prodotti set
    nome = coalesce(nullif(btrim(p_campi->>'nome'), ''), nome),
    descrizione = case when p_campi ? 'descrizione' then nullif(btrim(p_campi->>'descrizione'), '') else descrizione end,
    categoria_id = case when p_campi ? 'categoria_id' then (p_campi->>'categoria_id')::bigint else categoria_id end,
    prezzo_banco = case when p_campi ? 'prezzo_banco' then (p_campi->>'prezzo_banco')::numeric else prezzo_banco end,
    prezzo_tavolo = case when p_campi ? 'prezzo_tavolo' then (p_campi->>'prezzo_tavolo')::numeric else prezzo_tavolo end,
    visibilita = coalesce(p_campi->>'visibilita', visibilita),
    dalle = case when p_campi ? 'dalle' then (p_campi->>'dalle')::time else dalle end,
    alle = case when p_campi ? 'alle' then (p_campi->>'alle')::time else alle end,
    sala = coalesce((p_campi->>'sala')::boolean, sala),
    asporto = coalesce((p_campi->>'asporto')::boolean, asporto),
    bb = coalesce((p_campi->>'bb')::boolean, bb),
    allergeni = case when p_campi ? 'allergeni' then array(select jsonb_array_elements_text(p_campi->'allergeni')) else allergeni end,
    allergeni_confermati = case when p_campi ? 'allergeni' then true else allergeni_confermati end,
    allergeni_fonte = case when p_campi ? 'allergeni' then coalesce(p_campi->>'allergeni_fonte', 'confermati dal titolare') else allergeni_fonte end,
    aggiornato_il = v_ora
  where id = p_id and aggiornato_il = p_letto;
  if not found then raise exception 'il prodotto è cambiato nel frattempo: ricarica e riprova'; end if;
  return v_ora;
end $$;

create or replace function public.menu_nuova_categoria(p_nome text) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_id bigint;
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  insert into public.menu_categorie (nome, ordine) values (btrim(p_nome), (select coalesce(max(ordine), 0) + 1 from public.menu_categorie))
  on conflict (nome) do update set nome = excluded.nome returning id into v_id;
  return v_id;
end $$;

-- ── Permessi ─────────────────────────────────────────────────────────────
alter table public.ricette enable row level security;
alter table public.ricette_ingredienti enable row level security;
alter table public.ricette_basi enable row level security;
alter table public.allergeni enable row level security;
alter table public.menu_categorie enable row level security;
alter table public.prodotti enable row level security;
create policy lettura_ammessi on public.ricette for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.ricette_ingredienti for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.ricette_basi for select to authenticated using ((select public.ammesso()));
create policy lettura_tutti on public.allergeni for select to authenticated using (true);
create policy lettura_ammessi on public.menu_categorie for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.prodotti for select to authenticated using ((select public.ammesso()));
grant select on public.menu_prodotti_elenco, public.ricette_elenco to authenticated;
revoke execute on function public.menu_da_ricetta, public.menu_nuovo_diretto, public.menu_salva_prodotto, public.menu_nuova_categoria from public, anon;
grant execute on function public.menu_da_ricetta, public.menu_nuovo_diretto, public.menu_salva_prodotto, public.menu_nuova_categoria to authenticated;
