-- 0648: legame F24 ↔ movimento di banca (titolare 23/11/2026: «parti dal collegamento F24 e banca»).
-- Prima: nessun legame salvato; l'abbinamento si indovinava a ogni lettura per importo e data (±3 giorni), con coincidenze con movimenti che non sono F24.
-- Ora: tabella f24_movimenti (nell'albero: ramo «Fisco e tributi», ruolo «legame»; chiavi esterne verso f24 e movimenti_banca), un F24 ↔ un movimento.
-- Il legame si scrive da solo (f24_collega_banca, lavoro giornaliero) SOLO quando il movimento è «I24 AGENZIA ENTRATE» / «F24 TELEMATICO», l'importo è uguale al saldo
-- dell'F24 (senza doppi) e la data di incasso scritta nel movimento (o la valuta) è uguale alla data di versamento; e solo se la coppia è l'unica possibile da entrambi i lati
-- (certezza «alta»). Se la data differisce fino a 5 giorni ma la coppia è unica: «media». Le coppie dubbie (stesso importo e stessa data per più F24 o movimenti)
-- restano da collegare a mano: f24_movimenti_candidati(F24) li mostra e f24_collega_banca_manuale li collega («confermato dal titolare»). Lo scollegamento non cancella: attivo = false.
insert into public.albero_tabelle(tabella, ramo, ruolo) values ('f24_movimenti', 'Fisco e tributi', 'legame') on conflict do nothing;
insert into public.albero_relazioni(da_tabella, da_colonna, a_tabella, a_colonna, protezione) values
  ('f24_movimenti', 'f24_id', 'f24', 'id', 'chiave esterna'),
  ('f24_movimenti', 'movimento_id', 'movimenti_banca', 'id', 'chiave esterna')
on conflict do nothing;

create table if not exists public.f24_movimenti (
  id bigint generated always as identity primary key,
  f24_id uuid not null references public.f24(id),
  movimento_id bigint not null references public.movimenti_banca(id),
  certezza text not null check (certezza in ('alta', 'media', 'confermato dal titolare')),
  fonte text not null,
  attivo boolean not null default true,
  creato_il timestamptz not null default now(),
  scollegato_il timestamptz
);
create unique index if not exists f24_movimenti_f24_attivo on public.f24_movimenti (f24_id) where attivo;
create unique index if not exists f24_movimenti_mov_attivo on public.f24_movimenti (movimento_id) where attivo;
alter table public.f24_movimenti enable row level security;
create policy lettura_ammessi on public.f24_movimenti for select to authenticated using ((select public.ammesso()));
revoke all on public.f24_movimenti from anon, authenticated;
grant select on public.f24_movimenti to authenticated;

create or replace function public.f24_collega_banca() returns integer
language plpgsql security definer set search_path = public as $fn$
declare v_n integer;
begin
  with mv as (
    select m.id, abs(m.importo) s,
           coalesce(to_date(substring(m.descrizione from 'DATA INCASSO (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY'), m.data_valuta, m.data_contabile) d
    from public.movimenti_banca m
    where m.importo < 0 and (m.descrizione ilike 'I24 AGENZIA%' or m.descrizione ilike 'F24 TELEMATICO%')
      and not exists (select 1 from public.f24_movimenti x where x.movimento_id = m.id and x.attivo)),
  fx as (
    select f.id, f.saldo s, f.data_versamento d from public.f24_unici f
    where f.saldo > 0 and not exists (select 1 from public.f24_movimenti x where x.f24_id = f.id and x.attivo)),
  cand as (select fx.id f_id, mv.id m_id, (fx.d = mv.d) esatto from fx join mv on mv.s = fx.s and fx.d between mv.d - 5 and mv.d + 5),
  ex as (select f_id, m_id from cand where esatto),
  okx as (select f_id, m_id from ex
          where f_id in (select f_id from ex group by 1 having count(*) = 1) and m_id in (select m_id from ex group by 1 having count(*) = 1)),
  rest as (select f_id, m_id from cand where f_id not in (select f_id from okx) and m_id not in (select m_id from okx)),
  okn as (select f_id, m_id from rest
          where f_id in (select f_id from rest group by 1 having count(*) = 1) and m_id in (select m_id from rest group by 1 having count(*) = 1)),
  ins as (
    insert into public.f24_movimenti (f24_id, movimento_id, certezza, fonte)
    select f_id, m_id, 'alta', 'stesso importo e stessa data di incasso, coppia unica' from okx
    union all select f_id, m_id, 'media', 'stesso importo, data entro 5 giorni, coppia unica' from okn
    returning 1)
  select count(*) into v_n from ins;
  return v_n;
end $fn$;
revoke all on function public.f24_collega_banca() from public, anon, authenticated;

create or replace function public.f24_movimenti_candidati(p_f24 uuid)
returns table(movimento_id bigint, data date, importo numeric, descrizione text, giorni integer)
language sql stable security definer set search_path = public as $fn$
  select m.id, m.data_contabile, abs(m.importo), m.descrizione, (m.data_contabile - f.data_versamento)::integer
  from public.f24 f join public.movimenti_banca m on m.importo < 0 and abs(m.importo) = f.saldo and m.data_contabile between f.data_versamento - 10 and f.data_versamento + 15
  where f.id = p_f24 and public.ammesso() and not exists (select 1 from public.f24_movimenti x where x.movimento_id = m.id and x.attivo)
  order by abs(m.data_contabile - f.data_versamento), m.id;
$fn$;
revoke all on function public.f24_movimenti_candidati(uuid) from public, anon;
grant execute on function public.f24_movimenti_candidati(uuid) to authenticated;

create or replace function public.f24_collega_banca_manuale(p_f24 uuid, p_movimento bigint) returns bigint
language plpgsql security definer set search_path = public as $fn$
declare v_id bigint; m public.movimenti_banca%rowtype;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  select * into m from public.movimenti_banca where id = p_movimento;
  if not found or m.importo >= 0 then raise exception 'il movimento non è un pagamento in uscita'; end if;
  if not exists (select 1 from public.f24 where id = p_f24) then raise exception 'F24 non trovato'; end if;
  if exists (select 1 from public.f24_movimenti where f24_id = p_f24 and attivo) then raise exception 'questo F24 ha già un movimento collegato'; end if;
  if exists (select 1 from public.f24_movimenti where movimento_id = p_movimento and attivo) then raise exception 'questo movimento è già collegato a un F24'; end if;
  insert into public.f24_movimenti (f24_id, movimento_id, certezza, fonte) values (p_f24, p_movimento, 'confermato dal titolare', 'collegato a mano dalla pagina F24') returning id into v_id;
  return v_id;
end $fn$;
revoke all on function public.f24_collega_banca_manuale(uuid, bigint) from public, anon;
grant execute on function public.f24_collega_banca_manuale(uuid, bigint) to authenticated;

create or replace function public.f24_scollega_banca(p_f24 uuid) returns integer
language plpgsql security definer set search_path = public as $fn$
declare v_n integer;
begin
  if not public.ammesso() then raise exception 'non autorizzato'; end if;
  update public.f24_movimenti set attivo = false, scollegato_il = now() where f24_id = p_f24 and attivo;
  get diagnostics v_n = row_count;
  return v_n;
end $fn$;
revoke all on function public.f24_scollega_banca(uuid) from public, anon;
grant execute on function public.f24_scollega_banca(uuid) to authenticated;

create or replace view public.f24_banca_collegati with (security_invoker = true) as
select fm.f24_id, fm.movimento_id, fm.certezza, fm.fonte, m.data_contabile, m.data_valuta, abs(m.importo) as importo, m.descrizione
from public.f24_movimenti fm join public.movimenti_banca m on m.id = fm.movimento_id
where fm.attivo;
grant select on public.f24_banca_collegati to authenticated;

select public.f24_collega_banca();
select cron.schedule('f24-collega-banca', '31 5 * * *', $$select public.f24_collega_banca()$$);
