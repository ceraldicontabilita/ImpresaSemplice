-- Fatture estere: fornitori extra UE senza partita IVA (Emergent Labs, USA) e fatture Stripe in italiano.
-- Prima la lettura scartava ogni fattura senza partita IVA estera: le fatture Emergent finivano tra le scartate
-- con «non è una fattura estera». Nell'autofattura (XML Aruba) il fornitore ha IdPaese US e IdCodice 99999999999.
--  * fornitore senza partita IVA: si riconosce il paese dall'indirizzo (Stati Uniti / United States / USA);
--    id_iva resta vuoto e il fornitore si distingue per nome (ravvedimento e doppioni).
--  * fatture Stripe: «Numero fattura 8KUVDNJD 0001» → 8KUVDNJD-0001 (come nell'XML), «Data di emissione 16 gennaio 2026»,
--    «Totale 475,00 USD».
--  * ricevute Stripe («Ricevuta» / «Receipt», «Numero ricevuta»): ripetono la fattura, non sono la fattura.
--  * i crediti (Credits) sono servizi.
-- Le fatture già scartate per questo motivo tornano in lettura.

create or replace function public.analizza_fattura_estera(p_testo text, p_nome text)
 returns jsonb
 language plpgsql
 immutable
 set search_path to ''
as $function$
declare
  t text := left(coalesce(p_testo, ''), 15000);
  n text;           -- testo con gli spazi tolti dentro le partite IVA («IE 98 209 58W» → «IE9820958W»)
  v_iva text; v_forn text; v_num text; v_data date; v_tot numeric; v_val text; v_imp numeric; v_impon numeric;
  v_x text; v_rc boolean; v_serv boolean; v_tipo text; v_ric date; v_fric text; v_met text; v_paese text; v_anom text[] := '{}';
  m text[];
  ue text[] := array['AT','BE','BG','CY','CZ','DE','DK','EE','EL','ES','FI','FR','HR','HU','IE','LT','LU','LV','MT','NL','PL','PT','RO','SE','SI','SK'];
begin
  if length(t) < 100 or t !~* '04523831214|ceraldi' then return null; end if;
  if left(t, 900) !~* '(invoice|fattura|rechnung|facture|factura|faktura)' then return null; end if;
  -- non sono fatture estere: rappresentante fiscale in Italia, stampe dell'XML, rendiconti, estratti, ricevute, ordini
  if t ~* 'rappresentante fiscale|Rapporto metodi di pagamento|FATTURA ELETTRONICA\s+Versione|Cedente/prestatore \(fornitore\)|Estratto conto SumUp|Ricevuta di bonifico|Resoconto transazioni|Transaction Statement|conferma (dell.)?ordine|order confirmation'
     or coalesce(p_nome, '') ~* '^order |Ricevuta_bonifico|Resoconto transazioni|RISCONTRO|Transaction_Statement' then return null; end if;
  -- ricevute di pagamento Stripe: ripetono la fattura (che arriva a parte)
  if t ~ '^\s*(Ricevuta|Receipt)\s' and t ~* 'Numero ricevuta|Receipt number' then return null; end if;
  n := regexp_replace(t, '(?<=[A-Z]{2}) (?=\d)|(?<=\d) (?=\d)', '', 'g');
  v_iva := (regexp_match(n, '\m(DE\d{9}|ATU\d{8}|IE\d{7}[A-Z]{1,2}|IE\d[A-Z+*]\d{5}[A-Z]|NL\d{9}B\d{2}|GB\d{9}|GB\d{12}|XI\d{9}|SI\d{8}|BE[01]\d{9}|FR[0-9A-Z]{2}\d{9}|ES[0-9A-Z]\d{7}[0-9A-Z]|LU\d{8}|PL\d{10}|CZ\d{8,10}|DK\d{8}|SE\d{12}|PT\d{9}|EE\d{9}|LT\d{9}|LT\d{12}|FI\d{8}|EL\d{9}|HR\d{11}|HU\d{8}|SK\d{10}|BG\d{9,10}|MT\d{8}|CY\d{8}[A-Z]|LV\d{11}|CHE\d{9}|NO\d{9}MVA)\M'))[1];
  if v_iva is null then
    v_iva := (regexp_match(n, '(?:VAT|IVA|CUI|CIF)[^\n]{0,20}\m(RO\d{2,10})\M'))[1];
  end if;

  v_forn := (regexp_match(t, '([A-Z][A-Za-zÀ-ÿ&.''’ -]{1,45}?,? ?\m(?:Limited|LIMITED|Ltd\.?|LTD|GmbH|B\.V\.|BV|d\. ?o\. ?o\.|UG & Co\. KG|KG|AG|S\.A\.|SAS|SARL|S\.L\.|Inc\.?|INC|LLC|OÜ|ApS|Oy|N\.V\.|NV|SLU|S\.L\.U\.|S\.à r\.l\.|Sp\. z o\.o\.))(?![A-Za-z])'))[1];
  v_forn := nullif(btrim(regexp_replace(v_forn, '^(Venduto da|Sold by|Verkauft von)\s+', '')), '');

  if v_iva is not null then
    v_paese := case when v_iva ~ '^CHE' then 'CH' when v_iva ~ '^XI' then 'GB' else left(v_iva, 2) end;
  elsif v_forn is not null and t ~* '\m(Stati Uniti|United States|USA)\M' then
    -- fornitore extra UE senza partita IVA: nell'autofattura IdPaese US e IdCodice 99999999999
    v_paese := 'US';
    v_anom := array_append(v_anom, 'fornitore senza partita IVA: nell''autofattura IdCodice 99999999999'::text);
  else
    return null;
  end if;

  foreach v_x in array array[
    -- Stripe: «Numero fattura 8KUVDNJD 0001» / «Invoice number IUTPIHIN0001» → come nell'XML: 8KUVDNJD-0001
    (select m2[1] || '-' || m2[2] from regexp_match(t, '(?:Numero fattura|Invoice number)\s+([A-Z0-9]{8})[ -]?(\d{4})\M') m2),
    (regexp_match(t, 'Invoice Number:\s*([A-Za-z0-9]\S{2,})'))[1],
    (regexp_match(t, 'Fattura #:\s*([A-Za-z0-9]\S{2,})'))[1],
    (regexp_match(t, 'Numero [Ff]attura:?\s*([A-Za-z0-9]\S{2,})'))[1],
    (regexp_match(t, 'Rechnung \(Faktura\) Nr\.:\s*(\S+)'))[1],
    (regexp_match(t, 'Rechnungs?-?[Nn]r\.?:?\s*(\d[\w/-]*)'))[1],
    (regexp_match(t, 'Belegnummer\s+(\S+)'))[1],
    (regexp_match(t, 'Fattura N°:?\s*(\S+)'))[1],
    (regexp_match(t, 'Nr\. Fattura Nr\. Cliente Data\s+(\S+)'))[1],
    (regexp_match(t, '^Fattura (\d{5,})'))[1],
    (regexp_match(t, '\mNum:\s*(\S+)'))[1],
    (regexp_match(t, 'Invoice( No\.?|):\s*([A-Z0-9][\w-]{3,})'))[2],
    'nota di credito per ' || (regexp_match(t, 'nota di credito per la fattura (\S+)'))[1],
    (regexp_match(coalesce(p_nome, ''), '(?i)invoice[-_ ]([A-Z0-9][A-Z0-9-]{3,})\.pdf$'))[1]] loop
    if v_x ~ '\d' then v_num := v_x; exit; end if;
  end loop;

  v_data := coalesce(
    public.data_testo((regexp_match(t, 'Invoice Date:\s*([A-Z][a-z]+ \d{1,2}, \d{4})'))[1]),
    public.data_testo((regexp_match(t, 'Data fattura:\s*(\d{1,2}/\d{1,2}/\d{4})'))[1]),
    public.data_testo((regexp_match(t, '\mData:?\s+(\d{1,2}[./]\d{1,2}[./]\d{4})'))[1]),
    public.data_testo((regexp_match(t, '\mDatum:?\s+(\d{1,2}\.\d{1,2}\.\d{4})'))[1]),
    public.data_testo((regexp_match(t, 'Nr\.:\s*\S+\s+(\d{1,2}\.\d{1,2}\.\d{4})'))[1]),
    public.data_testo((regexp_match(t, 'Invoice date:[\s\S]{0,120}?(\d{1,2}/\d{1,2}/\d{4})'))[1]),
    public.data_testo((regexp_match(t, '\mDate:\s*(\d{4}/\d{1,2}/\d{1,2})'))[1]),
    public.data_testo((regexp_match(t, 'Nr\. Fattura Nr\. Cliente Data\s+\S+\s+\S+\s+(\d{2}-\d{2}-\d{4})'))[1]),
    public.data_testo((regexp_match(t, 'Data (?:di fatturazione|nota di credito|di emissione)\s+(\d{1,2} [a-z]+ \d{4})'))[1]),
    public.data_testo((regexp_match(t, 'Date of issue\s+([A-Z][a-z]+ \d{1,2}, \d{4})'))[1]),
    -- MongoDB: la fattura si chiude con la fine del periodo di fatturazione
    public.data_testo((regexp_match(t, 'billing period [A-Z][a-z]+ \d{1,2}, \d{4} - ([A-Z][a-z]+ \d{1,2}, \d{4})'))[1]));

  m := regexp_match(t, 'Amount Due \$\s?(\d[\d,]*\.\d{2})');
  if m is not null then v_tot := public.importo_testo(m[1]); v_val := 'USD'; end if;
  if v_tot is null then
    -- Stripe in italiano: «Totale 475,00 USD»
    m := regexp_match(t, '\mTotale\s+(\d[\d.]*,\d{2}) (USD|GBP)\M');
    if m is not null then v_tot := public.importo_testo(m[1]); v_val := m[2]; end if;
  end if;
  if v_tot is null then
    m := coalesce(regexp_match(t, 'Importo totale:\s*(\d[\d.]*,\d{2}) ?(EUR|€)'),
                  regexp_match(t, 'Totale \(IVA Incl\.\)\s*€\s*(\d[\d.]*,\d{2})'),
                  regexp_match(t, 'Somma totale:\s*(\d[\d.]*,\d{2}) ?EUR'),
                  regexp_match(t, 'Importo totale\s+(\d[\d.]*,\d{2}) ?€'),
                  regexp_match(t, 'Totale da pagare\s*-?€\s?(\d[\d.]*,\d{2})'),
                  regexp_match(t, '\mTotale:\s*(\d[\d.]*,\d{2})'),
                  regexp_match(t, 'Endsumme(?: EUR)?\s+(\d[\d.]*,\d{2})'),
                  regexp_match(t, 'Gesamt-Brutto\s+(\d[\d.]*,\d{2})'),
                  regexp_match(t, '\mTotal EUR\s+(\d[\d.]*,\d{2})'),
                  regexp_match(t, '\mTotale\s+(\d[\d.]*,\d{2})\s*€'));
    if m is not null then v_tot := public.importo_testo(m[1]); v_val := 'EUR'; end if;
  end if;
  if v_tot is null then
    m := regexp_match(t, '\mTotale\s*€\s?(\d[\d,]*\.\d{2})');   -- SumUp: «Totale €194.51»
    if m is not null then v_tot := public.importo_testo(m[1]); v_val := 'EUR'; end if;
  end if;
  if v_tot is null then
    m := regexp_match(t, '\mTotal(?: Amount| Due| amount due)?:?\s*(€|\$|£|EUR|USD|GBP)\s?(\d[\d.,]*\d)');
    if m is not null then
      v_tot := public.importo_testo(m[2]);
      v_val := case when m[1] in ('$', 'USD') then 'USD' when m[1] in ('£', 'GBP') then 'GBP' else 'EUR' end;
    end if;
  end if;

  v_imp := public.importo_testo(coalesce((regexp_match(t, '\nIVA\.\s+(\d[\d.]*,\d{2}) EUR'))[1],
                                        (regexp_match(t, '\nIVA:\s*(\d[\d.]*,\d{2}) EUR'))[1]));
  v_impon := public.importo_testo(coalesce((regexp_match(t, 'Gesamt ohne IVA\.\s+(\d[\d.]*,\d{2})'))[1],
                                           (regexp_match(t, 'Totale \(IVA Escl\.\)\s*€\s*(\d[\d.]*,\d{2})'))[1],
                                           (regexp_match(t, 'Gesamt Netto\s+(\d[\d.]*,\d{2})'))[1]));
  v_rc := t ~* 'reverse charge|inversione contabile|Reverse-Charge|steuerfrei|esent[ie] iva|OBRNJENA DAVČNA|OBRNJENA DAVCNA|IVA 0|0,00 ?%|\m0% ';

  v_serv := case
    when t ~* 'Zolltarif|Warennummer|Country of Origin|Gross weight|Nettogewicht|Versandkosten|Spedizione|Lieferanschrift|Delivery terms|shipping' then false
    when t ~* 'billing period|Periodo di fatturazione|Periodo servizio|subscription|abbonamento|Tasse di servizio|server hours|Sponsored|annunci|Servizi online|Commission[ei]|commission|\mCredits\M' then true
  end;
  v_tipo := case
    when v_serv is null then 'da decidere con il commercialista (servizi o beni)'
    when v_paese = any (ue) and v_serv then 'TD17 integrazione (servizi da fornitore UE)'
    when v_paese = any (ue) then 'TD18 integrazione (beni da fornitore UE)'
    when v_serv then 'TD17 autofattura (servizi da fornitore extra UE)'
    else 'importazione di beni extra UE: bolla doganale, con il commercialista'
  end;

  -- ricezione: la data della mail nel nome del file (come li salvava il vecchio lettore della posta)
  m := regexp_match(coalesce(p_nome, ''), '^(\d{4}-\d{2}-\d{2})_');
  if m is not null then v_ric := m[1]::date; v_fric := 'data della mail';
  else
    m := regexp_match(coalesce(p_nome, ''), 'RICEVUTO IL (\d{2})-(\d{2})-(\d{4})');
    if m is not null then v_ric := make_date(m[3]::int, m[2]::int, m[1]::int); v_fric := 'nome del file («ricevuto il»)'; end if;
  end if;

  v_met := case
    when t ~* 'detratt[oi] dai tuoi versamenti|automaticamente detratto|deducted from your payouts' then 'trattenuta sui versamenti'
    when t ~* 'PayPal' then 'PayPal'
    when t ~* 'eBay Managed Payment' then 'eBay'
    when t ~* 'pagat[oa] con carta|carta di credito|credit card|Kreditkarte|charged to your (card|Visa|Mastercard)' then 'carta'
    when t ~* 'Addebito SEPA|SEPA Direct Debit|Lastschrift|addebitato tramite la modalità di pagamento' then 'addebito automatico'
    when t ~* 'Contrassegno|cash on delivery' then 'contrassegno'
  end;

  if v_forn is null then v_anom := array_append(v_anom, 'nome del fornitore non letto'::text); end if;
  if v_num is null then v_anom := array_append(v_anom, 'numero non letto'::text); end if;
  if v_data is null then v_anom := array_append(v_anom, 'data non letta'::text); end if;
  if v_tot is null then v_anom := array_append(v_anom, 'totale non letto'::text); end if;
  if coalesce(v_imp, 0) > 0 then v_anom := array_append(v_anom, 'il fornitore ha applicato l''IVA: chiedere al commercialista'::text); end if;
  if t ~* 'nota di credito|credit note|Gutschrift' then
    v_anom := array_append(v_anom, 'è una nota di credito'::text);
    v_tot := -abs(v_tot);    -- le note di credito hanno sempre il segno meno
  end if;

  return jsonb_build_object('fornitore', coalesce(v_forn, v_iva), 'paese', v_paese, 'id_iva', v_iva, 'numero', v_num,
    'data', v_data, 'valuta', v_val, 'imponibile', v_impon, 'imposta', v_imp, 'totale', v_tot, 'inversione_contabile', v_rc,
    'servizi', v_serv, 'tipo_proposto', v_tipo, 'data_ricezione', v_ric, 'fonte_ricezione', v_fric, 'metodo_letto', v_met,
    'anomalia', nullif(array_to_string(v_anom, '; '), ''));
end $function$;

-- Doppioni: senza partita IVA il fornitore si riconosce dal nome.
create or replace function public.leggi_fatture_estere(p_limite integer default 500)
 returns integer
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare r record; a jsonb; n int := 0; doppio uuid; v_data date;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato'; elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  for r in
    select d.id, d.nome_file, t.testo
    from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where d.tipo = 'da_classificare' and d.esito_lettura = 'conservato'
      and (d.categoria is null or d.categoria in ('Fatture estere', 'Camera di Commercio', 'POS e pagamenti elettronici', 'altro'))
      and not exists (select 1 from public.fatture_estere f where f.documento_id = d.id)
      and not exists (select 1 from public.fatture_estere_scartate s where s.documento_id = d.id)
      and left(t.testo, 900) ~* '(invoice|fattura|rechnung|facture|factura|faktura)'
      and t.testo ~* '04523831214|ceraldi'
    limit p_limite
  loop
    a := public.analizza_fattura_estera(r.testo, r.nome_file);
    if a is null then
      insert into public.fatture_estere_scartate (documento_id, motivo) values (r.id, 'non è una fattura estera') on conflict do nothing;
      continue;
    end if;
    v_data := coalesce((a->>'data')::date, (a->>'data_ricezione')::date);
    if v_data is null or v_data < date '2026-01-01' then
      -- I registri partono dal 2026 (decisione del 27/11/2026): il documento resta in archivio con il motivo.
      insert into public.fatture_estere_scartate (documento_id, motivo)
      values (r.id, case when v_data is null then 'fattura estera senza data letta: da verificare' else 'fattura estera anteriore al 2026' end)
      on conflict do nothing;
      continue;
    end if;
    doppio := null;
    select f.documento_id into doppio from public.fatture_estere f
    where f.numero = a->>'numero'
      and (f.id_iva = a->>'id_iva'
           or (a->>'id_iva' is null and f.id_iva is null and lower(f.fornitore) = lower(a->>'fornitore')))
    limit 1;
    if doppio is not null then
      update public.documenti set categoria = 'Da eliminare - Fatture estere doppie',
        motivo = 'fattura estera già letta da un altro file' where id = r.id;
      continue;
    end if;
    insert into public.fatture_estere (documento_id, fornitore, paese, id_iva, numero, data, valuta, imponibile, imposta, totale,
      inversione_contabile, servizi, tipo_proposto, data_ricezione, fonte_ricezione, scadenza_integrazione, metodo_letto, storica, anomalia)
    values (r.id, a->>'fornitore', a->>'paese', a->>'id_iva', a->>'numero', (a->>'data')::date, a->>'valuta',
      (a->>'imponibile')::numeric, (a->>'imposta')::numeric, (a->>'totale')::numeric, (a->>'inversione_contabile')::boolean,
      (a->>'servizi')::boolean, a->>'tipo_proposto', (a->>'data_ricezione')::date, a->>'fonte_ricezione',
      (date_trunc('month', coalesce((a->>'data_ricezione')::date, (a->>'data')::date)) + interval '1 month 14 days')::date,
      a->>'metodo_letto', false, a->>'anomalia');
    update public.documenti set categoria = 'Fatture estere',
      anno_riferimento = extract(year from v_data)::int,
      motivo = case when a->>'anomalia' is not null then 'fattura estera, ' || (a->>'anomalia') else 'fattura estera letta' end
    where id = r.id;
    n := n + 1;
  end loop;
  perform public.aggancia_fatture_estere();
  perform public.avvisi_fatture_estere();
  return n;
end $function$;

-- Rilettura: tornano in lettura le fatture scartate solo perché il fornitore non aveva partita IVA.
-- La tabella delle scartate è un registro di «già guardato»: togliere la riga fa riguardare il documento.
delete from public.fatture_estere_scartate s
using public.documenti_testo t
where t.documento_id = s.documento_id
  and s.motivo = 'non è una fattura estera'
  and public.analizza_fattura_estera(t.testo, (select d.nome_file from public.documenti d where d.id = s.documento_id)) is not null;
