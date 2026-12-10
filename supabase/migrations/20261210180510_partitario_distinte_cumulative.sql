-- Distinte cumulative: più righe del partitario sullo stesso bonifico (titolare, 10/12/2026).
-- L'indice unico su movimento_id lasciava senza collegamento le righe pagate con una distinta di più bonifici.
-- Al suo posto: indice semplice e controllo che la somma delle righe non superi l'importo del movimento.
alter table public.partitario_stipendi drop constraint partitario_stipendi_movimento_unico;
create index partitario_stipendi_movimento on public.partitario_stipendi (movimento_id);

create or replace function public.partitario_movimento_capienza()
 returns trigger
 language plpgsql
 set search_path to ''
as $function$
declare v_mov numeric; v_righe numeric;
begin
  if new.movimento_id is null then return null; end if;
  select -importo into v_mov from public.movimenti_banca where id = new.movimento_id;
  select coalesce(sum(importo), 0) into v_righe from public.partitario_stipendi
   where movimento_id = new.movimento_id and not coalesce(escluso, false);
  if v_righe > v_mov + 0.005 then
    raise exception 'le righe collegate al movimento % sommano % €, più del bonifico (% €)', new.movimento_id, v_righe, v_mov;
  end if;
  return null;
end $function$;

create constraint trigger partitario_movimento_capienza
  after insert or update of movimento_id, importo, escluso on public.partitario_stipendi
  deferrable initially deferred
  for each row execute function public.partitario_movimento_capienza();

-- Le 8 righe delle tre distinte BPM (somme esatte, composizione indicata dal titolare il 16/11/2026).
update public.partitario_stipendi set movimento_id = 12184 where id in (1705, 1706, 1710, 1711, 1713) and movimento_id is null; -- MB0B71042503, 4.961,94
update public.partitario_stipendi set movimento_id = 12182 where id in (1707, 1712) and movimento_id is null;                    -- MB0B71042504, 3.439,00
update public.partitario_stipendi set movimento_id = 12529 where id = 1715 and movimento_id is null;                              -- MB0B90967288, 2.469,00
