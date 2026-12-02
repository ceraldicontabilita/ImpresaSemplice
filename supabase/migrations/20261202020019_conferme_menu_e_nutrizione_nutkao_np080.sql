-- Conferme per le sole referenze identificate. Le tracce eventualmente gia presenti
-- e le schede modificate dopo il riscontro richiedono un controllo separato.
with fonti(codice, nome, allergeni, fonte_precedente, fonte_verificata) as (
  values
    ('PRD-000247', 'Bitter Campari', array[]::text[],
     'carta precedente: da confermare',
     'Fonte verificata · 02/12/2026 · Dichiarazione allergeni Campari Group, Bitter 25% 1 L per l’Italia · https://patrioli.it/pdf/A004527.PDF#page=1 · https://cdn.metro-group.com/it/it_fir_23053001001_it.pdf#page=1'),
    ('PRD-000249', 'San Bitter Bianco', array[]::text[],
     'carta precedente: da confermare',
     'Fonte verificata · 02/12/2026 · Ingredienti dichiarati da Sanpellegrino, Sanbittèr Bianco 10 cl · https://www.buonalavita.it/prodotti/sanbitter/sanbitter-bianco-10-cl · https://prenotalaspesa.coopfirenze.it/vini-spumanti-e-aperitivi/aperitivi/analcolici/0100347885000.html'),
    ('PRD-000297', 'Crodino', array[]::text[],
     'carta precedente: da confermare',
     'Fonte verificata · 02/12/2026 · Dichiarazione del produttore italiano, Crodino classico · https://www.crodino.com/it-it/faq/'),
    ('PRD-000341', 'Cocktail San Pellegrino Rosso', array[]::text[],
     'carta precedente: da confermare',
     'Fonte verificata · 02/12/2026 · Ingredienti dichiarati da Sanpellegrino, Cocktail rosso 20 cl vetro · https://www.buonalavita.it/prodotti/bibite-sanpellegrino/cocktail-bottiglietta-vetro-20cl · https://cdn.winelivery.com/public/products/nutritional-values/cocktail-20-cl-sanpellegrino.pdf#page=1'),
    ('PRD-000392', 'Cocchi rosso', array['solfiti']::text[],
     'Riscontro documentale parziale · https://www.carrefour.it/p/cocchi-storico-vermouth-di-torino-igp-75-cl/8007117010191.html',
     'Fonte verificata · 02/12/2026 · Etichetta Cocchi Storico Vermouth di Torino rosso 75 cl, EAN 8007117010191 · https://www.cocchi.it/vini/storico-vermouth-di-torino/ · https://www.carrefour.it/p/cocchi-storico-vermouth-di-torino-igp-75-cl/8007117010191.html'),
    ('PRD-000448', 'Porto sandeman Bianco', array['solfiti']::text[],
     'Riscontro documentale parziale · https://eng.sograpevinhos.com/marcas/Sandeman/Sandeman%20Porto%20Fine%20White.pdf#page=1',
     'Fonte verificata · 02/12/2026 · Dichiarazione Sogrape, Sandeman Porto Fine White · https://www.sandeman.com/port-wine/white/porto-fine-white-2020/'),
    ('PRD-000457', 'Schweppes Arancia', array[]::text[],
     'carta precedente: da confermare',
     'Fonte verificata · 02/12/2026 · Dichiarazione ingredienti del distributore, Schweppes Arancia San Benedetto 18 cl · https://briascobevande.com/products/schweppes-arancio-cl-18x24'),
    ('PRD-000460', 'Porto Offley Tawny', array['solfiti']::text[],
     'Riscontro documentale parziale · https://infoconsumidor.sograpevinhos.com/informacao_nutricional?id=72&name=Offley+Porto+Tawny',
     'Fonte verificata · 02/12/2026 · Etichetta Offley Tawny Porto 750 ml, EAN 5601034001503 · https://www.carrefour.it/p/offley-tawny-porto-750-ml/5601034001503.html'),
    ('PRD-000478', 'Ceres', array['glutine']::text[],
     'Riscontro documentale parziale · https://www.bernabei.it/foodlabel/14--ceres-strong-ale-33cl',
     'Fonte verificata · 02/12/2026 · Scheda Ceres Strong Ale 33 cl ed etichetta EAN 5741000001981, malto d’orzo · https://sync.e-tipico.it/_framework7180/cattel/Schede_tecniche/0085635.pdf#page=2 · https://www.carrefour.it/p/ceres-strong-ale-77-33-cl/5741000001981.html'),
    ('PRD-000487', 'Tennent’s', array['glutine']::text[],
     'Riscontro documentale parziale · https://www.spesasicura.com/product/details/1210',
     'Fonte verificata · 02/12/2026 · Etichette Tennent’s Super 33 cl e 35,5 cl, malto d’orzo · https://shop.desparsicilia.it/spesa-consegna-domicilio/97100/prodotto/tennent-s-tennent-s-super-birra-strong-lager-doppio-malto-bottiglia-33cl-397229 · https://www.carrefour.it/p/tennents-super-birra-bottiglia-355cl/4100130008917.html')
)
update public.prodotti p
set allergeni_confermati = true,
    allergeni_fonte = fonti.fonte_verificata,
    aggiornato_il = now()
