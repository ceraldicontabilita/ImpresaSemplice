-- Consente di leggere le fonti della singola referenza dalla scheda ricetta.
create or replace function public.ricetta_riscontro_allergeni(p_ricetta uuid)
returns jsonb language sql stable security invoker set search_path='' as $fn$
 with recursive albero(id) as (
  select p_ricetta union
  select c.id from albero a cross join lateral (
   select base_id id from public.ricette r where r.id=a.id and base_id is not null
   union select b.base_id from public.ricette_basi b where b.ricetta_id=a.id
  ) c
 ), ingredienti as (
  select distinct coalesce(i.nome_nostro_id,nn.id) id,i.testo
  from public.ricette_ingredienti i join albero a on a.id=i.ricetta_id
  left join public.nomi_nostri nn on i.nome_nostro_id is null and lower(trim(nn.nome))=lower(trim(i.testo))
 ), elenco as (
  select distinct i.id from ingredienti i where i.id is not null
 ), collegati as (
  select e.id, n.nome, bool_or(a.righe_contiene>0) si,bool_or(a.righe_non_contiene>0) no,
   array(select distinct x from unnest(st.allergeni || coalesce(array(
    select distinct c from public.lotti_dichiarazioni_allergeni f cross join lateral unnest(f.presenti) c where f.nome_nostro_id=e.id),'{}')) x order by x) presenti,
   array(select distinct x from unnest(st.tracce || coalesce(array(
    select distinct c from public.lotti_dichiarazioni_allergeni f cross join lateral unnest(f.tracce) c where f.nome_nostro_id=e.id),'{}')) x order by x) tracce,
   array(select distinct c from public.lotti_dichiarazioni_allergeni f cross join lateral unnest(f.da_verificare) c where f.nome_nostro_id=e.id order by c) verifica
  from elenco e join public.nomi_nostri n on n.id=e.id
  left join public.lotti_dichiarazioni_allergeni a on a.nome_nostro_id=e.id
  left join public.schede_tecniche st on st.nome_nostro_id=e.id and st.confermata
  where a.nome_file is not null or st.id is not null
  group by e.id,n.nome,st.allergeni,st.tracce
 )
 select jsonb_build_object('ingredienti',coalesce((select jsonb_agg(jsonb_build_object('nome_nostro_id',id,'nome',nome,'si',si,'no',no,
  'presenti',presenti,'tracce',tracce,'verifica',verifica) order by nome) from collegati),'[]'),
  'senza_riscontro',coalesce((select jsonb_agg(testo order by testo) from (select distinct i.testo from ingredienti i where not exists(select from collegati c where c.id=i.id)) t),'[]'))
$fn$;

