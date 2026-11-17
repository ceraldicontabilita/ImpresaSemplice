-- 0286: lettore dei documenti di RISCOSSIONE (cartelle, avvisi, rateizzazioni, INPS dilazioni, avvisi bonari AdE), 17/11/2026.
-- Legge SOLO il contenuto (documenti_testo), mai il nome del file. Campo non trovato = NULL.
-- Crea: tabella letture_riscossione (una riga per documento), funzioni di aiuto, tipo_riscossione_da_testo(),
--       campi_attesi_riscossione(), leggi_riscossione(limite, offset). La funzione scrive anche il sottotipo
--       sui documenti tramite imposta_sottotipo() (migrazione 0267/0269: colonna sottotipo e funzione).
-- Si può rieseguire senza errori (create ... if not exists / create or replace, insert ... on conflict do update).
-- Categorie lette: «Riscossione e cartelle», «Avvisi bonari e comunicazioni AdE», «INPS - dilazioni».
-- Nessuna parola di cancellazione sui dati. I revoke riguardano solo le funzioni nuove (tolgono i permessi pubblici).

-- ===== Funzioni di aiuto (testo piatto -> numeri e date). Solo lettura del contenuto, mai del nome file. =====

-- Cerca un'espressione nel testo e restituisce il primo gruppo (o NULL)
create or replace function public.estrai_rx(x text, pat text)
returns text language sql immutable set search_path = '' as $$
  select (regexp_match(x, pat))[1];
$$;

-- «1.867,96» -> 1867.96 ; «7'490,40» -> 7490.40 ; «817.18» -> 817.18 ; non riconosciuto -> NULL
create or replace function public.numero_da_testo_it(t text)
returns numeric language plpgsql immutable set search_path = '' as $$
begin
  if t is null then return null; end if;
  t := regexp_replace(t, '[\s€'']', '', 'g');
  if t ~ ',\d{1,2}$' then
    t := replace(replace(t, '.', ''), ',', '.');
  elsif t ~ '^\d+\.\d{1,2}$' then
    null;
  else
    t := replace(t, '.', '');
  end if;
  return t::numeric;
exception when others then
  return null;
end $$;

-- «13/10/2025», «13-10-2025», «24 settembre 2024» -> date ; non riconosciuta -> NULL
create or replace function public.data_da_testo_it(t text)
returns date language plpgsql immutable set search_path = '' as $$
declare
  m text[];
  mesi text[] := array['gennaio','febbraio','marzo','aprile','maggio','giugno','luglio','agosto','settembre','ottobre','novembre','dicembre'];
  d date;
begin
  if t is null then return null; end if;
  m := regexp_match(t, '(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})');
  if m is not null then
    d := make_date(m[3]::int, m[2]::int, m[1]::int);
  else
    m := regexp_match(lower(t), '(\d{1,2}) (gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre) (\d{4})');
    if m is not null then
      d := make_date(m[3]::int, array_position(mesi, m[2]), m[1]::int);
    end if;
  end if;
  if d is not null and (d < date '1990-01-01' or d > date '2035-12-31') then return null; end if;
  return d;
exception when others then
  return null;
end $$;

revoke all on function public.estrai_rx(text, text) from public, anon, authenticated;
revoke all on function public.numero_da_testo_it(text) from public, anon, authenticated;
revoke all on function public.data_da_testo_it(text) from public, anon, authenticated;

