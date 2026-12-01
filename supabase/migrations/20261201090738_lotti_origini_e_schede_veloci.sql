create index if not exists magazzino_movimenti_produzione
  on public.magazzino_movimenti (produzione_id) where produzione_id is not null;

create or replace view public.produzioni_origini
with (security_invoker = true)
as
select m.produzione_id, p.lotto_codice, p.data_produzione, p.stato, r.nome as ricetta,
       m.riga_id, f.numero as fattura, f.data as data_fattura,
       coalesce(f.denominazione_fornitore_xml, s.denominazione) as fornitore,
       btrim(regexp_replace(fr.descrizione, '\s+', ' ', 'g')) as descrizione,
       public.lotto_fornitore_con_pdf(fr.lotti_xml, fr.descrizione, fr.lotti_pdf) as lotto_fornitore,
       sum(case when m.tipo = 'storno' then -m.quantita else m.quantita end) as quantita,
       max(m.unita) as unita, f.id as fattura_id
from public.magazzino_movimenti m
join public.produzioni p on p.id = m.produzione_id
join public.ricette r on r.id = p.ricetta_id
join public.fatture_righe fr on fr.id = m.riga_id
join public.fatture f on f.id = fr.fattura_id
join public.soggetti s on s.id = f.soggetto_id
where m.produzione_id is not null
group by m.produzione_id, p.lotto_codice, p.data_produzione, p.stato, r.nome,
         m.riga_id, f.id, s.denominazione, fr.descrizione, fr.lotti_xml, fr.lotti_pdf;

create or replace function public.produzione_schede(p_produzione bigint) returns jsonb
language sql stable set search_path = ''
as $function$
  with usati as (
    select distinct nn.id, nn.nome
    from public.produzioni_origini po
    join public.fatture_righe fr on fr.id = po.riga_id
    join public.fatture f on f.id = po.fattura_id
    join public.articoli_fornitore af
      on af.soggetto_id = f.soggetto_id and af.chiave = public.lotti_chiave(fr.descrizione)
    join public.nomi_nostri nn on nn.id = af.nome_nostro_id
    where po.produzione_id = p_produzione and po.quantita > 0
  ), schede as (
    select u.nome, st.id, st.confermata, st.allergeni, st.additivi
    from usati u left join public.schede_tecniche st on st.nome_nostro_id = u.id
  )
  select jsonb_build_object(
    'allergeni', coalesce((select jsonb_agg(distinct a) from schede cross join unnest(allergeni) a where confermata), '[]'::jsonb),
    'additivi', coalesce((select jsonb_agg(distinct a) from schede cross join unnest(additivi) a where confermata), '[]'::jsonb),
    'mancanti', coalesce((select jsonb_agg(nome order by nome) from schede where id is null), '[]'::jsonb),
    'da_confermare', coalesce((select jsonb_agg(nome order by nome) from schede where id is not null and not coalesce(confermata,false)), '[]'::jsonb)
  )
$function$;

-- Bozze dal documento di acquisto e dalla pagina del produttore. La verifica
-- dell'etichetta della confezione usata resta da registrare.
insert into public.schede_tecniche (nome_nostro_id, prodotto, fornitore, ingredienti, documento, confermata, aggiornato_da)
select nn.id, fonte.prodotto, fonte.fornitore, fonte.ingredienti, fonte.documento, false, 'riscontro documenti lotto'
from (values
  ('Cipolla', 'Cipolle origine Italia', 'I COZZOLINO SRL', 'Cipolla', 'Fattura D1696 del 30/09/2026, lotto 236/103 13/B/2026. Etichetta o dichiarazione del fornitore da verificare.'),
  ('Riso', 'Riso Gallo Arborio 1 kg', 'AP COMMERCIALE S.R.L.', 'Riso Arborio', 'Fattura 26566525100020@11385 del 18/09/2026. Prodotto: https://www.risogallo.it/products/riso-gallo-arborio-agricoltura-sostenibile. Confezione del lotto da verificare.')
) as fonte(nome, prodotto, fornitore, ingredienti, documento)
join public.nomi_nostri nn on nn.nome = fonte.nome
on conflict (nome_nostro_id) do nothing;
