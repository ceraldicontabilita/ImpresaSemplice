-- Partita doppia: piano dei conti, scritture e righe. Si parte dal 2026 (prima nota).
-- Registrazione nell'albero (guardia DDL)
insert into public.albero_tabelle(tabella, ramo, ruolo, nota) values
 ('piano_conti','Prima nota e cassa','regole','Piano dei conti: ogni conto con la voce di bilancio a cui va'),
 ('scritture','Prima nota e cassa','dati','Scritture in partita doppia generate dai documenti (fatture, pagamenti)'),
 ('scritture_righe','Prima nota e cassa','dati','Righe dare/avere di ogni scrittura')
on conflict (tabella) do nothing;

insert into public.albero_relazioni(da_tabella,da_colonna,a_tabella,a_colonna,protezione) values
 ('scritture_righe','scrittura_id','scritture','id','chiave esterna'),
 ('scritture_righe','conto','piano_conti','codice','chiave esterna')
on conflict do nothing;

create table public.piano_conti (
  codice text primary key,
  descrizione text not null,
  tipo text not null check (tipo in ('attivo','passivo','costo','ricavo')),
  voce_bilancio text not null,
  attivo boolean not null default true
);
create table public.scritture (
  id bigint generated always as identity primary key,
  data date not null,
  causale text not null,
  origine text not null,
  origine_chiave text not null,
  descrizione text,
  creato_il timestamptz not null default now(),
  annullata_il timestamptz,
  unique (origine, origine_chiave)
);
create table public.scritture_righe (
  id bigint generated always as identity primary key,
  scrittura_id bigint not null references public.scritture(id),
  conto text not null references public.piano_conti(codice),
  dare numeric(14,2) not null default 0 check (dare >= 0),
  avere numeric(14,2) not null default 0 check (avere >= 0),
  check (dare = 0 or avere = 0)
);
create index on public.scritture_righe(scrittura_id);
create index on public.scritture_righe(conto);

alter table public.piano_conti enable row level security;
alter table public.scritture enable row level security;
alter table public.scritture_righe enable row level security;
create policy lettura on public.piano_conti for select to authenticated using (public.ammesso());
create policy lettura on public.scritture for select to authenticated using (public.ammesso());
create policy lettura on public.scritture_righe for select to authenticated using (public.ammesso());
grant select on public.piano_conti, public.scritture, public.scritture_righe to authenticated;

insert into public.piano_conti(codice,descrizione,tipo,voce_bilancio) values
 ('100.01','Cassa contanti','attivo','SP attivo C.IV.3 Denaro e valori in cassa'),
 ('100.02','Banca c/c','attivo','SP attivo C.IV.1 Depositi bancari'),
 ('100.03','Conto SumUp','attivo','SP attivo C.IV.1 Depositi bancari'),
 ('100.04','Carte aziendali','attivo','SP attivo C.IV.1 Depositi bancari'),
 ('110.01','IVA a credito','attivo','SP attivo C.II.5-bis Crediti tributari'),
 ('200.01','Debiti verso fornitori','passivo','SP passivo D.7 Debiti verso fornitori'),
 ('200.02','Erario c/ritenute da versare','passivo','SP passivo D.12 Debiti tributari'),
 ('600.99','Costi da classificare','costo','CE B Costi della produzione (da classificare)'),
 ('700.01','Ricavi da corrispettivi','ricavo','CE A.1 Ricavi delle vendite e delle prestazioni');