-- ===== Riconoscimento del tipo dal contenuto (x = testo con spazi normalizzati) =====
create or replace function public.tipo_riscossione_da_testo(x text)
returns text language sql immutable set search_path = '' as $$
select case
 when left(x,200) ~* 'Dettaglio disposizione: CBILL' then 'pagamento_cbill_banca'
 when left(x,200) ~ '^Ricevuta di pagamento' and x ~* 'Agenzia delle Entrate-Riscossione' then 'ricevuta_pagamento_ader'
 when left(x,400) ~* 'Ricevuta di pagamento - Transazione' then 'ricevuta_pagamento_ader'
 when left(x,200) ~ '(DOMANDA|ISTANZA) E ATTO DI IMPEGNO PER IL PAGAMENTO DILAZIONATO' then 'istanza_dilazione_inps'
 when left(x,600) ~ 'Oggetto: Accoglimento richiesta rateazione' then 'accoglimento_rateazione_inps'
 when left(x,600) ~ 'Oggetto: Revoca rateazione' then 'revoca_rateazione_inps'
 when left(x,300) ~ 'D I L A Z I O N E' then 'piano_dilazione_inps'
 when left(x,100) ~ '^INPS-CPC Lista Ruoli Esattoriali' then 'lista_ruoli_inps'
 when left(x,300) ~ 'Numero dell.{0,3}atto \d{3} \d{4}' then 'avviso_addebito_inps'
 when left(x,100) ~ '^Dettaglio importi Documento' then 'dettaglio_importi_portale'
 when left(x,100) ~ '^Avvisi e cartelle \| \d' then 'scheda_avviso_cartella_inps'
 when left(x,150) ~* 'documenti saldati - Indice|Avvisi e cartelle \| Indice' then 'indice_raccolta_cartelle'
 when x ~ 'LISTA DEI DOCUMENTI CARTELLE/AVVISI' then 'lista_documenti_non_pagati'
 when left(x,600) ~ 'Situazione debitoria - consulta e paga' then 'situazione_debitoria_portale'
 when x ~ 'DETTAGLIO DELLA CARTELLA N' and x ~ 'Importi in Euro' then 'dettaglio_cartella'
 when left(x,30) ~ '^(\(Q\) )?(No |0,00 )' and x ~ 'Importi in Euro' then 'dettaglio_cartella'
 when left(x,1500) ~ 'Modulo di pagamento per le rate' then 'rateizzazione_modulo_pagamento'
 when left(x,300) ~ 'Prospetto del piano di ammortamento' then 'rateizzazione_piano_ammortamento'
 when left(x,800) ~ 'Accoglimento dell.istanza di rate(iz)?zazione|Accoglimento dell.istanza di rateazione' then 'rateizzazione_accoglimento'
 when left(x,100) ~ '^Istanza numero' then 'rateizzazione_istanza'
 when left(x,300) ~ 'Calcolo interessi rata' then 'prospetto_calcolo_interessi'
 when left(x,300) ~ 'SOSPENSIONE LEGALE DELLA RISCOSSIONE' then 'sospensione_legale'
 when x ~ 'DICHIARAZIONE DI ADESIONE ALLA DEFINIZIONE AGEVOLATA' and left(x,300) ~* 'definizione agevolata' then 'definizione_agevolata_adesione'
 when left(x,400) ~ 'Documento rif\. A[TP] ' and x ~* 'definizione agevolata' then 'definizione_agevolata_comunicazione'
 when x ~ 'DEFINIZIONE AGEVOLATA - PROSPETTO INFORMATIVO' then 'definizione_agevolata_prospetto'
 when left(x,200) ~ '^Documenti delle rottamazioni' then 'controllo_documenti_rottamazioni'
 when left(x,900) ~* 'comunicazione preventiva di iscrizione' then 'comunicazione_preventiva_iscrizione'
 when left(x,200) ~ '^Richiesta di informazioni tramite il canale Contattaci' then 'richiesta_informazioni_ader'
 when left(x,200) ~ '^Spett\.le Agenzia delle entrate-Riscossione, ho ricevuto' then 'istanza_professionista_ader'
 when x ~ 'Omesso o insufficiente pagamento del contributo unificato' then 'invito_contributo_unificato'
 when left(x,1500) ~ 'Autorit.: Commissione Tributaria' then 'sentenza_commissione_tributaria'
 when left(x,400) ~ 'IN NOME DEL POPOLO ITALIANO' and left(x,400) ~* 'COMMISSIONE TRIBUTARIA' then 'sentenza_commissione_tributaria'
 when left(x,200) ~ 'Ricevuta Ricorso depositato' then 'ricevuta_deposito_ricorso'
 when left(x,300) ~* 'COMMISSIONE TRIBUTARIA|S T U D I O L E G A L E' then 'ricorso_tributario'
 when x ~ 'C ?ARTELLA DI PAG ?AM ?ENTO N' and left(x,300) !~ '^(Ministero|\d\d/\d\d/\d\d)' then 'cartella_pagamento'
 when left(x,300) ~* 'In caso di mancato recapito|REGISTRO UFFICIALE' then 'atto_concessionario_locale'
 when left(x,200) ~ '^Richiesta di assistenza per' or left(x,300) ~ 'Servizi Telematici - Sportello virtuale' then 'richiesta_assistenza_civis'
 when left(x,200) ~ 'COMUNICAZIONE DI SGRAVIO' then 'comunicazione_sgravio'
 when left(x,200) ~ '^Comunicazione 54-bis n\.' then 'comunicazione_54bis_iva'
 when left(x,900) ~ 'non ci risulta pervenuta la sua Comunicazione liquidazioni periodiche IVA' then 'comunicazione_anomalia_liquidazioni_iva'
 when left(x,400) ~ 'Attestazione n\. \d+' and x ~* 'contributo a fondo perduto' then 'attestazione_contributo_fondo_perduto'
 when left(x,300) ~ 'Intimazione di pagamento n\.' then 'intimazione_pagamento_ufficio'
 when left(x,150) ~ '^REDDITI .{0,40} MODELLO' or left(x,600) ~ 'controlli automatizzati sulle dichiarazioni' or left(x,300) ~ 'Comunicazione n\. \d+ Progressivo' then 'comunicazione_irregolarita'
 when left(x,300) ~ 'CONSEGNA COMUNICAZIONE' then 'consegna_comunicazione_telematica'
 when left(x,200) ~ '^UFFICIO UT ' then 'elenco_richieste_assistenza'
 when left(x,200) ~ 'Concordato Preventivo Biennale' then 'informativa_agenzia_entrate'
 when left(x,200) ~ 'COMUNICATO STAMPA' then 'informativa_agenzia_entrate'
 when left(x,400) ~ 'sospensione degli adempimenti tributari' then 'informativa_agenzia_entrate'
 when left(x,500) ~* 'Bilancio di esercizio al|Capitale Sociale Euro 40\.000 i\.v\.' then 'bilancio_esercizio'
 else null end;
