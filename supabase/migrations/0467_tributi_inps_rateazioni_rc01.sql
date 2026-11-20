-- 0467
-- Pagina Tributi: rateazioni INPS (RC01 con periodo «da ... a») (titolare, 20/11/2026)
-- Febbraio 2020 risultava pagato 6.198,00 contro 3.591,00. Le righe RC01 lette dalle quietanze
-- hanno il periodo «2 2020 8 2020»: non sono il mese di febbraio, sono le 9 rate di una
-- rateazione INPS che copre i mesi scoperti da febbraio ad agosto 2020
-- (febbraio 3.591,00 + agosto 2.275,00 = 5.866,00; rate pagate 6.198,00).
-- Stessa cosa per «10 2019 12 2019»: ottobre 4.203,00 + dicembre 11.029,00 = 15.232,00; rate 15.741,16.
-- Regola nella vista tributi_dovuto_versato:
--   1) rateazione = riga INPS RC01 a debito con periodo «da» diverso da «a»;
--   2) mesi coperti = mesi DM10 chiesti da un modello dentro il periodo, senza quietanza DM10
--      e senza RC01 del solo mese;
--   3) vale solo se il totale delle rate sta tra il 100% e il 125% della somma dei mesi coperti;
--   4) allora ogni rata si divide sui mesi coperti in proporzione, e i modelli delle rate
--      non contano più come dovuto a parte.
-- Le rateazioni che non rispettano il punto 3 restano come prima.
-- La vista si cambia sul testo esistente (niente drop).

