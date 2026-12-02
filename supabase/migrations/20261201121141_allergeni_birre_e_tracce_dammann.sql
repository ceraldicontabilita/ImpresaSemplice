-- Tè e tisane del listino Dammann. Le avvertenze rimangono nel campo tracce.
with dammann(nome, categoria, scheda_web) as (
  values
    ('4 Frutti rossi', 'Tè neri  ⏳4/5 mim', null),
    ('Breakfast', 'Tè neri  ⏳4/5 mim', null),
    ('Camomilla', 'Tisane ⏳ 6 min', 'https://dammann.it/tisane/1382-tisana-alla-camomilla-20-bustine-cristal.html'),
    ('Caramel', 'Tè neri  ⏳4/5 mim', null),
    ('Carrot Cake', 'Tè bianchi, Rooibos, Carcadet ⏳ 6 min', null),
    ('Ceylon O.P', 'Tè neri  ⏳4/5 mim', 'https://dammann.it/te-nero/19131-te-nero-ceylan-op-24-bustine-termosigillate.html'),
    ('Christmas tea', 'Tè neri  ⏳4/5 mim', null),
    ('Darjeeling', 'Tè neri  ⏳4/5 mim', 'https://dammann.it/te-nero/498-te-nero-darjeeling-50-bustine-cristal.html'),
    ('Earl Grey deteinato', 'Tè neri  ⏳4/5 mim', 'https://dammann.it/te-nero/478-te-nero-earl-grey-yin-zhen-deteinato-24-bustine-termosigillate.html'),
    ('Earl Grey Yin Zhen', 'Tè neri  ⏳4/5 mim', null),
    ('Frutti Rossi', 'Tisane ⏳ 6 min', null),
    ('Jaune Lemon', 'Tè verdi ⏳3/4 min', 'https://dammann.it/te-verde/1201-te-verde-jaune-lemon-24-bustine-termosigillate.html'),
    ('L'' ôriental', 'Tè verdi ⏳3/4 min', 'https://dammann.it/te-verde/422-te-verde-l-oriental-24-bustine-termosigillate.html'),
    ('Menta Piperita', 'Tisane ⏳ 6 min', 'https://dammann.it/tisane/1202-tisana-menta-piperita-24-bustine-termosigillate.html'),
    ('Miss Damman', 'Tè verdi ⏳3/4 min', 'https://dammann.it/te-verde/19005-te-verde-miss-dammann-sfuso-100g.html'),
    ('Oolong Caramel Au Beurre Salè', 'Tè verdi ⏳3/4 min', null),
    ('Passion De Fleur', 'Tè bianchi, Rooibos, Carcadet ⏳ 6 min', 'https://dammann.it/te-bianco/459-te-bianco-passion-de-fleurs-24-bustine-termosigillate.html'),
    ('Passion Framboise', 'Tè bianchi, Rooibos, Carcadet ⏳ 6 min', 'https://dammann.it/carcadet/392-carcadet-passion-framboise-24-bustine-termosigillate.html'),
    ('Pomme d’Amour', 'Tè neri  ⏳4/5 mim', null),
    ('Smokey Lapsang', 'Tè neri  ⏳4/5 mim', 'https://dammann.it/te-nero/1246-te-nero-smokey-lapsang-25-bustine-cristal.html'),
    ('Tiglio', 'Tisane ⏳ 6 min', null),
    ('Tiglio E Menta', 'Tisane ⏳ 6 min', null),
    ('Tisane Bali', 'Tisane ⏳ 6 min', 'https://dammann.it/tisane/377-tisana-bali-latta-da-45g.html'),
    ('Tisane Du Berger', 'Tisane ⏳ 6 min', 'https://dammann.it/tisane/396-tisane-du-berger-24-bustine-termosigillate.html'),
    ('Tisane Fidji', 'Tisane ⏳ 6 min', 'https://dammann.it/tisane/509-tisana-fidji-24-bustine-termosigillate.html'),
    ('Tisane Nuit À Versailles', 'Tisane ⏳ 6 min', 'https://dammann.it/tisane/1266-tisana-nuit-a-versailles-24-bustine-termosigillate.html'),
    ('Vanille', 'Tè neri  ⏳4/5 mim', null),
    ('Verbena', 'Tisane ⏳ 6 min', 'https://dammann.it/tisane/425-tisana-alla-verbena-24-bustine-termosigillate.html'),
    ('Verbena E Menta', 'Tisane ⏳ 6 min', 'https://dammann.it/tisane/1261-tisana-alla-verbena-e-menta-24-bustine-termosigillate.html')
), riscontri as (
  select p.id, d.scheda_web,
    d.scheda_web is not null and not p.allergeni_confermati
      and coalesce(cardinality(p.allergeni), 0) = 0
      and (p.allergeni_fonte is null or p.allergeni_fonte = 'carta precedente: da confermare')
      as conferma_assenza,
    array(select distinct a from unnest(coalesce(p.tracce, '{}') || array['arachidi','frutta_guscio']) a
          order by a) as tracce
  from public.prodotti p
  join public.menu_categorie c on c.id = p.categoria_id
  join dammann d on d.nome = p.nome and d.categoria = c.nome
  where p.origine = 'diretto' and not (coalesce(p.tracce, '{}') @> array['arachidi','frutta_guscio'])
  for update of p
)
update public.prodotti p
set tracce = r.tracce,
    allergeni = case when r.conferma_assenza then '{}'::text[] else p.allergeni end,
    allergeni_confermati = p.allergeni_confermati or r.conferma_assenza,
    allergeni_fonte = case when r.conferma_assenza
      then 'Fonte verificata · 01/12/2026 · ' || r.scheda_web
      else concat_ws(' · ', p.allergeni_fonte,
        'Tracce Dammann · 01/12/2026 · https://www.dammann.fr/fr/cms/notre-sourcing.html',
        'https://dammann.it/tisane/396-tisane-du-berger-24-bustine-termosigillate.html')
      end,
    aggiornato_il = now()
