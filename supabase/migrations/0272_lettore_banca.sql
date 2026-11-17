-- 0272: lettore dei documenti di banca (bonifici, ricevute, distinte, dettagli movimento, avvisi di operazione), 17/11/2026.
-- Si legge SOLO il contenuto (documenti_testo), mai il nome del file. Una riga per documento in banca_documenti_letti.
-- Il lettore non inventa: dato non trovato = vuoto. «completo» = direzione, data e importo letti.
-- Nota: i documenti con più operazioni (liste movimenti, ricevute del socio con più righe) hanno solo il sottotipo e la prima operazione.
-- Solo create / insert. Nessuna parola di cancellazione.

create table if not exists public.banca_documenti_letti (
  documento_id uuid primary key,
  sottotipo text not null,
  banca text,
  direzione text,                 -- uscita | entrata | altro
  data_operazione date,
  data_valuta date,
  importo numeric(14,2),
  commissioni numeric(14,2),
  controparte text,
  iban_controparte text,
  causale text,
  riferimento text,               -- MB..., CRO/TRN, identificativo distinta
  conto text,                     -- ultime cifre del conto addebitato/accreditato
  completo boolean not null default false,
  letto_il timestamptz not null default now()
);
alter table public.banca_documenti_letti enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='banca_documenti_letti' and policyname='lettura_ammessi') then
    create policy lettura_ammessi on public.banca_documenti_letti for select to authenticated using ((select public.ammesso()));
  end if;
end $$;

create or replace function public._num_it(t text) returns numeric language sql immutable set search_path = '' as $$
  select case when t is null then null when t like '%,%' then replace(replace(t, '.', ''), ',', '.')::numeric else t::numeric end
$$;