from fonti
where p.codice = fonti.codice
  and p.nome = fonti.nome
  and p.origine = 'diretto'
  and p.ricetta_id is null
  and p.visibilita = 'sempre'
  and not p.allergeni_confermati
  and p.allergeni is not distinct from fonti.allergeni
  and p.allergeni_fonte is not distinct from fonti.fonte_precedente
  and coalesce(cardinality(p.tracce), 0) = 0;

-- La scheda Nutkao NP080, ricevuta da SAIMA il 17/11/2025, riporta
-- il cartone da 12 kg gia identificato nel prospetto e nel catalogo SAIMA.
-- Si abilita solo la scheda della referenza, senza sostituire i profili dei
-- prodotti alternativi che condividono lo stesso nome canonico.
update public.valori_nutrizionali v
set da_confermare = false,
    fonte = 'https://mail.google.com/mail/#all/19a91ddd3141cdd4',
    dati_referenza = v.dati_referenza || jsonb_build_object(
      'verifica', 'Riscontro documentale confermato',
      'prodotto', 'Nutkao Surrogato di cioccolato fondente Mignon 12 kg',
      'verifica_documentale', jsonb_build_object(
        'codice_prodotto', '41000317',
        'codice_catalogo', 'NP080',
        'data_scheda', '2024-09-02',
        'allergeni', array['soia'],
        'tracce', array['latte', 'frutta_guscio'],
        'catalogo', 'https://www.saimafoodsolutions.com/wp-content/uploads/2025/04/CATALOGO-Nutkao_PROFESSIONAL_2025.pdf#page=29',
        'allegato', 'nutkao_080.pdf'
      )
    )
from public.articoli_fornitore a
join public.soggetti s on s.id = a.soggetto_id
where (v.soggetto_id, v.chiave_articolo) = (a.soggetto_id, a.chiave)
  and s.denominazione = 'SAIMA S.p.A.'
  and a.chiave = '*GOCCINE MIGNON DI SURROGATO FONDENTE 1000/HG DA KG 12'
  and a.stato = 'associato'
  and a.nome_nostro_id is not null
  and v.dati_referenza->>'riga' = '391'
  and v.dati_referenza->>'base' = '100 g'
  and v.dati_referenza->>'verifica' = 'Dati dagli allegati'
  and v.da_confermare
  and (v.kcal, v.kj, v.grassi, v.saturi, v.carboidrati, v.zuccheri, v.fibre, v.proteine, v.sale) =
      (522, 2178, 30, 28.9, 56.3, 54, 5.3, 4.1, 0.02);
