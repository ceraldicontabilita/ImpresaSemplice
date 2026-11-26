CREATE OR REPLACE FUNCTION public.lotti_web_v32_bootstrap()
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare s jsonb;
begin
 if current_user not in ('postgres','service_role') then raise insufficient_privilege; end if;
 select valore::jsonb into s from public.impostazioni where chiave='lotti_web_v32_interfaccia';
 return jsonb_build_object('snapshot',s,
 'ricette',(select coalesce(jsonb_agg(to_jsonb(r) order by r.id),'[]') from public.ricette r),
 'ingredienti',(select coalesce(jsonb_agg(to_jsonb(i) order by i.ricetta_id,i.ordine,i.id),'[]') from public.ricette_ingredienti i),
 'nomi',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'nome',nome,'illimitato',illimitato)),'[]') from public.nomi_nostri),
 'libro_menu',(select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'nome',p.nome,'categoria',c.nome,'ricetta_id',p.ricetta_id,'allergeni',p.allergeni,'confermati',p.allergeni_confermati,'tracce',p.tracce,'modifica',p.aggiornato_il) order by p.id),'[]') from public.prodotti p left join public.menu_categorie c on c.id=p.categoria_id where p.visibilita<>'nascosto'),
 'libro_schede',(select coalesce(jsonb_agg(jsonb_build_object('id',t.id,'ingrediente',t.nome_nostro_id,'modifica',t.aggiornato_il,'confermata',t.confermata,'composizione',t.ingredienti,'allergeni',t.allergeni,'tracce',t.tracce) order by t.id),'[]') from public.schede_tecniche t),
 'libro_basi',(select coalesce(jsonb_agg(jsonb_build_object('ricetta',b.ricetta_id,'base',b.base_id) order by b.ricetta_id,b.base_id),'[]') from public.ricette_basi b),
 'foto',(select coalesce(jsonb_agg(to_jsonb(i)),'[]') from public.ricette_immagini i where i.url is not null));
end $function$;
