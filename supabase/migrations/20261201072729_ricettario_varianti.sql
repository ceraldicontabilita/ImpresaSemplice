-- Le varianti nuove usano la distinta della base e solo le aggiunte.
create or replace function public.ricettario_variante_crea(p_base uuid,p_nome text,p_ingredienti jsonb)
returns uuid language plpgsql security definer set search_path to '' as $$
declare
  base public.ricette%rowtype;
  nuovo uuid;
  nome_nuovo text := btrim(p_nome);
  nome_base text;
  riga record;
  canonico text;
begin
  if not public.ammesso() then raise exception 'Accesso non consentito'; end if;
  if coalesce(length(nome_nuovo),0) not between 2 and 120 then raise exception 'Indica il nome della variante'; end if;
  if jsonb_typeof(p_ingredienti) is distinct from 'array' then raise exception 'Indica gli ingredienti aggiunti'; end if;
  if jsonb_array_length(p_ingredienti) not between 1 and 30 then raise exception 'Indica da 1 a 30 ingredienti aggiunti'; end if;

  select * into base from public.ricette where id=p_base and not nascosta for update;
  if not found or base.web_dati #>> '{ricettario_unico,card}' is distinct from 'true'
      or base.web_dati #>> '{ricettario_unico,consultazione}' = 'true' then
    raise exception 'Scegli una ricetta base operativa';
  end if;
  nome_base := coalesce(base.web_dati #>> '{ricettario_unico,nome}',base.nome);
  if lower(nome_base)=lower(nome_nuovo) or exists (
    select 1 from public.ricette r where not r.nascosta and
      r.web_dati #>> '{ricettario_unico,padre}'=p_base::text and
      lower(coalesce(r.web_dati #>> '{ricettario_unico,nome}',r.nome))=lower(nome_nuovo)
  ) then raise exception 'Esiste già una ricetta con questo nome'; end if;

  insert into public.ricette(nome,base_id,dosi_base,porzioni,peso_pezzo_g,semilavorato,fonte,web_dati)
  values(nome_nuovo,p_base,base.dosi_base,base.porzioni,base.peso_pezzo_g,base.semilavorato,'Ricettario · variante del laboratorio',
    jsonb_build_object('ricettario_unico',jsonb_build_object('nome',nome_nuovo,'etichetta',nome_nuovo,'padre',p_base,
      'card',false,'consultazione',false,'modalita','personalizzata','unita',base.web_dati #>> '{ricettario_unico,unita}',
      'reparto',base.web_dati #>> '{ricettario_unico,reparto}','ruolo',base.web_dati #>> '{ricettario_unico,ruolo}')))
  returning id into nuovo;

  for riga in select value,ordinality from jsonb_array_elements(p_ingredienti) with ordinality loop
    select n.nome into canonico from public.nomi_nostri n where n.id=(riga.value->>'id')::uuid;
    if not found or coalesce((riga.value->>'q')::numeric,0) <= 0 or riga.value->>'u' is null
      or riga.value->>'u' not in ('g','kg','ml','l','pz') then raise exception 'Controlla ingrediente, quantità e unità'; end if;
    insert into public.ricette_ingredienti(ricetta_id,ordine,testo,nome_nostro_id,quantita,unita)
    values(nuovo,riga.ordinality,canonico,(riga.value->>'id')::uuid,(riga.value->>'q')::numeric,riga.value->>'u');
  end loop;
  return nuovo;
end
$$;

create or replace function public.ricettario_variante_archivia(p_ricetta uuid)
returns void language plpgsql security definer set search_path to '' as $$
declare variante public.ricette%rowtype;
begin
  if not public.ammesso() then raise exception 'Accesso non consentito'; end if;
  select * into variante from public.ricette where id=p_ricetta for update;
  if not found or variante.web_dati #>> '{ricettario_unico,padre}' is null then raise exception 'Variante non trovata'; end if;
  if variante.nascosta then return; end if;
  insert into public.ricettario_backup(ricetta_id,motivo,dati) values (variante.id,'Variante archiviata',to_jsonb(variante));
  update public.ricette set nascosta=true where id=variante.id;
end
$$;

grant execute on function public.ricettario_variante_crea(uuid,text,jsonb) to authenticated;
grant execute on function public.ricettario_variante_archivia(uuid) to authenticated;
