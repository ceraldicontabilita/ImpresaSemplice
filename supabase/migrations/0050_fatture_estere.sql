-- Fatture estere (titolare, 12/11/2026): ogni fattura di un fornitore estero entra in contabilità, va agganciata
-- al pagamento (banca, carta di credito o PayPal) e va sempre segnalata al commercialista, perché va integrata o
-- autofatturata e trasmessa allo SDI (TD17 servizi, TD18 beni UE, TD19 beni già in Italia) entro il 15 del mese
-- successivo alla ricezione. La logica c'era già nel vecchio gestionale (lettore PDF delle fatture estere e coda di
-- verifica): qui la lettura è deterministica, dal testo del PDF, come per gli altri lettori.
--   * Estera = nel testo c'è una partita IVA di un altro paese (non IT) e la fattura è intestata alla società.
--     Un fornitore con partita IVA italiana o con rappresentante fiscale in Italia manda l'XML: non è estera.
--   * Il dato non letto resta vuoto, mai zero; il motivo va nel nome del file su Drive (regola unica dei lettori).
--   * La contabilità parte dal 2026: le fatture con data prima del 2026 sono «storiche», si leggono e si archiviano
--     ma non fanno avvisi.
--   * Il pagamento: in banca si aggancia solo con importo (al massimo 2 € di commissioni in più), data vicina e nome
--     del fornitore nella causale, e un solo candidato. PayPal e carta: si aspetta il loro estratto.

create table public.fatture_estere (
  documento_id uuid primary key references public.documenti(id) on delete cascade,
  fornitore text,
  paese text,                       -- prefisso della partita IVA estera
  id_iva text,                      -- partita IVA estera del fornitore, senza spazi
  numero text,
  data date,
  valuta text,
  imponibile numeric,
  imposta numeric,                  -- IVA esposta dal fornitore (vuota se non scritta)
  totale numeric,
  inversione_contabile boolean not null default false,   -- il testo dice reverse charge / esente / 0%
  servizi boolean,                  -- true servizi, false beni, vuoto se non si capisce
  tipo_proposto text,               -- proposta per il commercialista, non una decisione
  data_ricezione date,
  fonte_ricezione text,
  scadenza_integrazione date,       -- 15 del mese successivo alla ricezione (o alla data della fattura)
  metodo_letto text,                -- come risulta pagata dal documento (PayPal, carta, addebito, eBay, contrassegno)
  movimento_id bigint references public.movimenti_banca(id),
  pagamento text,                   -- in parole: cosa si sa del pagamento
  storica boolean not null,
  anomalia text,
  letto_il timestamptz not null default now()
);
-- documenti guardati dal lettore e non riconosciuti come fatture estere: non si rileggono a ogni giro
-- (una regola nuova del lettore svuota questa tabella e li fa riguardare)
create table public.fatture_estere_scartate (documento_id uuid primary key references public.documenti(id) on delete cascade,
  guardato_il timestamptz not null default now());
create unique index fatture_estere_numero on public.fatture_estere (id_iva, numero) where id_iva is not null and numero is not null;

create table public.avvisi (
  id bigserial primary key,
  tipo text not null,
  per text not null check (per in ('commercialista', 'titolare')),
  documento_id uuid references public.documenti(id) on delete cascade,
  testo text not null,
  scadenza date,
  stato text not null default 'aperto' check (stato in ('aperto', 'chiuso')),
  creato_il timestamptz not null default now(),
  chiuso_il timestamptz,
  unique (tipo, documento_id)
);

alter table public.fatture_estere enable row level security;
alter table public.avvisi enable row level security;
alter table public.fatture_estere_scartate enable row level security;
revoke all on public.fatture_estere_scartate from anon, authenticated;
create policy lettura_ammessi on public.fatture_estere for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.avvisi for select to authenticated using ((select public.ammesso()));
revoke all on public.fatture_estere, public.avvisi from anon;
revoke insert, update, delete, truncate on public.fatture_estere, public.avvisi from authenticated;
grant select on public.fatture_estere, public.avvisi to authenticated;

-- Importo scritto in un PDF: «1.234,56», «1,234.56», «30,40», «0.83». Formato non riconosciuto = vuoto.
create or replace function public.importo_testo(x text) returns numeric
language sql immutable set search_path = '' as $$
  select case
    when x is null then null
    when x ~ '^\d{1,3}(\.\d{3})+,\d{2}$' or x ~ '^\d+,\d{2}$' then replace(replace(x, '.', ''), ',', '.')::numeric
    when x ~ '^\d{1,3}(,\d{3})+\.\d{2}$' or x ~ '^\d+\.\d{2}$' then replace(x, ',', '')::numeric
  end
