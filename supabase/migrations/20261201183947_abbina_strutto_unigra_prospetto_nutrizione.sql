-- Recupera la corrispondenza XML della riga 136 con accenti danneggiati nel prospetto.
-- La dichiarazione importata e la richiesta di confermare la scheda restano nel record.
update public.valori_nutrizionali v
set chiave_articolo = a.chiave,
    dati_referenza = v.dati_referenza || jsonb_build_object('descrizione_abbinata_xml', a.descrizione)
from public.articoli_fornitore a
where v.dati_referenza->>'riga' = '136'
  and v.nome like '% [Ceraldi 20261201/136]'
  and a.soggetto_id = v.soggetto_id
  and a.chiave = public.lotti_chiave('STRUTTO RAFFINATO UNìGRà KG.25');
