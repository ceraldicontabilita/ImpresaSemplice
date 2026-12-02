-- Schede tecniche delle referenze Acquaviva e riscontri sulle confezioni dei succhi acquistati.
with ricerca as materialized (
    select *
    from jsonb_to_recordset($tabelle$
[
{"codice":"PRD-000291","nome":"Croissant Crema & Amarena","tabella":{"base":"100 g","kj":1396,"kcal":334,"fonte":"https://ristopiupiemonte.it/images/03/CS0031.pdf#page=2","nota":"Acquaviva Calise dritto 105 g, CS0031, rev. 3 del 14/12/2024. Vale per il formato dritto; in archivio esiste anche il curvo.","grassi":18,"saturi":11,"carboidrati":37,"zuccheri":8.7,"proteine":5.9,"sale":0.71,"fibre":1},"riga":"Valori nutrizionali per 100 g · 1396 kJ / 334 kcal · grassi 18 g · saturi 11 g · carboidrati 37 g · zuccheri 8.7 g · proteine 5.9 g · sale 0.71 g · fibre 1 g","ingredienti":"Doppio impasto lievitato e brioche di frumento, crema alla vaniglia con latte e burro, amarena, uova.","allergeni":["glutine","latte","uova"],"tracce":["frutta_guscio","senape","sesamo","soia"],"correggi_ananas":false},
{"codice":"PRD-000338","nome":"Succo all'Ace","tabella":{"base":"100 ml","kj":190,"kcal":45,"fonte":"https://www.bernabei.it/foodlabel/2258--yoga-magic-ace-20cl","nota":"Yoga Magic ACE 20 cl, variante storica di acquisto. L’ACE 100% ha tabella propria.","grassi":0,"carboidrati":10.9,"proteine":0.2,"sale":0},"riga":"Valori nutrizionali per 100 ml · 190 kJ / 45 kcal · grassi 0 g · carboidrati 10.9 g · proteine 0.2 g · sale 0 g","ingredienti":null,"allergeni":null,"tracce":null,"correggi_ananas":false},
{"codice":"PRD-000374","nome":"Succo di Pesca","tabella":{"base":"100 ml","kj":245,"kcal":58,"fonte":"https://www.succhiyoga.it/prodotti/pesca-classic/","nota":"Yoga Classic Pesca 1 L, da confrontare con l’etichetta del PET in giacenza. Magic Pesca 20 cl in archivio: 227 kJ / 54 kcal per 100 ml."},"riga":"Valori nutrizionali per 100 ml · 245 kJ / 58 kcal","ingredienti":null,"allergeni":null,"tracce":null,"correggi_ananas":false},
{"codice":"PRD-000390","nome":"Succo all'Albicocca","tabella":{"base":"100 ml","kj":271,"kcal":64,"fonte":"https://sugros.com/prodotto/yoga-magic-albicocca-x-24-200-gr","nota":"Yoga Magic 200 ml, variante storica di acquisto. Le altre linee albicocca hanno composizioni proprie.","grassi":0.1,"saturi":0,"carboidrati":14.7,"zuccheri":14.7,"proteine":0.2,"sale":0,"fibre":0.8},"riga":"Valori nutrizionali per 100 ml · 271 kJ / 64 kcal · grassi 0.1 g · saturi 0 g · carboidrati 14.7 g · zuccheri 14.7 g · proteine 0.2 g · sale 0 g · fibre 0.8 g","ingredienti":null,"allergeni":null,"tracce":null,"correggi_ananas":false},
{"codice":"PRD-000403","nome":"Croissant Mela e Cannella","tabella":{"base":"100 g","kj":1445,"kcal":346,"fonte":"https://www.ristopiupiemonte.it/images/03/CR0072.pdf#page=1","nota":"Acquaviva 95 g CR0072. Dati relativi alla revisione della scheda tecnica; verificare il codice dell’imballo.","grassi":19,"saturi":11,"carboidrati":36,"zuccheri":11,"proteine":7.2,"sale":0.93,"fibre":0.9},"riga":"Valori nutrizionali per 100 g · 1445 kJ / 346 kcal · grassi 19 g · saturi 11 g · carboidrati 36 g · zuccheri 11 g · proteine 7.2 g · sale 0.93 g · fibre 0.9 g","ingredienti":"Croissant di frumento con burro, latte e uova, farcito con preparato di mela e crema alla cannella.","allergeni":["glutine","latte","uova"],"tracce":["frutta_guscio","sesamo","soia"],"correggi_ananas":false},
{"codice":"PRD-000406","nome":"Succo di Arancia","tabella":{"base":"100 ml","kj":170,"kcal":40,"fonte":"https://www.succhiyoga.it/prodotti/arancia-di-sicilia/","nota":"Yoga 100% Arancia di Sicilia 200 ml. Dato valido per questa variante in archivio.","grassi":0,"saturi":0,"carboidrati":8.7,"zuccheri":8.7,"proteine":0.5,"sale":0,"fibre":0.4},"riga":"Valori nutrizionali per 100 ml · 170 kJ / 40 kcal · grassi 0 g · saturi 0 g · carboidrati 8.7 g · zuccheri 8.7 g · proteine 0.5 g · sale 0 g · fibre 0.4 g","ingredienti":null,"allergeni":null,"tracce":null,"correggi_ananas":false},
{"codice":"PRD-000419","nome":"Succo di Arancia rossa","tabella":{"base":"100 ml","kj":207,"kcal":49,"fonte":"https://www.succhiyoga.it/prodotti/arancia-rossa-vetro-200/","nota":"Yoga Arancia Rossa 200 ml, variante in archivio."},"riga":"Valori nutrizionali per 100 ml · 207 kJ / 49 kcal","ingredienti":null,"allergeni":null,"tracce":null,"correggi_ananas":false},
{"codice":"PRD-000433","nome":"Succo di Pera","tabella":{"base":"100 ml","kj":240,"kcal":57,"fonte":"https://www.bernabei.it/foodlabel/2210--yoga-magic-pera-20cl","nota":"Yoga Magic Pera 20 cl. Il dato vale per la variante indicata.","grassi":0.1,"carboidrati":13.5,"proteine":0.2,"sale":0},"riga":"Valori nutrizionali per 100 ml · 240 kJ / 57 kcal · grassi 0.1 g · carboidrati 13.5 g · proteine 0.2 g · sale 0 g","ingredienti":null,"allergeni":null,"tracce":null,"correggi_ananas":false},
{"codice":"PRD-000446","nome":"Succo alla Mela Verde","tabella":{"base":"100 ml","kj":212,"kcal":50,"fonte":"https://www.succhiyoga.it/prodotti/mela-verde-vetro-200/","nota":"Yoga Mela Verde vetro 200 ml.","grassi":0,"carboidrati":12.2,"proteine":0.1,"sale":0},"riga":"Valori nutrizionali per 100 ml · 212 kJ / 50 kcal · grassi 0 g · carboidrati 12.2 g · proteine 0.1 g · sale 0 g","ingredienti":null,"allergeni":null,"tracce":null,"correggi_ananas":false},
{"codice":"PRD-000458","nome":"Succo all'Ananas","tabella":{"base":"100 ml","kj":106,"kcal":25,"fonte":"https://www.skipperzuegg.it/prodotti/ananas-senza-zuccheri-aggiunti-1000ml/","nota":"Skipper Ananas senza zuccheri aggiunti 1 L, riscontrato in giacenza. La precedente voce frutta a guscio è priva di riscontro per questo prodotto.","carboidrati":5.7,"zuccheri":5.7},"riga":"Valori nutrizionali per 100 ml · 106 kJ / 25 kcal · carboidrati 5.7 g · zuccheri 5.7 g","ingredienti":"Bevanda Skipper Ananas senza zuccheri aggiunti, bottiglia da 1 L. La variante Yoga 200 ml ha etichetta distinta.","allergeni":null,"tracce":null,"correggi_ananas":true},
{"codice":"PRD-000468","nome":"Succo al Mirtillo","tabella":{"base":"100 ml","kj":220,"kcal":52,"fonte":"https://accademia.horeca.conserveitalia.it/accademia/prodotti/yoga/prodotti/bottiglia-vetro-200ml-arte-del-100-per-100/mirtillo-100-.kl","nota":"Riferimento Yoga Arte del 100% Mirtillo, formato 200 ml. Verificare che coincida con la linea Magic delle fatture."},"riga":"Valori nutrizionali per 100 ml · 220 kJ / 52 kcal","ingredienti":null,"allergeni":null,"tracce":null,"correggi_ananas":false},
{"codice":"PRD-000473","nome":"Croissant al Melograno","tabella":{"base":"100 g","kj":1474,"kcal":353,"fonte":"https://www.puntoqui.com/file/cr0038.pdf#page=1","nota":"Acquaviva CR0038, 85 g. La matrice separa il glutine presente da latte e uova come possibili contaminazioni.","grassi":19,"saturi":10,"carboidrati":38,"zuccheri":12,"proteine":6.6,"sale":0.54,"fibre":1.6},"riga":"Valori nutrizionali per 100 g · 1474 kJ / 353 kcal · grassi 19 g · saturi 10 g · carboidrati 38 g · zuccheri 12 g · proteine 6.6 g · sale 0.54 g · fibre 1.6 g","ingredienti":"Cornetto dritto vegano di cereali con glutine, fiocchi d’avena e farcitura alla melagrana.","allergeni":["glutine"],"tracce":["frutta_guscio","latte","senape","sesamo","soia","uova"],"correggi_ananas":false},
{"codice":"PRD-000477","nome":"Succo al Pomodoro","tabella":{"base":"100 ml","kj":null,"kcal":16,"fonte":"https://doreca.gruppotuo.com/schede/392500.pdf#page=1","nota":"Cirio Succo di Pomodoro, scheda tecnica C054. L’archivio contiene anche il distinto Naty’s."},"riga":"Valori nutrizionali per 100 ml · 16 kcal","ingredienti":null,"allergeni":null,"tracce":null,"correggi_ananas":false},
{"codice":"PRD-000486","nome":"Succo al Pompelmo","tabella":{"base":"100 ml","kj":141,"kcal":33,"fonte":"https://www.bernabei.it/foodlabel/2246--yoga-magic-pompelmo-20cl","nota":"Yoga Magic Pompelmo 20 cl in archivio; separato da Skipper 1 L.","grassi":0,"carboidrati":6.5,"proteine":0.6,"sale":0},"riga":"Valori nutrizionali per 100 ml · 141 kJ / 33 kcal · grassi 0 g · carboidrati 6.5 g · proteine 0.6 g · sale 0 g","ingredienti":null,"allergeni":null,"tracce":null,"correggi_ananas":false}
]
$tabelle$::jsonb) as fonte(codice text, nome text, tabella jsonb, riga text, ingredienti text,
                         allergeni text[], tracce text[], correggi_ananas boolean)
), corrispondenze as materialized (
    select r.id, p.id prodotto_id, r.web_dati, x.*
    from ricerca x
    join public.prodotti p on p.codice = x.codice and p.nome = x.nome
    join public.ricette r on r.id = md5('ceraldi-menu-ricettario:' || p.codice)::uuid
    where r.fonte = 'menu_ricerca_20261202'
      and r.web_dati#>'{riscontro_carta,nutrizione}' = 'null'::jsonb
), schede as (
    select c.id, c.tabella,
           (c.web_dati->'ricettario_unico') ||
           jsonb_strip_nulls(jsonb_build_object('testo_ingredienti', c.ingredienti)) ||
           jsonb_build_object('procedure', (
               select jsonb_agg(item order by posizione)
               from (
                   select case when t.item->>'testo' = 'Valori nutrizionali: scheda o dosi effettive da acquisire.'
                               then jsonb_build_object('tipo', 'informazione', 'testo', c.riga)
                               when c.allergeni is not null and (t.item->>'testo' like 'Allergeni:%'
                                                         or t.item->>'testo' like 'Allergeni individuati%')
                               then jsonb_build_object('tipo', 'informazione', 'testo', 'Allergeni presenti secondo la scheda: ' ||
                                    (select string_agg(d.nome, ', ' order by d.ordine) from public.allergeni d where d.codice = any(c.allergeni)))
                               else t.item end as item, t.posizione
                   from jsonb_array_elements(c.web_dati#>'{ricettario_unico,procedure}') with ordinality as t(item,posizione)
                   union all
                   select jsonb_build_object('tipo','informazione','testo',c.tabella->>'nota'),1000
                   union all
                   select jsonb_build_object('tipo','informazione','testo','Scheda tecnica: ' || (c.tabella->>'fonte')),1001
                   union all
                   select jsonb_build_object('tipo','informazione','testo','Possibili tracce dichiarate: ' ||
                       (select string_agg(d.nome, ', ' order by d.ordine) from public.allergeni d where d.codice = any(c.tracce))),1002
                   where cardinality(c.tracce)>0
               ) righe
           )) catalogo,
           (c.web_dati->'riscontro_carta') ||
           jsonb_strip_nulls(jsonb_build_object('allergeni_individuati',c.allergeni,'tracce_documentate',c.tracce)) ||
           jsonb_build_object('nutrizione',c.tabella) riscontro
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
set allergeni = case when c.correggi_ananas then null else c.allergeni end,
    tracce = coalesce(p.tracce,c.tracce),
    allergeni_fonte = 'Riscontro per referenza da verificare sulla confezione · ' || (c.tabella->>'fonte'),
    aggiornato_il = now()
from corrispondenze c
where p.id = c.prodotto_id and not p.allergeni_confermati
  and (c.allergeni is not null or c.correggi_ananas and p.allergeni = array['frutta_guscio']::text[]);