$$;

-- Data scritta in un PDF: 31/05/2025, 7.10.2025, 2019/8/30, «June 27, 2019», «1 dicembre 2025». Non valida = vuota.
create or replace function public.data_testo(x text) returns date
language plpgsql immutable set search_path = '' as $$
declare m text[];
  en text[] := array['january','february','march','april','may','june','july','august','september','october','november','december'];
  it text[] := array['gennaio','febbraio','marzo','aprile','maggio','giugno','luglio','agosto','settembre','ottobre','novembre','dicembre'];
begin
  if x is null then return null; end if;
  x := btrim(x);
  begin
    m := regexp_match(x, '^(\d{1,2})[./-](\d{1,2})[./-](\d{4})$');
    if m is not null then return make_date(m[3]::int, m[2]::int, m[1]::int); end if;
    m := regexp_match(x, '^(\d{4})[/-](\d{1,2})[/-](\d{1,2})$');
    if m is not null then return make_date(m[1]::int, m[2]::int, m[3]::int); end if;
    m := regexp_match(lower(x), '^([a-z]+) (\d{1,2}), (\d{4})$');
    if m is not null and array_position(en, m[1]) is not null then return make_date(m[3]::int, array_position(en, m[1]), m[2]::int); end if;
    m := regexp_match(lower(x), '^(\d{1,2}) ([a-z]+) (\d{4})$');
    if m is not null and array_position(it, m[2]) is not null then return make_date(m[3]::int, array_position(it, m[2]), m[1]::int); end if;
  exception when others then return null;
  end;
  return null;
end $$;

-- Analizza il testo di un PDF: null se non è una fattura estera della società, altrimenti i dati letti.
create or replace function public.analizza_fattura_estera(p_testo text, p_nome text) returns jsonb
language plpgsql immutable set search_path = '' as $$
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
  n := regexp_replace(t, '(?<=[A-Z]{2}) (?=\d)|(?<=\d) (?=\d)', '', 'g');
  v_iva := (regexp_match(n, '\m(DE\d{9}|ATU\d{8}|IE\d{7}[A-Z]{1,2}|IE\d[A-Z+*]\d{5}[A-Z]|NL\d{9}B\d{2}|GB\d{9}|GB\d{12}|XI\d{9}|SI\d{8}|BE[01]\d{9}|FR[0-9A-Z]{2}\d{9}|ES[0-9A-Z]\d{7}[0-9A-Z]|LU\d{8}|PL\d{10}|CZ\d{8,10}|DK\d{8}|SE\d{12}|PT\d{9}|EE\d{9}|LT\d{9}|LT\d{12}|FI\d{8}|EL\d{9}|HR\d{11}|HU\d{8}|SK\d{10}|BG\d{9,10}|MT\d{8}|CY\d{8}[A-Z]|LV\d{11}|CHE\d{9}|NO\d{9}MVA)\M'))[1];
  if v_iva is null then
    v_iva := (regexp_match(n, '(?:VAT|IVA|CUI|CIF)[^\n]{0,20}\m(RO\d{2,10})\M'))[1];
  end if;
  if v_iva is null then return null; end if;
  v_paese := case when v_iva ~ '^CHE' then 'CH' when v_iva ~ '^XI' then 'GB' else left(v_iva, 2) end;

  v_forn := (regexp_match(t, '([A-Z][A-Za-zÀ-ÿ&.''’ -]{1,45}?,? ?\m(?:Limited|LIMITED|Ltd\.?|LTD|GmbH|B\.V\.|BV|d\. ?o\. ?o\.|UG & Co\. KG|KG|AG|S\.A\.|SAS|SARL|S\.L\.|Inc\.?|LLC|OÜ|ApS|Oy|N\.V\.|NV|SLU|S\.L\.U\.|S\.à r\.l\.|Sp\. z o\.o\.))(?![A-Za-z])'))[1];
  v_forn := nullif(btrim(regexp_replace(v_forn, '^(Venduto da|Sold by|Verkauft von)\s+', '')), '');

  foreach v_x in array array[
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
    public.data_testo((regexp_match(t, 'Data (?:di fatturazione|nota di credito)\s+(\d{1,2} [a-z]+ \d{4})'))[1]),
    -- MongoDB: la fattura si chiude con la fine del periodo di fatturazione
    public.data_testo((regexp_match(t, 'billing period [A-Z][a-z]+ \d{1,2}, \d{4} - ([A-Z][a-z]+ \d{1,2}, \d{4})'))[1]));

  m := regexp_match(t, 'Amount Due \$\s?(\d[\d,]*\.\d{2})');
  if m is not null then v_tot := public.importo_testo(m[1]); v_val := 'USD'; end if;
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
    when t ~* 'billing period|Periodo di fatturazione|Periodo servizio|subscription|abbonamento|Tasse di servizio|server hours|Sponsored|annunci|Servizi online|Commission[ei]|commission' then true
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
end $$;

