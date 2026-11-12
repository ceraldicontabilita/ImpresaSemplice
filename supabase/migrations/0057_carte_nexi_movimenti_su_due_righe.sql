-- Estratti Nexi, movimenti su due righe (12/11/2026): un movimento in valuta ha la descrizione sulla riga
-- sopra («Replit, Inc. Foster City U») e la riga con data, importo in euro, importo in valuta, sigla e cambio
-- («01/11/25 54,31 61,05 USD 0,86798»). Vale l'importo in euro. Le «Commissione di conversione applicata da Nexi»
-- non fanno parte del totale spese né dell'addebito (verificato sui conti: 54,31 + 54,66 = 108,97 di differenza),
-- quindi non vengono sommate. Se un estratto le contiene, la quadratura fallisce e il file resta «non quadra».
-- Gli estratti «non quadra» per questo motivo vengono riletti.

create or replace function public.analizza_carta_nexi(p_testo text) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  a int; b int; sez text; lines text[]; i int; line text; prev text;
  carta text; chiusura date;
  spese numeric; prec numeric; bollo numeric; invio numeric; addebito numeric;
  m text[]; righe jsonb := '[]'; ord int := 0; imp numeric; descr text;
  somma numeric := 0; n_date int := 0; ok boolean;
begin
  a := position('DETTAGLIO DEI SUOI' in p_testo);
  b := position('TOTALE SPESE' in p_testo);
  if a = 0 or b <= a then
    return jsonb_build_object('ok', false, 'motivo', 'sezione dei movimenti non letta');
  end if;
  sez := substr(p_testo, a, b - a);
  lines := regexp_split_to_array(sez, '\n');
  for i in 1 .. coalesce(array_length(lines, 1), 0) loop
    line := lines[i];
    if line ~ '^\d{2}/\d{2}/\d{2} ' then
      n_date := n_date + 1;
    end if;
    -- movimento su una riga: data, descrizione, importo
    m := regexp_match(line, '^(\d{2}/\d{2}/\d{2}) ([^\n]+?)(?: [A-Z])? ((?:- ?)?[\d.]+,\d{2})$');
    if m is not null then
      imp := public.importo_carta(m[3]);
      descr := m[2];
    else
      -- movimento in valuta su due righe: data, importo in euro, importo in valuta, sigla, cambio
      m := regexp_match(line, '^(\d{2}/\d{2}/\d{2}) ((?:- ?)?[\d.]+,\d{2}) (?:- ?)?[\d.]+,\d{2} [A-Z]{3} [\d,]+$');
      if m is null then
        continue;
      end if;
      imp := public.importo_carta(m[2]);
      prev := case when i > 1 then lines[i - 1] else '' end;
      descr := case when prev ~ '^\d{2}/\d{2}/\d{2}' or prev ~ '^Commissione' then '' else btrim(prev) end;
    end if;
    ord := ord + 1;
    somma := somma + imp;
    righe := righe || jsonb_build_object('ordine', ord, 'data', to_date(m[1], 'DD/MM/YY'), 'descrizione', descr, 'importo', imp);
  end loop;

  carta := (regexp_match(p_testo, 'CARTA NUMERO[ *]+(\d{4})'))[1];
  chiusura := to_date((regexp_match(p_testo, 'Debito residuo al (\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY');
  spese := public.importo_carta((regexp_match(p_testo, '(?i)totale spese(?: con carte a saldo)? (-?[\d.]+,\d{2})'))[1]);
  prec := public.importo_carta((regexp_match(p_testo, '(?i)debito residuo al mese precedente (-? ?[\d.]+,\d{2})'))[1]);
  bollo := public.importo_carta((regexp_match(p_testo, '(?i)imposta di bollo (-?[\d.]+,\d{2})'))[1]);
  invio := public.importo_carta((regexp_match(p_testo, '(?i)spese invio estratto conto (-?[\d.]+,\d{2})'))[1]);
  addebito := public.importo_carta((regexp_match(p_testo, '(?i)totale addebito sul suo c/c (-?[\d.]+,\d{2})'))[1]);
  ok := coalesce(spese is not null and addebito is not null and carta is not null and chiusura is not null
    and ord > 0 and ord = n_date and somma = spese
    and spese + coalesce(prec, 0) + coalesce(bollo, 0) + coalesce(invio, 0) = addebito, false);
  return jsonb_build_object('ok', ok, 'carta', carta, 'chiusura', chiusura, 'spese', spese,
    'precedente', coalesce(prec, 0), 'bollo', coalesce(bollo, 0), 'spese_invio', coalesce(invio, 0),
    'addebito', addebito, 'somma', somma, 'righe_lette', ord, 'righe_trovate', n_date, 'movimenti', righe);
end $$;

-- Riapre gli estratti non quadrati: il giro li rilegge con la regola corretta.
update public.documenti set motivo = null
where motivo like 'carta non quadra%'
  and not exists (select 1 from public.carte_estratti e where e.documento_id = documenti.id);
