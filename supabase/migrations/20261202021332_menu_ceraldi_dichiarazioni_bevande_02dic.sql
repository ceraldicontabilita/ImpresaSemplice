-- Dichiarazioni nutrizionali di bevande e varianti commerciali del Menu Ceraldi.
-- Il dataset aggiorna soltanto schede di consultazione già associate per codice e nome.
with ricerca as materialized (
    select * from jsonb_to_recordset($fonti$
[
{"codice":"PRD-000296","nome":"Aperol Soda","fonte":"https://www.bernabei.it/foodlabel/a11--aperol-soda-10-cl-confezione-48-bottiglie","nota":"Dichiarazione Aperol Soda in bottiglia da 12,5 cl.","tabella":{"base":"100 ml","kj":440,"kcal":105,"grassi":0,"saturi":0,"carboidrati":12,"zuccheri":6,"proteine":0,"sale":0,"fonte":"https://www.bernabei.it/foodlabel/a11--aperol-soda-10-cl-confezione-48-bottiglie","nota":"Dichiarazione Aperol Soda in bottiglia da 12,5 cl."},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 ml · 440 kJ / 105 kcal · grassi 0 g · saturi 0 g · carboidrati 12 g · zuccheri 6 g · proteine 0 g · sale 0 g"},
{"codice":"PRD-000408","nome":"Pastis 51","fonte":"https://www.aecoctrade.es/es/producto/S8gdBpGZ1gRw6sJC6qm7R4","nota":"Pastis 51 al 45% vol, prodotto puro. La diluizione al servizio cambia i valori per 100 ml.","tabella":{"base":"100 ml","kj":1074,"kcal":257,"grassi":0,"saturi":0,"carboidrati":2.1,"zuccheri":2.1,"proteine":0,"sale":0,"fonte":"https://www.aecoctrade.es/es/producto/S8gdBpGZ1gRw6sJC6qm7R4","nota":"Pastis 51 al 45% vol, prodotto puro. La diluizione al servizio cambia i valori per 100 ml."},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":["https://www.intermarche.com/produit/pastis-de-marseille-anise-45%25/3047100000230"],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 ml · 1074 kJ / 257 kcal · grassi 0 g · saturi 0 g · carboidrati 2,1 g · zuccheri 2,1 g · proteine 0 g · sale 0 g"},
{"codice":"PRD-000434","nome":"Pernod Ricard","fonte":"https://www.pernod-ricard.com/en/brands/ricard","nota":"Riferimento Ricard Original. La voce Menu è ambigua: confrontare la bottiglia perché Pernod Anis ha una propria ricetta.","tabella":{"base":"100 ml","kj":1053,"kcal":252,"grassi":0,"saturi":0,"carboidrati":1,"zuccheri":1,"proteine":0,"sale":0,"fonte":"https://www.pernod-ricard.com/en/brands/ricard","nota":"Riferimento Ricard Original. La voce Menu è ambigua: confrontare la bottiglia perché Pernod Anis ha una propria ricetta."},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 ml · 1053 kJ / 252 kcal · grassi 0 g · saturi 0 g · carboidrati 1 g · zuccheri 1 g · proteine 0 g · sale 0 g"},
{"codice":"PRD-000457","nome":"Schweppes Arancia","fonte":"https://www.spesasicura.com/product/schweppes-arancia-ml180x4-id-9049","nota":"Schweppes Arancia 180 ml, versione al 12% di succo.","tabella":{"base":"100 ml","kj":202,"kcal":48,"grassi":0,"saturi":0,"carboidrati":11.4,"zuccheri":11.3,"proteine":0.1,"sale":0,"fonte":"https://www.spesasicura.com/product/schweppes-arancia-ml180x4-id-9049","nota":"Schweppes Arancia 180 ml, versione al 12% di succo."},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 ml · 202 kJ / 48 kcal · grassi 0 g · saturi 0 g · carboidrati 11,4 g · zuccheri 11,3 g · proteine 0,1 g · sale 0 g"},
{"codice":"PRD-000379","nome":"Hennessy V.S.O.P","fonte":"https://www.alko.fi/en/products/000892/Hennessy-VSOP/","nota":"Cognac Hennessy VSOP. Energia riportata nella scheda della bottiglia.","tabella":{"base":"100 ml","kj":940,"kcal":230,"fonte":"https://www.alko.fi/en/products/000892/Hennessy-VSOP/","nota":"Cognac Hennessy VSOP. Energia riportata nella scheda della bottiglia."},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 ml · 940 kJ / 230 kcal"},
{"codice":"PRD-000283","nome":"Bombay","fonte":"https://www.bernabei.it/foodlabel/1755--gin-bombay-sapphire-1litro","nota":"Bombay Sapphire, bottiglia da 1 L. Valori del solo gin. Per il gin tonic registrare quantità e tonica.","tabella":{"base":"100 ml","kj":920,"kcal":220,"grassi":0,"saturi":0,"carboidrati":0,"zuccheri":0,"proteine":0,"sale":0,"fonte":"https://www.bernabei.it/foodlabel/1755--gin-bombay-sapphire-1litro","nota":"Bombay Sapphire, bottiglia da 1 L. Valori del solo gin. Per il gin tonic registrare quantità e tonica."},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 ml · 920 kJ / 220 kcal · grassi 0 g · saturi 0 g · carboidrati 0 g · zuccheri 0 g · proteine 0 g · sale 0 g"},
{"codice":"PRD-000258","nome":"Tanqueray","fonte":"https://coopacasa.coopetruria.coop.it/vini-birre-e-liquori/liquori-e-distillati/gin/1161555.html","nota":"Riferimento Tanqueray London Dry 43,1% vol. Per il gin tonic registrare quantità e tonica.","tabella":{"base":"100 ml","kj":996,"kcal":238,"fonte":"https://coopacasa.coopetruria.coop.it/vini-birre-e-liquori/liquori-e-distillati/gin/1161555.html","nota":"Riferimento Tanqueray London Dry 43,1% vol. Per il gin tonic registrare quantità e tonica."},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 ml · 996 kJ / 238 kcal"},
{"codice":"PRD-000254","nome":"Havana 7 Anos","fonte":"https://profi.pernod-ricard.cz/brand/havana-club/","nota":"Dichiarazione Pernod Ricard per Havana Club Añejo 7 Años 40% vol.","tabella":{"base":"100 ml","kj":931.7,"kcal":222.6,"grassi":0,"saturi":0,"carboidrati":0.4,"zuccheri":0.4,"proteine":0,"sale":0,"fonte":"https://profi.pernod-ricard.cz/brand/havana-club/","nota":"Dichiarazione Pernod Ricard per Havana Club Añejo 7 Años 40% vol."},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 ml · 931,7 kJ / 222,6 kcal · grassi 0 g · saturi 0 g · carboidrati 0,4 g · zuccheri 0,4 g · proteine 0 g · sale 0 g"},
{"codice":"PRD-000318","nome":"Spremuta di Melagrana","fonte":"https://videoelearning.clio.it/3241/allegati/Banca_dati_alimenti.pdf#page=361","nota":"Valore compositivo di riferimento BDA per succo fresco senza aggiunte. Varietà e maturazione possono cambiare il dato.","tabella":{"base":"100 g di succo fresco","kj":null,"kcal":44,"saturi":0,"carboidrati":11.6,"zuccheri":11.6,"proteine":0.2,"fonte":"https://videoelearning.clio.it/3241/allegati/Banca_dati_alimenti.pdf#page=361","nota":"Valore compositivo di riferimento BDA per succo fresco senza aggiunte. Varietà e maturazione possono cambiare il dato.","stimato":true},"ingredienti":null,"allergeni":null,"tracce":null,"procedura":null,"altre_fonti":[],"allergeni_menu":false,"riga":"Valori nutrizionali per 100 g di succo fresco · 44 kcal · saturi 0 g · carboidrati 11,6 g · zuccheri 11,6 g · proteine 0,2 g"},
{"codice":"PRD-000428","nome":"Martini bianco/rosso/rosato/extra dry","fonte":"https://www.heinemann-shop.com/en/global/martini/martini-bianco-15vol-1l/p/000000000001694959/","nota":"Ogni valore si riferisce a 100 ml della singola variante. Le quattro schede dichiarano solfiti.","tabella":{"base":"100 ml","kj":null,"kcal":null,"fonte":"https://www.heinemann-shop.com/en/global/martini/martini-bianco-15vol-1l/p/000000000001694959/","nota":"Ogni valore si riferisce a 100 ml della singola variante. Le quattro schede dichiarano solfiti.","varianti":[{"nome":"Bianco 15% vol","kj":625,"kcal":150,"base":"100 ml","fonte":"https://www.heinemann-shop.com/en/global/martini/martini-bianco-15vol-1l/p/000000000001694959/","grassi":0,"saturi":0,"carboidrati":16,"zuccheri":16,"proteine":0,"sale":0},{"nome":"Rosso 15% vol","kj":605,"kcal":145,"base":"100 ml","fonte":"https://www.heinemann-shop.com/en/global/martini/martini-rosso-15vol-1l/p/000000000001694996/","grassi":0,"saturi":0,"carboidrati":15,"zuccheri":15,"proteine":0,"sale":0},{"nome":"Rosato 15% vol","kj":625,"kcal":150,"base":"100 ml","fonte":"https://hme.heinemann-shop.com/en/global/martini/martini-rosato-15vol-1l/p/000000000001694958/","grassi":0,"saturi":0,"carboidrati":16,"zuccheri":16,"proteine":0,"sale":0},{"nome":"Extra Dry 18% vol","kj":395,"kcal":95,"base":"100 ml","fonte":"https://www.heinemann-shop.com/en/global/martini/martini-extra-dry-18vol-1l/p/000000000001694926/"}]},"ingredienti":null,"allergeni":["solfiti"],"tracce":null,"procedura":null,"altre_fonti":["https://www.heinemann-shop.com/en/global/martini/martini-bianco-15vol-1l/p/000000000001694959/","https://www.heinemann-shop.com/en/global/martini/martini-rosso-15vol-1l/p/000000000001694996/","https://hme.heinemann-shop.com/en/global/martini/martini-rosato-15vol-1l/p/000000000001694958/","https://www.heinemann-shop.com/en/global/martini/martini-extra-dry-18vol-1l/p/000000000001694926/"],"allergeni_menu":false,"riga":"Valori per 100 ml della singola variante. Bianco 15% vol · 625 kJ / 150 kcal · grassi 0 g · saturi 0 g · carboidrati 16 g · zuccheri 16 g · proteine 0 g · sale 0 g | Rosso 15% vol · 605 kJ / 145 kcal · grassi 0 g · saturi 0 g · carboidrati 15 g · zuccheri 15 g · proteine 0 g · sale 0 g | Rosato 15% vol · 625 kJ / 150 kcal · grassi 0 g · saturi 0 g · carboidrati 16 g · zuccheri 16 g · proteine 0 g · sale 0 g | Extra Dry 18% vol · 395 kJ / 95 kcal"}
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