$$;
revoke all on function public.tipo_riscossione_da_testo(text) from public, anon, authenticated;

-- ===== Tabella dei dati letti: una riga per documento =====
create table if not exists public.letture_riscossione (
  documento_id uuid primary key,                 -- collegamento logico a documenti.id
  sottotipo text,                                -- tipo preciso letto dal contenuto (NULL = non riconosciuto)
  ente_emittente text,                           -- chi ha scritto il documento
  numero_atto text,                              -- numero cartella / avviso / documento / comunicazione / protocollo
  ente_creditore text,                           -- chi deve ricevere i soldi
  anno integer,                                  -- anno del numero atto (emissione) o dell'imposta
  importo_totale numeric(14,2),                  -- totale da pagare / carico / debito
  importo_residuo numeric(14,2),                 -- ancora da pagare, se scritto
  data_atto date,                                -- data del documento
  data_notifica date,
  scadenza date,                                 -- prima scadenza o scadenza scritta
  codice_rateizzazione text,                     -- numero istanza / protocollo domanda di rateizzazione
  numero_rate integer,
  intestatario text,
  codice_fiscale text,
  note_lettura text,
  campi_mancanti text[] not null default '{}',   -- campi attesi per quel tipo e non trovati
  completo boolean not null default false,       -- true = tutti i campi attesi trovati
  letto_il timestamptz not null default now()
);
comment on table public.letture_riscossione is 'Dati letti dal testo dei documenti di riscossione (cartelle, rateizzazioni, avvisi AdE, INPS). Si riempie con leggi_riscossione(). Campo non trovato = NULL. Mai dal nome del file.';
alter table public.letture_riscossione enable row level security;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'letture_riscossione' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.letture_riscossione for select using ((select ammesso()));
  end if;
end $$;
create index if not exists letture_riscossione_sottotipo_idx on public.letture_riscossione (sottotipo);
create index if not exists letture_riscossione_numero_idx on public.letture_riscossione (numero_atto);

-- ===== Funzioni di aiuto per questo lettore =====
create or replace function public.estrai_rx(x text, pat text, n integer)
returns text language sql immutable set search_path = '' as $$
  select (regexp_match(x, pat))[n];
$$;
revoke all on function public.estrai_rx(text, text, integer) from public, anon, authenticated;

-- numero documento di 20 cifre (a volte scritto con spazi o senza il «000» finale)
create or replace function public.numero_documento_riscossione(t text)
returns text language sql immutable set search_path = '' as $$
  select case
    when d is null or d = '' then null
    when length(d) = 17 then d || '000'
    when length(d) >= 20 then left(d, 20)
    else d end
  from (select regexp_replace(coalesce(t, ''), '[^0-9]', '', 'g') as d) q;
$$;
revoke all on function public.numero_documento_riscossione(text) from public, anon, authenticated;

-- ente scritto nel testo, ridotto a un nome semplice (il primo che compare)
create or replace function public.ente_da_testo(w text)
returns text language sql immutable set search_path = '' as $$
  select case
    when m is null then null
    when m ~* '^AMMINISTRAZIONE' or m ~* '^Agenzia delle Entrate' then 'Agenzia delle Entrate'
    when m ~* '^INPS' then 'INPS'
    when m ~* '^(INAIL|I\.N\.A\.I\.L)' then 'INAIL'
    when m ~* '^MULTIENTE' then 'Più enti'
    when m ~* '^Comune di' then 'Comune di ' || initcap(lower(substr(m, 11)))
    when m ~* '^Regione' then 'Regione Campania'
    when m ~* '^CAMERA DI' then 'Camera di Commercio'
    when m ~* '^Provincia di' then 'Provincia di ' || initcap(lower(substr(m, 14)))
    else initcap(lower(m)) end
  from (select (regexp_match(coalesce(w, ''), '(?i)(AMMINISTRAZIONE\M.{0,60}?FINANZIARIA|Agenzia delle Entrate|\mINPS\M|\mINAIL\M|I\.N\.A\.I\.L|MULTIENTE|Comune di [A-Za-z]+|Regione Campania|CAMERA DI\M.{0,40}?COMMERCIO|Ministero della Giustizia|Provincia di [A-Za-z]+|Prefettura)'))[1] as m) q;
$$;
revoke all on function public.ente_da_testo(text) from public, anon, authenticated;

