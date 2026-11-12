-- Aggancio automatico banca ↔ fatture (controllo del 12/11/2026). Due correzioni:
-- 1) un collegamento automatico si fa solo se la fattura ha un solo movimento candidato e il movimento ha una sola
--    fattura candidata. Caso reale: tre fatture con due addebiti ciascuna, entrambi di importo intero (possibile
--    doppio pagamento): non si collegano da soli, restano per il titolare (regola dei doppi pagamenti);
-- 2) prima dell'inserimento il filtro «fattura già collegata» non vedeva le righe dello stesso lotto: ora il lotto
--    è già ridotto a coppie uniche, così un solo errore non annulla tutto il lotto.

create or replace function public.banca_aggancia_automatici()
returns integer
language plpgsql security definer set search_path = ''
as $$
declare
  n integer := 0;
begin
  with candidati as (
    select m.id as movimento_id, x.fattura_id, abs(m.importo) as importo, x.numero_in_causale, x.nome_in_causale,
           count(*) filter (where x.numero_in_causale or x.nome_in_causale) over (partition by m.id) as n_segni
    from public.movimenti_banca m
    cross join lateral public.banca_candidati(m.id) x
    where m.data_contabile >= date '2026-01-01'
      and not exists (select 1 from public.banca_collegamenti b where b.movimento_id = m.id and b.annullato_il is null)
  ), sicuri as (
    select movimento_id, fattura_id, importo,
           case when numero_in_causale then 'numero fattura nella causale'
                else 'nome del fornitore nella causale' end as segno
    from candidati
    where n_segni = 1 and (numero_in_causale or nome_in_causale)
      and not exists (select 1 from public.banca_collegamenti b where b.fattura_id = candidati.fattura_id and b.annullato_il is null)
  ), unici as (
    select s.* from sicuri s
    where (select count(*) from sicuri t where t.fattura_id = s.fattura_id) = 1
      and (select count(*) from sicuri t where t.movimento_id = s.movimento_id) = 1
  ), inseriti as (
    insert into public.banca_collegamenti (movimento_id, fattura_id, importo, esito, motivo)
    select movimento_id, fattura_id, importo, 'automatico',
           'Importo esatto al centesimo, unico candidato con segno: ' || segno
    from unici
    on conflict do nothing
    returning 1
  )
  select count(*) into n from inseriti;
  return n;
end;
$$;