do $do$
declare v_def text; a1 text; a2 text; a3 text; a4 text;
begin
  v_def := pg_get_viewdef('public.tributi_dovuto_versato'::regclass, true);
  if v_def like '%inps_rate_valide AS%' then return; end if;
  a1 := (regexp_match(v_def, '\), righe AS \('))[1];
  a2 := (regexp_match(v_def, 'FROM uniche u\s+JOIN f24_righe r ON r\.f24_id = u\.id\s+\), periodi AS'))[1];
  a3 := (regexp_match(v_def, 'r\.codice = ''RC01''::text AND r\.debito > 0::numeric AND \(EXISTS'))[1];
  a4 := (regexp_match(v_def, 'r\.debito > 0::numeric AND mo\.non_da_pagare IS NULL'))[1];
  if a1 is null or a2 is null or a3 is null or a4 is null
     or (length(v_def) - length(replace(v_def, a1, ''))) / length(a1) <> 1
     or (length(v_def) - length(replace(v_def, a2, ''))) / length(a2) <> 1
     or (length(v_def) - length(replace(v_def, a3, ''))) / length(a3) <> 1
     or (length(v_def) - length(replace(v_def, a4, ''))) / length(a4) <> 1 then
    raise exception 'tributi_dovuto_versato: testo atteso non trovato';
  end if;

  v_def := replace(v_def, a1, $r$), inps_rc01_periodi AS (
         SELECT x.f24_id, x.riga, x.debito,
            x.p[2]::integer * 12 + x.p[1]::integer AS da,
            x.p[4]::integer * 12 + x.p[3]::integer AS a
           FROM ( SELECT r0.f24_id, r0.riga, r0.debito,
                    regexp_match(r0.riferimento, 'RC01 \d+ (\d{1,2}) (\d{4}) ?(\d{1,2}) (\d{4})$') AS p
                   FROM f24_righe r0
                  WHERE r0.sezione = 'INPS' AND r0.codice = 'RC01' AND r0.debito > 0) x
          WHERE x.p IS NOT NULL AND (x.p[1] <> x.p[3] OR x.p[2] <> x.p[4])
        ), inps_mesi_pagati AS (
         SELECT DISTINCT r2.anno, r2.mese
           FROM uniche u2
             JOIN f24_righe r2 ON r2.f24_id = u2.id
          WHERE r2.sezione = 'INPS' AND r2.codice IN ('DM10', 'RC01') AND r2.debito > 0
            AND NOT EXISTS ( SELECT 1 FROM inps_rc01_periodi q WHERE q.f24_id = r2.f24_id AND q.riga = r2.riga)
        ), inps_dm10_modelli AS (
         SELECT mr.anno, mr.mese, max(mr.debito) AS dovuto
           FROM f24_modelli mo
             JOIN f24_modelli_righe mr ON mr.modello_id = mo.id
          WHERE mo.codice_fiscale = (( SELECT azienda.cf FROM azienda)) AND mo.non_da_pagare IS NULL
            AND mr.sezione = 'INPS' AND mr.codice = 'DM10' AND mr.debito > 0 AND mr.mese IS NOT NULL
          GROUP BY mr.anno, mr.mese
        ), inps_rate_tot AS (
         SELECT q.da, q.a, sum(q.debito) AS rate
           FROM inps_rc01_periodi q
             JOIN uniche u3 ON u3.id = q.f24_id
          GROUP BY q.da, q.a
        ), inps_rate_mesi AS (
         SELECT t.da, t.a, t.rate, m.anno, m.mese, m.dovuto,
            sum(m.dovuto) OVER (PARTITION BY t.da, t.a) AS scoperto
           FROM inps_rate_tot t
             JOIN inps_dm10_modelli m ON (m.anno * 12 + m.mese) >= t.da AND (m.anno * 12 + m.mese) <= t.a
          WHERE NOT EXISTS ( SELECT 1 FROM inps_mesi_pagati p WHERE p.anno = m.anno AND p.mese = m.mese)
        ), inps_rate_valide AS (
         SELECT g.da, g.a, g.anno, g.mese, g.dovuto / g.scoperto AS quota
           FROM inps_rate_mesi g
          WHERE g.scoperto > 0 AND g.rate >= g.scoperto AND g.rate <= g.scoperto * 1.25
        ), inps_righe_riviste AS (
         SELECT r1.f24_id, r1.riga, r1.sezione, r1.ente, r1.codice, r1.riferimento, r1.mese, r1.anno, r1.debito, r1.credito,
            EXISTS ( SELECT 1 FROM inps_rc01_periodi q WHERE q.f24_id = r1.f24_id AND q.riga = r1.riga) AS rateazione
           FROM f24_righe r1
          WHERE NOT EXISTS ( SELECT 1
                   FROM inps_rc01_periodi q
                     JOIN inps_rate_valide v ON v.da = q.da AND v.a = q.a
                  WHERE q.f24_id = r1.f24_id AND q.riga = r1.riga)
        UNION ALL
         SELECT r1.f24_id, r1.riga, r1.sezione, r1.ente, 'DM10'::text, r1.riferimento, v.mese, v.anno,
            round(r1.debito * v.quota, 2), 0::numeric, true
           FROM f24_righe r1
             JOIN inps_rc01_periodi q ON q.f24_id = r1.f24_id AND q.riga = r1.riga
             JOIN inps_rate_valide v ON v.da = q.da AND v.a = q.a
        ), righe AS ($r$);
  v_def := replace(v_def, a2, replace(a2, 'JOIN f24_righe r ON', 'JOIN inps_righe_riviste r ON'));
  v_def := replace(v_def, a3, replace(a3, 'AND (EXISTS', 'AND NOT r.rateazione AND (EXISTS'));
  v_def := replace(v_def, a4, a4 || $r$ AND NOT (r.sezione = 'INPS' AND r.codice = 'RC01' AND EXISTS ( SELECT 1
                   FROM inps_rate_valide v
                  WHERE r.testo ~ ('RC01 \d+ 0?' || (v.da - 1) % 12 + 1 || ' ' || (v.da - 1) / 12 || ' 0?' || (v.a - 1) % 12 + 1 || ' ' || (v.a - 1) / 12 || ' ')))$r$);
  execute 'create or replace view public.tributi_dovuto_versato with (security_invoker = true) as ' || v_def;
end
$do$;

-- Secondo passo: un modello RC01 del solo mese (es. ottobre 2019, 4.224,00, mai pagato)
-- è superato quando quel mese è coperto da una rateazione valida.
do $do$
declare v_def text; a text;
begin
  v_def := pg_get_viewdef('public.tributi_dovuto_versato'::regclass, true);
  if v_def like '%v0.anno%' then return; end if;
  a := (regexp_match(v_def, 'mo\.non_da_pagare IS NULL AND NOT \('))[1];
  if a is null or (length(v_def) - length(replace(v_def, a, ''))) / length(a) <> 1 then
    raise exception 'tributi_dovuto_versato: testo atteso non trovato';
  end if;
  v_def := replace(v_def, a, $r$mo.non_da_pagare IS NULL AND NOT (r.sezione = 'INPS' AND r.codice = 'RC01' AND EXISTS ( SELECT 1
                   FROM inps_rate_valide v0
                  WHERE v0.anno = r.anno AND v0.mese = r.mese)) AND NOT ($r$);
  execute 'create or replace view public.tributi_dovuto_versato with (security_invoker = true) as ' || v_def;
end
$do$;
