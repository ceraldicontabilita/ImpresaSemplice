-- 0288: LETTORE dei verbali e delle sanzioni (Codice della Strada). 17/11/2026.
-- Legge il TESTO dei PDF (documenti_testo), MAI il nome del file. Una riga per documento in «verbali_letti».
-- Non tocca verbali_controllo, verbali_pagamenti, verbali_esito: la nuova tabella è separata e serve anche a controllarne la copertura
-- (vista «verbali_copertura»: quali numeri di verbale letti dal contenuto non sono in verbali_controllo).
-- Per ogni documento scrive anche il sottotipo con public.imposta_sottotipo (motivo -> «tipo riconosciuto dal contenuto: ...»).
-- Campo non trovato nel testo = NULL (non si inventa niente). Nessuna parola di cancellazione. Rieseguibile.

-- 1. funzioni di aiuto (leggono le date e gli importi scritti all'italiana senza mai dare errore)
create or replace function public.lv_data(t text) returns date language plpgsql immutable set search_path = '' as $$
declare m text[];
begin
  if t is null then return null; end if;
  m := regexp_match(t, '^\s*(\d{1,2})[/ .-](\d{1,2})[/ .-](\d{4}|\d{2})\s*$');
  if m is null then return null; end if;
  return make_date(case when length(m[3]) = 2 then 2000 + m[3]::int else m[3]::int end, m[2]::int, m[1]::int);
exception when others then return null;
end $$;

create or replace function public.lv_importo(t text) returns numeric language plpgsql immutable set search_path = '' as $$
begin
  if t is null then return null; end if;
  t := regexp_replace(t, '[.,]+$', '');
  if t ~ '^\d+\.\d{1,2}$' then return t::numeric; end if;
  if t !~ '^\d{1,3}(\.\d{3})*(,\d{1,2})?$|^\d+(,\d{1,2})?$' then return null; end if;
  return replace(replace(t, '.', ''), ',', '.')::numeric;
exception when others then return null;
end $$;

create or replace function public.lv_mese(t text) returns int language sql immutable set search_path = '' as $$
  select case lower(left(t, 3))
    when 'gen' then 1 when 'jan' then 1 when 'feb' then 2 when 'mar' then 3 when 'apr' then 4 when 'mag' then 5 when 'may' then 5
    when 'giu' then 6 when 'jun' then 6 when 'lug' then 7 when 'jul' then 7 when 'ago' then 8 when 'aug' then 8
    when 'set' then 9 when 'sep' then 9 when 'ott' then 10 when 'oct' then 10 when 'nov' then 11 when 'dic' then 12 when 'dec' then 12 end
$$;

-- 2. tabella: una riga per documento letto
create table if not exists public.verbali_letti (
  documento_id uuid primary key,
  sottotipo text,
  numero_verbale text,
  numero_registro text,
  targa text,
  data_verbale date,
  data_violazione date,
  data_notifica date,
  ente text,
  articolo text,
  intestatario text,
  importo_5gg numeric,
  importo_60gg numeric,
  importo_ruolo numeric,
  importo_spese numeric,
  importo_dovuto numeric,
  data_scadenza date,
  importo_pagato numeric,
  data_pagamento date,
  esito_pagamento text,
  codice_avviso text,
  completo boolean,
  letto_il timestamptz default now()
);
comment on table public.verbali_letti is 'Verbali, avvisi, solleciti, quietanze lette dal CONTENUTO dei PDF (documenti_testo). Una riga per documento. Scritta da leggi_verbali().';
alter table public.verbali_letti enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'verbali_letti' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.verbali_letti for select to authenticated using ((select public.ammesso()));
  end if;
end $$;
create index if not exists verbali_letti_numero_idx on public.verbali_letti (numero_verbale);

-- 3. il lettore: legge TUTTI i documenti pertinenti (categoria «Verbali e sanzioni» + verbali, avvisi, notifiche PEC, quietanze di verbali
-- trovati per CONTENUTO in qualsiasi categoria) e riempie verbali_letti. Idempotente (insert ... on conflict do update).
-- Nota: il perimetro prende solo i documenti che parlano davvero di verbali del Codice della Strada; quello che è già stato letto resta letto;
-- il sottotipo sul documento non sovrascrive quello scritto da un altro lettore (es. cartelle della riscossione).
create or replace function public.leggi_verbali() returns integer
language plpgsql security definer set search_path = '' as $f$
declare n integer;
begin
  with b as materialized (
    select d.id, d.categoria, regexp_replace(t.testo, '\s+', ' ', 'g') x
    from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where d.categoria = 'Verbali e sanzioni'
       or t.testo ~* 'verbale|violazione|sanzion|contravvenzion'
       or d.id in (select documento_id from public.verbali_letti)
  ),
  p as (
    select * from b
    where categoria = 'Verbali e sanzioni'
       or x ~* 'VERBALE DI ACCERTAMENTO VIOLAZIONE ALLE NORME|Relazione di notificazione di atto amministrativo|Verbale di Accertamento di Violazione|Violazione CdS|AVVISO DI PAGAMENTO VIOLAZIONE CDS|Notifica di atto amministrativo relativo ad una sanzione|NOTIFICAZIONE VIOLAZIONE AL CODICE DELLA STRADA|^Avviso di pagamento Verbale C\.D\.S'
       or (left(x, 500) ~* 'Giudice di Pace' and x ~* 'codice della strada|L ?689/1981|ordinanza.ingiunzione')
       or id in (select documento_id from public.verbali_letti)
       or (categoria = 'Banca - bonifici e contabili'
           and x ~* 'SANZ(IONI)? ?AMM|GEST[A-Z. ]*SANZ|VIOL NORME STRAD|SERV GEST SANZ|SAN\.?AM\.?AL C\.D\.S|POL\.?MUN'
           and x ~* 'verbale|targa|[A-Z][0-9]{2}[0-9]{9}')
  ),
  c as (
    select id, categoria, x,
      case
        when x ~ '^<\?xml|^[0-9/, :]+ Gmail - POSTA CERTIFICATA: Notifica' and x ~* 'Notifica di atto amministrativo relativo ad una sanzione' then 'busta PEC di notifica del verbale'
        when x ~* '^CARTELLA DI PAGAMENTO|^NAPOLI OBIETTIVO VALORE' then 'cartella di pagamento (non è un verbale)'
        when x ~ '^ESTRATTO CONTO|^"Ragione Sociale"' then 'elenco movimenti bancari che cita verbali (non è un verbale)'
        when x ~* 'Verbale di Accertamento di Violazione|VERBALE DI ACCERTAMENTO VIOLAZIONE ALLE NORME|Verbale No\. SCV' then 'verbale di accertamento'
        when x ~* 'Relazione di notificazione di atto amministrativo|NOTIFICAZIONE VIOLAZIONE AL CODICE DELLA STRADA' then 'notifica del verbale via PEC (relata)'
        when x ~* '^AVVISO DI PAGAMENTO VIOLAZIONE CDS|^Avviso di pagamento Verbale C\.D\.S' then 'avviso di pagamento PagoPA del verbale'
        when x ~* 'non risulta che Lei abbia eseguito il pagamento' then 'sollecito di pagamento (avviso del Comune)'
        when x ~* 'Hai ricevuto una comunicazione a valore legale' and x ~* 'VERBALE' then 'avviso di notifica digitale (SEND) del verbale'
        when x ~* '^ATTESTAZIONE DI PAGAMENTO' then 'quietanza di pagamento PagoPA (attestazione)'
        when x ~* 'Presa in carico disposizione' then 'presa in carico del pagamento PartenoPay'
        when x ~* 'Consegna Attestazione di Pagamento|stato eseguito con successo' then 'quietanza di pagamento PagoPA (email PartenoPay)'
        when x ~* 'Il riepilogo del tuo pagamento|Ricevuta email PagoPA' then 'ricevuta di pagamento PagoPA (email)'
        when x ~* 'Oggetto: Quietanza di Pagamento' then 'quietanza di bollettino (banca)'
        when x ~* 'Stipendi SEPA' and x ~* 'verbale' then 'distinta bonifici con verbale'
        when x ~* 'Bollettino postale' and (categoria like 'Banca%' or x ~* 'Dettaglio disposizione') then 'quietanza bancaria (bollettino postale)'
        when categoria like 'Banca%' or x ~* 'REGISTRIAMO A VOSTRO DEBITO|Dettaglio disposizione|Bonifico Singolo|Dettaglio Esito Pagamento|VOSTRA DISPOSIZIONE|Registriamo a Vostro sul conto' then 'quietanza bancaria (bonifico)'
        when x ~* 'Contestazione verbale' and x ~* 'Ricevuta di (accettazione|avvenuta consegna)' then 'ricevuta PEC della contestazione del verbale'
        when x ~* 'Oggetto: Contestazione verbale' then 'contestazione del verbale (richiesta di annullamento)'
        when x ~* 'POSTA CERTIFICATA' and x ~* 'VERBALE|VEBRALE' then 'PEC con verbale (comunicazione del Comune)'
        when x ~* '^CONDUCENTE COMUNE DI' then 'elenco riepilogativo dei verbali'
        when left(x, 500) ~* 'Giudice di Pace' and x ~* 'codice della strada|L ?689/1981|ordinanza.ingiunzione' then 'ricorso o atto del giudice di pace (sanzione del Codice della Strada)'
        when categoria = 'Verbali e sanzioni' and x ~* 'Giudice di Pace|TRIBUNALE|Consulente Tecnico|CTU|Cassazione|Sentenza|RICORSO' and x !~* 'Codice della Strada' then 'atto legale o giudiziario (non è un verbale)'
        when categoria = 'Verbali e sanzioni' and x ~* 'Leasys|Dottore Commercialista|Docusign' then 'atto legale o giudiziario (non è un verbale)'
      end sott
    from p
  ),
  e as (
    select id, sott, x,
      upper(replace(coalesce(
        substring(x from '(?i)Verbale [0-9]{8,} - ([A-Z]{1,3}[0-9]{8,})'),
        substring(x from '(?i)Verbale n\.? ?:? ?([A-Z]{1,3}[0-9]{8,} [0-9])-'),
        substring(x from '(?i)Verbale n\.? ?:? ?([A-Z]{1,3}/?[0-9]{8,})'),
        substring(x from '(?i)Verbale n\.? ?:? ?([0-9]{8,})'),
        substring(x from '(?i)VEBRALE N\.? ?([0-9]{8,})'),
        substring(x from '(?i)Atto n\. ?([A-Z]{1,3}[0-9]{6,})'),
        substring(x from '(?i)\(Art\. 201\) - N\. ([A-Z]{0,3}[0-9]{5,})'),
        substring(x from '(?i)Verbale No\. ?([A-Z]{2,4} ?[0-9]{6,})'),
        substring(x from '(?i)Verbale C\.D\.S ([A-Z]{2,4} ?[0-9]{6,})'),
        (select a[1] || a[2] from regexp_match(x, '(?i)SERIE ([A-Z]+) NUMERO ([0-9]+)') a),
        substring(x from '(?i)verbale ([A-Z]{1,3}[0-9]{8,})'),
        substring(x from '(?i)verbale ([0-9]{8,})')
      ), ' ', '')) numero_verbale,
      coalesce(
        substring(x from '(?i)Registro n\. ?([0-9]{8,})'),
        substring(x from '(?i)Atto n\. ?[A-Z0-9]+ - ([0-9]{8,})'),
        substring(x from '(?i)Atto ([0-9]{8,}) del'),
        substring(x from '(?i)Verbale ([0-9]{8,}) - [A-Z]{1,3}[0-9]{8,}')) numero_registro,
      upper(replace(coalesce(
        substring(x from '(?i)(?:targat[oa]|targa|\mtg\.?)\s*:?\s*([A-Z]{2}\s?[0-9]{3}\s?[A-Z]{2})\M'),
        substring(x from '(?i)ATVV ([A-Z]{2}[0-9]{3}[A-Z]{2})')), ' ', '')) targa,
      public.lv_data(coalesce(
        substring(x from '(?i)data verbale ([0-9]{2}/[0-9]{2}/[0-9]{4})'),
        substring(x from '(?i)Registro n\. ?[0-9]+ data ([0-9]{2}/[0-9]{2}/[0-9]{4})'),
        substring(x from '(?i)Atto n\. ?[A-Z0-9]+ - [0-9]+ del ([0-9]{2}/[0-9]{2}/[0-9]{4})'),
        substring(x from '(?i)Atto [0-9]{8,} del ([0-9]{2}/[0-9]{2}/[0-9]{4})'),
        substring(x from '(?i)DATA: ([0-9]{2}/[0-9]{2}/[0-9]{4}) VERBALE N'),
        substring(x from '(?i)Verbale C\.D\.S [A-Z]{2,4} ?[0-9]+ del ([0-9]{2}/[0-9]{2}/[0-9]{4})'),
        substring(x from '(?i)verbale n\.? ?:? ?[A-Z0-9/]{8,} del ([0-9]{2}/[0-9]{2}/[0-9]{4})'),
        substring(x from '(?i)verbale [A-Z]{0,3}[0-9]{8,} del ([0-9]{1,2}/[0-9]{1,2}/[0-9]{2,4})'),
        substring(x from '(?i)verbale [A-Z]{0,3}[0-9]{8,} del ([0-9]{1,2}-[0-9]{1,2}-[0-9]{4})'),
        substring(x from '(?i)verbale [A-Z]{0,3}[0-9]{8,} del ([0-9]{1,2} [0-9]{1,2} [0-9]{4})'),
        substring(x from '(?i)DEL ([0-9]{2}/[0-9]{2}/[0-9]{4}) CERALDI GROUP'))) data_verbale,
      public.lv_data(coalesce(
        substring(x from '(?i)In data ([0-9]{2}/[0-9]{2}/[0-9]{4}) (?:alle ore [0-9:.]{4,5} nel Comune|\(.{0,15}ecorrenza)'),
        substring(x from '(?i)rilevazione del giorno ([0-9]{2}/[0-9]{2}/[0-9]{4}) alle ore [0-9:.]{4,5}, nel comune'),
        substring(x from '(?i)accertato che il giorno ([0-9]{2}/[0-9]{2}/[0-9]{4}) alle ore'),
        substring(x from 'Reparto \(1\) ([0-9]{2} [0-9]{2} [0-9]{4})'))) data_violazione,
      public.lv_data(coalesce(
        substring(x from '(?i)Il giorno ([0-9]{2}/[0-9]{2}/[0-9]{4}),? il sottoscritto'),
        substring(x from '(?i)In data ([0-9]{2}/[0-9]{2}/[0-9]{4}) alle ore [0-9:.]{4,5} presso gli uffici'),
        substring(x from '(?i)Verbale [0-9]{8,} - [A-Z]{1,3}[0-9]{8,} ([0-9]{2}/[0-9]{2}/[0-9]{4}) (?:Notificato|Raccomandata|Atto)'),
        substring(x from '(?i)(?:not\.? ?pec|PEC del) ([0-9]{2}/[0-9]{2}/[0-9]{4})'))) data_notifica,
      case
        when x ~* 'COMUNE DI CELLOLE|notifica\.pl\.cellole' then 'Comune di Cellole'
        when x ~* 'MINTURNO' then 'Comune di Minturno'
        when x ~* 'CENTRO NAZIONALE ACCERTAMENTO INFRAZIONI|C\.N\.A\.I\.' then 'Polizia Stradale - CNAI Roma'
        when x ~* 'ASIA Napoli' then 'ASIA Napoli'
        when x ~* 'COMUNE DI NAPOLI|COMUNE NAPOLI|Sanzioni Amministrative Via|notifica\.pl\.napoli|PartenoPay|SANZ AMM|GEST[A-Z. ]*SANZ|SAN\.?AM\.?AL C\.D\.S' then 'Comune di Napoli'
      end ente,
      coalesce(
        substring(x from '(?i)seguenti articoli: (Art\. ?[0-9]+(?: c\. ?[0-9]+(?: [a-z]\))?(?: e c\. ?[0-9]+)?)?)'),
        substring(x from 'VIOLAZIONE COMMESSA: - (Art\. ?[0-9]+ C\. ?[0-9]+)'),
        substring(x from '(?i)(CDS-ART\. [0-9]+ COMMA [0-9]+)')) articolo,
      upper(substring(left(x, 1500) from '(?i)(CERALDI GROUP S\.?R\.?L\.?|CERALDI [A-Z]{3,})')) intestatario,
      public.lv_importo(coalesce(
        substring(x from '(?i)entro 5 giorni dall.avvenuta notifica\. Entro tale termine è ammesso il pagamento di Euro ([0-9.,]+)'),
        substring(x from '(?i)([0-9.,]+) Euro entro 5 giorni'))) importo_5gg,
      public.lv_importo(coalesce(
        substring(x from '(?i)Dal sesto al sessantesimo giorno dalla contestazione o notificazione è ammesso il pagamento di Euro ([0-9.,]+)'),
        substring(x from '(?i)([0-9.,]+) Euro da 6 a 60 giorni'))) importo_60gg,
      public.lv_importo(coalesce(
        substring(x from '(?i)per un totale di ([0-9.,]+)'),
        substring(x from '(?i)([0-9.,]+) Euro oltre 60 giorni'))) importo_ruolo,
      public.lv_importo(substring(x from '(?i)Euro ([0-9.,]+) per spese di accertamento e notifica')) importo_spese,
      public.lv_importo(coalesce(
        substring(x from 'TOTALE IMPORTO DOVUTO ([0-9.,]+)'),
        substring(x from 'PAGA SUL SITO O CON LE APP ([0-9.,]+) Euro entro il'),
        substring(x from 'IMPORTO TOTALE DA PAGARE : ([0-9.,]+)'))) importo_dovuto,
      public.lv_data(substring(x from 'PAGA SUL SITO O CON LE APP [0-9.,]+ Euro entro il ([0-9]{2}/[0-9]{2}/[0-9]{4})')) data_scadenza,
      public.lv_importo(coalesce(
        substring(x from 'IMPORTO TOTALE PAGATO : ([0-9.,]+)'),
        substring(x from 'EUR [0-9.,]+- ([0-9.,]+)-'),
        substring(x from 'IMPORTO EUR ([0-9.,]+)'),
        substring(x from 'IMPORTO VALUTA EUR ([0-9.,]+)'),
        substring(x from '(?i)Importo:? ([0-9.,]+) EUR'),
        substring(x from 'Importo \[€\]: ([0-9.,]+)'),
        substring(x from 'Importo ([0-9.,]+) €'),
        substring(x from 'Importo:? ?([0-9.,]+) false'),
        substring(x from 'falseImporto: ([0-9.,]+)'),
        substring(x from 'Importo Bollettino € ([0-9.,]+)'),
        substring(x from '(?i)Importo ([0-9.,]+) Data esecuzione'),
        substring(x from '-([0-9.,]+) [0-9]{2}/[0-9]{2}/[0-9]{4} VOSTRA DISPOSIZIONE'))) importo_pagato_x,
      public.lv_data(coalesce(
        substring(x from 'DATA RICEVUTA : ([0-9]{2}/[0-9]{2}/[0-9]{4})'),
        substring(x from 'Stato Confermata - Eseguita ([0-9]{2}/[0-9]{2}/[0-9]{4})'),
        substring(x from 'DATA ([0-9]{2}/[0-9]{2}/[0-9]{4}) UFFICIO SERVIZI VARI'),
        substring(x from '(?i)Data esecuzione:? ([0-9]{2}/[0-9]{2}/[0-9]{4})'),
        substring(x from 'Data pagamento: ([0-9]{2}/[0-9]{2}/[0-9]{4})'),
        substring(x from 'DATA RICHIESTA : ([0-9]{2}/[0-9]{2}/[0-9]{4})'),
        substring(x from 'DATA ([0-9]{2}/[0-9]{2}/[0-9]{4}) (?:RIF|MB)'),
        substring(x from 'DATA ([0-9]{2}/[0-9]{2}/[0-9]{4}) DATI OPERAZIONE'),
        substring(x from 'Data Valuta Ordinante ([0-9]{2}/[0-9]{2}/[0-9]{4})'),
        substring(x from 'Data dell.operazione ([0-9]{2}/[0-9]{2}/[0-9]{2})'),
        substring(x from '(?i)-[0-9.,]+ ([0-9]{2}/[0-9]{2}/[0-9]{4}) VOSTRA DISPOSIZIONE'))) data_pagamento_x,
      (select make_date(a[3]::int, public.lv_mese(a[2]), a[1]::int)
         from regexp_match(x, '(?i)Data e ora:? ([0-9]{1,2}) ([a-z]+) ([0-9]{4})') a
        where public.lv_mese(a[2]) is not null) data_ora_it,
      (select make_date(a[3]::int, public.lv_mese(a[2]), a[1]::int)
         from regexp_match(x, '(?i)(?:Data|Date): [A-Za-z]{3}, ([0-9]{1,2}) ([A-Za-z]{3}) ([0-9]{4})') a
        where public.lv_mese(a[2]) is not null) data_intest,
      case
        when x ~* 'ESITO : Pagamento eseguito|è andato a buon fine|e'' stato eseguito con successo|Confermata - Eseguita|Autorizzata|Esito all.ordinante:? Si|IL SEGUENTE BONIFICO|REGISTRIAMO A VOSTRO DEBITO|disposta l.esecuzione|confermiamo di aver disposto' then 'eseguito'
        when x ~* 'presa in carico' then 'presa in carico'
        when x ~* 'In attesa' then 'in attesa'
      end esito_pagamento,
      coalesce(substring(x from '(?i)Codice avviso:? ([0-9]{15,18})'), substring(x from '(?i)ID UNIVOCO VERSAMENTO : ([0-9]{15,18})')) codice_avviso
    from c
  ),
  r as (
    select id, sott, numero_verbale, numero_registro, targa, data_verbale, data_violazione, data_notifica, ente, articolo, intestatario,
      importo_5gg, importo_60gg, importo_ruolo, importo_spese, importo_dovuto, data_scadenza,
      case when sott ~ 'quietanza|ricevuta di pagamento|presa in carico|bonifici' then importo_pagato_x end importo_pagato,
      case when sott ~ 'quietanza|ricevuta di pagamento|presa in carico|bonifici' then coalesce(data_pagamento_x, data_ora_it, data_intest) end data_pagamento,
      case when sott ~ 'quietanza|ricevuta di pagamento|presa in carico|bonifici' then esito_pagamento end esito_pagamento,
      codice_avviso
    from e
  )
  insert into public.verbali_letti (documento_id, sottotipo, numero_verbale, numero_registro, targa, data_verbale, data_violazione, data_notifica,
      ente, articolo, intestatario, importo_5gg, importo_60gg, importo_ruolo, importo_spese, importo_dovuto, data_scadenza,
      importo_pagato, data_pagamento, esito_pagamento, codice_avviso, completo, letto_il)
  select id, sott, numero_verbale, numero_registro, targa, data_verbale, data_violazione, data_notifica, ente, articolo, intestatario,
      importo_5gg, importo_60gg, importo_ruolo, importo_spese, importo_dovuto, data_scadenza,
      importo_pagato, data_pagamento, esito_pagamento, codice_avviso,
      case
        when sott is null then false
        when sott = 'verbale di accertamento' then numero_verbale is not null and targa is not null and data_violazione is not null
        when sott like 'elenco movimenti bancari%' or sott like 'cartella di pagamento%' or sott like 'ricorso o atto del giudice%' then true
        when sott like 'notifica del verbale%' then numero_verbale is not null and data_notifica is not null
        when sott like 'busta PEC%' then numero_registro is not null and data_verbale is not null
        when sott like 'avviso di pagamento PagoPA%' then numero_verbale is not null and targa is not null and coalesce(importo_dovuto, importo_5gg) is not null
        when sott like 'quietanza di bollettino%' then importo_pagato is not null and data_pagamento is not null
        when sott like 'sollecito%' then numero_verbale is not null and importo_dovuto is not null and data_notifica is not null
        when sott ~ 'quietanza|ricevuta di pagamento|presa in carico|bonifici' then numero_verbale is not null and importo_pagato is not null and data_pagamento is not null
        when sott like 'atto legale%' then true
        else numero_verbale is not null
      end, now()
  from r
  on conflict (documento_id) do update set
    sottotipo = excluded.sottotipo, numero_verbale = excluded.numero_verbale, numero_registro = excluded.numero_registro,
    targa = excluded.targa, data_verbale = excluded.data_verbale, data_violazione = excluded.data_violazione,
    data_notifica = excluded.data_notifica, ente = excluded.ente, articolo = excluded.articolo, intestatario = excluded.intestatario,
    importo_5gg = excluded.importo_5gg, importo_60gg = excluded.importo_60gg, importo_ruolo = excluded.importo_ruolo,
    importo_spese = excluded.importo_spese, importo_dovuto = excluded.importo_dovuto, data_scadenza = excluded.data_scadenza,
    importo_pagato = excluded.importo_pagato, data_pagamento = excluded.data_pagamento, esito_pagamento = excluded.esito_pagamento,
    codice_avviso = excluded.codice_avviso, completo = excluded.completo, letto_il = excluded.letto_il;
  get diagnostics n = row_count;
  perform public.imposta_sottotipo(v.documento_id, v.sottotipo)
    from public.verbali_letti v join public.documenti d on d.id = v.documento_id
   where v.sottotipo is not null and v.sottotipo not like 'cartella%'
     and (d.sottotipo is null or d.sottotipo in (select w.sottotipo from public.verbali_letti w));
  return n;
end $f$;
revoke all on function public.leggi_verbali() from public, anon, authenticated;

-- 4. vista di copertura: un verbale per riga (numero letto dal contenuto), con tutti i documenti che lo riguardano,
-- e se il numero è già in verbali_controllo / verbali_pagamenti (quelli esistenti non si toccano).
create or replace view public.verbali_copertura with (security_invoker = true) as
select l.numero_verbale,
       count(*) as n_documenti,
       array_agg(distinct l.sottotipo order by l.sottotipo) as sottotipi,
       max(l.targa) as targa,
       min(l.data_violazione) as data_violazione,
       min(l.data_notifica) as data_notifica,
       max(l.ente) as ente,
       max(l.importo_5gg) as importo_5gg,
       max(l.importo_60gg) as importo_60gg,
       max(l.importo_ruolo) as importo_ruolo,
       count(*) filter (where l.importo_pagato is not null) as n_quietanze_lette,
       (c.numero is not null) as in_verbali_controllo,
       exists (select 1 from public.verbali_pagamenti p where p.numero = l.numero_verbale) as in_verbali_pagamenti
  from public.verbali_letti l
  left join public.verbali_controllo c on c.numero = l.numero_verbale
 where l.numero_verbale is not null
   and l.sottotipo not like 'elenco movimenti%' and l.sottotipo not like 'cartella%'
 group by l.numero_verbale, c.numero;