-- Aggancio al pagamento in banca: importo uguale o con al massimo 2 € di commissioni, data tra 5 giorni prima e
-- 45 dopo la fattura, nome del fornitore nella causale, un solo candidato. Altrimenti si dice cosa manca.
create or replace function public.aggancia_fatture_estere() returns integer
language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  with c as (
    select f.documento_id, (array_agg(m.id order by m.data_contabile))[1] as mov, count(*) as quanti
    from public.fatture_estere f
    join public.movimenti_banca m
      on m.importo between -(f.totale + 2.00) and -f.totale
     and m.data_contabile between f.data - 5 and f.data + 45
     and lower(m.descrizione) like '%' || lower(substring(f.fornitore from '^([A-Za-zÀ-ÿ]{4,})')) || '%'
    where f.movimento_id is null and f.valuta = 'EUR' and f.totale > 0 and f.data is not null
      and substring(f.fornitore from '^([A-Za-zÀ-ÿ]{4,})') is not null
    group by f.documento_id
  )
  update public.fatture_estere f set movimento_id = c.mov
  from c where c.documento_id = f.documento_id and c.quanti = 1;
  get diagnostics n = row_count;

  update public.fatture_estere f set pagamento = case
      when f.movimento_id is not null then (select 'addebito in banca del ' || to_char(m.data_contabile, 'DD/MM/YYYY') || ' (' || co.banca || ')'
                                              || case when -m.importo > f.totale then ', con ' || replace(to_char(-m.importo - f.totale, 'FM9990.00'), '.', ',') || ' € di commissioni' else '' end
                                            from public.movimenti_banca m join public.conti co on co.id = m.conto_id where m.id = f.movimento_id)
      when f.metodo_letto = 'trattenuta sui versamenti' then 'trattenuta dal fornitore sui versamenti: nessun pagamento da cercare in banca'
      when f.metodo_letto = 'PayPal' then 'pagata con PayPal: si aggancia con l''estratto PayPal'
      when f.metodo_letto = 'eBay' then 'pagata su eBay: si aggancia con l''estratto della carta o del conto usato'
      when f.metodo_letto = 'carta' then 'pagata con carta: si aggancia con l''estratto della carta'
      when f.metodo_letto = 'addebito automatico' then 'addebito automatico: movimento in banca non trovato'
      when f.valuta <> 'EUR' then 'in ' || f.valuta || ': il pagamento in euro si aggancia con l''estratto (banca, carta o PayPal)'
      else 'pagamento non trovato: banca, carta o PayPal'
    end;
  return n;
end $$;

-- Avvisi: al commercialista per ogni fattura estera non storica; al titolare finché manca il pagamento.
create or replace function public.avvisi_fatture_estere() returns integer
language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  insert into public.avvisi (tipo, per, documento_id, testo, scadenza)
  select 'fattura_estera_integrazione', 'commercialista', f.documento_id,
         'Fattura estera di ' || f.fornitore || ' (' || f.paese || ', ' || f.id_iva || ')'
         || coalesce(' n. ' || f.numero, '') || coalesce(' del ' || to_char(f.data, 'DD/MM/YYYY'), '')
         || ', totale ' || coalesce(replace(to_char(f.totale, 'FM9999999990.00'), '.', ',') || ' ' || f.valuta, 'non letto')
         || ': ' || f.tipo_proposto || ', da trasmettere allo SDI entro il ' || to_char(f.scadenza_integrazione, 'DD/MM/YYYY')
         || case when f.data_ricezione is null then ' (data di ricezione non nota: scadenza calcolata dalla data della fattura)' else '' end || '.',
         f.scadenza_integrazione
  from public.fatture_estere f where not f.storica
  on conflict (tipo, documento_id) do nothing;
  get diagnostics n = row_count;

  insert into public.avvisi (tipo, per, documento_id, testo)
  select 'fattura_estera_pagamento', 'titolare', f.documento_id,
         'Fattura estera di ' || f.fornitore || coalesce(' n. ' || f.numero, '') || ': ' || f.pagamento || '.'
  from public.fatture_estere f where not f.storica and f.movimento_id is null and f.metodo_letto is distinct from 'trattenuta sui versamenti'
  on conflict (tipo, documento_id) do update set testo = excluded.testo where public.avvisi.stato = 'aperto';

  update public.avvisi a set stato = 'chiuso', chiuso_il = now()
  from public.fatture_estere f
  where a.tipo = 'fattura_estera_pagamento' and a.documento_id = f.documento_id and a.stato = 'aperto' and f.movimento_id is not null;
  return n;
