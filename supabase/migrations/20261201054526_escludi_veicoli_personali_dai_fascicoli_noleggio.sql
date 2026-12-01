-- Il perimetro dei fascicoli aziendali usa le targhe personali già confermate.
-- La classificazione e i documenti originali restano consultabili nel loro archivio.
create or replace view public.noleggi_veicoli_elenco with (security_invoker=true) as
 SELECT targa,
    count(*) AS verbali,
    min(data_violazione) AS primo_verbale,
    max(data_violazione) AS ultimo_verbale,
    count(*) FILTER (WHERE n_pagamenti > 0) AS verbali_con_pagamento,
    COALESCE(sum(pagato), 0::numeric) AS pagato_verbali,
    string_agg(DISTINCT intestatario, ' / '::text) FILTER (WHERE intestatario IS NOT NULL) AS intestatari,
    ( SELECT count(*) AS count
           FROM noleggi_veicoli_documenti d
          WHERE d.targa = v.targa AND d.categoria = 'Auto e noleggio'::text) AS documenti_noleggio,
    ( SELECT count(*) AS count
           FROM noleggi_veicoli_documenti d
          WHERE d.targa = v.targa) AS documenti_totali,
    bool_or(COALESCE(intestatario, ''::text) !~* 'ceraldi group|gruppo|srl|s\.r\.l'::text) AS intestatario_persona
   FROM verbali_elenco v
  WHERE targa ~ '^[A-Za-z]{2}\d{3}[A-Za-z]{2}$'::text
    and not exists (select 1 from public.veicoli_personali p
                    where p.targa=upper(v.targa))
  GROUP BY targa;
