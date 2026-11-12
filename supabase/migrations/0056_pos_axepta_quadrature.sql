-- Rendiconti POS Axepta / Worldline, quadrature (12/11/2026):
-- * commissioni: la riga «Totale commissioni sul transato» se c'è, altrimenti la somma delle righe
--   «Totale commissioni <circuito>» (nel 2023 le due cose coincidono al centesimo: 81,94);
-- * spese: la somma di tutte le righe che iniziano con «Spese» (produzione estratto, modifiche ai sistemi,
--   gestione contestazioni), che prima non erano conteggiate;
-- * bollo: «Imposta di bollo» in qualunque maiuscolo;
-- * altre commissioni: «Totale altre commissioni» se c'è, altrimenti zero.
-- Nessuna tolleranza: un debito che non torna resta «non quadra» (es. 149,96 contro 150,00 del 10/2021).
-- I rendiconti non quadrati vengono riletti con la nuova regola.

create or replace function public.analizza_pos_axepta(p_testo text) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  periodo date; esercente text; n_tr int; imp_tr numeric; n_tot int; imp_tot numeric;
  comm numeric; altre numeric; spese numeric; bollo numeric; debito numeric; ok boolean;
  comm_sum numeric; comm_righe int;
begin
  periodo := to_date((regexp_match(p_testo, 'Data Estratto Conto (\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY');
  esercente := (regexp_match(p_testo, '(?:Codice Esercente|Codice Punto Vendita|Esercente) (\d+)'))[1];
  n_tr := coalesce((regexp_match(p_testo, '\nTransazioni (\d+) [\d.]+,\d{2}'))[1]::int, 0);
  imp_tr := coalesce(public.importo_carta((regexp_match(p_testo, '\nTransazioni \d+ (-?[\d.]+,\d{2})'))[1]), 0);
  n_tot := coalesce((regexp_match(p_testo, 'Totale transazioni (\d+) [\d.]+,\d{2}'))[1]::int, 0);
  imp_tot := coalesce(public.importo_carta((regexp_match(p_testo, 'Totale transazioni \d+ (-?[\d.]+,\d{2})'))[1]), 0);

  -- commissioni sul transato: riga esplicita, oppure somma delle righe per circuito
  comm := public.importo_carta((regexp_match(p_testo, '\nTotale commissioni sul transato (-?[\d.]+,\d{2})(?=\n)'))[1]);
  select coalesce(sum(public.importo_carta(m[1])), 0), count(*) into comm_sum, comm_righe
  from regexp_matches(p_testo, '\nTotale commissioni (?!sul transato)[^\n]*? (-?[\d.]+,\d{2})(?=\n)', 'g') m;
  if comm is null and (comm_righe > 0 or imp_tot = 0) then
    comm := comm_sum;
  end if;

  altre := coalesce(public.importo_carta((regexp_match(p_testo, '\nTotale altre commissioni (-?[\d.]+,\d{2})(?=\n)'))[1]), 0);
  -- spese: tutte le righe che iniziano con «Spese» e finiscono con un importo
  select coalesce(sum(public.importo_carta(m[1])), 0) into spese
  from regexp_matches(p_testo, '\nSpese [^\n]*? (-?[\d.]+,\d{2})(?=\n)', 'g') m;
  bollo := coalesce(public.importo_carta((regexp_match(p_testo, '(?i)\nimposta di bollo (-?[\d.]+,\d{2})(?=\n)'))[1]), 0);
  debito := public.importo_carta((regexp_match(p_testo, 'Totale a vostro debito al \d{2}/\d{2}/\d{4} (-?[\d.]+,\d{2})'))[1]);

  ok := coalesce(periodo is not null and esercente is not null
    and n_tot = n_tr and imp_tot = imp_tr
    and comm is not null and debito is not null
    and comm + altre + spese + bollo = debito, false);
  return jsonb_build_object('ok', ok, 'periodo', periodo, 'esercente', esercente, 'transazioni', n_tot,
    'importo', imp_tot, 'commissioni', comm, 'altre_commissioni', altre, 'spese', spese,
    'bollo', bollo, 'debito', debito, 'transazioni_lette', n_tr, 'importo_letto', imp_tr);
end $$;

-- Riapre i rendiconti non quadrati: il giro di lettura li rilegge con la regola corretta.
update public.documenti set motivo = null
where motivo like 'non quadra: rendiconto POS%'
  and not exists (select 1 from public.pos_estratti e where e.documento_id = documenti.id);
