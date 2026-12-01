-- Mantiene identità della ricetta e righe canoniche mentre cambia la scheda.
create or replace function public.ricettario_scheda_modifica(p_ricetta uuid,p_versione timestamptz,p_nome text,p_righe jsonb)
returns void language plpgsql security definer set search_path to '' as $$
declare
  scheda public.ricette%rowtype;
  riga jsonb;
  nome_modificato text := btrim(p_nome);
  canonico uuid;
  q numeric;
  u text;
begin
  if not public.ammesso() then raise exception 'Accesso non consentito'; end if;
  if coalesce(length(nome_modificato),0) not between 2 and 120 then raise exception 'Indica il nome della ricetta'; end if;
  if jsonb_typeof(p_righe) is distinct from 'array' then raise exception 'Ingredienti non validi'; end if;
  select * into scheda from public.ricette where id=p_ricetta and not nascosta for update;
  if not found or scheda.web_dati->'ricettario_unico' is null
    or scheda.web_dati #>> '{ricettario_unico,consultazione}' = 'true' then raise exception 'Scheda operativa non trovata'; end if;
  if scheda.aggiornata_il is distinct from p_versione then raise exception 'La scheda è stata aggiornata. Riaprila prima di salvare'; end if;
  insert into public.ricettario_backup(ricetta_id,motivo,dati)
  select scheda.id,'Modifica ricettario',jsonb_build_object('ricetta',to_jsonb(scheda),'ingredienti',
    coalesce(jsonb_agg(to_jsonb(i)) filter (where i.id is not null),'[]'::jsonb))
  from public.ricette_ingredienti i where i.ricetta_id=scheda.id;
  for riga in select value from jsonb_array_elements(p_righe) loop
    q := (riga->>'q')::numeric;
    u := nullif(btrim(riga->>'u'),'');
    canonico := (riga->>'canonico')::uuid;
    if q is not null and (q <= 0 or q >= 10000000) then raise exception 'Controlla le quantità'; end if;
    if canonico is not null and not exists(select 1 from public.nomi_nostri n where n.id=canonico) then raise exception 'Nome di magazzino non trovato'; end if;
    update public.ricette_ingredienti i
    set quantita=q,unita=u,nome_nostro_id=coalesce(canonico,i.nome_nostro_id)
    where i.id=(riga->>'id')::bigint and i.ricetta_id=p_ricetta;
    if not found then raise exception 'Riga ricetta non trovata'; end if;
  end loop;
  update public.ricette
  set aggiornata_il=now(),
    web_dati=jsonb_set(web_dati,'{ricettario_unico,nome}',to_jsonb(nome_modificato),true)
  where id=p_ricetta;
end
$$;
grant execute on function public.ricettario_scheda_modifica(uuid,timestamptz,text,jsonb) to authenticated;
