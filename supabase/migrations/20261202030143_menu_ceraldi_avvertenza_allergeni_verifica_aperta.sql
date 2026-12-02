-- Avviso interno per le voci con riscontri ancora aperti nella matrice dei 14 allergeni.
-- L'avviso non è una dichiarazione di ingredienti o di tracce.
with testo as (
    select 'Può contenere allergeni · verifica aperta'::text as avviso
), voci as materialized (
    select r.id,r.nome
    from public.ricette r where r.web_dati ? 'riscontro_allergeni_20261202' and (exists (select 1 from jsonb_each_text(r.web_dati#>'{riscontro_allergeni_20261202,matrice}') esito where esito.value in ('Da verificare','Già a Menu · da verificare','Non documentato','Non risulta dalle fonti consultate')))
), ricettario as (
    update public.ricette r
    set web_dati = jsonb_set(
      case
        when jsonb_typeof(r.web_dati#>'{ricettario_unico,procedure}')='array'
        then jsonb_set(r.web_dati,'{ricettario_unico,procedure}',
               jsonb_build_array(jsonb_build_object('tipo','informazione','testo',t.avviso))
               || (r.web_dati#>'{ricettario_unico,procedure}'))
        else r.web_dati
      end,
      '{riscontro_allergeni_20261202,avvertenza}',to_jsonb(t.avviso)),
      aggiornata_il = now()
    from voci v cross join testo t
    where r.id = v.id
      and r.web_dati#>>'{riscontro_allergeni_20261202,avvertenza}' is distinct from t.avviso
    returning r.id
)
update public.prodotti p
set allergeni_fonte = concat_ws(' · ', t.avviso, nullif(p.allergeni_fonte,'')),
    aggiornato_il = now()
from voci r cross join testo t
where (r.id = md5('ceraldi-menu-ricettario:' || p.codice)::uuid
        or (r.id = p.ricetta_id and p.codice in ('PRD-000229','PRD-000240','PRD-000565'))
        or (p.codice = 'PRD-000555' and r.nome = 'arancini di riso funghi e provola (variante di: arancini di riso)'))
  and not p.allergeni_confermati
  and position(t.avviso in coalesce(p.allergeni_fonte,''))=0;
