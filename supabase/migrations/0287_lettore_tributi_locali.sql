-- 0287: lettore dei documenti di TRIBUTI LOCALI (TARI, IMU, COSAP, pagamenti pagoPA/PartenoPay/CBILL, bollettini), 17/11/2026.
-- Legge SOLO il contenuto (documenti_testo), mai il nome del file. Campo non trovato = NULL.
-- Richiede la migrazione 0286 (funzioni estrai_rx, numero_da_testo_it, data_da_testo_it, ente_da_testo) e 0269 (imposta_sottotipo).
-- Crea: tabella letture_tributi_locali (una riga per documento), tipo_tributo_locale_da_testo(),
--       campi_attesi_tributi_locali(), leggi_tributi_locali(limite, offset).
-- Categorie lette: TARI, PagoPA, «Tributi locali - IMU», «Tributi locali - COSAP», «Bollettini e avvisi di pagamento»
-- e, nelle altre categorie (non «File personali»), i documenti con titoli tipici di tributi locali.
-- Si può rieseguire senza errori. Nessuna parola di cancellazione sui dati.

-- ===== Riconoscimento del tipo dal contenuto (x = testo con spazi normalizzati) =====
create or replace function public.tipo_tributo_locale_da_testo(x text)
returns text language sql immutable set search_path = '' as $$
select case
 when left(x,120) ~ '^ATTESTAZIONE DI PAGAMENTO' then 'attestazione_pagamento_pagopa'
 when left(x,100) ~ '^CBILL - pagoPA' then 'bonifico_cbill_pagopa'
 when left(x,300) ~* 'Partenopay' and x ~* 'Pagamento eseguito|Presa in carico disposizione' then 'ricevuta_partenopay'
 when left(x,300) ~ 'Il team di pagoPA' then 'ricevuta_pagopa_vecchio_formato'
 when left(x,700) ~* 'Il riepilogo del tuo pagamento' then 'ricevuta_email_pagopa'
 when left(x,100) ~ '^AVVISO DI PAGAMENTO ENTE CREDITORE' then 'avviso_pagamento_pagopa_modello'
 when left(x,120) ~ '^RICEVUTA PER (IL CLIENTE|L.UTENTE)' and x ~ 'Mooney' then 'ricevuta_mooney'
 when left(x,100) ~ '^RICEVUTA DI PAGAMENTO Tipo debito' then 'ricevuta_pagamento_ente'
 when left(x,1200) ~ 'AVVISO DI PAGAMENTO (?:PROT\. [0-9 /]+DEL [0-9/]+ - )?(?:TARI - )?(?:ACCONTO|SALDO) \d{4}' then 'avviso_pagamento_tari'
 when left(x,1500) ~ 'AVVISO DI ACCERTAMENTO (?:TARI|TARES)' then 'avviso_accertamento_tari'
 when left(x,700) ~ 'RECLAMO - MEDIAZIONE' then 'reclamo_mediazione_tari'
 when left(x,300) ~* 'AUTOTUTELA TARI|RIESAME IN AUTOTUTELA' then 'istanza_autotutela_tari'
 when left(x,300) ~ 'In caso di mancato recapito' then 'intimazione_concessionario_regionale'
 when left(x,400) ~* 'tari-tares-tarsu@pec' then 'pec_tari'
 when left(x,300) ~ 'TRIBUTO COMUNALE SUI RIFIUTI' and left(x,400) ~ 'TARIFFE ANNO' then 'tariffe_tares'
 when left(x,300) ~* 'Regolamento comunale per la gestione del ciclo integrato dei rifiuti' then 'regolamento_comunale_rifiuti'
 when left(x,1500) ~ 'CANONE UNICO PATRIMONIALE|canone di occupazione di spazi ed aree pubbliche' and left(x,800) ~ 'Prot\.' then 'invito_pagamento_canone_cosap'
 when left(x,300) ~* 'Regolamento per la disciplina del canone patrimoniale' then 'regolamento_canone_patrimoniale'
 when left(x,500) ~* 'entrate\.cosap@pec\.comune\.napoli\.it' then 'pec_cosap'
 when regexp_replace(left(x,400), '\s', '', 'g') ~* 'DICHIARAZIONEIMPOSTAMUNICIPALE|IMPOSTAMUNICIPALEPROPRIA' then 'dichiarazione_imu_modulo'
 when left(x,300) ~* 'esenzione pagamento imu' then 'pec_esenzione_imu'
 when x ~ 'IMU/TRIB\.LOCALI' or x ~ 'E L 39\d\d F 8 ?3 ?9' then 'delega_f24_imu'
 when left(x,200) ~ 'CONTI CORRENTI POSTALI - Ricevuta di [Aa]ccredito' and x ~ 'intestato a' then 'ricevuta_accredito_postale'
 when left(x,200) ~ 'CONTI CORRENTI POSTALI - Ricevuta di Versamento' then 'bollettino_postale_in_bianco'
 when left(x,100) ~ '^Quietanza di Pagamento Bollettino Postale' then 'quietanza_bollettino_postale'
 when left(x,100) ~* '^M\.AV\. elettronico' then 'mav_bancario'
 when left(x,300) ~ 'SIAE' and x ~* 'rinnovo dell.abbonamento' then 'avviso_rinnovo_siae'
 when left(x,200) ~ '^<\?xml' and x ~* 'tari\.comune\.napoli@legalmail\.it' then 'pec_notifica_tari'
 when left(x,200) ~* '^ALLA COMMISSIONE TRIBUTARIA' then 'ricorso_commissione_tributaria'
 when left(x,500) ~ 'Cbill - pagoPA' and x ~ 'Tipo disp\.' then 'elenco_disposizioni_cbill'
 else null end;
