-- Valori nutrizionali aggiuntivi delle etichette individuate.
with ricerca as (
    select *
    from jsonb_to_recordset($tabelle$
[
{"codice":"PRD-000281","nome":"Averna","tabella":{"base":"100 ml","kj":1050,"kcal":250,"fonte":"https://www.bernabei.it/foodlabel/5907--amaro-averna-1litro","nota":"Etichetta Amaro Averna 1 L."},"riga":"Valori nutrizionali per 100 ml · 1050 kJ / 250 kcal"},
{"codice":"PRD-000294","nome":"Spremuta di Pompelmo","tabella":{"base":"100 g","kj":163,"kcal":39,"fonte":"https://www.ars.usda.gov/ARSUserFiles/80400535/Data/SR/SR28/reports/sr28fg09.pdf#page=368","nota":"USDA, succo fresco di pompelmo rosa senza zucchero. Valore indicativo."},"riga":"Valori nutrizionali per 100 g · 163 kJ / 39 kcal"},
{"codice":"PRD-000301","nome":"Zacapa 23 Anos","tabella":{"base":"100 ml","kj":964,"kcal":230,"fonte":"https://wedl.scanner.popscan.ch/dta.php/vendfiles/wedl/prodspecs/de/042839.pdf#page=1","nota":"Zacapa Solera 23, dati Diageo per bottiglia 0,7 L."},"riga":"Valori nutrizionali per 100 ml · 964 kJ / 230 kcal"},
{"codice":"PRD-000304","nome":"Botanist","tabella":{"base":"25 ml di gin liscio","kj":263,"kcal":64,"fonte":"https://www.thebotanist.com/en-us/products/the-botanist-70cl","nota":"The Botanist Islay Dry Gin. La tonica è esclusa dal valore."},"riga":"Valori nutrizionali per 25 ml di gin liscio · 263 kJ / 64 kcal"},
{"codice":"PRD-000323","nome":"Chivas Regal Scotch","tabella":{"base":"100 ml","kj":null,"kcal":221,"fonte":"https://www.pernod-ricard.com/en/brands/chivas","nota":"Chivas Regal 12 anni, 40% vol. Per altre gradazioni usare la rispettiva colonna."},"riga":"Valori nutrizionali per 100 ml · 221 kcal"},
{"codice":"PRD-000325","nome":"Unicum","tabella":{"base":"100 ml","kj":1248,"kcal":297,"fonte":"https://shop.altasferasicilia.it/spesa-consegna-domicilio/97015/prodotto/unicum-unicum-zwack-100-cl-1256700","nota":"Valore in etichetta Unicum Zwack 100 cl."},"riga":"Valori nutrizionali per 100 ml · 1248 kJ / 297 kcal"},
{"codice":"PRD-000327","nome":"Hendrick’s","tabella":{"base":"100 ml di gin liscio","kj":947,"kcal":229,"fonte":"https://www.williamgrant.com/product-information?ageVer=1","nota":"Hendrick’s Original 41,4% vol. Esclusa la tonica.","grassi":0,"saturi":0,"carboidrati":"<0,1","zuccheri":"<0,1","proteine":0,"fibre":0,"sale":0},"riga":"Valori nutrizionali per 100 ml di gin liscio · 947 kJ / 229 kcal · grassi 0 g · saturi 0 g · carboidrati <0,1 g · zuccheri <0,1 g · proteine 0 g · fibre 0 g · sale 0 g"},
{"codice":"PRD-000343","nome":"Courvoisier V.S","tabella":{"base":"1,5 fl oz (circa 44 ml)","kj":null,"kcal":99,"fonte":"https://www.camparigroup.info/usa/it/courvoisier/courvoisier-vs-19/","nota":"Scheda USA Courvoisier V.S 40% vol, verificare equivalenza per la bottiglia in uso.","grassi":0,"carboidrati":0.4},"riga":"Valori nutrizionali per 1,5 fl oz (circa 44 ml) · 99 kcal · grassi 0 g · carboidrati 0.4 g"},
{"codice":"PRD-000409","nome":"Laphoraig 10y Single Malt","tabella":{"base":"100 ml","kj":926,"kcal":221,"fonte":"https://www.tesco.ie/shop/en-IE/products/256706597","nota":"Laphroaig 10 anni, bottiglia 70 cl; verificare la gradazione."},"riga":"Valori nutrizionali per 100 ml · 926 kJ / 221 kcal"},
{"codice":"PRD-000432","nome":"Schweppes al Limone","tabella":{"base":"100 ml","kj":211,"kcal":50,"fonte":"https://decoacasa.multicedi.it/spesa-ritiro-negozio/ss-7-bis-560/prodotto/schweppes-schweppes-limone-018-l-ow-x4-49137","nota":"Schweppes Limone da succhi 12%, formato 0,18 L. Verificare etichetta."},"riga":"Valori nutrizionali per 100 ml · 211 kJ / 50 kcal"},
{"codice":"PRD-000450","nome":"Lagavulin 16y Single Malt","tabella":{"base":"100 ml","kj":994,"kcal":238,"fonte":"https://www.weinquelle.com/datenblaetter/s181.pdf#page=1","nota":"Lagavulin 16 anni, dati da scheda tecnica di prodotto."},"riga":"Valori nutrizionali per 100 ml · 994 kJ / 238 kcal"},
{"codice":"PRD-000452","nome":"Monkey tonic","tabella":{"base":"100 ml di gin liscio","kj":1079,"kcal":260,"fonte":"https://www.pernod-ricard.com/en/brands/monkey-47","nota":"Monkey 47 Schwarzwald Dry Gin 47% vol, esclusa la tonica.","grassi":0,"saturi":0},"riga":"Valori nutrizionali per 100 ml di gin liscio · 1079 kJ / 260 kcal · grassi 0 g · saturi 0 g"}
]
$tabelle$::jsonb) as fonte(codice text, nome text, tabella jsonb, riga text)
), schede as (
    select r.id, x.tabella,
           (select jsonb_agg(item order by posizione)
            from (
                select case when t.item->>'testo' = 'Valori nutrizionali: scheda o dosi effettive da acquisire.'
                            then jsonb_build_object('tipo', 'informazione', 'testo', x.riga)
                            else t.item end as item, t.posizione
                from jsonb_array_elements(r.web_dati#>'{ricettario_unico,procedure}') with ordinality as t(item,posizione)
                union all
                select jsonb_build_object('tipo', 'informazione', 'testo', x.tabella->>'nota'), 1000
                union all
                select jsonb_build_object('tipo', 'informazione', 'testo', 'Fonte valori nutrizionali: ' || (x.tabella->>'fonte')), 1001
            ) righe) procedure
    from ricerca x
    join public.prodotti p on p.codice = x.codice and p.nome = x.nome
    join public.ricette r on r.id = md5('ceraldi-menu-ricettario:' || p.codice)::uuid
    where r.fonte = 'menu_ricerca_20261202'
      and r.web_dati#>'{riscontro_carta,nutrizione}' = 'null'::jsonb
)
update public.ricette r
set web_dati = jsonb_set(jsonb_set(r.web_dati, '{riscontro_carta,nutrizione}', s.tabella), '{ricettario_unico,procedure}', s.procedure),
    aggiornata_il = now()
from schede s
where r.id = s.id;
