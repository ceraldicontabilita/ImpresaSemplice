-- Rendiconti POS Axepta / Worldline, correzioni dopo la prima lettura (12/11/2026):
-- * il codice esercente compare come «Codice Punto Vendita» o «Esercente» nei rendiconti del 2023-2024;
-- * un mese senza transazioni non ha la riga «Totale transazioni»: vale zero, se le commissioni sono zero.
-- I rendiconti rimasti «non quadra» solo per il codice esercente vengono riletti.

create or replace function public.analizza_pos_axepta(p_testo text) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  periodo date; esercente text; n_tr int; imp_tr numeric; n_tot int; imp_tot numeric;
  comm numeric; altre numeric; spese numeric; bollo numeric; debito numeric; ok boolean;
begin
  periodo := to_date((regexp_match(p_testo, 'Data Estratto Conto (\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY');
  esercente := (regexp_match(p_testo, '(?:Codice Esercente|Codice Punto Vendita|Esercente) (\d+)'))[1];
  n_tr := coalesce((regexp_match(p_testo, '\nTransazioni (\d+) [\d.]+,\d{2}'))[1]::int, 0);
  imp_tr := coalesce(public.importo_carta((regexp_match(p_testo, '\nTransazioni \d+ (-?[\d.]+,\d{2})'))[1]), 0);
  n_tot := coalesce((regexp_match(p_testo, 'Totale transazioni (\d+) [\d.]+,\d{2}'))[1]::int, 0);
  imp_tot := coalesce(public.importo_carta((regexp_match(p_testo, 'Totale transazioni \d+ (-?[\d.]+,\d{2})'))[1]), 0);
  comm := public.importo_carta((regexp_match(p_testo, 'Totale commissioni sul transato (-?[\d.]+,\d{2})'))[1]);
  altre := public.importo_carta((regexp_match(p_testo, 'Totale altre commissioni (-?[\d.]+,\d{2})'))[1]);
  spese := public.importo_carta((regexp_match(p_testo, 'Spese di produzione ed invio estratto conto (-?[\d.]+,\d{2})'))[1]);
  bollo := public.importo_carta((regexp_match(p_testo, 'Imposta di bollo (-?[\d.]+,\d{2})'))[1]);
  debito := public.importo_carta((regexp_match(p_testo, 'Totale a vostro debito al \d{2}/\d{2}/\d{4} (-?[\d.]+,\d{2})'))[1]);
  ok := coalesce(periodo is not null and esercente is not null
    and n_tot = n_tr and imp_tot = imp_tr
    and comm is not null and altre is not null and debito is not null
    and comm + altre + coalesce(spese, 0) + coalesce(bollo, 0) = debito, false);
  return jsonb_build_object('ok', ok, 'periodo', periodo, 'esercente', esercente, 'transazioni', n_tot,
    'importo', imp_tot, 'commissioni', comm, 'altre_commissioni', altre, 'spese', coalesce(spese, 0),
    'bollo', coalesce(bollo, 0), 'debito', debito, 'transazioni_lette', n_tr, 'importo_letto', imp_tr);
end $$;

-- Riapre i rendiconti che non quadravano solo per il codice esercente o per il mese senza transazioni.
update public.documenti set motivo = null
where motivo like 'non quadra: rendiconto POS%'
  and not exists (select 1 from public.pos_estratti e where e.documento_id = documenti.id);