$$;
revoke all on function public.tipo_tributo_locale_da_testo(text) from public, anon, authenticated;

-- campi attesi per ogni tipo (se un tipo non è qui, basta riconoscerlo)
create or replace function public.campi_attesi_tributi_locali(s text)
returns text[] language sql immutable set search_path = '' as $$
  select string_to_array(case s
    when 'attestazione_pagamento_pagopa' then 'ente_creditore,oggetto,importo_totale,esito,data_pagamento,codice_avviso'
    when 'bonifico_cbill_pagopa' then 'ente_creditore,codice_avviso,data_pagamento,importo,importo_totale,esito'
    when 'ricevuta_partenopay' then 'ente_creditore,codice_avviso,oggetto,importo,data_pagamento'
    when 'ricevuta_email_pagopa' then 'ente_creditore,codice_avviso,oggetto,importo,importo_totale,data_pagamento'
    when 'ricevuta_pagopa_vecchio_formato' then 'importo_totale,data_pagamento'
    when 'ricevuta_mooney' then 'importo,importo_totale'
    when 'ricevuta_pagamento_ente' then 'ente_creditore,codice_avviso,importo_totale,data_pagamento'
    when 'avviso_pagamento_tari' then 'numero_atto,data_atto,anno,importo_totale'
    when 'avviso_accertamento_tari' then 'numero_atto,data_atto,anno,importo_totale'
    when 'reclamo_mediazione_tari' then 'numero_atto,anno'
    when 'intimazione_concessionario_regionale' then 'numero_atto,ente_creditore,importo_totale'
    when 'pec_tari' then 'data_atto'
    when 'pec_cosap' then 'data_atto'
    when 'pec_esenzione_imu' then 'data_atto'
    when 'tariffe_tares' then 'anno'
    when 'invito_pagamento_canone_cosap' then 'numero_atto,data_atto,anno'
    when 'quietanza_bollettino_postale' then 'importo,importo_totale,data_pagamento'
    when 'ricevuta_accredito_postale' then 'ente_creditore,importo_totale,data_pagamento'
    when 'pec_notifica_tari' then 'numero_atto,data_atto'
    when 'avviso_pagamento_pagopa_modello' then 'codice_avviso,importo_totale'
    when 'bollettino_postale_in_bianco' then 'importo_totale'
    when 'mav_bancario' then 'importo_totale'
    else '' end, ',');
