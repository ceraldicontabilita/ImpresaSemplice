-- 0321: LETTORE dei documenti «POS e pagamenti elettronici» rimasti da riconoscere (SumUp, Satispay, Banco BPM POS, PayPal…). 18/11/2026.
-- Dopo 0320 (103 ricevute Banco BPM passate al lettore della banca) restano 107 documenti di forma diversa.
-- Legge il TESTO dei documenti (documenti_testo), MAI il nome del file. Campo non trovato = NULL (non si inventa niente).
-- Per ogni documento chiama public.imposta_sottotipo. Tipo e categoria non cambiano. Rieseguibile. Nessun nome di persona nei dati.
-- Famiglie con righe o importi: bonifici inviati tramite SumUp (ricevute), esportazioni «Payment report» di SumUp,
-- chiusure giornaliere Satispay, resoconti dei versamenti SumUp. Tutto il resto riceve il sottotipo e le date certe.
-- lv_data, lv_importo e li_data_lunga vengono dalle migrazioni 0289 e 0292.

create or replace function public.pos_data_en(t text) returns date language plpgsql immutable set search_path = '' as $$
declare m text[]; mesi text[] := array['jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'];
begin
  m := regexp_match(lower(coalesce(t, '')), '(\d{1,2}) (jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]* (\d{4})');
  if m is null then return null; end if;
  return make_date(m[3]::int, array_position(mesi, m[2]), m[1]::int);
exception when others then return null;
end $$;

create or replace function public.pos_varie_leggi(p_testo text) returns jsonb language plpgsql immutable set search_path = '' as $$
declare
  s text := regexp_replace(coalesce(p_testo, ''), '\s+', ' ', 'g');
  amt constant text := '(\d{1,3}(?:\.\d{3})*,\d{2})';
  v_tab text := 'generico'; v_sot text; v_data date; v_data2 date; v_per text; v_imp numeric; v_imp2 numeric; v_num text; v_note text; v_ok boolean := false;
  x text; m text[]; benef text; ib text[]; n_ver int; tot numeric; z numeric; lordo numeric; comm numeric; dal date; al date; sommav numeric;