end $$;

-- Il lettore: guarda i PDF conservati con testo, una volta sola per documento (fatture_estere o guardato).
create or replace function public.leggi_fatture_estere(p_limite integer default 500) returns integer
language plpgsql security definer set search_path = '' as $$
declare r record; a jsonb; n int := 0; doppio uuid;
begin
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
      insert into public.fatture_estere_scartate (documento_id) values (r.id) on conflict do nothing;
      continue;
    end if;
    select f.documento_id into doppio from public.fatture_estere f
    where f.id_iva = a->>'id_iva' and f.numero = a->>'numero' limit 1;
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
      a->>'metodo_letto', coalesce((a->>'data')::date, (a->>'data_ricezione')::date) < date '2026-01-01', a->>'anomalia');
    update public.documenti set categoria = 'Fatture estere',
      anno_riferimento = extract(year from coalesce((a->>'data')::date, (a->>'data_ricezione')::date))::int,
      motivo = case when a->>'anomalia' is not null then 'fattura estera, ' || (a->>'anomalia') else 'fattura estera letta' end
    where id = r.id;
    n := n + 1;
  end loop;
  -- i file già messi in un'altra cartella tornano da spostare verso «Documenti/Fatture estere/<anno>»
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p join public.fatture_estere fe on fe.documento_id = p.documento_id
  where p.drive_id = f.drive_id and f.spostato_il is not null and f.spostato_in not like 'Documenti/Fatture estere%'
    and f.spostato_in not like 'Copie da eliminare/%';
  perform public.aggancia_fatture_estere();
  perform public.avvisi_fatture_estere();
  return n;
end $$;

-- Il nome del file su Drive prende il motivo quando un dato della fattura estera non è letto.
create or replace function public.titolo_anomalia(p_motivo text) returns text
language sql immutable set search_path = '' as $$
  select case
    when p_motivo is null then null
    when p_motivo ~ 'nessuna riga tributo' then 'RIGHE MANCANTI'
    when p_motivo ~ 'non distinguibile' then 'DEBITO O CREDITO NON CHIARO'
    when p_motivo ~ 'non quadra' then 'NON QUADRA'
    when p_motivo ~ 'saldo finale non letto' then 'SALDO NON LETTO'
    when p_motivo ~ 'data del versamento non letta' then 'DATA NON LETTA'
    when p_motivo ~ 'IBAN non letto' then 'IBAN NON LETTO'
    when p_motivo ~ 'più dipendenti nello stesso PDF' then 'DA DIVIDERE PER DIPENDENTE'
    when p_motivo ~ 'codice fiscale non letto' then 'CODICE FISCALE NON LETTO'
    when p_motivo ~ 'mese non letto' then 'MESE NON LETTO'
    when p_motivo ~ 'non intestata alla società' then 'FATTURA NON DELLA SOCIETÀ'
    when p_motivo ~ 'copia di cortesia: fattura XML non trovata' then 'CORTESIA SENZA XML'
    when p_motivo ~ '^fattura estera, .*totale non letto' then 'ESTERA TOTALE NON LETTO'
    when p_motivo ~ '^fattura estera, .*(numero|data) non lett' then 'ESTERA DATI MANCANTI'
    when p_motivo ~ '^fattura estera, .*applicato l''IVA' then 'ESTERA CON IVA'
    when p_motivo ~ ' non letto:' then 'NON LETTO'
  end
$$;

-- Elenco per la pagina, con l'originale su Drive e gli avvisi aperti.
create or replace view public.fatture_estere_elenco with (security_invoker = true) as
select f.*, d.nome_file,
  (select p.drive_id from public.documenti_posizioni p where p.documento_id = f.documento_id order by p.id limit 1) as drive_id,
  m.data_contabile as data_pagamento, -m.importo as importo_pagato,
  (select a.testo from public.avvisi a where a.documento_id = f.documento_id and a.tipo = 'fattura_estera_integrazione' and a.stato = 'aperto') as avviso_commercialista,
  (select a.testo from public.avvisi a where a.documento_id = f.documento_id and a.tipo = 'fattura_estera_pagamento' and a.stato = 'aperto') as avviso_pagamento
from public.fatture_estere f
join public.documenti d on d.id = f.documento_id
left join public.movimenti_banca m on m.id = f.movimento_id;
grant select on public.fatture_estere_elenco to authenticated;

select cron.schedule('leggi-fatture-estere', '3-59/5 * * * *', $$select public.leggi_fatture_estere(500)$$);
select public.leggi_fatture_estere(2000);