-- campi attesi per ogni tipo di documento (se un tipo non è qui, basta riconoscerlo)
create or replace function public.campi_attesi_riscossione(s text)
returns text[] language sql immutable set search_path = '' as $$
  select string_to_array(case s
    when 'cartella_pagamento' then 'numero_atto,ente_creditore,importo_totale'
    when 'situazione_debitoria_portale' then 'numero_atto,data_notifica,importo_totale'
    when 'dettaglio_cartella' then 'numero_atto,data_notifica,importo_totale'
    when 'dettaglio_importi_portale' then 'numero_atto,ente_creditore,data_notifica,importo_totale,importo_residuo'
    when 'scheda_avviso_cartella_inps' then 'numero_atto,importo_totale,importo_residuo'
    when 'avviso_addebito_inps' then 'numero_atto,importo_totale,data_atto'
    when 'ricevuta_pagamento_ader' then 'numero_atto,data_atto,importo_totale'
    when 'pagamento_cbill_banca' then 'data_atto,importo_totale'
    when 'rateizzazione_modulo_pagamento' then 'numero_atto,codice_rateizzazione,numero_rate,scadenza'
    when 'rateizzazione_piano_ammortamento' then 'data_atto,numero_rate,importo_totale,scadenza'
    when 'rateizzazione_accoglimento' then 'codice_rateizzazione,data_atto,numero_rate,scadenza'
    when 'rateizzazione_istanza' then 'codice_rateizzazione,data_atto'
    when 'definizione_agevolata_comunicazione' then 'numero_atto,data_atto,importo_totale'
    when 'comunicazione_irregolarita' then 'numero_atto,importo_totale'
    when 'comunicazione_sgravio' then 'numero_atto,data_atto,anno'
    when 'comunicazione_54bis_iva' then 'numero_atto'
    when 'comunicazione_anomalia_liquidazioni_iva' then 'numero_atto,data_atto,anno'
    when 'attestazione_contributo_fondo_perduto' then 'numero_atto,data_atto'
    when 'intimazione_pagamento_ufficio' then 'numero_atto'
    when 'istanza_dilazione_inps' then 'numero_atto,data_atto'
    when 'accoglimento_rateazione_inps' then 'numero_atto,data_atto,numero_rate,importo_totale'
    when 'revoca_rateazione_inps' then 'numero_atto,data_atto'
    when 'piano_dilazione_inps' then 'anno,importo_totale,numero_rate'
    when 'sentenza_commissione_tributaria' then 'numero_atto,data_atto'
    when 'ricorso_tributario' then 'numero_atto'
    when 'ricevuta_deposito_ricorso' then 'numero_atto,data_atto'
    when 'atto_concessionario_locale' then 'ente_creditore'
    else '' end, ',');
$$;
revoke all on function public.campi_attesi_riscossione(text) from public, anon, authenticated;

