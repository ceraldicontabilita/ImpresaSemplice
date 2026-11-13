-- Aggancio degli assegni a importo esatto: due cautele in più.
--  • Veto del rapporto del titolare: se «Fatture ricevute 2026» indica per quel numero di assegno un'altra fattura, non si associa
--    (la fattura giusta può non essere ancora importata).
--  • Un assegno la cui associazione è stata ritirata non si ripropone da solo.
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
        and not exists (
          select 1 from public.report_fatture_2026 rp
          where rp.movimenti like '%' || a.numero || '%'
            and f.numero not like '%' || rp.numero)
        and not exists (
          select 1 from public.banca_collegamenti_conferme cf
          join public.banca_collegamenti k2 on k2.id = cf.collegamento_id
          where k2.movimento_id = a.movimento_id and k2.annullato_il is not null)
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
