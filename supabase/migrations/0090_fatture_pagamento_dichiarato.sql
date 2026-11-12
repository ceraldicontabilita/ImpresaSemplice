-- Le fatture con pagamento dichiarato in prima nota (cassa, carta, SumUp, banca «dichiarato») contano come pagate:
-- nuovo stato «pagata_dichiarata» e colonna «dichiarato». Il collegamento in banca resta la prova più forte.
create or replace view public.fatture_pagamento_controllo with (security_invoker = true) as
 WITH m AS (
   SELECT partita_iva, chiave_nome(nome) AS nome_chiave, metodo, 1 AS priorita FROM public.fornitori_anagrafica WHERE metodo IS NOT NULL
   UNION ALL
   SELECT partita_iva, chiave_nome(nome), metodo, 2 FROM public.fornitori_metodi_pagamento
 ), f AS (
   SELECT f.id, f.numero, f.data, f.soggetto_id, s.denominazione, s.partita_iva, f.totale,
     COALESCE(f.netto_da_pagare, f.totale) AS dovuto,
     COALESCE((SELECT sum(b.importo) FROM public.banca_collegamenti b WHERE b.fattura_id = f.id AND b.annullato_il IS NULL), 0::numeric) AS collegato,
     COALESCE((SELECT sum(-p.importo) FROM public.prima_nota p WHERE p.fattura_id = f.id AND p.annullato_il IS NULL AND p.esito = 'dichiarato'), 0::numeric) AS dichiarato
   FROM public.fatture f JOIN public.soggetti s ON s.id = f.soggetto_id
   WHERE f.verso = 'ricevuta' AND f.data >= date '2026-01-01' AND NOT COALESCE(f.nota_credito, false)
 ), x AS (
   SELECT f.*, COALESCE(mp.metodo, mn.metodo) AS metodo
   FROM f
   LEFT JOIN LATERAL (SELECT m.metodo FROM m WHERE m.partita_iva = f.partita_iva ORDER BY m.priorita LIMIT 1) mp ON true
   LEFT JOIN LATERAL (SELECT m.metodo FROM m WHERE m.partita_iva IS NULL AND m.nome_chiave = chiave_nome(f.denominazione) ORDER BY m.priorita LIMIT 1) mn ON true
 )
 SELECT id, numero, data, soggetto_id, denominazione, partita_iva, totale, dovuto, collegato, metodo,
   CASE
     WHEN collegato >= (dovuto - 0.005) THEN 'pagata_in_banca'
     WHEN collegato + dichiarato >= (dovuto - 0.005) AND dichiarato > 0 THEN 'pagata_dichiarata'
     WHEN collegato + dichiarato > 0 THEN 'pagata_in_parte'
     WHEN metodo = 'non si paga' THEN 'non_da_pagare'
     WHEN metodo = 'cassa' THEN 'cassa_dichiarata'
     WHEN metodo IS NULL THEN 'senza_metodo'
     WHEN metodo = 'misto' THEN 'misto_da_decidere'
     ELSE 'banca_da_collegare'
   END AS stato,
   dichiarato
 FROM x;