$$;
revoke all on function public.campi_attesi_tributi_locali(text) from public, anon, authenticated;

-- ===== Tabella dei dati letti: una riga per documento =====
create table if not exists public.letture_tributi_locali (
  documento_id uuid primary key,                 -- collegamento logico a documenti.id
  sottotipo text,                                -- tipo preciso letto dal contenuto (NULL = non riconosciuto)
  ente_creditore text,                           -- Comune, Regione, ecc.
  tributo text,                                  -- TARI, TARES, IMU, canone suolo pubblico, multa codice della strada, ...
  anno integer,                                  -- anno d'imposta
  codice_avviso text,                            -- codice avviso / IUV / identificativo bolletta / id versamento
  numero_atto text,                              -- protocollo o numero del documento
  codice_contribuente text,
  oggetto text,                                  -- causale o oggetto del pagamento
  importo numeric(14,2),                         -- importo senza commissioni
  importo_commissioni numeric(14,2),
  importo_totale numeric(14,2),                  -- totale dovuto o totale pagato
  scadenza date,
  data_atto date,                                -- data del documento / protocollo
  data_pagamento date,
  esito text,                                    -- eseguito, autorizzata, ...
  intestatario text,
  codice_fiscale text,
  note_lettura text,
  campi_mancanti text[] not null default '{}',   -- campi attesi per quel tipo e non trovati
  completo boolean not null default false,       -- true = tutti i campi attesi trovati
  letto_il timestamptz not null default now()
);
comment on table public.letture_tributi_locali is 'Dati letti dal testo dei documenti di tributi locali (TARI, IMU, COSAP, pagamenti pagoPA, bollettini). Si riempie con leggi_tributi_locali(). Campo non trovato = NULL. Mai dal nome del file.';
alter table public.letture_tributi_locali enable row level security;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'letture_tributi_locali' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.letture_tributi_locali for select using ((select ammesso()));
  end if;
end $$;
create index if not exists letture_tributi_locali_sottotipo_idx on public.letture_tributi_locali (sottotipo);
create index if not exists letture_tributi_locali_avviso_idx on public.letture_tributi_locali (codice_avviso);

