do $$
declare d text := pg_get_viewdef('public.tributi_pagina'::regclass, true);
declare agg text := $q$AS descrizione_codice,
    ( SELECT jsonb_build_object('esito', x.esito, 'fonte', x.fonte, 'nota', x.nota, 'da_confermare', x.da_confermare)
           FROM ( SELECT ca.esito, 'cartella '||ca.numero_cartella AS fonte, ca.nota, ca.da_confermare, 1 AS pr
                   FROM tributi_cartelle_abbinamenti ca
                  WHERE ca.codice = t.codice AND ca.anno = t.anno AND NOT ca.mese IS DISTINCT FROM t.mese
                UNION ALL
                 SELECT fa.esito, COALESCE(fa.fonte_prova, 'Cassetto F24'), concat_ws(' – ', fa.criterio, fa.nota), fa.da_confermare,
                    2 + array_position(ARRAY['non_dovuto_da_dichiarazione','rettificato_da_dichiarazione','pagato_trovato_in_cassetto','pagato_in_ritardo','pagato_con_altro_codice','pagato_con_altro_anno','pagato_con_altro_periodo','pagato_secondo_dichiarazione','differenza_arrotondamento','pagato_importo_diverso','pagato_parziale_differenza','dovuto_non_determinato','dovuto_provvisorio_non_confermato','abbinamento_debole','non_trovato'], fa.esito)
                   FROM tributi_f24_abbinamenti fa
                  WHERE fa.codice = t.codice AND fa.anno = t.anno AND NOT fa.mese IS DISTINCT FROM t.mese) x
          ORDER BY x.pr
         LIMIT 1) AS riconciliazione,
    ( SELECT jsonb_agg(jsonb_build_object('ruolo', p.ruolo, 'documento_id', p.documento_id, 'nome_file', doc.nome_file, 'protocollo_f24', p.protocollo_f24, 'cartella', p.numero_cartella, 'pratica_civis', p.pratica_civis, 'nota', p.nota, 'da_confermare', p.da_confermare) ORDER BY p.ruolo)
           FROM tributi_prove p
             LEFT JOIN documenti doc ON doc.id = p.documento_id
          WHERE p.codice = t.codice AND p.anno = t.anno AND NOT p.mese IS DISTINCT FROM t.mese) AS prove
   FROM t$q$;
begin
  if position(E'AS descrizione_codice\n   FROM t' in d) = 0 then raise exception 'punto di innesto non trovato'; end if;
  d := replace(d, E'AS descrizione_codice\n   FROM t', agg);
  execute 'create or replace view public.tributi_pagina as ' || d;
end $$;
update albero_tabelle set nota = coalesce(nota,'') || ' Colonne riconciliazione e prove (07/12/2026): esito da tributi_cartelle_abbinamenti / tributi_f24_abbinamenti e PDF da tributi_prove.' where tabella='tributi_pagina';