begin
  if s = '' then return null; end if;

  -- bonifici inviati tramite il conto SumUp (ricevute)
  if s ~ '^Ricevuta di bonifico \d{1,2} [A-Z][a-z]{2} \d{4}, \d{2}:\d{2} GMT Dettagli bonifico' then
    v_tab := 'bonifico_sumup'; v_sot := 'SumUp: bonifico inviato (ricevuta)';
    v_data := public.pos_data_en(substring(s from '^Ricevuta di bonifico (\d{1,2} [A-Z][a-z]{2} \d{4})'));
    v_data2 := public.pos_data_en(substring(s from 'Causale pagamento (\d{1,2} [A-Z][a-z]{2} \d{4})'));
    x := substring(s from '€\s?([0-9,]+\.\d{2}) Stato');
    if x is not null then v_imp := replace(x, ',', '')::numeric; end if;
    v_num := substring(s from 'Riferimento esterno (\S+)');
    v_per := substring(s from 'Stato (\w+)');
    benef := regexp_replace(coalesce(substring(s from 'Nome Nome (.+?) IBAN IBAN'), ''), '^ceraldi group srl ', '', 'i');
    ib := regexp_match(s, 'IBAN IBAN (\S+) (\S+)');
    v_note := nullif(btrim(replace(replace(coalesce(substring(s from 'Causale pagamento \d{1,2} [A-Z][a-z]{2} \d{4}, \d{2}:\d{2} GMT (.+?) €\d'), ''), ' Importo ', ' '), ' Importo', '')), '');
    v_ok := v_data2 is not null and v_imp is not null and benef <> '' and ib is not null;
    return jsonb_build_object('tab', v_tab, 'sottotipo', v_sot, 'data_ricevuta', v_data, 'data_pagamento', v_data2, 'importo', v_imp, 'stato', v_per,
      'beneficiario', nullif(benef, ''), 'iban_mittente', ib[1], 'iban_beneficiario', ib[2], 'causale', v_note, 'riferimento', v_num, 'completo', v_ok);
  end if;

  -- chiusure giornaliere Satispay
  if s ~ '^Chiusura giornaliera Satispay Business' then
    v_tab := 'satispay'; v_sot := 'Satispay: chiusura giornaliera';
    v_data := public.li_data_lunga(substring(s from '^Chiusura giornaliera Satispay Business (\d{1,2} [a-z]+ \d{4})'));
    v_imp := public.lv_importo(substring(s from amt || ' € TOTALE GIORNALIERO'));
    v_data2 := public.li_data_lunga(substring(s from 'TOTALE GIORNALIERO (\d{1,2} [a-z]+ \d{4})'));
    v_ok := v_data is not null and v_imp is not null and v_data2 is not null;
    return jsonb_build_object('tab', v_tab, 'sottotipo', v_sot, 'data_stampa', v_data, 'giorno', v_data2, 'importo', v_imp, 'completo', v_ok);
  end if;

  -- esportazioni «Payment report» di SumUp (le righe si leggono dal testo originale)
  if s ~ '^## FOGLIO «Payment report»' then
    v_tab := 'payment_report'; v_sot := 'SumUp: payment report (esportazione dei pagamenti incassati)';
    return jsonb_build_object('tab', v_tab, 'sottotipo', v_sot,
      'righe_attese', greatest(coalesce(substring(s from '\(A1:I(\d+)\)')::int, 1) - 1, 0));
  end if;

  -- resoconti dei versamenti SumUp
  if s ~ '^Per maggiori informazioni: VISITA IL NOSTRO CENTRO DI SUPPORTO ONLINE' and s ~ 'Resoconto Versamenti' then
    v_tab := 'resoconto_sumup'; v_sot := 'SumUp: resoconto dei versamenti';
    dal := public.lv_data(substring(s from 'Periodo (\d{2}/\d{2}/\d{4}) - '));
    al := public.lv_data(substring(s from 'Periodo \d{2}/\d{2}/\d{4} - (\d{2}/\d{2}/\d{4})'));
    select count(*), coalesce(sum(public.lv_importo(q.mm[1])), 0) into n_ver, sommav
      from (select regexp_matches(s, 'L.importo totale di ' || amt || ' € è stato versato', 'g') as mm) q;
    m := regexp_match(s, 'TOTAL ' || amt || ' € -' || amt || ' € ' || amt || ' €');
    if m is not null then lordo := public.lv_importo(m[1]); comm := public.lv_importo(m[2]); z := public.lv_importo(m[3]); end if;
    v_ok := dal is not null and al is not null and n_ver > 0 and z is not null and abs(z - sommav) < 0.005;
    return jsonb_build_object('tab', v_tab, 'sottotipo', v_sot, 'dal', dal, 'al', al, 'n_versamenti', n_ver, 'importo_versato', sommav,
      'lordo', lordo, 'commissioni', comm, 'totale_tabella', z, 'completo', v_ok);
  end if;

  -- tutti gli altri: sottotipo e date certe
  if s ~ '^Merchant Account ID: \S+ PayPal ID: \S+ \d{1,2}/\d{1,2}/\d{4} - \d{1,2}/\d{1,2}/\d{4} Bank Statement' then
    v_sot := 'PayPal: estratto conto (Bank Statement)';
    m := regexp_match(s, '(\d{1,2}/\d{1,2}/\d{4}) - (\d{1,2}/\d{1,2}/\d{4}) Bank Statement');
    v_per := m[1] || ' - ' || m[2]; v_data := public.lv_data(m[2]); v_ok := v_data is not null;
  elsif s ~ '^Milano, \d{2}/\d{2}/\d{4} CredImpPos' then
    v_sot := 'Banco BPM: comunicazione sul credito d''imposta per le commissioni POS (CredImpPos)';
    v_data := public.lv_data(substring(s from '^Milano, (\d{2}/\d{2}/\d{4})')); v_ok := v_data is not null;
  elsif s ~ '^(NUMIA - |OGGETTO Banco BPM lancia la partnership con Numia)' then
    v_sot := 'Banco BPM: comunicazione ai clienti POS (partnership Numia)';
    v_data := public.li_data_lunga(substring(s from 'Milano, (\d{1,2} [a-z]+ \d{4})')); v_ok := v_data is not null;
  elsif s ~ '^Milano, \d{1,2} [A-Za-z]+ \d{4} Proposta di modifica unilaterale' then
    v_sot := 'Banco BPM: proposta di modifica del contratto «Servizi di Incasso Elettronici»';
    v_data := public.li_data_lunga(substring(s from '^Milano, (\d{1,2} [A-Za-z]+ \d{4})')); v_ok := v_data is not null;
  elsif s ~ '^0101A8001\S* IN CASO DI RESO' then
    v_sot := 'Banco BPM: resoconto scalare POS'; v_num := substring(s from 'Resoconto scalare n\. (\d+)'); v_ok := v_num is not null;
  elsif s ~ '^Sezione Ordine di Lavoro e Appuntamento di Servizio' then v_sot := 'Banco BPM: ordine di lavoro POS (appuntamento di servizio)';
  elsif s ~ '^Per maggiori informazioni: VISITA IL NOSTRO CENTRO DI SUPPORTO ONLINE \S+ Resoconto Versamento ' then
    v_sot := 'SumUp: resoconto di un singolo versamento';
    v_data := public.lv_data(substring(s from 'Data Versamento (\d{2}/\d{2}/\d{4})'));
    v_num := substring(s from 'Versamento N° (\d+)');
    v_imp := public.lv_importo(substring(s from 'L.importo totale di ' || amt || ' €'));
    v_ok := v_data is not null and v_num is not null and v_imp is not null;
  elsif s ~ '^Amsterdam, .{0,30} Refund Transaction Letter' then
    v_sot := 'Adyen: lettera di rimborso di una transazione'; v_data := public.pos_data_en(substring(s from '^Amsterdam, ([A-Za-z]+ \d{1,2}, \d{4})'));
  elsif s ~ '^AMERICAN EXPRESS PAYMENTS EUROPE' then v_sot := 'American Express: comunicazione';
  elsif s ~ '^(A B C D E F G Fornitore Tipologia|B C D E F G H I( 5)? Fornitore)' then v_sot := 'foglio di appunti su fornitori e pagamenti';
  elsif s ~ '^Bolletta Numero Cliente' then v_sot := 'bolletta energia (contratto di una persona fisica)'; v_note := 'da rivedere: possibile file personale';
  elsif s ~ '^EXPRESS WORLDWIDE' then v_sot := 'etichetta di spedizione (corriere)';
  elsif s ~ '^PORTA TABLET' then v_sot := 'scheda prodotto (supporto per tablet e registratore di cassa)';
  elsif s ~ '^R E G I S T R O D E I B E N I' then
    v_sot := 'registro dei beni ammortizzabili'; v_per := substring(s from 'Esercizio (\d{4})'); v_ok := v_per is not null;
  elsif s ~ '^Rendiconto annuale per il \d{4}' then
    v_sot := 'Tecmarket: rendiconto annuale del servizio POS (testo illeggibile)'; v_per := substring(s from '^Rendiconto annuale per il (\d{4})'); v_note := 'da leggere come immagine';
  elsif s ~ '^Richiesta cambio pos' then v_sot := 'richiesta di cambio POS';
  elsif s ~ '^Termini generali e Condizioni di SumUp' then
    v_sot := 'SumUp: termini e condizioni'; v_data := public.lv_data(substring(s from 'Validità (\d{2}/\d{2}/\d{4})')); v_ok := v_data is not null;
  elsif s ~ '^In caso di mancato recapito restituire a: Tecmarket' then
    v_sot := 'Tecmarket: allegato alla fattura dei servizi POS (non valido ai fini fiscali)';
    v_per := coalesce(substring(s from 'Trimestre \d/\d ([IV]+ / \d{4})'), substring(s from 'Trimestre [^A-Za-z]{0,12}([IV]+ ?/ ?\d{4})')); v_ok := v_per is not null;
  elsif s ~ '^UO Acquiring' then v_sot := 'Banco BPM: comunicazione acquiring (testo illeggibile)'; v_note := 'da leggere come immagine';
  elsif left(p_testo, 40) ~ '[\u0001-\u0008\u000e-\u001f]' then v_sot := 'testo illeggibile (da leggere come immagine)'; v_note := 'da leggere come immagine';
  else return null;
  end if;

  return jsonb_build_object('tab', 'generico', 'sottotipo', v_sot, 'data_documento', v_data, 'periodo', v_per, 'numero', v_num, 'importo', v_imp, 'note', v_note, 'completo', v_ok);