-- ===== Il lettore =====
-- Legge le categorie TARI, PagoPA, Tributi locali (IMU, COSAP), Bollettini e avvisi di pagamento
-- e, nelle altre categorie (non «File personali»), i documenti con titoli tipici di tributi locali.
-- p_limite / p_offset servono per eseguire a blocchi; senza parametri legge tutto. Si può rilanciare quante volte si vuole.
create or replace function public.leggi_tributi_locali(p_limite integer default null, p_offset integer default 0)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_ids uuid[]; r record; v_letti integer := 0; v_tipo integer := 0; v_completi integer := 0;
begin
  select array_agg(id) into v_ids from (
    select d.id from public.documenti d
      join public.documenti_testo t on t.documento_id = d.id and t.testo is not null
     where d.categoria in ('TARI', 'PagoPA', 'Tributi locali - IMU', 'Tributi locali - COSAP', 'Bollettini e avvisi di pagamento')
        or (d.categoria not like 'File personali%'
            and d.categoria not in ('Riscossione e cartelle', 'Avvisi bonari e comunicazioni AdE', 'INPS - dilazioni')
            and left(t.testo, 1500) ~* 'AVVISO DI PAGAMENTO\s+(PROT\.|TARI)|AVVISO DI ACCERTAMENTO\s+TAR|Pagamento eseguito\s+PartenoPay|ATTESTAZIONE DI PAGAMENTO\s+Legenda|CBILL - pagoPA|CANONE UNICO PATRIMONIALE|Il riepilogo del tuo pagamento|Il tuo pagamento con pagoPA|Quietanza di Pagamento Bollettino Postale|Servizio Gestione TARI|Servizio IMU e TARI')
     order by d.id offset p_offset limit coalesce(p_limite, 1000000)) q;

  with c as (
    select d.id, regexp_replace(t.testo, '\s+', ' ', 'g') as x
      from public.documenti d join public.documenti_testo t on t.documento_id = d.id
     where d.id = any(v_ids)
  ), c2 as (
    select id, x, public.tipo_tributo_locale_da_testo(x) as s from c
  ), e as (
    select c2.id, c2.x, c2.s,
      case c2.s
        when 'attestazione_pagamento_pagopa' then public.ente_da_testo(public.estrai_rx(x, 'ENTE BENEFICIARIO DENOMINAZIONE : (.{0,80}?) ANAGRAFICA'))
        when 'bonifico_cbill_pagopa' then public.estrai_rx(x, 'Beneficiario: (.{0,80}?) Codice benef')
        when 'ricevuta_partenopay' then public.estrai_rx(x, 'Ente Beneficiario: (.{0,80}?) Intestatario')
        when 'ricevuta_email_pagopa' then public.estrai_rx(x, 'Ente creditore:? (.{0,80}?) Codice Fiscale ente')
        when 'ricevuta_pagamento_ente' then public.estrai_rx(x, 'Beneficiario (.{0,80}?) Data di pagamento')
        when 'ricevuta_accredito_postale' then public.ente_da_testo(public.estrai_rx(x, 'intestato a: (.{0,80})'))
        when 'intimazione_concessionario_regionale' then case when x ~* 'Regione ?Campania' then 'Regione Campania' end
        when 'avviso_pagamento_tari' then case when x ~ 'Cod\. Contribuente' then 'Comune di Napoli' end
        when 'avviso_accertamento_tari' then case when x ~ 'Cod\. Contribuente' then 'Comune di Napoli' end
        when 'invito_pagamento_canone_cosap' then case when x ~ 'cosap@pec\.comune\.napoli\.it' then 'Comune di Napoli' end
      end as ente_creditore,
      case
        when c2.s in ('avviso_pagamento_tari','reclamo_mediazione_tari','istanza_autotutela_tari','pec_tari','pec_notifica_tari') then 'TARI'
        when c2.s = 'avviso_accertamento_tari' then public.estrai_rx(x, 'AVVISO DI ACCERTAMENTO (TARI|TARES)')
        when c2.s = 'tariffe_tares' then 'TARES'
        when c2.s in ('invito_pagamento_canone_cosap','pec_cosap','regolamento_canone_patrimoniale') then 'canone occupazione suolo pubblico (COSAP)'
        when c2.s in ('dichiarazione_imu_modulo','pec_esenzione_imu','delega_f24_imu') then 'IMU'
        when c2.s in ('attestazione_pagamento_pagopa','ricevuta_partenopay','ricevuta_email_pagopa','ricevuta_accredito_postale','ricevuta_pagamento_ente') then
          case when x ~* 'Violazione CdS|C\.D\.S|verbale' then 'multa codice della strada'
               when x ~* 'Refezione' then 'refezione scolastica'
               when x ~* '\mTARI\M' then 'TARI'
               when x ~* '\mIMU\M' then 'IMU' end
      end as tributo,
      case c2.s
        when 'avviso_pagamento_tari' then public.estrai_rx(x, '(?:ACCONTO|SALDO) (\d{4})')::int
        when 'avviso_accertamento_tari' then public.estrai_rx(x, 'ACCERTAMENTO (?:TARI|TARES)[ -]+ANNO (\d{4})')::int
        when 'reclamo_mediazione_tari' then public.estrai_rx(x, 'accertamento TARI anno (\d{4})')::int
        when 'tariffe_tares' then public.estrai_rx(x, 'TARIFFE ANNO (\d{4})')::int
        when 'invito_pagamento_canone_cosap' then coalesce(public.estrai_rx(x, 'INVITO AL PAGAMENTO . ANNO (\d{4})'), public.estrai_rx(x, 'per l.anno (\d{4})'))::int
      end as anno,
      case c2.s
        when 'attestazione_pagamento_pagopa' then public.estrai_rx(x, 'ID UNIVOCO VERSAMENTO : (\d+)')
        when 'bonifico_cbill_pagopa' then public.estrai_rx(x, 'Identificativo bolletta: (\d+)')
        when 'ricevuta_partenopay' then public.estrai_rx(x, 'Codice Avviso: (\d+)')
        when 'ricevuta_email_pagopa' then public.estrai_rx(x, 'Codice [Aa]vviso:? (\d+)')
        when 'ricevuta_pagamento_ente' then public.estrai_rx(x, 'IUV (\d+)')
        when 'ricevuta_mooney' then public.estrai_rx(x, 'ID Ricevuta: (\S+)')
        when 'quietanza_bollettino_postale' then public.estrai_rx(x, 'Codice: (\S+)')
      end as codice_avviso,
      case c2.s
        when 'avviso_pagamento_tari' then replace(public.estrai_rx(x, 'Prot\. (?:n° ?)?(\d+ ?/ ?\d+)'), ' ', '')
        when 'avviso_accertamento_tari' then replace(public.estrai_rx(x, 'Prot\. (?:n° ?)?(\d+ ?/ ?\d+)'), ' ', '')
        when 'reclamo_mediazione_tari' then public.estrai_rx(x, 'prot\. n\. (\d+/\d+)')
        when 'intimazione_concessionario_regionale' then coalesce(public.estrai_rx(x, 'N\.Doc\.(\d+)'), public.estrai_rx(x, '(?<!\d)(20\d{21})(?!\d)'))
        when 'pec_notifica_tari' then public.estrai_rx(x, 'Accertamento TARI n\. (\d+/\d+)')
        when 'invito_pagamento_canone_cosap' then public.estrai_rx(x, 'Prot\. (?:n\. )?(PG/[0-9/]+)')
      end as numero_atto,
      public.estrai_rx(x, 'Cod\. Contribuente: (\d+)') as codice_contribuente,
      case c2.s
        when 'attestazione_pagamento_pagopa' then public.estrai_rx(x, 'OGGETTO DEL PAGAMENTO : (.{0,150}?) IMPORTO TOTALE DA PAGARE')
        when 'ricevuta_partenopay' then public.estrai_rx(x, 'Oggetto del pagamento: (.{0,150}?) Ente Beneficiario')
        when 'ricevuta_email_pagopa' then public.estrai_rx(x, 'Oggetto del pagamento:? (.{0,150}?) (?:- - -|Indirizzo email)')
        when 'ricevuta_pagamento_ente' then public.estrai_rx(x, 'Causale Pratica: (.{0,100}?) Pratica \[')
        when 'avviso_pagamento_tari' then initcap(lower(public.estrai_rx(x, '(ACCONTO|SALDO) \d{4}')))
      end as oggetto,
      case c2.s
        when 'bonifico_cbill_pagopa' then public.numero_da_testo_it(public.estrai_rx(x, 'Importo: ([\d.,]+) EUR'))
        when 'ricevuta_partenopay' then public.numero_da_testo_it(public.estrai_rx(x, 'Importo \[€\]: ([\d.,]+)'))
        when 'ricevuta_email_pagopa' then public.numero_da_testo_it(public.estrai_rx(x, 'Codice [Aa]vviso:? \d+ (?:false)?Importo:? ([\d.,]+)'))
        when 'ricevuta_mooney' then public.numero_da_testo_it(public.estrai_rx(x, 'Importo: ([\d.,]+) €'))
        when 'quietanza_bollettino_postale' then public.numero_da_testo_it(public.estrai_rx(x, 'Importo: ([\d.,]+) €'))
      end as importo,
      case c2.s
        when 'bonifico_cbill_pagopa' then public.numero_da_testo_it(public.estrai_rx(x, 'Commissioni: ([\d.,]+) EUR'))
        when 'ricevuta_email_pagopa' then public.numero_da_testo_it(public.estrai_rx(x, 'Commissione \(applicata da [^)]{1,60}\):? (?:false)?([\d.,]+) €'))
        when 'ricevuta_mooney' then public.numero_da_testo_it(public.estrai_rx(x, 'Diritti: ([\d.,]+) €'))
        when 'quietanza_bollettino_postale' then public.numero_da_testo_it(public.estrai_rx(x, 'Commissioni: ([\d.,]+) €'))
      end as importo_commissioni,
      case c2.s
        when 'attestazione_pagamento_pagopa' then public.numero_da_testo_it(public.estrai_rx(x, 'IMPORTO TOTALE PAGATO : ([\d.,]+)'))
        when 'bonifico_cbill_pagopa' then public.numero_da_testo_it(public.estrai_rx(x, 'Totale: ([\d.,]+) EUR'))
        when 'ricevuta_partenopay' then public.numero_da_testo_it(public.estrai_rx(x, 'Importo \[€\]: ([\d.,]+)'))
        when 'ricevuta_email_pagopa' then public.numero_da_testo_it(public.estrai_rx(x, 'Totale:? ([\d.,]+) €'))
        when 'ricevuta_pagopa_vecchio_formato' then public.numero_da_testo_it(public.estrai_rx(x, 'pagamento di ([\d.,]+) €'))
        when 'ricevuta_mooney' then public.numero_da_testo_it(public.estrai_rx(x, 'Totale: ([\d.,]+) €'))
        when 'ricevuta_pagamento_ente' then public.numero_da_testo_it(public.estrai_rx(x, 'Importo ([\d.,]+) €'))
        when 'quietanza_bollettino_postale' then public.numero_da_testo_it(public.estrai_rx(x, 'Totale Pagato: ([\d.,]+) €'))
        when 'ricevuta_accredito_postale' then public.numero_da_testo_it(public.estrai_rx(x, 'sul C/C N\. \d+ di Euro ([\d.,]+)'))
        when 'avviso_pagamento_tari' then public.numero_da_testo_it(public.estrai_rx(x, 'TOTALE DOVUTO (?:IN ACCONTO |\(TARI\+TEFA\) )?€ ([\d.,]+)'))
        when 'avviso_accertamento_tari' then public.numero_da_testo_it(coalesce(public.estrai_rx(x, 'TOTALE DOVUTO ARROTONDATO € ([\d.,]+)'), public.estrai_rx(x, 'TOTALE DOVUTO € ([\d.,]+)'), public.estrai_rx(x, 'IMPORTO DA VERSARE entro 60 gg\. dalla notifica del presente atto\. € ([\d.,]+)')))
        when 'intimazione_concessionario_regionale' then public.numero_da_testo_it(public.estrai_rx(x, 'TOTALE DA PAGARE € ([\d.,]+)'))
      end as importo_totale,
      case c2.s
        when 'bonifico_cbill_pagopa' then public.data_da_testo_it(public.estrai_rx(x, 'Data scadenza: (\d\d/\d\d/\d{4})'))
        when 'avviso_pagamento_tari' then public.data_da_testo_it(public.estrai_rx(x, 'DETTAGLIO PAGAMENTI.{0,240}?(\d\d/\d\d/\d{4})'))
        when 'invito_pagamento_canone_cosap' then public.data_da_testo_it(public.estrai_rx(x, 'deve essere corrisposto entro il (\d\d/\d\d/\d{4})'))
      end as scadenza,
      case c2.s
        when 'avviso_pagamento_tari' then public.data_da_testo_it(public.estrai_rx(x, 'Prot\. (?:n° ?)?\d+ ?/ ?\d+ del (\d\d/\d\d/\d{4})'))
        when 'avviso_accertamento_tari' then public.data_da_testo_it(public.estrai_rx(x, 'Prot\. (?:n° ?)?\d+ ?/ ?\d+ del (\d\d/\d\d/\d{4})'))
        when 'reclamo_mediazione_tari' then public.data_da_testo_it(public.estrai_rx(x, 'prot\. n\. \d+/\d+ del (\d\d/\d\d/\d{4})'))
        when 'invito_pagamento_canone_cosap' then public.data_da_testo_it(public.estrai_rx(x, 'Prot\. (?:n\. )?PG/[0-9/]+ del:? (\d{1,2}/\d{1,2}/\d{4})'))
        when 'pec_notifica_tari' then public.data_da_testo_it(public.estrai_rx(x, '<giorno>(\d\d/\d\d/\d{4})</giorno>'))
        when 'pec_tari' then public.data_da_testo_it(public.estrai_rx(x, 'Data: (\d\d/\d\d/\d{4})'))
        when 'pec_cosap' then public.data_da_testo_it(public.estrai_rx(x, 'Data: (\d{1,2} [A-Za-z]+ \d{4})'))
        when 'pec_esenzione_imu' then public.data_da_testo_it(public.estrai_rx(x, 'Il giorno (\d\d/\d\d/\d{4})'))
      end as data_atto,
      case c2.s
        when 'attestazione_pagamento_pagopa' then public.data_da_testo_it(public.estrai_rx(x, 'DATA RICEVUTA : (\d\d/\d\d/\d{4})'))
        when 'bonifico_cbill_pagopa' then public.data_da_testo_it(public.estrai_rx(x, 'Data esecuzione: (\d\d/\d\d/\d{4})'))
        when 'ricevuta_partenopay' then public.data_da_testo_it(public.estrai_rx(x, 'Data pagamento: (\d\d/\d\d/\d{4})'))
        when 'ricevuta_email_pagopa' then public.data_da_testo_it(public.estrai_rx(x, 'Data e ora:? (\d{1,2} [A-Za-z]+ \d{4})'))
        when 'ricevuta_pagopa_vecchio_formato' then public.data_da_testo_it(public.estrai_rx(x, 'Data e ora (\d{1,2} [A-Za-z]+ \d{4})'))
        when 'ricevuta_pagamento_ente' then public.data_da_testo_it(public.estrai_rx(x, 'Data di pagamento (\d\d-\d\d-\d{4})'))
        when 'quietanza_bollettino_postale' then public.data_da_testo_it(public.estrai_rx(x, 'Data: (\d\d/\d\d/\d{4})'))
        when 'ricevuta_accredito_postale' then public.data_da_testo_it(public.estrai_rx(x, '(\d\d/\d\d/\d{4})'))
      end as data_pagamento,
      case c2.s
        when 'attestazione_pagamento_pagopa' then public.estrai_rx(x, 'ESITO : (.{0,40}?) IMPORTO TOTALE PAGATO')
        when 'bonifico_cbill_pagopa' then public.estrai_rx(x, 'Stato operazione: (.{0,60}?) Totale')
        when 'ricevuta_partenopay' then coalesce(public.estrai_rx(x, 'pagamento da te disposto e. stato (eseguito) con successo'), case when x ~* 'presa in carico' then 'presa in carico' end)
        when 'ricevuta_email_pagopa' then case when x ~ 'andato a buon fine' then 'eseguito' end
      end as esito,
      case c2.s
        when 'attestazione_pagamento_pagopa' then public.estrai_rx(x, 'ANAGRAFICA : (.{0,60}?) TIPO')
        when 'bonifico_cbill_pagopa' then public.estrai_rx(x, 'Ragione sociale: (.{0,60}?) Rapporto')
        when 'ricevuta_partenopay' then public.estrai_rx(x, 'Intestatario Pagamento: (.{0,60}?) C\.F\.')
        when 'ricevuta_accredito_postale' then public.estrai_rx(x, 'eseguito da: (.{0,60}?) (?:UPV|indirizzo)')
        else case when x ~ 'CERALDI GROUP' then 'CERALDI GROUP SRL' end
      end as intestatario,
      public.estrai_rx(x, '(?:Fisc\.?|fiscale|C\.F\.?|P\.IVA/C\.F\.|CODICE FISCALE :)[^0-9A-Z]{0,20}(\d{11})(?!\d)') as codice_fiscale,
      case when c2.s = 'attestazione_pagamento_pagopa' and length(x) < 200 then 'testo troppo corto: solo l''intestazione, senza dati'
           when c2.s = 'avviso_pagamento_pagopa_modello' then 'modulo senza dati compilati'
           when c2.s = 'bollettino_postale_in_bianco' then 'bollettino non compilato'
      end as note_lettura
    from c2
  ), g as (
    select e.*,
      array(select k from unnest(public.campi_attesi_tributi_locali(e.s)) k
             where case k when 'numero_atto' then e.numero_atto is null
                          when 'ente_creditore' then e.ente_creditore is null
                          when 'importo' then e.importo is null
                          when 'importo_totale' then e.importo_totale is null
                          when 'data_atto' then e.data_atto is null
                          when 'data_pagamento' then e.data_pagamento is null
                          when 'codice_avviso' then e.codice_avviso is null
                          when 'oggetto' then e.oggetto is null
                          when 'esito' then e.esito is null
                          when 'anno' then e.anno is null
                          else false end) as mancanti
    from e
  )
  insert into public.letture_tributi_locali as l
    (documento_id, sottotipo, ente_creditore, tributo, anno, codice_avviso, numero_atto, codice_contribuente, oggetto,
     importo, importo_commissioni, importo_totale, scadenza, data_atto, data_pagamento, esito, intestatario, codice_fiscale,
     note_lettura, campi_mancanti, completo, letto_il)
  select g.id, g.s, g.ente_creditore, g.tributo, g.anno, g.codice_avviso, g.numero_atto, g.codice_contribuente, g.oggetto,
         g.importo, g.importo_commissioni, g.importo_totale, g.scadenza, g.data_atto, g.data_pagamento, g.esito, g.intestatario, g.codice_fiscale,
         g.note_lettura, g.mancanti, (g.s is not null and cardinality(g.mancanti) = 0), now()
    from g
  on conflict (documento_id) do update set
    sottotipo = excluded.sottotipo, ente_creditore = excluded.ente_creditore, tributo = excluded.tributo, anno = excluded.anno,
    codice_avviso = excluded.codice_avviso, numero_atto = excluded.numero_atto, codice_contribuente = excluded.codice_contribuente,
    oggetto = excluded.oggetto, importo = excluded.importo, importo_commissioni = excluded.importo_commissioni,
    importo_totale = excluded.importo_totale, scadenza = excluded.scadenza, data_atto = excluded.data_atto,
    data_pagamento = excluded.data_pagamento, esito = excluded.esito, intestatario = excluded.intestatario,
    codice_fiscale = excluded.codice_fiscale, note_lettura = excluded.note_lettura, campi_mancanti = excluded.campi_mancanti,
    completo = excluded.completo, letto_il = excluded.letto_il;
  get diagnostics v_letti = row_count;

  for r in select documento_id, sottotipo from public.letture_tributi_locali
            where documento_id = any(v_ids) and sottotipo is not null loop
    perform public.imposta_sottotipo(r.documento_id, r.sottotipo);
    v_tipo := v_tipo + 1;
  end loop;
  select count(*) into v_completi from public.letture_tributi_locali where documento_id = any(v_ids) and completo;

  return jsonb_build_object('letti', v_letti, 'con_sottotipo', v_tipo, 'completi', v_completi);
end $$;
revoke all on function public.leggi_tributi_locali(integer, integer) from public, anon, authenticated;
