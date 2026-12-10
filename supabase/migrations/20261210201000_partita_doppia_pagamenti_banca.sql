-- Pagamenti collegati alla banca che non sono ancora in prima nota (273 su 292 ci sono già).
create or replace function public.scritture_genera_banca_interna() returns integer
language plpgsql security definer set search_path = '' as $$
declare nr integer;
begin
  with b as (
    select b.id, b.data_pagamento data, b.importo
    from public.banca_collegamenti b
    where b.annullato_il is null and b.fattura_id is not null and b.importo > 0 and b.data_pagamento >= date '2026-01-01'
      and not exists (select 1 from public.prima_nota pn where pn.movimento_id = b.movimento_id and pn.fattura_id = b.fattura_id and pn.annullato_il is null)
  ), ins as (
    insert into public.scritture(data,causale,origine,origine_chiave,descrizione)
    select data, 'Pagamento fattura', 'banca_collegamento', id::text, 'Pagamento in banca' from b
    on conflict (origine,origine_chiave) do nothing returning id, origine_chiave
  ), r as (select i.id sid, b.importo from ins i join b on b.id::text = i.origine_chiave)
  insert into public.scritture_righe(scrittura_id, conto, dare, avere)
  select sid, '200.01', importo, 0 from r union all select sid, '100.02', 0, importo from r;
  get diagnostics nr = row_count;
  return nr;
end $$;
revoke all on function public.scritture_genera_banca_interna() from public, anon, authenticated;

create or replace function public.scritture_genera() returns integer
language plpgsql security definer set search_path = '' as $$
begin
  if not public.ammesso() then raise exception 'non ammesso'; end if;
  return public.scritture_genera_interna() + public.scritture_genera_banca_interna();
end $$;
grant execute on function public.scritture_genera() to authenticated;

select public.scritture_genera_banca_interna();