end $$;

create or replace function public.sumup_report_righe(p_testo text) returns jsonb language plpgsql immutable set search_path = '' as $$
declare riga text; m text[]; out jsonb := '[]'::jsonb;
begin
  for riga in select trim(x) from regexp_split_to_table(coalesce(p_testo, ''), E'\n') x loop
    m := regexp_match(riga, '^([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}),(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}),([^,]*),([^,]*),([0-9.]+),([0-9.]+),([A-Z_]+),([^,]*),(.*)$');
    if m is null then continue; end if;
    out := out || jsonb_build_object('uid', m[1], 'data', m[2], 'negozio', m[3], 'totale', m[5]::numeric, 'commissione', m[6]::numeric, 'tipo', m[7], 'descrizione', nullif(m[8], '0'), 'origine', nullif(m[9], '0'));
  end loop;
  return out;
end $$;

-- ---------- tabelle ----------
create table if not exists public.sumup_bonifici_inviati (
  documento_id uuid primary key,
  data_ricevuta date, data_pagamento date, importo numeric, stato text, beneficiario text,
  iban_mittente text, iban_beneficiario text, causale text, riferimento_esterno text, completo boolean,
  letto_il timestamptz default now()
);
comment on table public.sumup_bonifici_inviati is 'Bonifici inviati dal conto SumUp della societa a fornitori (ricevute «Ricevuta di bonifico … GMT»), letti dal CONTENUTO. Sono USCITE non presenti negli estratti conto della banca: prova di pagamento di fatture dei fornitori. data_pagamento = data scritta in «Causale pagamento». Scritta da leggi_pos_varie().';
create table if not exists public.sumup_payment_report_righe (
  documento_id uuid not null, riga integer not null,
  payment_uid text, data_pagamento timestamp, negozio text, totale numeric, commissione numeric, tipo text, descrizione text, uid_origine text,
  primary key (documento_id, riga)
);
comment on table public.sumup_payment_report_righe is 'Pagamenti incassati con SumUp, una riga per pagamento, dalle esportazioni «Payment report». totale e commissione in euro; tipo TO_BUSINESS = incasso dalla clientela. Scritta da leggi_pos_varie().';
create table if not exists public.satispay_chiusure_giornaliere (
  documento_id uuid primary key, data_stampa date, giorno date, totale numeric, completo boolean, letto_il timestamptz default now()
);
comment on table public.satispay_chiusure_giornaliere is 'Chiusure giornaliere Satispay Business: totale incassato nel giorno indicato. Scritta da leggi_pos_varie().';
create table if not exists public.sumup_resoconti_versamenti (
  documento_id uuid primary key, periodo_dal date, periodo_al date, n_versamenti integer, importo_versato numeric, lordo numeric, commissioni numeric, totale_tabella numeric,
  quadra boolean, letto_il timestamptz default now()
);
comment on table public.sumup_resoconti_versamenti is 'Resoconti dei versamenti SumUp sul conto bancario. quadra = somma degli importi versati uguale al totale della tabella dei versamenti. Scritta da leggi_pos_varie().';
create table if not exists public.pos_varie_lette (
  documento_id uuid primary key, sottotipo text, data_documento date, periodo text, importo numeric, importo2 numeric, numero text, note text, completo boolean,
  letto_il timestamptz default now()
);
comment on table public.pos_varie_lette is 'Documenti della categoria POS e pagamenti elettronici di forma diversa (PayPal, Banco BPM, Tecmarket, Adyen, registro beni…): sottotipo e date certe, letti dal CONTENUTO. Scritta da leggi_pos_varie().';

