-- Satispay: il giro non prendeva nessun riepilogo perché cercava «Totale netto» in minuscolo, mentre nel
-- riepilogo è «Totale Netto». La ricerca dei candidati ignora ora le maiuscole.

create or replace function public.leggi_satispay(p_limite integer default 100) returns integer
language plpgsql security definer set search_path = '' as $$
declare r record; n int := 0;
begin
  for r in
    select d.id from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where t.testo ~ 'Satispay Business' and t.testo ~ 'Periodo di riferimento' and t.testo ~* 'Totale netto'
      and not exists (select 1 from public.satispay_mesi s where s.documento_id = d.id)
      and coalesce(d.categoria, '') not like 'Da eliminare%'
      and coalesce(d.motivo, '') not like '%non quadra%'
    order by d.id
    limit p_limite
  loop
    perform public.carica_satispay(r.id);
    n := n + 1;
  end loop;
  return n;
end $$;
