-- 0525: saldo di cassa iniziale modificabile (titolare, 20/11/2026: «il saldo era di 3500 ma dammi la possibilità di modificare») e saldo di cassa giornaliero.
-- cassa_riporti: il saldo di cassa al 1° gennaio di un anno. Un solo valore valido per anno; per cambiarlo si usa cassa_riporto_imposta(), che annulla il vecchio (resta nello storico, con motivo) e scrive il nuovo. Mai cancellazioni.
-- cassa_saldo_giornaliero: per ogni giorno dal 01/01/2026 a oggi: contanti dei corrispettivi, movimenti della Prima nota cassa, contanti versati in banca (BPM «vers. contanti») e saldo a fine giornata = riporto + somma di tutto.
-- cassa_prima_data_disponibile() ora legge questa vista (un'unica fonte per il saldo).
create table if not exists public.cassa_riporti (
  id bigserial primary key,
  anno integer not null check (anno between 2000 and 2100),
  importo numeric(14,2) not null,
  nota text,
  creato_il timestamptz not null default now(),
  annullato_il timestamptz,
  annullato_motivo text,
  check ((annullato_il is null) = (annullato_motivo is null))
);
create unique index if not exists cassa_riporti_valido_per_anno on public.cassa_riporti (anno) where annullato_il is null;
alter table public.cassa_riporti enable row level security;
do $mig$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'cassa_riporti' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.cassa_riporti for select using ((select public.ammesso()));
  end if;
end $mig$;

create or replace function public.cassa_riporto_imposta(p_anno integer, p_importo numeric, p_nota text default null)
returns bigint language plpgsql security definer set search_path = '' as $$
declare v_id bigint;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  if p_importo is null then raise exception 'importo non valido'; end if;
  update public.cassa_riporti set annullato_il = now(), annullato_motivo = 'sostituito da un nuovo valore del ' || to_char(now() at time zone 'Europe/Rome', 'DD/MM/YYYY')
    where anno = p_anno and annullato_il is null;
  insert into public.cassa_riporti (anno, importo, nota) values (p_anno, round(p_importo, 2), p_nota) returning id into v_id;
  return v_id;
end $$;
revoke all on function public.cassa_riporto_imposta(integer, numeric, text) from public, anon;
grant execute on function public.cassa_riporto_imposta(integer, numeric, text) to authenticated;

insert into public.cassa_riporti (anno, importo, nota)
select 2026, 3500.00, 'saldo di cassa al 01/01/2026 indicato dal titolare il 20/11/2026 (modificabile dalla pagina Cassa)'
where not exists (select 1 from public.cassa_riporti where anno = 2026 and annullato_il is null);

create or replace view public.cassa_saldo_giornaliero with (security_invoker = true) as
with giorni as (select generate_series(date '2026-01-01', current_date, interval '1 day')::date as data),
inc as (select c.data, sum(c.pagato_contanti) as v from public.corrispettivi c where c.data >= date '2026-01-01' group by c.data),
usc as (select p.data, sum(p.importo) as v from public.prima_nota p where p.registro = 'cassa' and p.annullato_il is null and p.data >= date '2026-01-01' group by p.data),
ver as (select m.data_contabile as data, sum(m.importo) as v from public.movimenti_banca m
        where m.conto_id = '5321b1ef-797c-4d08-a05a-6e1a7e4b2738' and m.descrizione ilike '%vers%contanti%' and m.data_contabile >= date '2026-01-01' group by m.data_contabile),
base as (select g.data, coalesce(i.v, 0) as contanti_incassati, coalesce(u.v, 0) as movimenti_cassa, coalesce(b.v, 0) as versato_in_banca
         from giorni g left join inc i on i.data = g.data left join usc u on u.data = g.data left join ver b on b.data = g.data)
select b.data, b.contanti_incassati::numeric(14,2), b.movimenti_cassa::numeric(14,2), b.versato_in_banca::numeric(14,2),
  (coalesce((select r.importo from public.cassa_riporti r where r.anno = 2026 and r.annullato_il is null), 0)
   + sum(b.contanti_incassati + b.movimenti_cassa - b.versato_in_banca) over (order by b.data))::numeric(14,2) as saldo
from base b;

create or replace function public.cassa_prima_data_disponibile(p_dal date, p_importo numeric)
returns date language plpgsql stable security definer set search_path = '' as $$
declare v date;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  select min(s.data) into v from public.cassa_saldo_giornaliero s where s.data >= p_dal and s.saldo >= p_importo;
  return v;
end $$;
