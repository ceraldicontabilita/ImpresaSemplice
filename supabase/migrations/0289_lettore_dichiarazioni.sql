-- 0289: LETTORE delle dichiarazioni fiscali, certificazioni uniche e dichiarazioni dei dipendenti. 17/11/2026.
-- Legge il TESTO dei PDF (documenti_testo), MAI il nome del file. Una riga per documento in «dichiarazioni_lette».
-- Le CU con piu persone nello stesso PDF (elenchi di 10-18 dipendenti) hanno anche una riga per persona in «cu_percipienti».
-- Non tocca dichiarazioni_770 e d770_quadri (770 gia caricati dalla funzione carica_770): i documenti 770 «scartati perche gia letti
-- da un altro file» sono solo riconosciuti (sottotipo), non riletti.
-- Per ogni documento chiama public.imposta_sottotipo (motivo -> «tipo riconosciuto dal contenuto: ...»).
-- Campo non trovato nel testo = NULL (non si inventa niente). Nessuna parola di cancellazione. Rieseguibile.

-- 1. funzioni di aiuto (le stesse del lettore verbali: create or replace, nessun conflitto)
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

-- periodi della comunicazione liquidazioni IVA (LIPE): M04 = mese 4, T2 = secondo trimestre
create or replace function public.ld_periodi(x text) returns text language sql immutable set search_path = '' as $$
  select coalesce(
    (select string_agg(case when length(replace(m[1], ' ', '')) = 1 then 'T' || replace(m[1], ' ', '') else 'M' || replace(m[1], ' ', '') end, ',')
       from regexp_matches(x, 'VP1 ([0-9] [0-9]|[0-9]) LIQUIDAZIONE', 'g') m),
    (select string_agg('M' || lpad(m[1], 2, '0'), ',') from regexp_matches(x, 'VP1 Mese:([0-9]+)', 'g') m),
    (select string_agg('T' || m[1], ',') from regexp_matches(x, 'VP1 Trimestre:([0-9]+)', 'g') m),
    (select string_agg('M' || lpad(m[1], 2, '0'), ',') from regexp_matches(x, '<Mese>([0-9]+)</Mese>', 'g') m),
    (select string_agg('T' || m[1], ',') from regexp_matches(x, '<Trimestre>([0-9]+)</Trimestre>', 'g') m))
$$;

-- 2. tabelle
create table if not exists public.dichiarazioni_lette (
  documento_id uuid primary key,
  sottotipo text,
  anno_imposta integer,
  periodo text,
  data_presentazione date,
  data_impegno date,
  protocollo text,
  cf_intestatario text,
  intestatario text,
  esito text,
  iva_da_versare numeric,
  iva_a_credito numeric,
  n_percipienti integer,
  completo boolean,
  letto_il timestamptz default now()
);
comment on table public.dichiarazioni_lette is 'Dichiarazioni fiscali, ricevute, LIPE, CU, dichiarazioni dei dipendenti lette dal CONTENUTO dei PDF (documenti_testo). Una riga per documento. Scritta da leggi_dichiarazioni().';
alter table public.dichiarazioni_lette enable row level security;

create table if not exists public.cu_percipienti (
  documento_id uuid not null,
  cf_percipiente text not null,
  nome text,
  anno_cu integer,
  anno_imposta integer,
  reddito_lavoro_dipendente numeric,
  ritenute_irpef numeric,
  imponibile_inps numeric,
  contributi_inps numeric,
  letto_il timestamptz default now(),
  primary key (documento_id, cf_percipiente)
);
comment on table public.cu_percipienti is 'Una riga per persona dentro le Certificazioni Uniche (anche quando un PDF ne contiene molte). Letta dal contenuto. Scritta da leggi_dichiarazioni().';
alter table public.cu_percipienti enable row level security;