do $$ declare t text; begin
  foreach t in array array['sumup_bonifici_inviati','sumup_payment_report_righe','satispay_chiusure_giornaliere','sumup_resoconti_versamenti','pos_varie_lette'] loop
    execute format('alter table public.%I enable row level security', t);
    if not exists (select 1 from pg_policies where tablename = t and policyname = 'lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    end if;
  end loop;
end $$;

-- ---------- lettore ----------
create or replace function public.leggi_pos_varie()
returns table(letti integer, riconosciuti integer, completi integer, residui integer)
language plpgsql set search_path = '' as $$
declare r record; j jsonb; e jsonb; k int; n_letti int := 0; n_ric int := 0; n_comp int := 0; n_res int := 0; righe jsonb; attese int; ok boolean; a date; b date;
begin
  for r in
    select d.id, tt.testo from public.documenti d join public.documenti_testo tt on tt.documento_id = d.id
     where d.categoria = 'POS e pagamenti elettronici' and d.motivo ilike '%tipo da riconoscere%'
  loop
    n_letti := n_letti + 1;
    j := public.pos_varie_leggi(r.testo);
    if j is null then n_res := n_res + 1; continue; end if;
    n_ric := n_ric + 1; ok := coalesce((j->>'completo')::boolean, false);
    case j->>'tab'
      when 'bonifico_sumup' then
        insert into public.sumup_bonifici_inviati (documento_id, data_ricevuta, data_pagamento, importo, stato, beneficiario, iban_mittente, iban_beneficiario, causale, riferimento_esterno, completo)
        values (r.id, (j->>'data_ricevuta')::date, (j->>'data_pagamento')::date, (j->>'importo')::numeric, j->>'stato', j->>'beneficiario', j->>'iban_mittente', j->>'iban_beneficiario', j->>'causale', j->>'riferimento', ok)
        on conflict (documento_id) do update set data_ricevuta = excluded.data_ricevuta, data_pagamento = excluded.data_pagamento, importo = excluded.importo, stato = excluded.stato,
          beneficiario = excluded.beneficiario, iban_mittente = excluded.iban_mittente, iban_beneficiario = excluded.iban_beneficiario, causale = excluded.causale,
          riferimento_esterno = excluded.riferimento_esterno, completo = excluded.completo, letto_il = now();
      when 'satispay' then
        insert into public.satispay_chiusure_giornaliere (documento_id, data_stampa, giorno, totale, completo)
        values (r.id, (j->>'data_stampa')::date, (j->>'giorno')::date, (j->>'importo')::numeric, ok)
        on conflict (documento_id) do update set data_stampa = excluded.data_stampa, giorno = excluded.giorno, totale = excluded.totale, completo = excluded.completo, letto_il = now();
      when 'resoconto_sumup' then
        insert into public.sumup_resoconti_versamenti (documento_id, periodo_dal, periodo_al, n_versamenti, importo_versato, lordo, commissioni, totale_tabella, quadra)
        values (r.id, (j->>'dal')::date, (j->>'al')::date, (j->>'n_versamenti')::int, (j->>'importo_versato')::numeric, (j->>'lordo')::numeric, (j->>'commissioni')::numeric, (j->>'totale_tabella')::numeric, ok)
        on conflict (documento_id) do update set periodo_dal = excluded.periodo_dal, periodo_al = excluded.periodo_al, n_versamenti = excluded.n_versamenti, importo_versato = excluded.importo_versato,
          lordo = excluded.lordo, commissioni = excluded.commissioni, totale_tabella = excluded.totale_tabella, quadra = excluded.quadra, letto_il = now();
      when 'payment_report' then
        righe := public.sumup_report_righe(r.testo); attese := (j->>'righe_attese')::int;
        ok := jsonb_array_length(righe) = attese;
        k := 0;
        for e in select x from jsonb_array_elements(righe) x loop
          k := k + 1;
          insert into public.sumup_payment_report_righe (documento_id, riga, payment_uid, data_pagamento, negozio, totale, commissione, tipo, descrizione, uid_origine)
          values (r.id, k, e->>'uid', (e->>'data')::timestamp, e->>'negozio', (e->>'totale')::numeric, (e->>'commissione')::numeric, e->>'tipo', e->>'descrizione', e->>'origine')
          on conflict (documento_id, riga) do update set payment_uid = excluded.payment_uid, data_pagamento = excluded.data_pagamento, negozio = excluded.negozio, totale = excluded.totale,
            commissione = excluded.commissione, tipo = excluded.tipo, descrizione = excluded.descrizione, uid_origine = excluded.uid_origine;
        end loop;
        insert into public.pos_varie_lette (documento_id, sottotipo, data_documento, periodo, importo, importo2, numero, note, completo)
        values (r.id, j->>'sottotipo', null,
                (select (min(x.data_pagamento)::date)::text || ' - ' || (max(x.data_pagamento)::date)::text from public.sumup_payment_report_righe x where x.documento_id = r.id),
                (select sum(x.totale) from public.sumup_payment_report_righe x where x.documento_id = r.id),
                (select sum(x.commissione) from public.sumup_payment_report_righe x where x.documento_id = r.id),
                jsonb_array_length(righe)::text, 'importo = incassato, importo2 = commissioni, numero = righe lette (attese ' || attese || ')', ok)
        on conflict (documento_id) do update set sottotipo = excluded.sottotipo, periodo = excluded.periodo, importo = excluded.importo, importo2 = excluded.importo2,
          numero = excluded.numero, note = excluded.note, completo = excluded.completo, letto_il = now();
      else
        insert into public.pos_varie_lette (documento_id, sottotipo, data_documento, periodo, importo, numero, note, completo)
        values (r.id, j->>'sottotipo', (j->>'data_documento')::date, j->>'periodo', (j->>'importo')::numeric, j->>'numero', j->>'note', ok)
        on conflict (documento_id) do update set sottotipo = excluded.sottotipo, data_documento = excluded.data_documento, periodo = excluded.periodo, importo = excluded.importo,
          numero = excluded.numero, note = excluded.note, completo = excluded.completo, letto_il = now();
    end case;
    if ok then n_comp := n_comp + 1; end if;
    perform public.imposta_sottotipo(r.id, j->>'sottotipo');
  end loop;
  return query select n_letti, n_ric, n_comp, n_res;
end $$;