create or replace function public.scritture_genera_interna() returns integer
language plpgsql security definer set search_path = '' as $$
declare n integer := 0; nr integer;
begin
  -- Fatture ricevute (non autofatture TD16-TD19), dal 2026
  with f as (
    select f.id, f.data, f.numero, f.totale, f.imposta, f.ritenuta, f.nota_credito,
           (case when f.nota_credito then -1 else 1 end) s
    from public.fatture f
    where f.verso='ricevuta' and f.data >= date '2026-01-01' and f.tipo_documento not in ('TD16','TD17','TD18','TD19')
  ), ins as (
    insert into public.scritture(data,causale,origine,origine_chiave,descrizione)
    select data, case when nota_credito then 'Nota di credito ricevuta' else 'Fattura ricevuta' end, 'fattura', id::text, 'Fattura '||coalesce(numero,'') from f
    on conflict (origine,origine_chiave) do nothing returning id, origine_chiave
  ), r as (
    select i.id sid, f.* from ins i join f on f.id::text = i.origine_chiave
  ), righe as (
    select sid, '600.99' conto, (totale - imposta) importo, s, 'costo' k from r
    union all select sid, '110.01', imposta, s, 'iva' from r where imposta <> 0
    union all select sid, '200.01', (totale - coalesce(ritenuta,0)), s, 'deb' from r
    union all select sid, '200.02', coalesce(ritenuta,0), s, 'rit' from r where coalesce(ritenuta,0) <> 0
  )
  insert into public.scritture_righe(scrittura_id, conto, dare, avere)
  select sid, conto,
    case when (k in ('costo','iva') and s=1) or (k in ('deb','rit') and s=-1) then abs(importo) else 0 end,
    case when (k in ('deb','rit') and s=1) or (k in ('costo','iva') and s=-1) then abs(importo) else 0 end
  from righe where importo <> 0;
  get diagnostics nr = row_count; n := n + nr;

  -- Pagamenti registrati in prima nota e collegati a una fattura
  with p as (
    select p.id, p.data, p.importo, p.registro,
      case p.registro when 'cassa' then '100.01' when 'banca' then '100.02' when 'sumup' then '100.03' when 'carta' then '100.04' else '100.01' end liquidita
    from public.prima_nota p
    where p.fattura_id is not null and p.annullato_il is null and p.data >= date '2026-01-01' and p.importo <> 0
  ), ins as (
    insert into public.scritture(data,causale,origine,origine_chiave,descrizione)
    select data, 'Pagamento fattura', 'prima_nota', id::text, 'Pagamento '||registro from p
    on conflict (origine,origine_chiave) do nothing returning id, origine_chiave
  ), r as (
    select i.id sid, p.* from ins i join p on p.id::text = i.origine_chiave
  )
  insert into public.scritture_righe(scrittura_id, conto, dare, avere)
  select sid, '200.01', case when importo < 0 then abs(importo) else 0 end, case when importo > 0 then importo else 0 end from r
  union all
  select sid, liquidita, case when importo > 0 then importo else 0 end, case when importo < 0 then abs(importo) else 0 end from r;
  get diagnostics nr = row_count; n := n + nr;
  return n;
end $$;
revoke all on function public.scritture_genera_interna() from public, anon, authenticated;

create or replace function public.scritture_genera() returns integer
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  return public.scritture_genera_interna();
end $$;
grant execute on function public.scritture_genera() to authenticated;

create or replace view public.bilancio_verifica as
select c.codice, c.descrizione, c.tipo, c.voce_bilancio,
  coalesce(sum(r.dare),0) dare, coalesce(sum(r.avere),0) avere,
  coalesce(sum(r.dare),0) - coalesce(sum(r.avere),0) saldo,
  count(distinct r.scrittura_id) scritture
from public.piano_conti c
left join (select r.* from public.scritture_righe r join public.scritture s on s.id = r.scrittura_id and s.annullata_il is null) r on r.conto = c.codice
where public.ammesso()
group by c.codice, c.descrizione, c.tipo, c.voce_bilancio;
grant select on public.bilancio_verifica to authenticated;

create or replace view public.scritture_squadrate as
select s.id, s.data, s.causale, s.origine, s.origine_chiave, sum(r.dare) dare, sum(r.avere) avere
from public.scritture s join public.scritture_righe r on r.scrittura_id = s.id
where public.ammesso()
group by s.id having sum(r.dare) <> sum(r.avere);
grant select on public.scritture_squadrate to authenticated;

select public.scritture_genera_interna();
