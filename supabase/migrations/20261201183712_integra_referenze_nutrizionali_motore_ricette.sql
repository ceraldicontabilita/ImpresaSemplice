create or replace view public.ricette_ingredienti_nutrizione
with (security_invoker = true)
as
with profili as materialized (
    select v.id, a.soggetto_id, a.chiave, a.nome_nostro_id,
           lower(btrim(a.descrizione)) as descrizione, v.dati_referenza->>'canonico_verificato' as canonico_verificato
    from public.valori_nutrizionali v
    join public.articoli_fornitore a
      on a.soggetto_id = v.soggetto_id and a.chiave = v.chiave_articolo
    where v.dati_referenza is not null and not v.da_confermare
      and a.stato = 'associato' and a.nome_nostro_id is not null
), descrizioni_univoche as (
    select a.nome_nostro_id, lower(btrim(a.descrizione)) as descrizione, min(p.id) as valore_id
    from public.articoli_fornitore a
    left join profili p on p.soggetto_id = a.soggetto_id and p.chiave = a.chiave
    where a.stato = 'associato' and a.nome_nostro_id is not null
    group by a.nome_nostro_id, lower(btrim(a.descrizione))
    having count(*) = 1 and count(p.id) = 1
), canonici_univoci as (
    -- La ricetta con il solo nome canonico può usare una referenza verificata solo
    -- quando il dizionario ha un solo articolo associato. Nuovi articoli fanno decadere la scelta.
    select n.id as nome_nostro_id, min(p.id) as valore_id
    from public.nomi_nostri n
    join public.articoli_fornitore a on a.nome_nostro_id = n.id and a.stato = 'associato'
    left join profili p on p.soggetto_id = a.soggetto_id and p.chiave = a.chiave
         and p.canonico_verificato = n.nome
    group by n.id
    having count(*) = 1 and count(p.id) = 1
)
select i.ricetta_id, i.ordine, i.testo,
       case lower(btrim(coalesce(i.unita, '')))
           when 'g' then nullif(i.quantita, 0)
           when 'kg' then nullif(i.quantita, 0) * 1000
           else null::numeric
       end as grammi,
       coalesce(v.id, storico.id) as valore_id,
       coalesce(v.nome, storico.nome) as valore_nome
from public.ricette_ingredienti i
left join public.nomi_nostri nn on nn.id = i.nome_nostro_id
left join descrizioni_univoche d
       on d.nome_nostro_id = nn.id and d.descrizione = lower(btrim(i.testo))
left join canonici_univoci c on c.nome_nostro_id = nn.id
left join public.valori_nutrizionali v on v.id = coalesce(d.valore_id, c.valore_id)
left join lateral (
    select x.id, x.nome
    from public.valori_nutrizionali x
    where v.id is null and x.dati_referenza is null and x.kcal is not null
      and ((nn.id is not null and public.chiave_nome(nn.nome) = public.chiave_nome(x.nome))
           or lower(btrim(i.testo)) = lower(btrim(x.nome))
           or lower(btrim(i.testo)) = any (x.alias))
    order by coalesce(public.chiave_nome(nn.nome) = public.chiave_nome(x.nome), false) desc,
             (lower(btrim(i.testo)) = lower(btrim(x.nome))) desc, x.da_confermare, x.id
    limit 1
) storico on true;