from riscontri r where r.id = p.id;

-- Verifiche aggiuntive per le birre e riscontri cautelativi per gli aperitivi.
with fonti(nome, categoria, allergeni, completa, fonte) as (
  values
    ('Ceres Extreme Ten', 'Birre', array['glutine'], true, 'https://www.carrefour.it/p/ceres-extreme-ten-10-50-cl/5741000173442.html'),
    ('Franziskaner Weissbier 50cl', 'Birre', array['glutine'], true, 'https://www.cantinadellabirra.it/shop/franziskaner.html'),
    ('Peroni non filtrata', 'Birre', array['glutine'], true, 'https://www.birraperoni.it/prodotto/peroni-non-filtrata/'),
    ('Campari Soda', 'Aperitivi Alcolici', array['solfiti'], false, 'Riscontri divergenti tra etichetta e scheda precedente · https://www.bernabei.it/foodlabel/2140--campari-soda-9-8cl'),
    ('Martini bianco/rosso/rosato/extra dry', 'Aperitivi Alcolici', array['solfiti'], false, 'Scheda Bacardi-Martini per altro mercato · https://www.getraenke-welt.at/download/LMIV/Bacardi.pdf#page=4')
)
update public.prodotti p
set allergeni = array(select distinct a from unnest(coalesce(p.allergeni, '{}') || f.allergeni) a order by a),
    allergeni_confermati = f.completa,
    allergeni_fonte = (case when f.completa then 'Fonte verificata' else 'Riscontro parziale' end)
      || ' · 01/12/2026 · ' || f.fonte,
    aggiornato_il = now()
from fonti f join public.menu_categorie c on c.nome = f.categoria
where p.nome = f.nome and p.categoria_id = c.id and p.origine = 'diretto'
  and not p.allergeni_confermati
  and (p.allergeni_fonte is null or p.allergeni_fonte = 'carta precedente: da confermare');
