alter table public.riscossione_rate drop constraint riscossione_rate_stato_check;
alter table public.riscossione_rate add constraint riscossione_rate_stato_check check (stato = any (array['da_associare'::text, 'pagata'::text, 'superata'::text]));

update public.riscossione_rate
set stato = 'superata'
where protocollo in ('313922','325328','396164')
  and stato = 'da_associare'
  and scadenza >= date '2017-10-01'
  and jsonb_array_length(coalesce(dichiarazioni_pagamento, '[]'::jsonb)) = 0
  and nota like 'Piano superato dalla definizione agevolata%';

create or replace view public.riscossione_rateizzi_elenco as
 SELECT protocollo,
    ente,
    data_istanza,
    data_accoglimento,
    n_rate,
    importo_rateizzato,
    cartelle,
    documento_id,
    ( SELECT count(*) AS count FROM riscossione_rate r WHERE ((r.protocollo = z.protocollo) AND (r.stato = 'pagata'::text))) AS rate_pagate,
    ( SELECT count(*) AS count FROM riscossione_rate r WHERE ((r.protocollo = z.protocollo) AND (r.stato = 'da_associare'::text) AND (r.scadenza < CURRENT_DATE))) AS rate_scadute_da_associare,
    ( SELECT count(*) AS count FROM riscossione_rate r WHERE ((r.protocollo = z.protocollo) AND (r.stato = 'da_associare'::text) AND (r.scadenza >= CURRENT_DATE))) AS rate_future,
    ( SELECT COALESCE(sum(r.importo), (0)::numeric) AS "coalesce" FROM riscossione_rate r WHERE (r.protocollo = z.protocollo)) AS totale_piano,
    ( SELECT min(r.scadenza) AS min FROM riscossione_rate r WHERE (r.protocollo = z.protocollo)) AS prima_scadenza,
    ( SELECT max(r.scadenza) AS max FROM riscossione_rate r WHERE (r.protocollo = z.protocollo)) AS ultima_scadenza,
    ( SELECT e.ente_creditore FROM riscossione_elenco e WHERE ((e.ente_creditore IS NOT NULL) AND (e.numero_atto ~~ (z.cartelle[1] || '%'::text))) LIMIT 1) AS ente_creditore,
    ( SELECT array_agg(DISTINCT p.drive_id) AS array_agg FROM (letture_riscossione l JOIN documenti_posizioni p ON ((p.documento_id = l.documento_id))) WHERE ((l.sottotipo = 'rateizzazione_accoglimento'::text) AND (l.codice_rateizzazione = z.protocollo))) AS drive_piano,
    ( SELECT count(*) AS count FROM riscossione_rate r WHERE ((r.protocollo = z.protocollo) AND (r.stato = 'superata'::text))) AS rate_superate
   FROM riscossione_rateizzi z;