-- I per-100 g continuano a usare il peso coperto. Se manca la fibra di una
-- referenza pesata e coperta, la fibra totale resta priva di valore.
create or replace view public.ricette_nutrizione
with (security_invoker = true)
as
WITH pesi AS (
         SELECT n.ricetta_id,
            sum(n.grammi) AS peso_totale_g,
            count(*) AS righe_totali,
            count(n.grammi) AS righe_pesate,
            sum(n.grammi) FILTER (WHERE (n.valore_id IS NOT NULL)) AS peso_coperto_g,
            sum(((n.grammi * v.kcal) / (100)::numeric)) AS kcal_dose,
            sum(((n.grammi * v.grassi) / (100)::numeric)) AS grassi_dose,
            sum(((n.grammi * v.saturi) / (100)::numeric)) AS saturi_dose,
            sum(((n.grammi * v.carboidrati) / (100)::numeric)) AS carboidrati_dose,
            sum(((n.grammi * v.zuccheri) / (100)::numeric)) AS zuccheri_dose,
            CASE WHEN count(n.grammi) FILTER (WHERE v.fibre IS NOT NULL)
                = count(n.grammi) FILTER (WHERE v.id IS NOT NULL)
                THEN sum(n.grammi * v.fibre / 100)
            END AS fibre_dose,
            sum(((n.grammi * v.proteine) / (100)::numeric)) AS proteine_dose,
            sum(((n.grammi * v.sale) / (100)::numeric)) AS sale_dose
           FROM (ricette_ingredienti_nutrizione n
             LEFT JOIN valori_nutrizionali v ON ((v.id = n.valore_id)))
          GROUP BY n.ricetta_id
        )
 SELECT r.id AS ricetta_id,
    r.nome,
    r.semilavorato,
    r.nascosta,
    ((r.base_id IS NOT NULL) AND (r.extra_per = 'pezzo'::text)) AS e_variante,
    COALESCE(NULLIF(r.porzioni, 0), NULLIF(b.porzioni, 0)) AS pezzi_per_dose,
    round(p.peso_totale_g, 1) AS peso_totale_g,
    round(COALESCE(p.peso_coperto_g, (0)::numeric), 1) AS peso_coperto_g,
        CASE
            WHEN (p.peso_totale_g > (0)::numeric) THEN round(((COALESCE(p.peso_coperto_g, (0)::numeric) / p.peso_totale_g) * (100)::numeric), 0)
            ELSE NULL::numeric
        END AS copertura_pct,
        CASE
            WHEN (p.peso_coperto_g > (0)::numeric) THEN round(((p.kcal_dose / p.peso_coperto_g) * (100)::numeric), 0)
            ELSE NULL::numeric
        END AS kcal_100g,
        CASE
            WHEN (p.peso_coperto_g > (0)::numeric) THEN round(((p.grassi_dose / p.peso_coperto_g) * (100)::numeric), 1)
            ELSE NULL::numeric
        END AS grassi_100g,
        CASE
            WHEN (p.peso_coperto_g > (0)::numeric) THEN round(((p.saturi_dose / p.peso_coperto_g) * (100)::numeric), 1)
            ELSE NULL::numeric
        END AS saturi_100g,
        CASE
            WHEN (p.peso_coperto_g > (0)::numeric) THEN round(((p.carboidrati_dose / p.peso_coperto_g) * (100)::numeric), 1)
            ELSE NULL::numeric
        END AS carboidrati_100g,
        CASE
            WHEN (p.peso_coperto_g > (0)::numeric) THEN round(((p.zuccheri_dose / p.peso_coperto_g) * (100)::numeric), 1)
            ELSE NULL::numeric
        END AS zuccheri_100g,
        CASE
            WHEN (p.peso_coperto_g > (0)::numeric) THEN round(((p.fibre_dose / p.peso_coperto_g) * (100)::numeric), 1)
            ELSE NULL::numeric
        END AS fibre_100g,
        CASE
            WHEN (p.peso_coperto_g > (0)::numeric) THEN round(((p.proteine_dose / p.peso_coperto_g) * (100)::numeric), 1)
            ELSE NULL::numeric
        END AS proteine_100g,
        CASE
            WHEN (p.peso_coperto_g > (0)::numeric) THEN round(((p.sale_dose / p.peso_coperto_g) * (100)::numeric), 2)
            ELSE NULL::numeric
        END AS sale_100g,
        CASE
            WHEN ((NOT ((r.base_id IS NOT NULL) AND (r.extra_per = 'pezzo'::text))) AND (p.peso_coperto_g > (0)::numeric) AND (COALESCE(NULLIF(r.porzioni, 0), NULLIF(b.porzioni, 0)) IS NOT NULL)) THEN round((p.kcal_dose / (COALESCE(NULLIF(r.porzioni, 0), NULLIF(b.porzioni, 0)))::numeric), 0)
            ELSE NULL::numeric
        END AS kcal_pezzo,
    COALESCE(p.righe_totali, (0)::bigint) AS righe_totali,
    COALESCE(p.righe_pesate, (0)::bigint) AS righe_pesate
   FROM ((ricette r
     LEFT JOIN ricette b ON ((b.id = r.base_id)))
     LEFT JOIN pesi p ON ((p.ricetta_id = r.id)));
