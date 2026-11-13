-- Atti amministrativi: segna un avviso come chiuso o lo riapre (unica scrittura della sezione 2).
create or replace function public.avviso_imposta_chiuso(p_id bigint, p_chiuso boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_id is null or p_chiuso is null then raise exception 'Dati mancanti'; end if;
  update public.avvisi
     set chiuso_il = case when p_chiuso then now() else null end,
         stato = case when p_chiuso then 'chiuso' else 'aperto' end
   where id = p_id;
  if not found then raise exception 'Atto non trovato'; end if;
end $$;

revoke all on function public.avviso_imposta_chiuso(bigint, boolean) from public;
grant execute on function public.avviso_imposta_chiuso(bigint, boolean) to authenticated;
