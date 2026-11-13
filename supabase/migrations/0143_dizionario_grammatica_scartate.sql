-- Dizionario più intelligente (richiesta del titolare, 13/11/2026). DA APPLICARE (l'applicazione dal gestionale è rimasta in attesa di approvazione).
--  1) grammatica italiana: articoli, preposizioni e congiunzioni (a, e, i, o, u, di, da, in, con, per, il, lo, la, le, gli, un, del, della…) non contano come parole del prodotto;
--  2) «zucchero a velo» non è «zucchero»: se dopo il nome c'è «a/di/da/al/alla/in/con + parola» il nome proposto diventa l'espressione intera («Zucchero a velo», «Farina di mandorle»);
--  3) quello a cui si toglie la spunta non si ripropone con lo stesso nome: si registra come scartato e al giro dopo ricompare con un altro nome (o resta in «Da associare»).
create table if not exists public.dizionario_scartate (
  articolo_id uuid not null references public.articoli_fornitore(id),
  nome_norm text not null,
  scartato_il timestamptz not null default now(),
  scartato_da text,
  primary key (articolo_id, nome_norm)
);
alter table public.dizionario_scartate enable row level security;
drop policy if exists lettura_ammessi on public.dizionario_scartate;
create policy lettura_ammessi on public.dizionario_scartate for select to authenticated using ((select public.ammesso()));
revoke all on public.dizionario_scartate from anon;
revoke insert, update, delete, truncate on public.dizionario_scartate from authenticated;
grant select on public.dizionario_scartate to authenticated;

create or replace function public.parole_prodotto(p text) returns text[]
language sql immutable set search_path = '' as $$
  select coalesce(array_agg(w order by o), array[]::text[]) from (
    select w, o from unnest(regexp_split_to_array(lower(translate(coalesce(p, ''), 'àèéìòù’''', 'aeeiou  ')), '[^a-z0-9]+')) with ordinality t(w, o)
    where length(w) > 0 and w !~ '^[0-9]+$'
      and w not in ('a', 'e', 'i', 'o', 'u', 'ed', 'ad', 'di', 'd', 'da', 'in', 'con', 'per', 'su', 'tra', 'fra', 'il', 'lo', 'la', 'le', 'gli', 'un', 'uno', 'una', 'del', 'dello', 'della', 'dei', 'degli', 'delle', 'dell', 'al', 'allo', 'alla', 'ai', 'agli', 'alle', 'dal', 'dallo', 'dalla', 'dai', 'dagli', 'dalle', 'nel', 'nello', 'nella', 'nei', 'negli', 'nelle', 'sul', 'sullo', 'sulla', 'sui', 'col', 'senza', 'non')
  ) q
$$;

create or replace view public.dizionario_proposte with (security_invoker = true) as
with nomi as (
  select public.nome_norm(nome) n, nome, array(select distinct left(w, 5) from unnest(public.parole_prodotto(nome)) w where length(w) > 2) st
  from (select distinct nome_proposto nome from public.ricette_ingredienti where nome_proposto is not null union select nome from public.nomi_nostri) u),
art as (
  select af.id, af.soggetto_id, af.descrizione, af.righe, af.ultima_data,
         array(select distinct left(w, 5) from unnest(public.parole_prodotto(af.descrizione)) w where length(w) > 2) st,
         lower(translate(af.descrizione, 'àèéìòù’''', 'aeeiou  ')) d
  from public.articoli_fornitore af join public.lotti_fornitori lf on lf.soggetto_id = af.soggetto_id and lf.stato = 'merce' where af.stato = 'da_associare'),
cand as (
  select a.id, a.soggetto_id, a.descrizione, a.righe, a.ultima_data, n.nome, n.n, cardinality(n.st) termini, false derivata, n.st nst, a.d
  from art a join nomi n on n.st <@ a.st and cardinality(n.st) > 0),
deriv as (
  select c.id, c.soggetto_id, c.descrizione, c.righe, c.ultima_data,
         initcap(m[1]) || ' ' || m[2] || ' ' || m[3] nome, c.termini + 1 termini, true derivata
  from cand c cross join lateral regexp_match(c.d, '(?:^|[^a-z0-9])(' || regexp_replace(lower(c.nome), '[^a-z]', '', 'g') || '[a-z]*)\s+(a|di|da|al|alla|allo|in|con|d)\s+([a-z]{3,})') m
  where cardinality(c.nst) = 1 and m is not null and m[3] !~ '^(kg|gr|lt|ml|cl|pz|conf|cf|ct|crt|sfuso|sfusa)$'),
tutti as (
  select id, soggetto_id, descrizione, righe, ultima_data, nome, termini, derivata from cand
  union all select id, soggetto_id, descrizione, righe, ultima_data, nome, termini, derivata from deriv),
ok as (
  select t.* from tutti t where not exists (select 1 from public.dizionario_scartate s where s.articolo_id = t.id and s.nome_norm = public.nome_norm(t.nome))),
ord as (select o.*, row_number() over (partition by o.id order by o.termini desc, o.derivata desc, length(o.nome) desc) rn from ok o)
select o.id as articolo_id, o.soggetto_id, o.descrizione, o.righe, o.ultima_data, o.nome as nome_proposto, o.termini, false as sicura, o.derivata
from ord o where o.rn = 1;
grant select on public.dizionario_proposte to authenticated;
revoke all on public.dizionario_proposte from anon;

drop function if exists public.dizionario_conferma(text, uuid[]);
create or replace function public.dizionario_conferma(p_nome text, p_articoli uuid[], p_rifiutati uuid[] default array[]::uuid[]) returns integer
language plpgsql security definer set search_path = '' as $$
declare v_id uuid; v_n integer;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if btrim(coalesce(p_nome, '')) = '' then raise exception 'manca il nome'; end if;
  if coalesce(cardinality(p_articoli), 0) > 0 then
    select id into v_id from public.nomi_nostri where public.nome_norm(nome) = public.nome_norm(p_nome) order by creato_il limit 1;
    if v_id is null then insert into public.nomi_nostri (nome, creato_da) values (btrim(p_nome), auth.jwt()->>'email') returning id into v_id; end if;
    update public.articoli_fornitore set stato = 'associato', nome_nostro_id = v_id, deciso_il = now(), deciso_da = auth.jwt()->>'email'
    where id = any (p_articoli) and stato = 'da_associare';
    get diagnostics v_n = row_count;
    update public.ricette_ingredienti set nome_nostro_id = v_id where nome_nostro_id is null and public.nome_norm(nome_proposto) = public.nome_norm(p_nome);
  else v_n := 0; end if;
  insert into public.dizionario_scartate (articolo_id, nome_norm, scartato_da)
  select a, public.nome_norm(p_nome), auth.jwt()->>'email' from unnest(coalesce(p_rifiutati, array[]::uuid[])) a
  on conflict do nothing;
  return v_n;
end $$;
revoke all on function public.dizionario_conferma(text, uuid[], uuid[]) from public, anon;
grant execute on function public.dizionario_conferma(text, uuid[], uuid[]) to authenticated;