create or replace function public.leggi_banca(p_limite integer default 100000)
returns table (sottotipo text, n bigint, completi bigint)
language plpgsql security definer set search_path = '' as $f$
declare v_n integer;
begin
  with src as (
    select d.id, regexp_replace(t.testo, '\s+', ' ', 'g') x
    from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where d.categoria in ('Banca - bonifici e contabili', 'Banca - liste movimenti', 'Banca - conto anticipi')
    limit p_limite
  ), k as (
    select id, x,
      case
        when left(x, 90) ~ 'UFFICIO SERVIZI VARI' then 'addebito_servizi_vari'
        when x ~ '^(BONIFICO:? )?RICEVUTA PER (ORDINANTE|BENEFICIARIO)' or x ~ '^DATA \d\d/\d\d/\d{4} RIF\. INTERNO' then 'ricevuta_bonifico_banco_bpm'
        when x ~ '^Bonifico Singolo' then 'bonifico_online'
        when x ~ '^Dettaglio Esito Pagamento' then 'esito_pagamento_stipendio'
        when x ~ '^Distinta Stipendi' then 'distinta_stipendi'
        when x ~ '^Bollettino Postale' then 'bollettino_postale'
        when x ~ '^(Gestione Finanziaria )?Dettaglio movimento' then 'dettaglio_movimento'
        when x ~ '^Dettaglio disposizione: Bonifico' then 'dettaglio_disposizione_bonifico'
        when x ~ '^Elenco Disposizioni Bonifico' then 'elenco_disposizioni_bonifico'
        when x ~ '^Copia di conservazione . notifica banc' then 'copia_notifica_bonifico'
        when x ~ '^(IL RESPONSABILE )?COD\. DIPENDENZA DEL C/C' then 'avviso_operazione_banca'
        when x ~ 'RICEVUTA Milano, \d\d/\d\d/\d{4} Vi informiamo' then 'ricevuta_operazione_conto_socio'
        when x ~ '^Lista Movimenti C/C|^Saldo e movimenti C/C|^Stampa Estratto Conto|^Ragione Sociale;Data contabile|^Data di riferimento Del conto|Evidenza postergate' then 'lista_movimenti'
        when x ~ '^## FOGLIO' then 'foglio_excel_registro'
        when x ~ '^MOVIMENTI CONTI ANTICIPI' then 'movimenti_conto_anticipi'
        when x ~ 'RICEVUTA PER (ORDINANTE|BENEFICIARIO)' then 'ricevuta_bonifico_banco_bpm'
        when x ~ 'Esiti Pagamenti|Stato Addebitata' then 'elenco_esiti_pagamento'
      end st
    from src
  ), n as (
    select id, st, x,
      to_date(coalesce(substring(x from '\mDATA (\d\d/\d\d/\d{4})'), substring(x from '^(\d\d/\d\d/\d{4})')), 'DD/MM/YYYY') d_ric,
      (replace(replace(substring(x from 'EUR\s*(\d{1,3}(?:\.\d{3})*,\d\d)'), '.', ''), ',', '.'))::numeric imp_ric
    from k where st is not null
  ), r as (
    select n.id, n.st,
      case n.st
        when 'ricevuta_bonifico_banco_bpm' then 'Banco BPM'
        when 'addebito_servizi_vari' then 'Banco BPM'
        when 'avviso_operazione_banca' then 'Banco BPM'
        when 'ricevuta_operazione_conto_socio' then 'Banco BPM'
        else case when n.x ~ 'BANCO BPM' then 'Banco BPM' when n.x ~ 'POSTE' then 'Poste' else null end
      end banca,
      case
        when n.st = 'ricevuta_bonifico_banco_bpm' then case when n.x ~ 'PER BENEFICIARIO|A VOSTRO CREDITO' then 'entrata' when n.x ~ 'PER ORDINANTE|A VOSTRO DEBITO' then 'uscita' else null end
        when n.st = 'addebito_servizi_vari' then case when n.x ~* 'a vostro debito|debito registriamo|registriamo a vostro debito' then 'uscita' when n.x ~* 'a vostro credito' then 'entrata' else null end
        when n.st in ('bonifico_online','esito_pagamento_stipendio','distinta_stipendi','bollettino_postale','dettaglio_disposizione_bonifico','elenco_disposizioni_bonifico','copia_notifica_bonifico') then 'uscita'
        when n.st = 'dettaglio_movimento' then case when substring(n.x from 'Importo: (-?[\d.,]+)') like '-%' then 'uscita' else 'entrata' end
        when n.st = 'avviso_operazione_banca' then case when n.x ~ 'TOTALE A CREDITO' then 'entrata' when n.x ~ 'TOTALE A DEBITO' then 'uscita' else null end
        when n.st = 'ricevuta_operazione_conto_socio' then case when substring(n.x from 'VALUTA DESCRIZIONE (-?[\d.,]+)') like '-%' then 'uscita' else 'entrata' end
        else null end direzione,
      case n.st
        when 'ricevuta_bonifico_banco_bpm' then n.d_ric
        when 'addebito_servizi_vari' then n.d_ric
        when 'bonifico_online' then to_date(substring(n.x from 'Data esecuzione:? (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY')
        when 'esito_pagamento_stipendio' then to_date(substring(n.x from 'Data esecuzione:? (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY')
        when 'distinta_stipendi' then to_date(substring(n.x from 'Data esecuzione:? (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY')
        when 'bollettino_postale' then to_date(substring(n.x from 'Data esecuzione Stato [A-Za-z -]+ (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY')
        when 'dettaglio_movimento' then to_date(substring(n.x from 'Data contabile: (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY')
        when 'dettaglio_disposizione_bonifico' then to_date(substring(n.x from 'Data esecuzione (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY')
        when 'elenco_disposizioni_bonifico' then to_date(substring(n.x from 'Data esecuzione (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY')
        when 'copia_notifica_bonifico' then to_date(substring(n.x from 'Data operazione indicata (\d{4}-\d\d-\d\d)'), 'YYYY-MM-DD')
        when 'avviso_operazione_banca' then to_date(substring(n.x from 'OPERATORE [A-Z ]+? (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY')
        when 'ricevuta_operazione_conto_socio' then to_date(substring(n.x from 'RICEVUTA Milano, (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY')
      end data_op,
      case n.st
        when 'ricevuta_bonifico_banco_bpm' then to_date(substring(n.x from 'DATA VALUTA (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY')
        when 'dettaglio_movimento' then to_date(substring(n.x from 'Data valuta: (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY')
        when 'dettaglio_disposizione_bonifico' then to_date(substring(n.x from 'Data Valuta Beneficiario (\d\d/\d\d/\d{4})'), 'DD/MM/YYYY')
      end data_val,
      (case when n.st is null then null else public._num_it(case n.st
        when 'ricevuta_bonifico_banco_bpm' then substring(n.x from 'EUR\s*(\d{1,3}(?:\.\d{3})*,\d\d)')
        when 'addebito_servizi_vari' then substring(n.x from 'EUR\s*(\d{1,3}(?:\.\d{3})*,\d\d)')
        when 'bonifico_online' then substring(n.x from 'Importo:? (\d{1,3}(?:\.\d{3})*,\d\d|\d+\.\d\d) EUR')
        when 'esito_pagamento_stipendio' then substring(n.x from 'Importo:? (\d{1,3}(?:\.\d{3})*,\d\d|\d+\.\d\d) EUR')
        when 'distinta_stipendi' then substring(n.x from 'Tot\. distinta: (\d{1,3}(?:\.\d{3})*,\d\d) EUR')
        when 'bollettino_postale' then substring(n.x from 'Importo (\d{1,3}(?:\.\d{3})*,\d\d) EUR')
        when 'dettaglio_movimento' then substring(n.x from 'Importo: -?(\d{1,3}(?:\.\d{3})*,\d\d)')
        when 'dettaglio_disposizione_bonifico' then substring(n.x from 'Importo (\d{1,3}(?:\.\d{3})*,\d\d)')
        when 'elenco_disposizioni_bonifico' then substring(n.x from 'Importo (\d{1,3}(?:\.\d{3})*,\d\d)')
        when 'copia_notifica_bonifico' then substring(n.x from 'Importo (\d{1,3}(?:\.\d{3})*,\d\d) EUR')
        when 'avviso_operazione_banca' then substring(n.x from 'TOTALE A (?:CREDITO|DEBITO)(?: EUR)? (\d{1,3}(?:\.\d{3})*,\d\d)')
        when 'ricevuta_operazione_conto_socio' then substring(n.x from 'VALUTA DESCRIZIONE -?(\d{1,3}(?:\.\d{3})*,\d\d)')
      end) end) importo,
      (public._num_it(case n.st
        when 'ricevuta_bonifico_banco_bpm' then substring(n.x from 'SPESE E CO (\d{1,3}(?:\.\d{3})*,\d\d)')
        when 'bonifico_online' then substring(n.x from 'Commissione fissa:? (\d{1,3}(?:\.\d{3})*,\d\d) EUR')
        when 'bollettino_postale' then substring(n.x from 'Commissioni (\d{1,3}(?:\.\d{3})*,\d\d) EUR')
        when 'dettaglio_disposizione_bonifico' then substring(n.x from 'Commissioni (\d{1,3}(?:\.\d{3})*,\d\d)')
      end)) commissioni,
      nullif(trim(case n.st
        when 'bonifico_online' then coalesce(substring(n.x from 'Dati beneficiario (?:Ragione sociale|Nome beneficiario):? (.+?) (?:Banca|Filiale|IBAN):?'), substring(n.x from 'Dati Bonifico Beneficiario:? (.+?) Importo'))
        when 'esito_pagamento_stipendio' then substring(n.x from 'Dati Beneficiario: Ragione sociale: (.+?) (?:Identificativo|IBAN):')
        when 'distinta_stipendi' then substring(n.x from 'Descrizione causale Importo (.+?) IT\d\d[A-Z]\d{22}')
        when 'bollettino_postale' then substring(n.x from 'Beneficiario (.+?) Conto postale')
        when 'dettaglio_disposizione_bonifico' then substring(n.x from 'Intestato a .+? Intestato a (.+?) IBAN')
        when 'elenco_disposizioni_bonifico' then substring(n.x from 'Beneficiario Denominazione / (.+?) Ragione Sociale IBAN')
        when 'copia_notifica_bonifico' then substring(n.x from 'Beneficiario nel messaggio (.+?) Importo')
        when 'ricevuta_bonifico_banco_bpm' then substring(n.x from 'A (?:FAVORE|VOSTRO CREDITO PER CONTO) DI: (?:06009 01788 )?(.+?) (?:IBAN|PIAZZA|VIA|BENEFICIARI DIVERSI|\d{5} )')
      end), '') controparte,
      case n.st
        when 'ricevuta_bonifico_banco_bpm' then substring(n.x from 'IBAN BENEFICIARIO (IT\d\d[A-Z]\d{22})')
        when 'bonifico_online' then coalesce(substring(n.x from 'Dati beneficiario.*? IBAN:? (IT\d\d[A-Z]\d{22})'), substring(n.x from 'IBAN accredito: (IT\d\d[A-Z]\d{22})'))
        when 'esito_pagamento_stipendio' then substring(n.x from 'Dati Beneficiario:.*? IBAN: (IT\d\d[A-Z]\d{22})')
        when 'distinta_stipendi' then substring(n.x from ' (IT\d\d[A-Z]\d{22}) ')
        when 'elenco_disposizioni_bonifico' then replace(substring(n.x from 'Beneficiario Denominazione.*? IBAN (IT [\dA-Z ]{27,32}?) Indirizzo'), ' ', '')
      end iban_ctrl,
      nullif(trim(case n.st
        when 'bonifico_online' then coalesce(substring(n.x from 'Descrizione causale:? (.+?) (?:Autorizzata da|Assistenza Clienti)'), substring(n.x from 'Descrizione contr (.+?) Autorizzata da'))
        when 'esito_pagamento_stipendio' then substring(n.x from 'Causale: (.+?) Data invio')
        when 'bollettino_postale' then substring(n.x from 'Causale (.+?) Autorizzata da')
        when 'dettaglio_disposizione_bonifico' then substring(n.x from 'Causale (.+?) Codice CRO/TRN')
        when 'elenco_disposizioni_bonifico' then substring(n.x from 'Descrizione (.+?) pagamento \d')
        when 'dettaglio_movimento' then substring(n.x from 'Descrizione: (.+?)(?: Data valuta| CBILL| Importo| Assistenza| Categoria|$)')
        when 'ricevuta_bonifico_banco_bpm' then substring(n.x from 'CAUSALE (?!AGGIUNTIVA)(.{3,140}?)(?: CAUSALE AGGIUNTIVA| IMPORTO| IBAN| POSTE| BONIFICO| che contabilizziamo| OPERAZIONE| INDEX)')
      end), '') causale,
      case n.st
        when 'ricevuta_bonifico_banco_bpm' then substring(n.x from '\m(MB[0-9A-Z]{10,14})\M')
        when 'dettaglio_disposizione_bonifico' then substring(n.x from 'Codice CRO/TRN ([\d ]+?\w{0,3}) Le informazioni')
        when 'distinta_stipendi' then substring(n.x from 'Identificativo distinta: (\S+)')
        when 'esito_pagamento_stipendio' then substring(n.x from 'Nome supp\. dist\.: (\S+)')
        when 'elenco_disposizioni_bonifico' then substring(n.x from 'Codice CRO (\d+)')
        when 'ricevuta_operazione_conto_socio' then substring(n.x from 'RIF\.(MB\w+)')
      end riferimento,
      case
        when n.x ~ 'SUL CONTO CORRENTE N\. \d+ 0*(\d{4})' then substring(n.x from 'SUL CONTO CORRENTE N\. \d+ 0*(\d{4})\d*')
        when n.x ~ 'IT13X0503403406000000005462' then '5462'
        when n.x ~ 'Num\. conto: 0*(\d+)' then substring(n.x from 'Num\. conto: 0*(\d+)')
        when n.x ~ 'conto corrente N\. 0*(\d+)' then substring(n.x from 'conto corrente N\. 0*(\d+)')
      end conto
    from n
  ), ins as (
    insert into public.banca_documenti_letti as b (documento_id, sottotipo, banca, direzione, data_operazione, data_valuta, importo, commissioni, controparte, iban_controparte, causale, riferimento, conto, completo, letto_il)
    select r.id, r.st, r.banca, r.direzione, r.data_op, r.data_val, r.importo, r.commissioni, left(r.controparte, 200), r.iban_ctrl, left(r.causale, 400), left(r.riferimento, 80), r.conto,
           (r.direzione is not null and r.data_op is not null and r.importo is not null), now()
    from r
    on conflict (documento_id) do update set sottotipo = excluded.sottotipo, banca = excluded.banca, direzione = excluded.direzione,
      data_operazione = excluded.data_operazione, data_valuta = excluded.data_valuta, importo = excluded.importo, commissioni = excluded.commissioni,
      controparte = excluded.controparte, iban_controparte = excluded.iban_controparte, causale = excluded.causale, riferimento = excluded.riferimento,
      conto = excluded.conto, completo = excluded.completo, letto_il = now()
    returning b.documento_id, b.sottotipo
  )
  select count(*) into v_n from ins;
  -- riga di documento: sottotipo e motivo
  perform public.imposta_sottotipo(b.documento_id, b.sottotipo) from public.banca_documenti_letti b;
  return query select b.sottotipo, count(*), count(*) filter (where b.completo) from public.banca_documenti_letti b group by b.sottotipo order by 2 desc;
end $f$;
revoke all on function public.leggi_banca(integer) from public, anon, authenticated;