do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'dichiarazioni_lette' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.dichiarazioni_lette for select to authenticated using ((select public.ammesso()));
  end if;
  if not exists (select 1 from pg_policies where tablename = 'cu_percipienti' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.cu_percipienti for select to authenticated using ((select public.ammesso()));
  end if;
end $$;
create index if not exists cu_percipienti_cf_idx on public.cu_percipienti (cf_percipiente);

-- 3. il lettore
-- legge un blocco di documenti (p_da = quanti saltare, p_n = quanti leggere, in ordine di id): serve per non andare in timeout
-- Nota: CU = una riga per persona (anche nei PDF con molte persone); ogni pagina della CU comincia con «Codice fiscale del percipiente <CF>».
-- Le categorie di questo lettore sono solo sue: il sottotipo si scrive sempre sul documento.
create or replace function public.leggi_dichiarazioni_blocco(p_da integer, p_n integer) returns integer
language plpgsql security definer set search_path = '' as $f$
declare n integer; v_ids uuid[];
begin
  v_ids := array(select d.id from public.documenti d
                  where d.categoria in ('Dichiarazioni fiscali', 'Personale - certificazioni uniche', 'Personale - dichiarazioni dei dipendenti')
                  order by d.id offset p_da limit p_n);
  with b as materialized (
    select d.id, d.tipo, regexp_replace(t.testo, '\s+', ' ', 'g') x
    from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where d.id = any(v_ids)
  ),
  c as (
    select id, tipo, x,
      case
        when tipo = 'dichiarazione_770' then 'modello 770: quadro già letto da un altro file'
        when x ~ 'urn:www\.agenziaentrate\.gov\.it:specificheTecniche:sco:ivp' then 'LIPE: file XML della comunicazione liquidazioni IVA'
        when x ~ '^Comunicazione iva Frontespizio' then 'LIPE: dati della comunicazione liquidazioni IVA (testo)'
        when left(x, 700) ~ 'COMUNICAZIONE LIQUIDAZIONI PERIODICHE IVA' then 'LIPE: comunicazione liquidazioni periodiche IVA (modello)'
        when x ~ 'Dati RIEPILOGATIVI della RICEVUTA' and x ~ 'COMUNICAZIONE ANNUALE DATI IVA' then 'ricevuta della comunicazione annuale dati IVA'
        when x ~ 'COMUNICAZIONE DI AVVENUTO RICEVIMENTO' and x ~ 'CERTIFICAZIONE UNICA' then 'ricevuta di presentazione telematica: Certificazione Unica'
        when x ~ 'COMUNICAZIONE DI AVVENUTO RICEVIMENTO' and x ~ 'MODELLO DI DICHIARAZIONE IRAP|IRAP [0-9]{4} SERVIZIO' then 'ricevuta di presentazione telematica: IRAP'
        when x ~ 'COMUNICAZIONE DI AVVENUTO RICEVIMENTO' and x ~ 'UNICO [0-9]{4}' then 'ricevuta di presentazione telematica: UNICO'
        when x ~ 'COMUNICAZIONE DI AVVENUTO RICEVIMENTO' then 'ricevuta di presentazione telematica: altra comunicazione'
        when x ~ '^Ti trovi in: Conferma ricezione' then 'conferma di ricezione dell''invio telematico (Entratel)'
        when x ~ 'CERTIFICAZIONE DI CUI ALL.{0,3}ART' and x !~ 'Codice fiscale del percipiente' then 'certificazione unica (CU): pagina del datore di lavoro (senza dati della persona)'
        when x ~ 'CERTIFICAZIONE DI CUI ALL.{0,3}ART|Codice fiscale del percipiente' then 'certificazione unica (CU): lavoro dipendente'
        when x ~ 'Si certifica di aver corrisposto nell.anno' then 'certificazione dei redditi corrisposti (lavoro autonomo)'
        when x ~ '^DICHIARAZIONE IMPOSTA SUL REDDITO DELLE PERSONE FISICHE' then 'dichiarazione del dipendente: detrazioni e dati fiscali (art. 23 DPR 600/73)'
        when x ~ 'SPETTANZE LAVORATIVE' then 'verbale di saldo delle spettanze del dipendente'
        when x ~ 'MERGEFIELD' and x ~* 'richiesta ferie' then 'modulo in bianco: richiesta ferie'
        when x ~ 'DATI RICALCOLATI Modello|DATI DICHIARATI Modello [A-Z]{2}[0-9]{2}U|MODELLO ISA Codice' or x ~ 'Indici s ?intetici di affidabilit' then 'ISA: indici sintetici di affidabilità fiscale'
        when x ~ 'DAGLI STUDI DI SETTORE|STUDI DI SETTORE' then 'studi di settore'
        when x ~ 'Riepilogo istanza' and x ~ 'fondo perduto' then 'istanza di contributo a fondo perduto: riepilogo'
        when x ~ 'Ufficio Controllo dichiarazioni' then 'comunicazione dell''Agenzia Entrate: controllo della dichiarazione'
        when x ~ 'RIEPILOGO DEDUZIONI IRAP' then 'prospetto interno: deduzioni IRAP'
        when x ~ 'AUTORIZZAZIONE ALLA FRUIZIONE DEL CREDITO D.IMPOSTA' then 'autorizzazione al credito d''imposta (Mezzogiorno)'
        when x ~ '^Modello 770' then 'modello 770: prospetto della dichiarazione'
        when x ~ '^Data: [0-9/]+ - Ore: [0-9:]+ - Utente' and x ~ 'MODELLO 730' then 'dichiarazione 730 (copia dal cassetto fiscale)'
        when x ~ '^Data: [0-9/]+ - Ore: [0-9:]+ - Utente' and left(x, 900) ~ 'MODELLO IVA' then 'dichiarazione IVA annuale (copia dal cassetto fiscale)'
        when x ~ '^Data: [0-9/]+ - Ore: [0-9:]+ - Utente' and (left(x, 1500) ~ 'SOCIETÀ DI CAPITALI|REDDITI|Redditi' or x ~ 'QUADRO R[FNSX]\M') then 'dichiarazione Redditi/UNICO società di capitali (copia dal cassetto fiscale)'
        when x ~ '^Data: [0-9/]+ - Ore: [0-9:]+ - Utente' and x ~ 'QUADRO I[CRQS]\M' then 'dichiarazione IRAP (copia dal cassetto fiscale)'
        when x ~ '^Data: [0-9/]+ - Ore: [0-9:]+ - Utente' and (x ~ 'QUADRO S[TVXSQ]\M|SEMPLIFICATO|[0-9]{4} Anno [0-9]{4}') then 'modello 770 (copia dal cassetto fiscale)'
        when x ~ '^Data: [0-9/]+ - Ore: [0-9:]+ - Utente' then 'dichiarazione (copia dal cassetto fiscale): tipo da verificare'
        when x ~ 'Dati RIEPILOGATIVI della RICEVUTA' then 'ricevuta dei dati riepilogativi: modello ' || coalesce(substring(x from 'Modello (.{2,70}?) n\.[0-9]+ - '), 'altro')
        when x ~ '^770/[0-9]{4}' then 'esito del controllo automatizzato del modello 770 (comunicazione)'
        when x ~ 'Crediti d.im ?posta - artt\. 120 e 125' then 'comunicazione del credito d''imposta (adeguamento ambienti di lavoro)'
        when x ~ '^DELEGA ISTANZA CONTRIBUTO A FONDO PERDUTO' then 'delega: istanza di contributo a fondo perduto'
        when x ~ 'Modello Società di Capitali IL SOTTOSCRITTO' then 'delega o impegno alla presentazione (modello società di capitali)'
        when x ~ '^Credito/Debito' and x ~ 'IRES' then 'prospetto di calcolo IRES (ravvedimento)'
        when x ~ '^X X [0-9] [0-9] [0-9]' and x ~ 'genzia ntrate' then 'frontespizio di dichiarazione (modello)'
        when x ~ 'Fatture elettroniche e altri dati IVA' and x ~ 'Liquidazioni periodiche' then 'portale Fatture e Corrispettivi: liquidazioni periodiche IVA (schermata)'
        when x ~ 'Istituto Comprensivo' then 'comunicazione dell''istituto scolastico (dipendente)'
        when x ~ 'INDENNITA. TREDICESIMA MENSILIT' then 'dichiarazione sostitutiva: indennità tredicesima (L. 143/2024)'
        when x ~ 'Certificato di malattia telematico' then 'certificato di malattia (copia per il lavoratore)'
        when x ~ '^Dichiarazione di veridicità' then 'modulo in bianco: dichiarazione di veridicità'
        when x ~ '^DICHIARAZIONE SOSTITUTIVA DI CERTIFICAZIONE' then 'modulo: dichiarazione sostitutiva di certificazione'
        when x ~ 'MODELLO INFORMATIVA PRIVACY' then 'informativa privacy (dipendenti)'
        when x ~* 'indennità una tantum 150 euro' then 'dichiarazione: indennità una tantum 150 euro (DL 144/2022)'
        when x ~ '^Lettera di Manleva' then 'lettera di manleva (consegna cedolino e CU)'
        when x ~ 'Mod\. ANF/DIP' then 'domanda assegno per il nucleo familiare (ANF/DIP)'
        when x ~ '^MODULO RICHIESTA ANTICIPAZIONE STIPENDIO' then 'modulo: richiesta anticipazione stipendio'
        when x ~ 'Richiesta stipendio mese di' then 'lettera tipo: richiesta stipendio non corrisposto'
        when x ~ 'Riservato alla Banca o alla Poste italiane|^Periodo d.imposta [0-9]{4} Informativa|^MODELLO IVA [0-9]{4}' then 'dichiarazione su modello (stampa dell''intero modello)'
      end sott
    from b
  ),
  e as (
    select id, sott, x,
      coalesce(
        substring(x from 'Periodo d.imposta ([0-9]{4})'),
        substring(x from 'PERIODO D.IMPOSTA ([0-9]{4})'),
        substring(x from 'presentato per l.anno d.imposta ([0-9]{4})'),
        substring(x from 'Anno imposta:([0-9]{4})'),
        substring(x from '<AnnoImposta>([0-9]{4})<'),
        replace(substring(x from 'Anno di imposta ((?:[0-9] ){3}[0-9])'), ' ', ''),
        substring(x from 'del [0-9/]+ (?:[A-Z]+ )?[0-9]{4} Anno ([0-9]{4})'),
        substring(x from 'MODELLO 730/[0-9]{4} Redditi ([0-9]{4})'),
        substring(x from 'PERIODO D.IMPOSTA DAL 01/01/([0-9]{4})'),
        substring(x from 'Si certifica di aver corrisposto nell.anno: ([0-9]{4})'),
        substring(x from 'RELATIVA ALL.ANNO ([0-9]{4})'),
        substring(x from 'dichiarazione: [0-9]+ - [0-9]+ del [0-9/]+ Anno ([0-9]{4})'),
        (select (m[1]::int - 1)::text from regexp_match(x, 'UNICA ?([0-9]{4})') m),
        (select (m[1]::int - 1)::text from regexp_match(x, '^770/([0-9]{4})') m),
        (select (m[1]::int - 1)::text from regexp_match(x, 'MODELLO DI DICHIARAZIONE (?:IRAP|UNICO) ([0-9]{4})') m),
        (select (m[1]::int - 1)::text from regexp_match(x, 'CERTIFICAZIONE UNICA ([0-9]{4})') m),
        (select (m[1]::int - 1)::text from regexp_match(x, 'Modello Dichiarazione REDDITI [A-Z]{2}([0-9]{4})') m),
        substring(x from 'QUADRO [A-Z]{2} ([0-9]{4})'),
        (select (m[1]::int - 1)::text from regexp_match(x, 'MODELLO IVA ([0-9]{4})') m),
        (select (m[1]::int - 1)::text from regexp_match(x, 'SEMPLIFICATO ([0-9]{4})') m),
        (select (m[1]::int - 1)::text from regexp_match(x, 'SOCIETÀ DI CAPITALI ([0-9]{4})') m)
      )::int anno_imposta,
      public.ld_periodi(x) periodo,
      public.lv_data(coalesce(
        substring(x from 'Identificativo dichiarazione: [0-9]+ - [0-9]+ del ([0-9]{1,2}/[0-9]{1,2}/[0-9]{4})'),
        substring(x from 'Modello [^.]{2,70} n\.[0-9]+ - [0-9]+ del ([0-9]{1,2}/[0-9]{1,2}/[0-9]{4})'),
        substring(x from 'Dichiarazione n\. [0-9]+ - [0-9]+ del ([0-9]{1,2}/[0-9]{1,2}/[0-9]{4})'),
        substring(x from 'presentata il ([0-9]{1,2}/[0-9]{1,2}/[0-9]{4})'),
        substring(x from 'DATA DI TRASMISSIONE ([0-9]{1,2}/[0-9]{1,2}/[0-9]{4})'),
        substring(x from 'in data ([0-9]{1,2}/[0-9]{1,2}/[0-9]{4}) alle ore'))) data_presentazione,
      (select make_date(m[3]::int, m[2]::int, m[1]::int) from regexp_match(x, 'DELL.INCARICATO ([0-9]{2}) ([0-9]{2}) ([0-9]{4})') m where m is not null
         union all select make_date(m[3]::int, m[2]::int, m[1]::int) from regexp_match(x, 'Data dell.impegno:([0-9]{2}) ([0-9]{2}) ([0-9]{4})') m where m is not null
         limit 1) data_impegno,
      coalesce(
        substring(x from 'Identificativo dichiarazione: ([0-9]+ - [0-9]+)'),
        substring(x from 'Modello [^.]{2,70} n\.([0-9]+ - [0-9]+)'),
        substring(x from 'COMUNICAZIONE N\. ([0-9]{10,})'),
        substring(x from 'Dichiarazione n\. ([0-9]+ - [0-9]+)'),
        substring(x from 'PROTOCOLLO N\. ([0-9]+ ?- ?[0-9]+)'),
        substring(x from 'PROTOCOLLO N\. ([0-9]{15,})'),
        substring(x from 'Protocollo ([0-9]{15,})'),
        substring(x from 'protocollato con il numero ([0-9]{15,})'),
        substring(x from 'Richiesta acquisita con identificativo: ([0-9]{15,})')) protocollo,
      coalesce(
        substring(x from 'Soggetto: .{0,80}? \( ?([0-9A-Z]{11,16}) ?\)'),
        substring(x from 'del contribuente ([0-9]{11}) -'),
        replace(substring(x from 'CODICE FISCALE ((?:[0-9] ){10}[0-9])'), ' ', ''),
        substring(x from '<CodiceFiscale>([0-9]{11})<'),
        substring(x from 'Codice fiscale:([0-9]{11});'),
        substring(x from 'Codice fiscale : ([0-9]{11})'),
        substring(x from 'Codice Fiscale ([0-9]{11}) Codice Attività'),
        substring(x from 'Cod\.Fiscale: ([0-9]{11})'),
        substring(x from 'contribuente richiedente: ([0-9]{11})'),
        substring(x from '([A-Z]{6}[0-9]{2}[A-Z][0-9]{2}[A-Z][0-9]{3}[A-Z])')) cf_intestatario,
      coalesce(
        substring(x from 'Soggetto: (.{3,60}?) \('),
        substring(x from 'del contribuente [0-9]{11} - (.{3,50}?) Modello'),
        substring(x from 'Denominazione : (.{3,50}?) Codice fiscale'),
        substring(x from 'Io sottoscritto (.{3,40}?) Posizione'),
        substring(x from 'Sostituto d.imposta: (.{3,40}?) P?a?g?i?n?a? ?[0-9]? ?Indirizzo')) intestatario,
      case
        when x ~ 'ACCOLTE [0-9]+ SCARTATE 0\M' then 'accolta'
        when x ~ 'ACCOLTE 0 SCARTATE [0-9]+' then 'scartata'
        when x ~ 'ACCOLTE [0-9]+ SCARTATE [0-9]+' then 'in parte scartata'
        when x ~ 'COMUNICAZIONE DI AVVENUTO RICEVIMENTO|Conferma ricezione|Dati RIEPILOGATIVI della RICEVUTA' then 'ricevuta (avvenuto ricevimento)'
      end esito,
      coalesce(
        (select sum(public.lv_importo(m[1])) from regexp_matches(x, 'VP14 IVA da versare:([0-9.,]+)', 'g') m),
        (select sum(public.lv_importo(m[1])) from regexp_matches(x, '<ImportoDaVersare>([0-9,]+)<', 'g') m),
        public.lv_importo(substring(x from 'CD0*6 IVA DOVUTA ([0-9.,]+)'))) iva_da_versare,
      coalesce(
        (select sum(public.lv_importo(m[1])) from regexp_matches(x, 'VP14 IVA a credito:([0-9.,]+)', 'g') m),
        (select sum(public.lv_importo(m[1])) from regexp_matches(x, '<ImportoACredito>([0-9,]+)<', 'g') m),
        public.lv_importo(substring(x from 'CD0*6 IVA A CREDITO ([0-9.,]+)'))) iva_a_credito,
      (select count(distinct m[1]) from regexp_matches(x, 'Codice fiscale del percipiente\s+([A-Z0-9]{16})', 'g') m)::int n_percipienti
    from c
  )
  insert into public.dichiarazioni_lette (documento_id, sottotipo, anno_imposta, periodo, data_presentazione, data_impegno, protocollo,
      cf_intestatario, intestatario, esito, iva_da_versare, iva_a_credito, n_percipienti, completo, letto_il)
  select id, sott, anno_imposta, periodo, data_presentazione, data_impegno, protocollo, cf_intestatario, intestatario, esito,
      iva_da_versare, iva_a_credito, case when sott like 'certificazione unica%' then n_percipienti end,
      case
        when sott is null then false
        when sott like 'LIPE%' then anno_imposta is not null and periodo is not null and cf_intestatario is not null
        when sott like 'ricevuta della comunicazione annuale%' then anno_imposta is not null and protocollo is not null and data_presentazione is not null and iva_da_versare is not null
        when sott like 'ricevuta di presentazione%' then protocollo is not null and data_presentazione is not null
        when sott like 'conferma di ricezione%' then protocollo is not null and data_presentazione is not null
        when sott like 'certificazione unica (CU): pagina del datore%' then anno_imposta is not null
        when sott like 'certificazione unica%' then anno_imposta is not null and n_percipienti > 0
        when sott like 'modello 770: quadro già letto%' then true
        when sott like 'dichiarazione%(copia dal cassetto fiscale)' or sott like 'modello 770 (copia%' then anno_imposta is not null and protocollo is not null and data_presentazione is not null
        when sott like 'ricevuta dei dati riepilogativi%' then anno_imposta is not null and protocollo is not null and data_presentazione is not null
        when sott like 'esito del controllo%' then protocollo is not null
        when sott like 'ISA%' then anno_imposta is not null and protocollo is not null
        when sott like 'certificazione dei redditi%' then anno_imposta is not null
        when sott like 'dichiarazione del dipendente%' then cf_intestatario is not null
        else true
      end, now()
  from e
  on conflict (documento_id) do update set
    sottotipo = excluded.sottotipo, anno_imposta = excluded.anno_imposta, periodo = excluded.periodo,
    data_presentazione = excluded.data_presentazione, data_impegno = excluded.data_impegno, protocollo = excluded.protocollo,
    cf_intestatario = excluded.cf_intestatario, intestatario = excluded.intestatario, esito = excluded.esito,
    iva_da_versare = excluded.iva_da_versare, iva_a_credito = excluded.iva_a_credito, n_percipienti = excluded.n_percipienti,
    completo = excluded.completo, letto_il = excluded.letto_il;
  get diagnostics n = row_count;

  insert into public.cu_percipienti (documento_id, cf_percipiente, nome, anno_cu, anno_imposta, reddito_lavoro_dipendente, ritenute_irpef, imponibile_inps, contributi_inps)
  with b as materialized (
    select d.id, regexp_replace(t.testo, '\s+', ' ', 'g') x
    from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where d.id = any(v_ids) and d.categoria = 'Personale - certificazioni uniche' and t.testo ~ 'Codice fiscale del percipiente'
  ),
  s as (
    select b.id, b.x, substr(u.seg, 1, 16) cf, substr(u.seg, 17) seg
    from b, regexp_split_to_table(b.x, 'Codice fiscale del percipiente ') with ordinality as u(seg, ord)
    where u.ord > 1 and substr(u.seg, 1, 16) ~ '^[A-Z0-9]{16}$'
  )
  select id, cf,
    (select regexp_replace(substring(x from cf || ' ([A-Z][A-Z''’]+(?: [A-Z][A-Z''’]+){1,3})(?= PERCETTORE| DELLE SOMME| Provincia| Sesso| Categorie| ALTRO| Casi| [0-9])'), '( (PERCETTORE|DELLE|SOMME|ALTRO|PENSIONATO|O))+$', '')) nome,
    (select m[1]::int from regexp_match(x, 'UNICA ?([0-9]{4})') m) anno_cu,
    (select m[1]::int - 1 from regexp_match(x, 'UNICA ?([0-9]{4})') m) anno_imposta,
    max(public.lv_importo(coalesce(substring(seg from 'DATI FISCALI.{0,250}?1 2 3 4 (?:DATI PER LA )?([0-9.]+,[0-9]{2})')))) reddito,
    max(public.lv_importo(coalesce(
      substring(seg from 'Ritenute Irpef (?:[0-9]{2} ){2,6}([0-9.]+,[0-9]{2})'),
      substring(seg from '(?:21 22 2[0-9] 2[0-9]) ([0-9.]+,[0-9]{2})')))) ritenute,
    max(public.lv_importo(substring(seg from 'PREVIDENZIALI.{0,250}?1 2 3 4 5 6 (?:[0-9]{10} )?(?:X )?([0-9.]+,[0-9]{2}) [0-9.]+,[0-9]{2}'))) imponibile,
    max(public.lv_importo(substring(seg from 'PREVIDENZIALI.{0,250}?1 2 3 4 5 6 (?:[0-9]{10} )?(?:X )?[0-9.]+,[0-9]{2} ([0-9.]+,[0-9]{2})'))) contributi
  from s
  group by id, cf, x
  on conflict (documento_id, cf_percipiente) do update set
    nome = excluded.nome, anno_cu = excluded.anno_cu, anno_imposta = excluded.anno_imposta,
    reddito_lavoro_dipendente = excluded.reddito_lavoro_dipendente, ritenute_irpef = excluded.ritenute_irpef,
    imponibile_inps = excluded.imponibile_inps, contributi_inps = excluded.contributi_inps, letto_il = now();

  perform public.imposta_sottotipo(v.documento_id, v.sottotipo)
    from public.dichiarazioni_lette v join public.documenti d on d.id = v.documento_id
   where v.documento_id = any(v_ids) and v.sottotipo is not null;
  return n;
end $f$;
revoke all on function public.leggi_dichiarazioni_blocco(integer, integer) from public, anon, authenticated;

-- legge tutti i documenti pertinenti, a blocchi di 50
create or replace function public.leggi_dichiarazioni() returns integer
language plpgsql security definer set search_path = '' as $f$
declare tot integer := 0; da integer := 0; k integer;
begin
  loop
    k := public.leggi_dichiarazioni_blocco(da, 50);
    exit when k = 0;
    tot := tot + k; da := da + 50;
  end loop;
  return tot;
end $f$;
revoke all on function public.leggi_dichiarazioni() from public, anon, authenticated;
