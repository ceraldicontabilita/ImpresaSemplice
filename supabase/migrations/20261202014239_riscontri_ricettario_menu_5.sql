-- Riscontri Menu e Ricettario del 02/12/2026, parte 5.
-- Riferimenti, proposte e dichiarazioni conservano l'origine e la base.
-- Le schede di consultazione non confluiscono nella produzione né nei movimenti.
with ricerca as materialized (
    select *
    from jsonb_to_recordset($ricerca$
[
{"codice":"PRD-000560","nome_menu":"BabàMisù","nome_scheda":"BabàMisù","ricetta_esistente":"babàMisù (variante di: babà)","reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"farina 00, lievito di birra fresco, uova, burro, zucchero, sale, rhum scuro, acqua, zucchero per sciroppo, mascarpone.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":["glutine","latte","soia","uova"],"aggiorna_menu":true,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Ricettario Ceraldi e riscontro ingredienti · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000563","nome_menu":"Biscotto Pasta Frolla al Cioccolato","nome_scheda":"Biscotto Pasta Frolla al Cioccolato","ricetta_esistente":"Biscotto Pasta Frolla al Cioccolato (variante di: Pasta Frolla)","reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"Farina 00, Burro, Zucchero semolato, Tuorlo d'uovo, Cacao in polvere, Cioccolato fondente tritato, Sale, Vaniglia in polvere.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":["glutine"],"aggiorna_menu":true,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Ricettario Ceraldi e riscontro ingredienti · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000564","nome_menu":"Brioche Classica","nome_scheda":"Brioche Classica","ricetta_esistente":"brioche Classica (base)","reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"farina di grano tenero, zucchero, uova, burro, lievito di birra fresco, sale, latte, vaniglia, scorza di limone grattugiata.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":["glutine","latte","uova"],"aggiorna_menu":true,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Ricettario Ceraldi e riscontro ingredienti · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000565","nome_menu":"Brioche Classica Mignon","nome_scheda":"Brioche Classica Mignon","ricetta_esistente":"brioche Classica Mignon (variante di: brioche Classica)","reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"farina 00, burro, uova, zucchero, latte, lievito di birra fresco, sale, vaniglia, granella di zucchero.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":["glutine","latte","uova"],"aggiorna_menu":true,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Ricettario Ceraldi e riscontro ingredienti · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000568","nome_menu":"Buondì","nome_scheda":"Buondì","ricetta_esistente":"Buondì (variante di: brioche Classica)","reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"Farina tipo 0, Zucchero, Burro, Uova, Latte intero, Lievito di birra fresco, Sale, Vanillina, Buccia di limone grattugiata.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":null,"aggiorna_menu":false,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Riscontro documentale parziale · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000569","nome_menu":"Caprese cioccolato","nome_scheda":"Caprese cioccolato","ricetta_esistente":null,"reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"cioccolato fondente, burro, uova, zucchero, farina, cacao in polvere, lievito per dolci, sale, vaniglia.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":null,"aggiorna_menu":false,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Riscontro documentale parziale · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000570","nome_menu":"Coda di aragosta al Cioccolato","nome_scheda":"Coda di aragosta al Cioccolato","ricetta_esistente":null,"reparto":"pasticceria","tipo":"Identificazione da completare","testo":"Composizione da completare con la ricetta Ceraldi o la scheda del prodotto acquistato.","procedimento":null,"note":null,"fonti":[],"allergeni":null,"aggiorna_menu":false,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Riscontro documentale parziale"},
{"codice":"PRD-000571","nome_menu":"Cornetto ischitano","nome_scheda":"Cornetto ischitano","ricetta_esistente":"cornetto ischitano (variante di: brioche Classica)","reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"Farina di grano tenero tipo 0, Lievito di birra fresco, Zucchero semolato, Burro, Uova, Latte intero, Sale fino, Vaniglia.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":["glutine","latte","uova"],"aggiorna_menu":true,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Ricettario Ceraldi e riscontro ingredienti · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000572","nome_menu":"Cornetto Piccolo Sfoglia Vuoto","nome_scheda":"Cornetto Piccolo Sfoglia Vuoto","ricetta_esistente":"cornetto Piccolo Sfoglia Vuoto (variante di: cornetto Sfoglia Vuoto)","reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"Farina di grano tenero, Burro, Acqua, Sale, Zucchero, Lievito di birra fresco, Aceto.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":null,"aggiorna_menu":false,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Riscontro documentale parziale · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000573","nome_menu":"Cornetto Sfoglia Crema ed Amarene","nome_scheda":"Cornetto Sfoglia Crema ed Amarene","ricetta_esistente":"cornetto Sfoglia Crema ed Amarene (variante di: cornetto Sfoglia Vuoto)","reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"Farina di tipo 0, Burro, Acqua, Sale, Zucchero, Lievito di birra fresco, Latte intero, Tuorli d'uovo, Zucchero per crema.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":null,"aggiorna_menu":false,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Riscontro documentale parziale · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000574","nome_menu":"Cornetto Sfoglia Crema","nome_scheda":"Cornetto Sfoglia Crema","ricetta_esistente":"cornetto Sfoglia Crema (variante di: cornetto Sfoglia Vuoto)","reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"farina di grano tenero, burro, acqua, sale, zucchero, latte intero, tuorli d'uovo, amido di mais, zucchero semolato.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":null,"aggiorna_menu":false,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Riscontro documentale parziale · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000575","nome_menu":"Cornetto Sfoglia Vuoto","nome_scheda":"Cornetto Sfoglia Vuoto","ricetta_esistente":"cornetto Sfoglia Vuoto (base)","reparto":"pasticceria","tipo":"Identificazione da completare","testo":"Composizione da completare con la ricetta Ceraldi o la scheda del prodotto acquistato.","procedimento":null,"note":null,"fonti":[],"allergeni":null,"aggiorna_menu":false,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Riscontro documentale parziale"},
{"codice":"PRD-000577","nome_menu":"Crocche di patate","nome_scheda":"Crocche di patate","ricetta_esistente":"crocche di patate (base)","reparto":"rosticceria","tipo":"Composizione riportata nel gestionale","testo":"patate, mozzarella, parmigiano reggiano, uova, pangrattato, sale, pepe nero, olio di semi di girasole.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":["glutine","latte","uova"],"aggiorna_menu":true,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Ricettario Ceraldi e riscontro ingredienti · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000578","nome_menu":"Crostatina albicocca","nome_scheda":"Crostatina albicocca","ricetta_esistente":null,"reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"farina 00, burro, zucchero semolato, uovo, tuorlo d'uovo, sale, vaniglia, albicocche fresche, zucchero per la composta.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":null,"aggiorna_menu":false,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Riscontro documentale parziale · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000579","nome_menu":"Crostatina Cioccolato","nome_scheda":"Crostatina Cioccolato","ricetta_esistente":null,"reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"farina 00, burro, zucchero, uovo, sale, cioccolato fondente, panna fresca, burro per ganache, marmellata di albicocca.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":["glutine","latte","uova"],"aggiorna_menu":true,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Riscontro documentale parziale · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000580","nome_menu":"Crostatina Pistacchio","nome_scheda":"Crostatina Pistacchio","ricetta_esistente":null,"reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"farina 00, burro, zucchero, uovo, sale, pasta di pistacchio, crema pasticcera, latte, tuorlo d'uovo, maizena.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":["glutine","latte","uova","frutta_guscio"],"aggiorna_menu":true,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Riscontro documentale parziale · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000581","nome_menu":"Delizia al limone","nome_scheda":"Delizia al limone","ricetta_esistente":"delizia al limone (base)","reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"farina 00, zucchero, uova, burro, lievito per dolci, limoni, latte, maizena, panna montata, sale.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":null,"aggiorna_menu":false,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Riscontro documentale parziale · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000582","nome_menu":"Fiocco di neve","nome_scheda":"Fiocco di neve","ricetta_esistente":"fiocco di neve (base)","reparto":"pasticceria","tipo":"Composizione riportata nel gestionale","testo":"farina 00, burro, zucchero, uova, lievito per dolci, sale, vaniglia, zucchero a velo.","procedimento":null,"note":null,"fonti":["https://www.ceraldicaffe.it/menu/"],"allergeni":["glutine","latte","uova"],"aggiorna_menu":true,"togli_glutine_legacy":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Ricettario Ceraldi e riscontro ingredienti · https://www.ceraldicaffe.it/menu/"},
{"codice":"PRD-000253","nome_menu":"Jack Daniel’s Tennesse","nome_scheda":"Jack Daniel’s Tennesse","ricetta_esistente":null,"reparto":"bar","tipo":"Scheda di consultazione da completare","testo":"Whiskey Tennessee Jack Daniel’s; verificare se la bottiglia è Old No. 7.","procedimento":null,"note":null,"fonti":["https://pressroom.jackdaniels.com/products/"],"allergeni":null,"aggiorna_menu":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":null},
{"codice":"PRD-000270","nome_menu":"Cioccolata Calda Fondente","nome_scheda":"Cioccolata Calda Fondente","ricetta_esistente":null,"reparto":"bar","tipo":"Scheda di consultazione da completare","testo":"Cioccolata fondente da ricetta di banco. Verificare preparato, liquido, dosi e allergeni.","procedimento":null,"note":null,"fonti":[],"allergeni":null,"aggiorna_menu":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":null},
{"codice":"PRD-000283","nome_menu":"Bombay","nome_scheda":"Bombay","ricetta_esistente":null,"reparto":"bar","tipo":"Scheda di consultazione da completare","testo":"Gin Bombay Sapphire riscontrato in più fatture. Per il servizio gin tonic identificare anche tonica e guarnizione.","procedimento":null,"note":null,"fonti":["https://www.bacardilimited.com/nutrition/bombay-sapphire/"],"allergeni":null,"aggiorna_menu":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":null},
{"codice":"PRD-000323","nome_menu":"Chivas Regal Scotch","nome_scheda":"Chivas Regal Scotch","ricetta_esistente":null,"reparto":"bar","tipo":"Scheda di consultazione da completare","testo":"Chivas Regal 12 anni, riscontrato negli acquisti. La dichiarazione Chivas esclude i 14 allergeni UE nella gamma.","procedimento":null,"note":null,"fonti":["https://www.chivas.com/it-it/informazioni-di-prodotto/"],"allergeni":null,"aggiorna_menu":true,"nessuno_documentato":true,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":"Dichiarazione Chivas Regal sui 14 allergeni UE · https://www.chivas.com/it-it/informazioni-di-prodotto/"},
{"codice":"PRD-000343","nome_menu":"Courvoisier V.S","nome_scheda":"Courvoisier V.S","ricetta_esistente":null,"reparto":"bar","tipo":"Scheda di consultazione da completare","testo":"Courvoisier V.S, cognac riscontrato nelle fatture. Servire come da carta.","procedimento":null,"note":null,"fonti":["https://www.courvoisier.com/cognac-collection/vs/"],"allergeni":null,"aggiorna_menu":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":null},
{"codice":"PRD-000360","nome_menu":"Cocktail San Pellegrino Bianco","nome_scheda":"Cocktail San Pellegrino Bianco","ricetta_esistente":null,"reparto":"bar","tipo":"Scheda di consultazione da completare","testo":"Individuare marca, variante e formato. L’archivio ha referenze Sanpellegrino Cocktail Rosso e Sanbittér Bianco, distinte da questa voce.","procedimento":null,"note":null,"fonti":[],"allergeni":null,"aggiorna_menu":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":null},
{"codice":"PRD-000366","nome_menu":"Opificio di trasformazione alcolica (gin artigianale italiano)","nome_scheda":"Opificio di trasformazione alcolica (gin artigianale italiano)","ricetta_esistente":null,"reparto":"bar","tipo":"Scheda di consultazione da completare","testo":"Gin artigianale italiano. Marca, versione, tonica e guarnizione da identificare.","procedimento":null,"note":null,"fonti":[],"allergeni":null,"aggiorna_menu":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":null},
{"codice":"PRD-000379","nome_menu":"Hennessy V.S.O.P","nome_scheda":"Hennessy V.S.O.P","ricetta_esistente":null,"reparto":"bar","tipo":"Scheda di consultazione da completare","testo":"Cognac Hennessy V.S.O.P. La scheda produttore identifica la variante richiesta; l’archivio contiene anche il distinto V.S.","procedimento":null,"note":null,"fonti":["https://www.hennessy.com/en-int/collection/hennessy-vsop"],"allergeni":null,"aggiorna_menu":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":null},
{"codice":"PRD-000461","nome_menu":"Amaro locale","nome_scheda":"Amaro locale","ricetta_esistente":null,"reparto":"bar","tipo":"Scheda di consultazione da completare","testo":"Amaro locale. Identificare prodotto, produttore e formato di servizio.","procedimento":null,"note":null,"fonti":[],"allergeni":null,"aggiorna_menu":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":null},
{"codice":"PRD-000464","nome_menu":"Crema di Caffè","nome_scheda":"Crema di Caffè","ricetta_esistente":null,"reparto":"bar","tipo":"Scheda di consultazione da completare","testo":"Crema di caffè da banco. Verificare preparato effettivo e rapporto tra miscela e liquido.","procedimento":null,"note":null,"fonti":[],"allergeni":null,"aggiorna_menu":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":null},
{"codice":"PRD-000480","nome_menu":"Ice Coffee","nome_scheda":"Ice Coffee","ricetta_esistente":null,"reparto":"bar","tipo":"Scheda di consultazione da completare","testo":"Caffè freddo da banco. Verificare latte, zucchero, formato e dosi effettivi.","procedimento":null,"note":null,"fonti":[],"allergeni":null,"aggiorna_menu":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":null},
{"codice":"PRD-000491","nome_menu":"Ripieno del Giorno","nome_scheda":"Ripieno del Giorno","ricetta_esistente":null,"reparto":"rosticceria","tipo":"Scheda di consultazione da completare","testo":"Prodotto variabile: annotare separatamente base, farcitura e allergeni della produzione del giorno.","procedimento":null,"note":null,"fonti":[],"allergeni":null,"aggiorna_menu":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":null},
{"codice":"PRD-000497","nome_menu":"Rosticceria Mignon","nome_scheda":"Rosticceria Mignon","ricetta_esistente":null,"reparto":"rosticceria","tipo":"Scheda di consultazione da completare","testo":"Assortimento variabile: associare le singole preparazioni servite, con allergeni delle farciture.","procedimento":null,"note":null,"fonti":[],"allergeni":null,"aggiorna_menu":false,"nessuno_documentato":false,"base_nutrizionale":null,"nutrizione":null,"fonte_menu":null}
]
$ricerca$::jsonb) as fonte(
        codice text, nome_menu text, nome_scheda text, ricetta_esistente text, reparto text,
        tipo text, testo text, procedimento text, note text, fonti jsonb,
        allergeni text[], aggiorna_menu boolean, togli_glutine_legacy boolean,
        nessuno_documentato boolean, base_nutrizionale text, nutrizione jsonb, fonte_menu text
    )
), articoli as materialized (
    select r.*, p.id as prodotto_id,
           (select s.id from public.ricette s
            where s.nome = r.ricetta_esistente and not s.nascosta
            order by s.id limit 1) as scheda_operativa
    from ricerca r
    join public.prodotti p on p.codice = r.codice and p.nome = r.nome_menu
    where p.visibilita <> 'nascosto'
), nuove_schede as (
    insert into public.ricette (id, nome, fonte, foto_url, web_dati)
    select md5('ceraldi-menu-ricettario:' || a.codice)::uuid, a.nome_scheda,
           'menu_ricerca_20261202', p.foto_url,
           jsonb_build_object(
               'ricettario_unico', jsonb_build_object(
                   'nome', a.nome_scheda, 'reparto', a.reparto, 'ruolo', 'consultazione',
                   'consultazione', true, 'card', false, 'finito', false, 'base', false,
                   'testo_ingredienti', a.testo,
                   'procedure', (
                       select coalesce(jsonb_agg(jsonb_build_object('tipo', 'informazione', 'testo', t) order by n), '[]'::jsonb)
                       from (values
                           (1, a.tipo),
                           (2, a.procedimento),
                           (3, case when a.nessuno_documentato then 'Allergeni UE: assenti nella dichiarazione consultata; verificare la referenza al banco.'
                                    when cardinality(a.allergeni) > 0 then 'Allergeni individuati (verifica composizione completa aperta): ' ||
                                        (select string_agg(d.nome, ', ' order by d.ordine) from public.allergeni d where d.codice = any(a.allergeni))
                                    else 'Allergeni: dichiarazione in corso di verifica.' end),
                           (4, a.note),
                           (5, case when a.nutrizione is null then 'Valori nutrizionali: scheda o dosi effettive da acquisire.'
                                    else 'Valori nutrizionali per ' || a.base_nutrizionale || ' · ' ||
                                        (select string_agg(concat_ws(' ', campo, dato, unita), ' · ' order by ord)
                                         from (values
                                            (1, 'Energia', a.nutrizione->>'kj', 'kJ'),
                                            (2, 'Energia', a.nutrizione->>'kcal', 'kcal'),
                                            (3, 'Grassi', a.nutrizione->>'grassi', 'g'),
                                            (4, 'Saturi', a.nutrizione->>'saturi', 'g'),
                                            (5, 'Carboidrati', a.nutrizione->>'carboidrati', 'g'),
                                            (6, 'Zuccheri', a.nutrizione->>'zuccheri', 'g'),
                                            (7, 'Fibre', a.nutrizione->>'fibre', 'g'),
                                            (8, 'Proteine', a.nutrizione->>'proteine', 'g'),
                                            (9, 'Sale', a.nutrizione->>'sale', 'g')
                                         ) as v(ord, campo, dato, unita) where dato is not null)
                               end),
                           (6, a.nutrizione->>'nota'),
                           (7, case when jsonb_array_length(a.fonti) > 0 then 'Fonti: ' ||
                               (select string_agg(f, ' · ' order by n) from jsonb_array_elements_text(a.fonti) with ordinality as x(f,n)) end)
                       ) as righe(n,t) where t is not null
                   )
               ),
               'riscontro_carta', jsonb_build_object(
                   'codice', a.codice, 'origine', a.tipo, 'fonti', a.fonti,
                   'allergeni_individuati', a.allergeni, 'assenza_dichiarata', a.nessuno_documentato is true,
                   'stato', 'da_verificare', 'note', a.note,
                   'nutrizione', case when a.nutrizione is not null then a.nutrizione || jsonb_build_object('base', a.base_nutrizionale) end
               )
           )
    from articoli a
    join public.prodotti p on p.id = a.prodotto_id
    where a.scheda_operativa is null and a.ricetta_esistente is null
      and not exists (
          select 1 from public.ricette s
          where not s.nascosta and public.chiave_nome(s.nome) = public.chiave_nome(a.nome_scheda)
      )
    on conflict (id) do nothing
    returning id
)
update public.prodotti p
set allergeni = case
        when a.togli_glutine_legacy is true and p.allergeni = array['glutine']::text[] then null
        when a.nessuno_documentato is true and cardinality(coalesce(p.allergeni,'{}')) = 0 then '{}'::text[]
        else array(select distinct codice from unnest(coalesce(p.allergeni, '{}'::text[]) || coalesce(a.allergeni, '{}'::text[])) codice order by codice)
    end,
    allergeni_fonte = a.fonte_menu,
    aggiornato_il = now()
from articoli a
where p.id = a.prodotto_id and a.aggiorna_menu is true and not p.allergeni_confermati
  and (a.togli_glutine_legacy is not true or p.allergeni = array['glutine']::text[])
  and (coalesce(a.nessuno_documentato, false) = false or cardinality(coalesce(p.allergeni,'{}')) = 0);
