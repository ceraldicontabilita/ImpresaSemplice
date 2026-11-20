-- 0480
-- INPS ottobre 2014 (titolare, 20/11/2026): la quietanza non è in archivio, ma la lista F24 del
-- Cassetto previdenziale INPS riporta il versamento: RC01 del 09/12/2014, 2.100,00 (modello: DM10 2.360,00).
-- Regola nuova nella vista tributi_dovuto_versato: un versamento INPS (DM10, RC01, RC10 del solo mese)
-- scritto nella lista del Cassetto previdenziale conta come pagamento del DM10 di quel mese quando
--   1) c'è un modello F24 con DM10 per quel mese,
--   2) in archivio non c'è nessuna quietanza INPS per quel mese,
--   3) il mese non è coperto da una rateazione.
-- La lista è in archivio in due copie: ogni versamento (mese, data, importo) si conta una volta.

do $do$
declare v_def text; a text;
begin
  v_def := pg_get_viewdef('public.tributi_dovuto_versato'::regclass, true);
  if v_def like '%inps_f24_righe%' then return; end if;
  a := (regexp_match(v_def, 'JOIN inps_righe_riviste r ON r\.f24_id = u\.id\s+\), periodi AS \('))[1];
  if a is null or (length(v_def) - length(replace(v_def, a, ''))) / length(a) <> 1 then
    raise exception 'tributi_dovuto_versato: testo atteso non trovato';
  end if;
  v_def := replace(v_def, a, $r$JOIN inps_righe_riviste r ON r.f24_id = u.id
        UNION ALL
         SELECT 'Cassetto INPS ' || c.data_versamento AS protocollo,
            c.data_versamento,
            'INPS'::text AS sezione,
            'DM10'::text AS codice,
            c.importo AS debito,
            0::numeric AS credito,
            c.mese AS mese_f24,
            c.anno AS anno_f24,
            NULL::integer AS rata
           FROM ( SELECT DISTINCT split_part(i.rif_dal, '/', 1)::integer AS anno,
                    split_part(i.rif_dal, '/', 2)::integer AS mese,
                    i.data_versamento,
                    i.importo_pagamento AS importo
                   FROM inps_f24_righe i
                  WHERE i.codice IN ('DM10', 'RC01', 'RC10') AND i.importo_pagamento > 0 AND i.data_versamento IS NOT NULL
                    AND i.rif_dal ~ '^\d{4}/\d{2}$' AND (i.rif_al IS NULL OR i.rif_al = i.rif_dal)) c
          WHERE EXISTS ( SELECT 1 FROM inps_mod im WHERE im.codice = 'DM10' AND im.anno = c.anno AND im.mese = c.mese)
            AND NOT EXISTS ( SELECT 1 FROM inps_mesi_pagati mp WHERE mp.anno = c.anno AND mp.mese = c.mese)
            AND NOT EXISTS ( SELECT 1 FROM inps_rate_valide rv WHERE rv.anno = c.anno AND rv.mese = c.mese)
        ), periodi AS ($r$);
  execute 'create or replace view public.tributi_dovuto_versato with (security_invoker = true) as ' || v_def;
end
$do$;
