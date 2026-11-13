-- Assegni transitati in banca: associazione alla fattura quando l'importo coincide al centesimo e c'è UNA sola possibilità
-- (un solo candidato per l'assegno e un solo assegno per la fattura). L'associazione si fa subito ma resta «da confermare»:
-- il titolare la conferma o la ritira (banca_scollega). Niente si cancella.
--  • Solo fatture ricevute del 2026 (regola: contabilità dal 2026), con data non successiva all'assegno e non più vecchie di 150 giorni.
--  • Solo fatture senza altri collegamenti attivi; esclusi i fornitori «non si paga».
--  • Due candidati uguali (stesso importo) = nessuna associazione: resta la proposta che sceglie il titolare.

create table if not exists public.banca_collegamenti_conferme (
  collegamento_id bigint primary key references public.banca_collegamenti (id) on delete restrict,
  proposto_il     timestamptz not null default now(),
  confermato_il   timestamptz,
  confermato_da   text
);
alter table public.banca_collegamenti_conferme enable row level security;
create policy lettura_ammessi on public.banca_collegamenti_conferme for select to authenticated using ((select public.ammesso()));
revoke all on public.banca_collegamenti_conferme from anon, authenticated;
grant select on public.banca_collegamenti_conferme to authenticated;

create or replace function public.assegni_aggancia_esatti()
returns integer
language plpgsql security definer set search_path = ''
as $$
declare
  n integer := 0;
  r record;
  nuovo bigint;
begin
  for r in
    with a as (
      select b.movimento_id, b.numero, b.data, b.importo
      from public.assegni_banca b
      where b.data >= date '2026-01-01' and b.collegato = 0 and b.volte = 1
        and (b.importo_registrato is null or b.importo_registrato = b.importo)
    ), c as (
      select a.movimento_id, a.numero, a.importo, f.id as fattura_id,
             count(*) over (partition by a.movimento_id) as cand_mov,
             count(*) over (partition by f.id) as mov_fatt
      from a
      join public.fatture f
        on f.verso = 'ricevuta' and f.data >= date '2026-01-01' and not coalesce(f.nota_credito, false)
       and coalesce(f.netto_da_pagare, f.totale) = a.importo
       and f.data <= a.data and f.data >= a.data - 150
      where not exists (select 1 from public.banca_collegamenti k where k.fattura_id = f.id and k.annullato_il is null)
        and not exists (select 1 from public.anagrafica_fornitori g where g.soggetto_id = f.soggetto_id and g.metodo_pagamento = 'non si paga')
    )
    select * from c where cand_mov = 1 and mov_fatt = 1
  loop
    insert into public.banca_collegamenti (movimento_id, fattura_id, importo, esito, motivo)
    values (r.movimento_id, r.fattura_id, r.importo, 'automatico',
            'Assegno n. ' || r.numero || ': importo uguale al centesimo, una sola fattura possibile. Da confermare dal titolare')
    returning id into nuovo;
    insert into public.banca_collegamenti_conferme (collegamento_id) values (nuovo);
    n := n + 1;
  end loop;
  return n;
end;
$$;
revoke execute on function public.assegni_aggancia_esatti() from public, anon, authenticated;

-- Il titolare conferma l'associazione: da quel momento vale come collegamento deciso dal titolare.
create or replace function public.assegno_conferma(p_collegamento bigint)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not (select public.ammesso()) then
    raise exception 'Accesso non ammesso';
  end if;
  update public.banca_collegamenti_conferme
     set confermato_il = now(), confermato_da = (select auth.jwt() ->> 'email')
   where collegamento_id = p_collegamento and confermato_il is null;
  if not found then
    raise exception 'Nessuna associazione da confermare con questo numero';
  end if;
  update public.banca_collegamenti set esito = 'titolare' where id = p_collegamento;
end;
$$;
revoke execute on function public.assegno_conferma(bigint) from public, anon;
grant execute on function public.assegno_conferma(bigint) to authenticated;

-- Associazioni in attesa di conferma (e già confermate, per lo storico), con i dati da mostrare.
create or replace view public.assegni_da_confermare with (security_invoker = true) as
select c.collegamento_id, k.movimento_id, b.numero, b.data, b.importo, f.numero as fattura, f.data as data_fattura,
       s.denominazione, c.proposto_il, c.confermato_il
from public.banca_collegamenti_conferme c
join public.banca_collegamenti k on k.id = c.collegamento_id and k.annullato_il is null
join public.assegni_banca b on b.movimento_id = k.movimento_id
join public.fatture f on f.id = k.fattura_id
join public.soggetti s on s.id = f.soggetto_id;
revoke all on public.assegni_da_confermare from anon;
grant select on public.assegni_da_confermare to authenticated;
