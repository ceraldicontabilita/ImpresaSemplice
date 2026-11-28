CREATE OR REPLACE FUNCTION public.leggi_verbali()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  n integer;
  solo_nuovi constant boolean := coalesce(current_setting('impresasemplice.verbali_solo_nuovi', true) = 'on', false);
begin
  with b as materialized (
    select d.id, d.categoria, regexp_replace(t.testo, '\s+', ' ', 'g') x
    from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where (d.categoria = 'Verbali e sanzioni'
       or t.testo ~* 'verbale|violazione|sanzion|contravvenzion'
       or d.id in (select documento_id from public.verbali_letti))
       and (not solo_nuovi or (
         greatest(t.creato_il, d.creato_il) >= now() - interval '30 days'
         and not exists (select 1 from public.verbali_letti v where v.documento_id = d.id)
       ))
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
    codice_avviso = excluded.codice_avviso, completo = excluded.completo, letto_il = excluded.letto_il
  where not solo_nuovi;
  get diagnostics n = row_count;
  perform public.imposta_sottotipo(v.documento_id, v.sottotipo)
    from public.verbali_letti v join public.documenti d on d.id = v.documento_id
   where (not solo_nuovi or v.letto_il = transaction_timestamp())
     and v.sottotipo is not null and v.sottotipo not like 'cartella%'
     and (d.sottotipo is null or d.sottotipo in (select w.sottotipo from public.verbali_letti w));
  return n;
end $function$;

-- Esegue il lettore esistente con i soli nuovi testi, senza riclassificare i verbali già letti.
select cron.schedule(
  'leggi-verbali-nuovi',
  '3-59/10 * * * *',
  $cron$
  with avvio as materialized (
    select set_config('impresasemplice.verbali_solo_nuovi', 'on', true)
  )
  select public.leggi_verbali() from avvio;
  $cron$
);

create or replace view public.verbali_iter_operativo
with (security_invoker = true) as
with nuovi as (
  select distinct on (l.numero_verbale) l.*
  from public.verbali_letti l
  where l.sottotipo = 'verbale di accertamento' and nullif(l.numero_verbale,'') is not null
  order by l.numero_verbale, l.completo desc, l.letto_il desc, l.documento_id
), pratiche as (
  select numero, targa, data_violazione, data_notifica, importo_5gg, importo_60gg, documento_id, ente, articolo,
    intestatario, importo_ruolo, drive_id, false as nuovo
  from public.verbali_elenco
  union all
  select n.numero_verbale, n.targa, n.data_violazione, n.data_notifica, n.importo_5gg, n.importo_60gg, n.documento_id, n.ente, n.articolo,
    n.intestatario, n.importo_ruolo, p.drive_id, true
  from nuovi n
  left join lateral (select d.drive_id from public.documenti_posizioni d where d.documento_id = n.documento_id order by d.id limit 1) p on true
  where not exists (select 1 from public.verbali_controllo e where e.numero = n.numero_verbale)
), notifiche as (
  select c.numero, c.targa, c.data_violazione, coalesce(c.data_notifica, n.data_notifica) data_notifica,
    c.importo_5gg, c.importo_60gg, c.documento_id, c.ente, c.articolo, c.intestatario, c.importo_ruolo, c.drive_id, c.nuovo
  from pratiche c
  left join lateral (
    select min(v.data_notifica) as data_notifica from public.verbali_letti v
    where v.numero_verbale = c.numero and v.sottotipo = 'notifica del verbale via PEC (relata)'
    having count(distinct v.data_notifica) = 1
  ) n on true
), prove as (
  select distinct on (c.numero_verbale, coalesce(c.codice_avviso, c.data_pagamento::text || ':' || c.importo_pagato::text))
    c.numero_verbale, c.importo_pagato, c.data_pagamento, c.documento_id
  from public.verbali_letti c
  where c.esito_pagamento = 'eseguito' and c.data_pagamento is not null and c.importo_pagato > 0
    and c.sottotipo ~ '^(quietanza|ricevuta di pagamento)'
    and not exists (select 1 from public.documenti d where d.id = c.documento_id and d.sottotipo = 'esito_pagamento_stipendio')
  order by c.numero_verbale, coalesce(c.codice_avviso, c.data_pagamento::text || ':' || c.importo_pagato::text),
    (c.sottotipo like 'quietanza%') desc, c.letto_il desc
), comunicazioni as materialized (
  select m.message_id, m.oggetto, m.data
  from public.posta_messaggi m
  where m.oggetto ~* '^(consegna|avvenuta consegna|posta certificata: (consegna|avvenuta consegna))'
    and m.oggetto ~* '(dati (del )?conducente|decurtazione punti|punti patente)'
)
select n.*, a.assegnati, case when cardinality(a.assegnati) = 1 then a.assegnati[1] end conducente,
  veicolo.targa is not null veicolo_personale,
  coalesce(p.documenti, '[]'::jsonb) prove_pagamento, coalesce(p.saldo_5gg,false) saldo_5gg, coalesce(p.saldo_60gg,false) saldo_60gg,
  coalesce((n.data_notifica is not null and n.importo_5gg > 0
    and (now() at time zone 'Europe/Rome')::date between n.data_notifica and n.data_notifica + 5
    and not coalesce(p.saldo_5gg or p.saldo_60gg,false) and veicolo.targa is null),false) alert_5_giorni,
  coalesce(t.testo ~* '(sanzion[ei] accessor[iea]|sospensione della patente|confisca del veicolo)',false) as sanzione_citata,
  coalesce(t.testo ~* '(decurtazione.{0,25}punti|comunicare.{0,45}dati.{0,20}conducente|comunicazione.{0,25}dati.{0,20}conducente)',false) as punti_citati,
  m.message_id as pec_comunicazione,
  paghe.drive_id as cedolino_riferimento,
  coalesce(p.saldo_5gg or p.saldo_60gg, false) and cardinality(a.assegnati) = 1
    and veicolo.targa is null and paghe.drive_id is null as verifica_trattenuta
from notifiche n
left join public.veicoli_personali veicolo on veicolo.targa = n.targa
left join public.documenti_testo t on t.documento_id = n.documento_id
left join lateral (
  select array_agg(distinct c.conducente order by c.conducente) as assegnati
  from public.veicoli_conducenti c
  where c.targa = n.targa and c.annullato_il is null and n.data_violazione >= c.dal and (c.al is null or n.data_violazione <= c.al)
    and lower(btrim(c.conducente)) not in ('', 'pool', 'veicolo in pool', 'da assegnare')
) a on true
left join lateral (
  select jsonb_agg(jsonb_build_object('data', v.data_pagamento, 'importo', v.importo_pagato, 'drive_id', doc.drive_id)
                  order by v.data_pagamento, v.documento_id) documenti,
    bool_or(v.data_pagamento between n.data_notifica and n.data_notifica + 5 and v.importo_pagato >= n.importo_5gg) saldo_5gg,
    bool_or(v.data_pagamento between n.data_notifica and n.data_notifica + 60 and v.importo_pagato >= n.importo_60gg) saldo_60gg,
    min(v.data_pagamento) as primo_pagamento
  from prove v
  left join lateral (select d.drive_id from public.documenti_posizioni d where d.documento_id = v.documento_id order by d.id limit 1) doc on true
  where v.numero_verbale = n.numero
) p on true
left join lateral (
  select c.message_id from comunicazioni c
  where n.numero ~ '^[[:alnum:]/-]{7,24}$' and c.oggetto ~* ('(^|[^[:alnum:]])' || n.numero || '([^[:alnum:]]|$)')
    and c.data >= n.data_notifica
  order by c.data desc limit 1
) m on true
left join lateral (
  select d.drive_id from public.cedolini c
  join public.documenti_testo ct on ct.documento_id = c.documento_id
  join lateral (select x.drive_id from public.documenti_posizioni x where x.documento_id = c.documento_id order by x.id limit 1) d on true
  where cardinality(a.assegnati) = 1 and lower(btrim(c.nominativo)) = lower(btrim(a.assegnati[1]))
    and n.numero ~ '^[[:alnum:]/-]{7,24}$'
    and p.primo_pagamento is not null
    and (c.anno * 12 + c.mese) >= extract(year from p.primo_pagamento) * 12 + extract(month from p.primo_pagamento)
    and ct.testo ~* ('(trattenut|multa|verbale)[^\r\n]{0,60}(^|[^[:alnum:]])' || n.numero || '([^[:alnum:]]|$)')
  order by c.anno desc, c.mese desc limit 1
) paghe on true;

