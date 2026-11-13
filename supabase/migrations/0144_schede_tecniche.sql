-- Schede tecniche dei prodotti (richiesta del titolare, 13/11/2026).
-- Per ogni prodotto che entra e che si usa nelle ricette serve la scheda tecnica: ingredienti, allergeni, additivi (coloranti…), tracce.
-- Se manca, il sistema lo segnala. Gli allergeni e gli ingredienti della scheda entrano nella ricetta; sull'etichetta si aggiornano
-- solo fornitore, numero e data della fattura e gli allergeni trovati. Una scheda si legge o si copia a mano e RESTA «da confermare»
-- finché il titolare non la conferma: nessun dato inventato.
create table if not exists public.schede_tecniche (
  id uuid primary key default gen_random_uuid(),
  nome_nostro_id uuid not null unique references public.nomi_nostri(id),
  prodotto text,
  fornitore text,
  ingredienti text,
  allergeni text[] not null default '{}',
  additivi text[] not null default '{}',
  tracce text[] not null default '{}',
  documento text,
  confermata boolean not null default false,
  creato_il timestamptz not null default now(),
  aggiornato_il timestamptz not null default now(),
  aggiornato_da text
);
alter table public.schede_tecniche enable row level security;
create policy lettura_ammessi on public.schede_tecniche for select to authenticated using ((select public.ammesso()));
revoke all on public.schede_tecniche from anon;
revoke insert, update, delete, truncate on public.schede_tecniche from authenticated;
grant select on public.schede_tecniche to authenticated;

create or replace function public.scheda_tecnica_salva(p_nome_nostro uuid, p_prodotto text, p_fornitore text, p_ingredienti text, p_allergeni text[],
  p_additivi text[], p_tracce text[], p_documento text, p_confermata boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if exists (select 1 from unnest(coalesce(p_allergeni, array[]::text[]) || coalesce(p_tracce, array[]::text[])) a where a not in (select codice from public.allergeni)) then
    raise exception 'allergene non valido';
  end if;
  if coalesce(p_confermata, false) and btrim(coalesce(p_ingredienti, '')) = '' then raise exception 'per confermare scrivi gli ingredienti della scheda'; end if;
  insert into public.schede_tecniche (nome_nostro_id, prodotto, fornitore, ingredienti, allergeni, additivi, tracce, documento, confermata, aggiornato_da)
  values (p_nome_nostro, nullif(btrim(p_prodotto), ''), nullif(btrim(p_fornitore), ''), nullif(btrim(p_ingredienti), ''), coalesce(p_allergeni, '{}'),
          coalesce(p_additivi, '{}'), coalesce(p_tracce, '{}'), nullif(btrim(p_documento), ''), coalesce(p_confermata, false), auth.jwt()->>'email')
  on conflict (nome_nostro_id) do update set prodotto = excluded.prodotto, fornitore = excluded.fornitore, ingredienti = excluded.ingredienti,
    allergeni = excluded.allergeni, additivi = excluded.additivi, tracce = excluded.tracce, documento = excluded.documento,
    confermata = excluded.confermata, aggiornato_il = now(), aggiornato_da = excluded.aggiornato_da;
end $$;
revoke all on function public.scheda_tecnica_salva(uuid, text, text, text, text[], text[], text[], text, boolean) from public, anon;
grant execute on function public.scheda_tecnica_salva(uuid, text, text, text, text[], text[], text[], text, boolean) to authenticated;

-- Prodotti usati nelle ricette (o entrati con fattura negli ultimi 12 mesi, associati a un nome nostro) senza scheda tecnica confermata.
create or replace view public.schede_tecniche_mancanti with (security_invoker = true) as
with usati as (
  select nome_nostro_id, count(distinct ricetta_id) as ricette from public.ricette_ingredienti where nome_nostro_id is not null group by 1),
entrati as (
  select distinct on (nome_nostro_id) nome_nostro_id, fornitore, numero, data_fattura
  from public.magazzino_lotti where nome_nostro_id is not null order by nome_nostro_id, data_fattura desc)
select n.id as nome_nostro_id, n.nome, coalesce(u.ricette, 0) as ricette, e.fornitore as ultimo_fornitore, e.numero as ultima_fattura, e.data_fattura,
       case when st.id is null then 'manca' else 'da_confermare' end as stato
from public.nomi_nostri n
left join usati u on u.nome_nostro_id = n.id
left join entrati e on e.nome_nostro_id = n.id
left join public.schede_tecniche st on st.nome_nostro_id = n.id
where (u.nome_nostro_id is not null or e.nome_nostro_id is not null) and coalesce(st.confermata, false) = false;
grant select on public.schede_tecniche_mancanti to authenticated;
revoke all on public.schede_tecniche_mancanti from anon;

-- Ingredienti di ogni ricetta con la lista della scheda tecnica (se c'è).
create or replace view public.ricette_ingredienti_scheda with (security_invoker = true) as
select i.ricetta_id, i.ordine, i.testo, i.nome_nostro_id, st.ingredienti as scheda_ingredienti, st.allergeni as scheda_allergeni, st.additivi as scheda_additivi,
       st.confermata as scheda_confermata, (i.nome_nostro_id is not null and st.id is null) as scheda_mancante
from public.ricette_ingredienti i left join public.schede_tecniche st on st.nome_nostro_id = i.nome_nostro_id;
grant select on public.ricette_ingredienti_scheda to authenticated;
revoke all on public.ricette_ingredienti_scheda from anon;

-- Per una produzione: allergeni e additivi trovati nelle schede dei prodotti realmente usati, e quelli senza scheda.
create or replace function public.produzione_schede(p_produzione bigint) returns jsonb
language sql stable security invoker set search_path = '' as $$
  with usati as (
    select distinct ml.nome_nostro_id, ml.nome_nostro
    from public.produzioni_origini po join public.magazzino_lotti ml on ml.riga_id = po.riga_id
    where po.produzione_id = p_produzione and ml.nome_nostro_id is not null)
  select jsonb_build_object(
    'allergeni', coalesce((select jsonb_agg(distinct a) from usati u join public.schede_tecniche st on st.nome_nostro_id = u.nome_nostro_id cross join unnest(st.allergeni) a), '[]'::jsonb),
    'additivi', coalesce((select jsonb_agg(distinct a) from usati u join public.schede_tecniche st on st.nome_nostro_id = u.nome_nostro_id cross join unnest(st.additivi) a), '[]'::jsonb),
    'mancanti', coalesce((select jsonb_agg(u.nome_nostro order by u.nome_nostro) from usati u left join public.schede_tecniche st on st.nome_nostro_id = u.nome_nostro_id where st.id is null), '[]'::jsonb))
$$;
grant execute on function public.produzione_schede(bigint) to authenticated;

-- Allergeni proposti della ricetta: alle parole degli ingredienti si aggiungono quelli delle schede tecniche (sempre da confermare).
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
  ), da_parole as (
    select c from testi, lateral (values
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
      (case when t ~ '\m(vino|spumante)' then 'solfiti' end)) v(c)),
  da_schede as (
    select a as c from public.ricette_ingredienti i join albero al on al.id = i.ricetta_id
    join public.schede_tecniche st on st.nome_nostro_id = i.nome_nostro_id cross join unnest(st.allergeni) a)
  select coalesce(array_agg(distinct c) filter (where c is not null), '{}') from (select c from da_parole union all select c from da_schede) u;
$$;