-- ===== Il lettore =====
-- p_limite / p_offset servono per eseguire a blocchi; senza parametri legge tutto. Si può rilanciare quante volte si vuole.
create or replace function public.leggi_riscossione(p_limite integer default null, p_offset integer default 0)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_ids uuid[]; r record; v_letti integer := 0; v_tipo integer := 0; v_completi integer := 0;
begin
  select array_agg(id) into v_ids from (
    select d.id from public.documenti d
     where d.categoria in ('Riscossione e cartelle', 'Avvisi bonari e comunicazioni AdE', 'INPS - dilazioni')
       and exists (select 1 from public.documenti_testo t where t.documento_id = d.id and t.testo is not null)
     order by d.id offset p_offset limit coalesce(p_limite, 1000000)) q;

  with c as (
    select d.id, regexp_replace(t.testo, '\s+', ' ', 'g') as x
      from public.documenti d join public.documenti_testo t on t.documento_id = d.id
     where d.id = any(v_ids)
  ), c2 as (
    select id, x, public.tipo_riscossione_da_testo(x) as s from c
  ), e as (
    select c2.id, c2.x, c2.s,
      case c2.s
        when 'cartella_pagamento' then public.numero_documento_riscossione(public.estrai_rx(x, 'C ?ARTELLA DI PAG ?AM ?ENTO N\.? ?([0-9][0-9 /]{15,40}[0-9])'))
        when 'situazione_debitoria_portale' then public.estrai_rx(x, 'Dati documento (\d{17,20})')
        when 'dettaglio_cartella' then coalesce(public.estrai_rx(x, 'DETTAGLIO DELLA CARTELLA N\. ?(\d{17,20})'), public.estrai_rx(x, '(07120\d{15})'))
        when 'dettaglio_importi_portale' then public.estrai_rx(x, '^Dettaglio importi Documento (\d{17,20})')
        when 'scheda_avviso_cartella_inps' then public.estrai_rx(x, '^Avvisi e cartelle \| (\d{17,20})')
        when 'ricevuta_pagamento_ader' then coalesce(public.estrai_rx(x, 'Cartella/Avviso n\.: (\d{15,20})'), public.estrai_rx(x, 'Documento: (\d{15,20})'))
        when 'rateizzazione_modulo_pagamento' then public.estrai_rx(x, 'DOCUMENTO N\. (\d{15,20})')
        when 'avviso_addebito_inps' then coalesce(public.estrai_rx(x, 'AVVISO DI ADDEBITO N\. (\d{17,20})'), public.numero_documento_riscossione(public.estrai_rx(x, 'Numero dell.{0,3}atto ((?:\d+ ){4}\d+)')))
        when 'definizione_agevolata_comunicazione' then public.estrai_rx(x, 'Documento rif\. A[TP] - (\d{15,22})')
        when 'rateizzazione_istanza' then public.estrai_rx(x, '^Istanza numero: (\S+)')
        when 'comunicazione_irregolarita' then coalesce(public.estrai_rx(x, 'Comunicazione n\. (\d+)'), public.estrai_rx(x, 'COMUNICAZIONE N\. (\d+)'))
        when 'comunicazione_54bis_iva' then public.estrai_rx(x, 'Comunicazione 54-bis n\. (\d+)')
        when 'comunicazione_sgravio' then public.estrai_rx(x, 'provvedimento\*? (\S+)')
        when 'comunicazione_anomalia_liquidazioni_iva' then public.estrai_rx(x, 'Id\. comunicazione: (\S+)')
        when 'attestazione_contributo_fondo_perduto' then public.estrai_rx(x, 'Attestazione n\. (\d+)')
        when 'intimazione_pagamento_ufficio' then public.estrai_rx(x, 'Intimazione di pagamento n\. (\S+)')
        when 'istanza_dilazione_inps' then public.estrai_rx(x, 'Protocollo domanda: (INPS\.\S+)')
        when 'accoglimento_rateazione_inps' then public.estrai_rx(x, '^Rif: (INPS\.\S+)')
        when 'revoca_rateazione_inps' then public.estrai_rx(x, '^Rif: (INPS\.\S+)')
        when 'ricorso_tributario' then public.estrai_rx(x, 'CARTELLA DI PAGAMENTO (?:[NW]\.? ?)?(\d{17,20})')
        when 'ricevuta_deposito_ricorso' then public.estrai_rx(x, 'R\.G\.R\. (\S+ ?\d+/\d+)')
        when 'sentenza_commissione_tributaria' then public.estrai_rx(x, 'Numero: (\S+)')
        when 'pagamento_cbill_banca' then public.estrai_rx(x, 'Identificativo bolletta (\d+)')
      end as numero_atto,
      case c2.s
        when 'cartella_pagamento' then public.ente_da_testo(coalesce(public.estrai_rx(x, 'su incarico di:?(.{0,250})'), public.estrai_rx(x, 'ENTE CREDITORE SOMME DOVUTE (.{0,200})')))
        when 'situazione_debitoria_portale' then public.ente_da_testo(public.estrai_rx(x, 'Dati documento \d+(.{0,250})'))
        when 'dettaglio_cartella' then public.ente_da_testo(public.estrai_rx(x, 'Ente Creditore(.{0,250})'))
        when 'dettaglio_importi_portale' then public.ente_da_testo(public.estrai_rx(x, 'Ente creditore: (.{0,120}?) Data di notifica'))
        when 'ricevuta_pagamento_ader' then public.ente_da_testo(public.estrai_rx(x, 'Ente creditore: (.{0,80}?) Importo tributi'))
        when 'scheda_avviso_cartella_inps' then case when x ~ 'Dati INPS' then 'INPS' end
        when 'avviso_addebito_inps' then case when x ~ 'INPS' then 'INPS' end
        when 'atto_concessionario_locale' then public.ente_da_testo(left(x, 700))
        when 'pagamento_cbill_banca' then public.estrai_rx(x, 'Beneficiario (.{0,50}?) Intestato')
      end as ente_creditore,
      case c2.s
        when 'cartella_pagamento' then public.numero_da_testo_it(coalesce(
            public.estrai_rx(x, 'Totale da pagare entro 60 giorni dalla data di notifica euro ([\d.]+,\d\d)'),
            public.estrai_rx(x, 'euro ([\d.]+,\d\d) Totale da pagare'),
            public.estrai_rx(x, 'Entro 60 giorni ([\d.]+,\d\d) ([\d.]+,\d\d) ([\d.]+,\d\d)', 3)))
        when 'situazione_debitoria_portale' then public.numero_da_testo_it(public.estrai_rx(x, '(\d\d/\d\d/\d{4}) ([\d.]+,\d\d) ([\d.]+,\d\d) Sgravio', 2))
        when 'dettaglio_cartella' then public.numero_da_testo_it(coalesce(public.estrai_rx(x, '([\d.]+,\d\d) Carico ?affidato Data ?di ?notifica'), public.estrai_rx(x, 'Carico ?affidato ([\d.]+,\d\d)')))
        when 'dettaglio_importi_portale' then public.numero_da_testo_it(public.estrai_rx(x, 'Carico affidato ([\d.]+,\d\d)'))
        when 'scheda_avviso_cartella_inps' then public.numero_da_testo_it(public.estrai_rx(x, 'Iscritto ([\d.]+,\d\d)'))
        when 'ricevuta_pagamento_ader' then public.numero_da_testo_it(public.estrai_rx(x, 'Totale (?:Cartella/Avviso|pagamento): € ([\d.,]+\d)'))
        when 'pagamento_cbill_banca' then public.numero_da_testo_it(public.estrai_rx(x, 'Importo totale ([\d.]+,\d\d)'))
        when 'avviso_addebito_inps' then public.numero_da_testo_it(public.estrai_rx(x, 'comprensivo delle spese di notifica, di: € ([\d.]+,\d\d)'))
        when 'rateizzazione_piano_ammortamento' then public.numero_da_testo_it(public.estrai_rx(x, 'Importo complessivo rateizzato: € ([\d''.,]+\d)'))
        when 'definizione_agevolata_comunicazione' then public.numero_da_testo_it(public.estrai_rx(x, 'Debito da pagare per la definizione.{0,20}?([\d.]+,\d\d)'))
        when 'comunicazione_irregolarita' then public.numero_da_testo_it(coalesce(case when x ~ 'NON SONO PRESENTI IMPORTI A DEBITO' then '0' end, public.estrai_rx(x, 'versando la somma di euro ([\d.,]+\d)'), public.estrai_rx(x, 'TOTALE DELLE SOMME DOVUTE: ([\d.,]+\d)')))
        when 'piano_dilazione_inps' then public.numero_da_testo_it(public.estrai_rx(x, 'IMPORTO DA DILAZIONARE: ([\d.,]+\d)'))
        when 'accoglimento_rateazione_inps' then public.numero_da_testo_it(public.estrai_rx(x, 'TOTALE DEL DEBITO € ([\d.,]+\d)'))
      end as importo_totale,
      case c2.s
        when 'dettaglio_importi_portale' then public.numero_da_testo_it(public.estrai_rx(x, 'Residuo carico ([\d.]+,\d\d)'))
        when 'scheda_avviso_cartella_inps' then public.numero_da_testo_it(public.estrai_rx(x, 'Residuo (?:- )?([\d.]+,\d\d)'))
        when 'definizione_agevolata_comunicazione' then public.numero_da_testo_it(public.estrai_rx(x, 'Debito residuo alla data del \d\d/\d\d/\d{4} euro ([\d.]+,\d\d)'))
      end as importo_residuo,
      case c2.s
        when 'dettaglio_cartella' then public.data_da_testo_it(public.estrai_rx(x, 'Prodotto in data: (\d\d-\d\d-\d{4})'))
        when 'scheda_avviso_cartella_inps' then public.data_da_testo_it(public.estrai_rx(x, 'Data stato (\d\d/\d\d/\d{4})'))
        when 'ricevuta_pagamento_ader' then public.data_da_testo_it(coalesce(public.estrai_rx(x, 'Data/ora: (\d\d/\d\d/\d{4})'), public.estrai_rx(x, '(\d\d/\d\d/\d{4}) \d\d:\d\d:\d\d')))
        when 'pagamento_cbill_banca' then public.data_da_testo_it(public.estrai_rx(x, 'Data esecuzione (\d\d/\d\d/\d{4})'))
        when 'avviso_addebito_inps' then public.data_da_testo_it(public.estrai_rx(x, 'Formato il (\d{1,2} [a-z]+ \d{4})'))
        when 'rateizzazione_piano_ammortamento' then public.data_da_testo_it(public.estrai_rx(x, 'Dilazione di pagamento del (\d\d/\d\d/\d{4})'))
        when 'rateizzazione_modulo_pagamento' then public.data_da_testo_it(public.estrai_rx(x, 'identificativo \d+ del (\d\d/\d\d/\d{4})'))
        when 'rateizzazione_accoglimento' then coalesce(public.data_da_testo_it(public.estrai_rx(x, 'identificativo \d+ del (\d\d/\d\d/\d{4})')), public.data_da_testo_it(public.estrai_rx(x, 'protocollo n\. \d+ del (\d\d/\d\d/\d{4})')))
        when 'rateizzazione_istanza' then public.data_da_testo_it(coalesce(public.estrai_rx(x, 'Data presentazione: (\d{1,2}/\d{1,2}/\d{4})'), public.estrai_rx(x, '^Istanza numero: \S+ Data (\d{1,2}/\d{1,2}/\d{4})')))
        when 'definizione_agevolata_comunicazione' then public.data_da_testo_it(public.estrai_rx(x, 'Dichiarazione di adesione del (\d\d/\d\d/\d{4})'))
        when 'comunicazione_irregolarita' then public.data_da_testo_it(public.estrai_rx(x, 'DATA ELABORAZIONE: (\d\d-\d\d-\d{4})'))
        when 'comunicazione_sgravio' then public.data_da_testo_it(public.estrai_rx(x, 'in data (\d\d-\d\d-\d{4})'))
        when 'comunicazione_anomalia_liquidazioni_iva' then public.data_da_testo_it(public.estrai_rx(x, 'Roma, (\d\d-\d\d-\d{4})'))
        when 'attestazione_contributo_fondo_perduto' then public.data_da_testo_it(public.estrai_rx(x, 'Roma, (\d\d/\d\d/\d{4})'))
        when 'istanza_dilazione_inps' then public.data_da_testo_it(public.estrai_rx(x, 'Protocollo domanda: INPS\.\d+\.(\d\d/\d\d/\d{4})'))
        when 'accoglimento_rateazione_inps' then public.data_da_testo_it(public.estrai_rx(x, '^Rif: \S+ Data (\d\d/\d\d/\d{4})'))
        when 'revoca_rateazione_inps' then public.data_da_testo_it(public.estrai_rx(x, '^Rif: \S+ Data (\d\d/\d\d/\d{4})'))
        when 'ricevuta_deposito_ricorso' then public.data_da_testo_it(public.estrai_rx(x, 'depositato il (\d\d/\d\d/\d{4})'))
        when 'sentenza_commissione_tributaria' then public.data_da_testo_it(public.estrai_rx(x, 'Data: (\d\d\.\d\d\.\d{4})'))
      end as data_atto,
      case c2.s
        when 'situazione_debitoria_portale' then public.data_da_testo_it(public.estrai_rx(x, '(\d\d/\d\d/\d{4}) [\d.]+,\d\d [\d.]+,\d\d Sgravio'))
        when 'dettaglio_cartella' then public.data_da_testo_it(public.estrai_rx(x, 'Data ?di ?notifica (\d\d-\d\d-\d{4})'))
        when 'dettaglio_importi_portale' then public.data_da_testo_it(public.estrai_rx(x, 'Data di notifica: (\d\d/\d\d/\d{4})'))
      end as data_notifica,
      case c2.s
        when 'rateizzazione_modulo_pagamento' then public.data_da_testo_it(public.estrai_rx(x, 'in scadenza dal (\d\d/\d\d/\d{4})'))
        when 'rateizzazione_piano_ammortamento' then public.data_da_testo_it(public.estrai_rx(x, 'Prima Rata € [\d''.,]+ (\d\d/\d\d/\d{4})'))
        when 'rateizzazione_accoglimento' then public.data_da_testo_it(public.estrai_rx(x, 'a decorrere dal (\d\d/\d\d/\d{4})'))
        when 'accoglimento_rateazione_inps' then public.data_da_testo_it(public.estrai_rx(x, 'entro il (\d\d/\d\d/\d{4})'))
      end as scadenza,
      case c2.s
        when 'rateizzazione_modulo_pagamento' then public.estrai_rx(x, 'identificativo (\d+) del')
        when 'rateizzazione_accoglimento' then coalesce(public.estrai_rx(x, 'identificativo (\d+) del'), public.estrai_rx(x, 'protocollo n\. (\d+) del'))
        when 'rateizzazione_istanza' then public.estrai_rx(x, '^Istanza numero: (\S+)')
        when 'istanza_dilazione_inps' then public.estrai_rx(x, 'Protocollo domanda: (INPS\.\S+)')
        when 'accoglimento_rateazione_inps' then public.estrai_rx(x, '^Rif: (INPS\.\S+)')
        when 'revoca_rateazione_inps' then public.estrai_rx(x, '^Rif: (INPS\.\S+)')
      end as codice_rateizzazione,
      case c2.s
        when 'rateizzazione_modulo_pagamento' then public.estrai_rx(x, 'per un totale di (\d+) rate')::int
        when 'rateizzazione_piano_ammortamento' then public.estrai_rx(x, 'Numero rate accordato: (\d+)')::int
        when 'rateizzazione_accoglimento' then public.estrai_rx(x, 'in n\. (\d+) rate')::int
        when 'accoglimento_rateazione_inps' then public.estrai_rx(x, 'in (\d+) rate mensili')::int
        when 'piano_dilazione_inps' then public.estrai_rx(x, '\((\d+) RATE\)')::int
      end as numero_rate,
      case c2.s
        when 'comunicazione_irregolarita' then coalesce(public.estrai_rx(x, 'modello (?:REDDITI|IVA|IRAP|770)[A-Za-z'' ]{0,30}? ?(\d{4})'), public.estrai_rx(x, 'REDDITI [A-Za-z'' ]{0,30}(\d{4}) MODELLO'))::int
        when 'comunicazione_sgravio' then public.estrai_rx(x, 'Identificativo partita (\d{4})')::int
        when 'comunicazione_anomalia_liquidazioni_iva' then public.estrai_rx(x, 'Periodo d.imposta: (\d{4})')::int
        when 'piano_dilazione_inps' then public.estrai_rx(x, 'ANNO : (\d{4})')::int
      end as anno_esplicito,
      public.estrai_rx(x, '(?:Fisc\.?|fiscale|C\.F\.?|Partita IVA|P\.IVA)[^0-9]{0,30}(\d{11})(?!\d)') as codice_fiscale,
      case when c2.s = 'pagamento_cbill_banca' then public.estrai_rx(x, 'Intestato a ([A-Z ]+?) Filiale')
           when x ~ 'CERALDI GROUP' then 'CERALDI GROUP SRL' end as intestatario,
      case when c2.s = 'definizione_agevolata_comunicazione' then 'protocollo adesione ' || public.estrai_rx(x, 'prot\. (?:n\. )?(\S+)')
           when c2.s = 'cartella_pagamento' and x ~ 'C ARTELLA DI PAG' then 'testo scansionato con lettere staccate'
      end as note_lettura
    from c2
  ), f as (
    select e.*,
      coalesce(e.anno_esplicito, case when e.numero_atto ~ '^\d{20}$' and substr(e.numero_atto, 4, 4)::int between 1990 and 2035 then substr(e.numero_atto, 4, 4)::int end) as anno,
      case when e.s in ('cartella_pagamento','situazione_debitoria_portale','dettaglio_cartella','dettaglio_importi_portale','scheda_avviso_cartella_inps','ricevuta_pagamento_ader','rateizzazione_modulo_pagamento','rateizzazione_piano_ammortamento','rateizzazione_accoglimento','rateizzazione_istanza','definizione_agevolata_adesione','definizione_agevolata_comunicazione','definizione_agevolata_prospetto','controllo_documenti_rottamazioni','sospensione_legale','comunicazione_preventiva_iscrizione','richiesta_informazioni_ader','istanza_professionista_ader','indice_raccolta_cartelle','lista_documenti_non_pagati','prospetto_calcolo_interessi') then 'Agenzia delle entrate-Riscossione'
           when e.s in ('avviso_addebito_inps','istanza_dilazione_inps','accoglimento_rateazione_inps','revoca_rateazione_inps','piano_dilazione_inps','lista_ruoli_inps') then 'INPS'
           when e.s in ('richiesta_assistenza_civis','comunicazione_sgravio','comunicazione_54bis_iva','comunicazione_anomalia_liquidazioni_iva','attestazione_contributo_fondo_perduto','intimazione_pagamento_ufficio','comunicazione_irregolarita','consegna_comunicazione_telematica','elenco_richieste_assistenza','informativa_agenzia_entrate') then 'Agenzia delle Entrate'
           when e.s in ('ricorso_tributario','sentenza_commissione_tributaria','ricevuta_deposito_ricorso') then 'Commissione tributaria'
      end as ente_emittente
    from e
  ), g as (
    select f.*,
      array(select k from unnest(public.campi_attesi_riscossione(f.s)) k
             where case k when 'numero_atto' then f.numero_atto is null
                          when 'ente_creditore' then f.ente_creditore is null
                          when 'importo_totale' then f.importo_totale is null
                          when 'importo_residuo' then f.importo_residuo is null
                          when 'data_atto' then f.data_atto is null
                          when 'data_notifica' then f.data_notifica is null
                          when 'scadenza' then f.scadenza is null
                          when 'codice_rateizzazione' then f.codice_rateizzazione is null
                          when 'numero_rate' then f.numero_rate is null
                          when 'anno' then f.anno is null
                          else false end) as mancanti
    from f
  )
  insert into public.letture_riscossione as l
    (documento_id, sottotipo, ente_emittente, numero_atto, ente_creditore, anno, importo_totale, importo_residuo,
     data_atto, data_notifica, scadenza, codice_rateizzazione, numero_rate, intestatario, codice_fiscale,
     note_lettura, campi_mancanti, completo, letto_il)
  select g.id, g.s, g.ente_emittente, g.numero_atto, g.ente_creditore, g.anno, g.importo_totale, g.importo_residuo,
         g.data_atto, g.data_notifica, g.scadenza, g.codice_rateizzazione, g.numero_rate, g.intestatario, g.codice_fiscale,
         g.note_lettura, g.mancanti, (g.s is not null and cardinality(g.mancanti) = 0), now()
    from g
  on conflict (documento_id) do update set
    sottotipo = excluded.sottotipo, ente_emittente = excluded.ente_emittente, numero_atto = excluded.numero_atto,
    ente_creditore = excluded.ente_creditore, anno = excluded.anno, importo_totale = excluded.importo_totale,
    importo_residuo = excluded.importo_residuo, data_atto = excluded.data_atto, data_notifica = excluded.data_notifica,
    scadenza = excluded.scadenza, codice_rateizzazione = excluded.codice_rateizzazione, numero_rate = excluded.numero_rate,
    intestatario = excluded.intestatario, codice_fiscale = excluded.codice_fiscale, note_lettura = excluded.note_lettura,
    campi_mancanti = excluded.campi_mancanti, completo = excluded.completo, letto_il = excluded.letto_il;
  get diagnostics v_letti = row_count;

  for r in select documento_id, sottotipo from public.letture_riscossione
            where documento_id = any(v_ids) and sottotipo is not null loop
    perform public.imposta_sottotipo(r.documento_id, r.sottotipo);
    v_tipo := v_tipo + 1;
  end loop;
  select count(*) into v_completi from public.letture_riscossione where documento_id = any(v_ids) and completo;

  return jsonb_build_object('letti', v_letti, 'con_sottotipo', v_tipo, 'completi', v_completi);
end $$;
revoke all on function public.leggi_riscossione(integer, integer) from public, anon, authenticated;

comment on column public.letture_riscossione.importo_totale is 'Dipende dal tipo: cartella = totale da pagare entro 60 giorni; portale = da pagare; dettaglio cartella/importi = carico affidato; avviso addebito = importo totale; rateizzazioni = importo rateizzato/debito.';
comment on column public.letture_riscossione.anno is 'Anno scritto nel numero del documento (anno di emissione) oppure anno d''imposta/periodo per le comunicazioni AdE.';
