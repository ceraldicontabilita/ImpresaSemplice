-- Tabelle della referenza Sanpellegrino Silver e di alcuni distillati specifici.
-- Il dataset aggiorna soltanto schede di consultazione già associate per codice e nome.
with ricerca as materialized (
    select * from jsonb_to_recordset($fonti$
[
{"codice":"PRD-000360","nome":"Cocktail San Pellegrino Bianco","fonte":"https://www.sanpellegrino.com/it/bibite/silver-cocktail-sanpellegrino?_wrapper_format=html","nota":"Sanpellegrino Silver Cocktail. Il formato bianco in vetro da 20 cl corrisponde alla descrizione in fattura. La porzione intera dichiarata apporta 106 kcal.","tabella":{"base":"100 ml","kj":225,"kcal":53,"fonte":"https://www.sanpellegrino.com/it/bibite/silver-cocktail-sanpellegrino?_wrapper_format=html","nota":"Sanpellegrino Silver Cocktail. Il formato bianco in vetro da 20 cl corrisponde alla descrizione in fattura. La porzione intera dichiarata apporta 106 kcal.","grassi":0,"saturi":0,"carboidrati":12.8,"zuccheri":12.8,"proteine":0,"sale":0},"ingredienti":"Acqua, zucchero, anidride carbonica, aromi e acido citrico.","allergeni":null,"tracce":null,"procedura":null,"altre_fonti":["https://www.cicalia.com/it/bibite/63667-s-pellegrino-cocktail-bianco-cl20x4.html"],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 ml · 225 kJ / 53 kcal · grassi 0 g · saturi 0 g · carboidrati 12,8 g · zuccheri 12,8 g · proteine 0 g · sale 0 g"},
{"codice":"PRD-000280","nome":"Pampero Anniversario","fonte":"https://prikeshop.ee/product/pampero-aniversario/","nota":"Pampero Aniversario 40% vol da 70 cl. Base riportata dal distributore come 100 g.","tabella":{"base":"100 g","kj":943,"kcal":225,"fonte":"https://prikeshop.ee/product/pampero-aniversario/","nota":"Pampero Aniversario 40% vol da 70 cl. Base riportata dal distributore come 100 g."},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 g · 943 kJ / 225 kcal"},
{"codice":"PRD-000435","nome":"Oban 14y Single Malt","fonte":"https://www.alko.fi/sv/produkter/906087/oban-14-year-old-single-malt","nota":"Oban 14 anni Single Malt 43% vol.","tabella":{"base":"100 ml","kj":990,"kcal":240,"fonte":"https://www.alko.fi/sv/produkter/906087/oban-14-year-old-single-malt","nota":"Oban 14 anni Single Malt 43% vol."},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 ml · 990 kJ / 240 kcal"},
{"codice":"PRD-000380","nome":"Talisker 10y single mal Scotch","fonte":"https://www.heinemann-shop.com/en/global/talisker/talisker-10y-single-malt-scotch-whisky-45-8vol-1l-gp/p/000000000000051142/","nota":"Talisker 10 anni Single Malt 45,8% vol, bottiglia da 1 L.","tabella":{"base":"100 ml","kj":1052,"kcal":254,"fonte":"https://www.heinemann-shop.com/en/global/talisker/talisker-10y-single-malt-scotch-whisky-45-8vol-1l-gp/p/000000000000051142/","nota":"Talisker 10 anni Single Malt 45,8% vol, bottiglia da 1 L.","grassi":0,"carboidrati":0,"proteine":0},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 ml · 1052 kJ / 254 kcal · grassi 0 g · carboidrati 0 g · proteine 0 g"},
{"codice":"PRD-000300","nome":"J&B Scotch","fonte":"https://www.heinemann-shop.com/en/global/justerini-brooks/justerini-brooks-rare-blended-scotch-whisky-40vol-1l/p/000000000000012350/","nota":"Riferimento J&B Rare 40% vol da 1 L, verificare la variante della bottiglia in uso.","tabella":{"base":"100 ml","kj":919,"kcal":222,"fonte":"https://www.heinemann-shop.com/en/global/justerini-brooks/justerini-brooks-rare-blended-scotch-whisky-40vol-1l/p/000000000000012350/","nota":"Riferimento J&B Rare 40% vol da 1 L, verificare la variante della bottiglia in uso."},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 ml · 919 kJ / 222 kcal"},
{"codice":"PRD-000344","nome":"Glen Grant Scotch","fonte":"https://www.camparigroup.info/usa/it/the-glen-grant/10-years-old/","nota":"Riferimento The Glen Grant 10 anni 40% vol. Verificare l’invecchiamento indicato sulla bottiglia Ceraldi.","tabella":{"base":"1,5 fl oz USA (circa 44 ml)","kj":null,"kcal":98,"fonte":"https://www.camparigroup.info/usa/it/the-glen-grant/10-years-old/","nota":"Riferimento The Glen Grant 10 anni 40% vol. Verificare l’invecchiamento indicato sulla bottiglia Ceraldi.","grassi":0,"carboidrati":0,"proteine":0},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 1,5 fl oz USA (circa 44 ml) · 98 kcal · grassi 0 g · carboidrati 0 g · proteine 0 g"}
]
$fonti$::jsonb) as fonte(
        codice text, nome text, fonte text, nota text, tabella jsonb, ingredienti text,
        allergeni text[], tracce text[], procedura text, altre_fonti text[], allergeni_menu boolean, riga text
    )
), corrispondenze as materialized (
    select r.id, p.id prodotto_id, r.web_dati, x.*
    from ricerca x
    join public.prodotti p on p.codice = x.codice and p.nome = x.nome
    join public.ricette r on r.id = md5('ceraldi-menu-ricettario:' || p.codice)::uuid
    where r.fonte = 'menu_ricerca_20261202'
      and r.web_dati#>'{riscontro_carta,riferimento_20261202}' is null
      and (x.tabella is null or r.web_dati#>'{riscontro_carta,nutrizione}' = 'null'::jsonb)
), schede as (
    select c.id,
           (c.web_dati->'ricettario_unico') ||
           jsonb_strip_nulls(jsonb_build_object('testo_ingredienti', c.ingredienti)) ||
           jsonb_build_object('procedure', (
               select jsonb_agg(item order by posizione)
               from (
                   select case when c.riga is not null
                                    and t.item->>'testo' = 'Valori nutrizionali: scheda o dosi effettive da acquisire.'
                               then jsonb_build_object('tipo', 'informazione', 'testo', c.riga)
                               else t.item end as item, t.posizione
                   from jsonb_array_elements(c.web_dati#>'{ricettario_unico,procedure}') with ordinality as t(item,posizione)
                   union all
                   select jsonb_build_object('tipo','informazione','testo',c.procedura),1000 where c.procedura is not null
                   union all
                   select jsonb_build_object('tipo','informazione','testo',c.nota),1001
                   union all
                   select jsonb_build_object('tipo','informazione','testo','Fonte: ' || c.fonte),1002
                   union all
                   select jsonb_build_object('tipo','informazione','testo','Fonti aggiuntive: ' ||
                         array_to_string(c.altre_fonti,' · ')),1003
                   where cardinality(c.altre_fonti)>0
                   union all
                   select jsonb_build_object('tipo','informazione','testo','Allergeni documentati per la referenza citata: ' ||
                         (select string_agg(d.nome, ', ' order by d.ordine) from public.allergeni d where d.codice = any(c.allergeni))),1004
                   where cardinality(c.allergeni)>0
               ) righe
           )) catalogo,
           (c.web_dati->'riscontro_carta') ||
           jsonb_strip_nulls(jsonb_build_object('nutrizione',c.tabella,'riferimento_20261202',
               jsonb_strip_nulls(jsonb_build_object('fonte',c.fonte,'altre_fonti',c.altre_fonti,'nota',c.nota,
                    'allergeni_della_referenza',c.allergeni,'tracce_della_referenza',c.tracce)))) riscontro
    from corrispondenze c
), aggiorna_schede as (
    update public.ricette r
    set web_dati = jsonb_set(jsonb_set(r.web_dati,'{riscontro_carta}',s.riscontro),'{ricettario_unico}',s.catalogo),
        aggiornata_il = now()
    from schede s
    where r.id = s.id
    returning r.id
)
update public.prodotti p
set allergeni = array(select distinct a from unnest(coalesce(p.allergeni,'{}'::text[]) || c.allergeni) a order by a),
    allergeni_fonte = 'Riscontro per referenza da verificare sulla confezione · ' || c.fonte,
    aggiornato_il = now()
from corrispondenze c
join aggiorna_schede s on s.id = c.id
where p.id = c.prodotto_id and not p.allergeni_confermati and c.allergeni_menu
  and not coalesce(p.allergeni,'{}'::text[]) @> c.allergeni;
