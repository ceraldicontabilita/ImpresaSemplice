-- 0401: pagamenti PagoPA letti dalle ricevute (19/11/2026, richiesta del titolare: «parti con PagoPA, Dilazioni INPS e Noleggi»).
-- Già applicato sul database il 19/11/2026 (migrazioni pagopa_pagamenti, pagopa_pagamenti_correzioni_email, pagopa_pagamenti_email_vecchie, pagopa_attestazioni_lette_dal_pdf,
-- pagopa_leggi_protegge_letture_da_pdf_e_viste, pagopa_leggi_versione_pulita); questo file lo conserva. Si può rieseguire. Nessuna parola di cancellazione.
-- Risultato: 119 documenti (attestazioni, email di riepilogo, ricevute CBILL della banca, ricevute Mooney) = 83 pagamenti; 15 sono di persone (mensa scolastica) e non entrano nei totali dell'azienda; 1 attestazione dice «Pagamento non eseguito».
create table if not exists public.pagopa_documenti (
  documento_id uuid primary key references public.documenti(id),
  tipo text not null check (tipo in ('attestazione', 'email', 'cbill', 'ricevuta_punto_vendita')),
  data_pagamento date, importo numeric, commissione numeric, totale numeric, esito text,
  ente text, oggetto text, codice_avviso text, verbale text, targa text,
  debitore_cf text, personale boolean not null default false, psp text, metodo text, note text,
  attivo boolean not null default true,
  letto_il timestamptz not null default now()
);
alter table public.pagopa_documenti enable row level security;
do $p$ begin
  if not exists (select 1 from pg_policy where polrelid = 'public.pagopa_documenti'::regclass and polname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.pagopa_documenti for select using ((select public.ammesso()));
  end if;
end $p$;
create or replace function public.pagopa_mese(t text) returns integer language sql immutable set search_path = '' as
$$ select case lower(t) when 'gennaio' then 1 when 'febbraio' then 2 when 'marzo' then 3 when 'aprile' then 4 when 'maggio' then 5 when 'giugno' then 6 when 'luglio' then 7 when 'agosto' then 8 when 'settembre' then 9 when 'ottobre' then 10 when 'novembre' then 11 when 'dicembre' then 12 end $$;

create or replace function public.pagopa_leggi() returns integer language plpgsql security definer set search_path = '' as $f$
declare d record; t text; v_tipo text; v_data date; v_imp numeric; v_com numeric; v_tot numeric; v_esito text; v_ente text; v_ogg text; v_avv text; v_cf text; v_psp text; v_met text; m text[]; v_n integer := 0; v_note text; v_ver text; v_targa text;
begin
  if not public.ammesso() and auth.role() <> 'service_role' then raise exception 'accesso non consentito'; end if;
  -- le righe lette dal PDF originale (testo del database vuoto) restano attive
  update public.pagopa_documenti set attivo = false where note is null or note not like 'letto dal PDF originale%';
  for d in select doc.id, tt.testo from public.documenti doc join public.documenti_testo tt on tt.documento_id = doc.id
            where (tt.testo ~ '^\s*ATTESTAZIONE DI PAGAMENTO' and tt.testo ~ 'IMPORTO TOTALE')
               or tt.testo ~ '^\s*CBILL - pagoPA'
               or (tt.testo ~ '^\s*(Da: |From: |Ricevuta email PagoPA)' and tt.testo ~ 'noreply-checkout@ricevute\.pagopa\.it|no-reply@pagopa\.gov\.it')
               or (doc.categoria = 'PagoPA' and tt.testo ~ 'RICEVUTA PER IL CLIENTE' and tt.testo ~ 'Mooney') loop
    t := d.testo; v_data := null; v_imp := null; v_com := null; v_tot := null; v_esito := null; v_ente := null; v_ogg := null; v_avv := null; v_cf := null; v_psp := null; v_met := null; v_note := null; v_ver := null; v_targa := null;
    if t ~ '^\s*ATTESTAZIONE DI PAGAMENTO' then
      v_tipo := 'attestazione';
      v_ogg := btrim(regexp_replace((regexp_match(t, 'OGGETTO DEL PAGAMENTO :\s*(.*?)\s*\nIMPORTO TOTALE DA PAGARE', 's'))[1], '\s+', ' ', 'g'));
      v_imp := public.inps_importo((regexp_match(t, 'IMPORTO TOTALE PAGATO :\s*([\d.,]+)\s*€'))[1]);
      v_tot := v_imp; v_esito := btrim((regexp_match(t, 'ESITO :\s*([^\n]+)'))[1]);
      v_data := coalesce(to_date((regexp_match(t, 'DATA RICEVUTA :\s*(\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY'), to_date((regexp_match(t, 'DATA RICHIESTA :\s*(\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY'));
      v_avv := (regexp_match(t, 'ID UNIVOCO VERSAMENTO :\s*(\d+)'))[1];
      v_ente := btrim((regexp_match(t, 'DENOMINAZIONE :\s*(.+?)\s+ANAGRAFICA'))[1]);
      v_cf := (regexp_match(t, 'P\.IVA/COD FISCALE :\s*(\S+)'))[1];
    elsif t ~ '^\s*CBILL - pagoPA' then
      v_tipo := 'cbill';
      v_ente := btrim((regexp_match(t, 'Beneficiario:\s*(.+?)\s+Codice benef\.'))[1]);
      v_avv := (regexp_match(t, 'Identificativo bolletta:\s*(\d+)'))[1];
      v_data := to_date((regexp_match(t, 'Data esecuzione:\s*(\d{2}/\d{2}/\d{4})'))[1], 'DD/MM/YYYY');
      v_imp := public.inps_importo((regexp_match(t, 'Importo:\s*([\d.,]+) EUR'))[1]); v_com := public.inps_importo((regexp_match(t, 'Commissioni:\s*([\d.,]+) EUR'))[1]);
      v_tot := public.inps_importo((regexp_match(t, 'Totale:\s*([\d.,]+) EUR'))[1]); v_esito := btrim((regexp_match(t, 'Stato operazione:\s*([^\n]+)'))[1]);
      v_cf := case when t ~ 'Ragione sociale: CERALDI GROUP' then '04523831214' end; v_met := 'bonifico CBILL dalla banca';
      v_ogg := 'Bolletta ' || coalesce((regexp_match(t, 'Numero bolletta:\s*(\d+)'))[1], '');
    elsif t ~ 'RICEVUTA PER IL CLIENTE' then
      v_tipo := 'ricevuta_punto_vendita';
      v_imp := public.inps_importo((regexp_match(t, 'Importo:\s*([\d.,]+) €'))[1]); v_com := public.inps_importo((regexp_match(t, 'Diritti:\s*([\d.,]+) €'))[1]); v_tot := public.inps_importo((regexp_match(t, 'Totale:\s*([\d.,]+) €'))[1]);
      v_psp := 'Mooney S.p.A.'; v_note := 'nella ricevuta non c''è la data: si abbina per importo ai pagamenti con commissione';
    else
      v_tipo := 'email';
      v_tot := public.inps_importo((regexp_match(t, 'Hai inviato un pagamento di\s*([\d.,]+)\s*€'))[1]);
      v_ogg := btrim(regexp_replace((regexp_match(t, 'Oggetto del pagamento:?\s*\n(.*?)\n(?:- - - |Indirizzo email|ID transazione)', 's'))[1], '\s+', ' ', 'g'));
      m := regexp_match(t, 'Data e ora:?\s*(\d{1,2}) ([a-z]+) (\d{4})');
      if m is null then m := regexp_match(t, '(\d{1,2}) (gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre) (\d{4})'); end if;
      if m is not null and public.pagopa_mese(m[2]) is not null then v_data := make_date(m[3]::int, public.pagopa_mese(m[2]), m[1]::int); end if;
      v_ente := btrim((regexp_match(t, 'Ente creditore:?\s*([^\n]+)'))[1]);
      v_avv := (regexp_match(t, 'Codice [Aa]vviso:?\s*(\d+)'))[1];
      v_imp := public.inps_importo((regexp_match(t, E'(?:false)?Importo:?\\s*([\\d.,]+)\\s*(?:€)?\\s*\\n'))[1]);
      v_com := public.inps_importo((regexp_match(t, 'Commissione[^\n]*?:?\s*([\d.,]+)\s*€'))[1]);
      v_psp := btrim((regexp_match(t, 'Gestore della transazione(?: \(PSP\))?:?\s*\n?([^\n]+)'))[1]); v_met := btrim((regexp_match(t, 'Metodo di pagamento:?\s*\n?([^\n]+)'))[1]);
      v_esito := case when t ~ 'è andato a buon fine|Hai inviato un pagamento' then 'Pagamento eseguito' end;
      -- formato vecchio (2022-2024): IUV e importo nella tabella «Debitore / Beneficiario / IUV / Importo»
      if v_avv is null then v_avv := (regexp_match(t, '(\d{15,18})'))[1]; end if;
      if v_imp is null and v_avv is not null then v_imp := public.inps_importo((regexp_match(t, v_avv || E'[^\\d]*?([\\d.]+,\\d{2}) €'))[1]); end if;
      if v_ente is null and t ~ 'Agenzia delle [Ee]ntrate' then v_ente := 'Agenzia delle Entrate - Riscossione'; end if;
      if v_com is null and v_imp is not null and v_tot is not null and v_tot > v_imp then v_com := v_tot - v_imp; end if;
      if v_ogg ~ '^/RFB/' then v_avv := coalesce(v_avv, (regexp_match(v_ogg, '^/RFB/(\d+)'))[1]); end if;
      v_cf := case when t ~ '04523831214' or t ~ '0452383121\s*\n?\s*4' or t ~ 'ceraldigroupsrl@gmail\.com' then '04523831214' end;
    end if;
    v_ver := (regexp_match(coalesce(v_ogg, ''), 'VERBALE N\.?:?\s*([A-Z0-9]+)'))[1]; v_targa := (regexp_match(coalesce(v_ogg, ''), 'TARGA:\s*([A-Za-z0-9]+)'))[1];
    insert into public.pagopa_documenti (documento_id, tipo, data_pagamento, importo, commissione, totale, esito, ente, oggetto, codice_avviso, verbale, targa, debitore_cf, personale, psp, metodo, note, letto_il)
    values (d.id, v_tipo, v_data, v_imp, v_com, v_tot, v_esito, v_ente, v_ogg, v_avv, v_ver, upper(v_targa), v_cf, (v_cf is not null and v_cf <> '04523831214'), v_psp, v_met, v_note, now())
    on conflict (documento_id) do update set tipo = excluded.tipo, data_pagamento = excluded.data_pagamento, importo = excluded.importo, commissione = excluded.commissione, totale = excluded.totale, esito = excluded.esito, ente = excluded.ente,
      oggetto = excluded.oggetto, codice_avviso = excluded.codice_avviso, verbale = excluded.verbale, targa = excluded.targa, debitore_cf = excluded.debitore_cf, personale = excluded.personale, psp = excluded.psp, metodo = excluded.metodo, note = excluded.note, letto_il = now(), attivo = true;
    v_n := v_n + 1;
  end loop;
  return v_n;
end $f$;

-- Un pagamento = un codice avviso; più documenti (attestazione, email, ricevuta della banca) dello stesso pagamento si contano una volta.
create or replace view public.pagopa_pagamenti_elenco with (security_invoker = true) as
select distinct on (coalesce(p.codice_avviso, p.documento_id::text))
       p.documento_id, p.tipo, p.data_pagamento, p.importo, p.commissione, p.totale, p.esito, p.ente, p.oggetto, p.codice_avviso, p.verbale, p.targa, p.debitore_cf, p.personale, p.psp, p.metodo, p.note,
       (select count(*) from public.pagopa_documenti q where q.attivo and coalesce(q.codice_avviso, q.documento_id::text) = coalesce(p.codice_avviso, p.documento_id::text)) as documenti,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = p.documento_id order by x.id limit 1) as drive_id
  from public.pagopa_documenti p
 where p.attivo
 order by coalesce(p.codice_avviso, p.documento_id::text),
          case p.tipo when 'attestazione' then 1 when 'email' then 2 when 'cbill' then 3 else 4 end, p.data_pagamento desc nulls last;

-- 13 attestazioni con testo vuoto nel database: lette dal PDF originale (pdftotext), una per una; una dice «Pagamento non eseguito».
-- (documento identificato dal drive_id; i valori sono quelli scritti nelle ricevute)
update public.pagopa_documenti set data_pagamento = '2025-06-16', importo = 57.05, totale = 57.05, esito = 'Pagamento eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: GW980EP - DATA: 12/06/2025 VERBALE N.: A25110685326- C.F.: 04523831214', codice_avviso = '02000600006366445', verbale = 'A25110685326', targa = 'GW980EP', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto)', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '1Z3_c60UCXga8NIoAcufN9qaj8oi0H3a0' order by id limit 1) and tipo = 'attestazione';
update public.pagopa_documenti set data_pagamento = '2025-06-19', importo = null, totale = null, esito = 'Pagamento non eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: GG782PN - DATA: 17/06/2025 VERBALE N.: A25111105244- C.F.: 04523831214', codice_avviso = '02000600006396668', verbale = 'A25111105244', targa = 'GG782PN', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto); PAGAMENTO NON ESEGUITO: importo da pagare 57,05 euro', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '14TueO130pLK8fiwn2Wp_81l7boVQzqXg' order by id limit 1) and tipo = 'attestazione';
update public.pagopa_documenti set data_pagamento = '2025-06-19', importo = 57.05, totale = 57.05, esito = 'Pagamento eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: GG782PN - DATA: 17/06/2025 VERBALE N.: A25111105244- C.F.: 04523831214', codice_avviso = '02000600006396769', verbale = 'A25111105244', targa = 'GG782PN', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto)', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '1nsBKUxlZAL47tRN43FV-ohu1t1RCId-k' order by id limit 1) and tipo = 'attestazione';
update public.pagopa_documenti set data_pagamento = '2025-06-19', importo = 57.05, totale = 57.05, esito = 'Pagamento eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: GG782PN - DATA: 18/06/2025 VERBALE N.: A25111100610- C.F.: 04523831214', codice_avviso = '02000600006396971', verbale = 'A25111100610', targa = 'GG782PN', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto)', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '1aUWdcmVcptLiBxE31-OMGWPiBSxnk8DR' order by id limit 1) and tipo = 'attestazione';
update public.pagopa_documenti set data_pagamento = '2025-08-04', importo = 62.55, totale = 62.55, esito = 'Pagamento eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: GG782PN - DATA: 17/06/2025 VERBALE N.: A25111111375- C.F.: 04523831214', codice_avviso = '02000600006698720', verbale = 'A25111111375', targa = 'GG782PN', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto)', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '1NS8OPir94RKyXuzMj2ZiIUPt_UXUL48x' order by id limit 1) and tipo = 'attestazione';
update public.pagopa_documenti set data_pagamento = '2025-09-04', importo = 68.90, totale = 68.90, esito = 'Pagamento eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: GG782PN - DATA: 01/09/2025 VERBALE N.: A25111385234- C.F.: 04523831214', codice_avviso = '02000600006848530', verbale = 'A25111385234', targa = 'GG782PN', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto)', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '1BoazCXA2A6UBRqHv3BYuwUzgkn0burG6' order by id limit 1) and tipo = 'attestazione';
update public.pagopa_documenti set data_pagamento = '2025-09-10', importo = 68.90, totale = 68.90, esito = 'Pagamento eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: gg782pn - DATA: 05/09/2025 VERBALE N.: A25111437311- C.F.: 04523831214', codice_avviso = '02000600006900787', verbale = 'A25111437311', targa = 'GG782PN', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto)', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '1dO8-dyxUV3OTCjP7j610LyKF4q80AbC6' order by id limit 1) and tipo = 'attestazione';
update public.pagopa_documenti set data_pagamento = '2025-11-15', importo = 29.40, totale = 29.40, esito = 'Pagamento eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: GW980EP - DATA: 12/11/2025 VERBALE N.: A25111856676- C.F.: 04523831214', codice_avviso = '02000600007523483', verbale = 'A25111856676', targa = 'GW980EP', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto)', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '1juQ77rE9JxrbHzAr-sA0o2Hcr9WlZVDB' order by id limit 1) and tipo = 'attestazione';
update public.pagopa_documenti set data_pagamento = '2026-01-21', importo = 74.40, totale = 74.40, esito = 'Pagamento eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: GW980EP - DATA: 05/12/2025 VERBALE N.: A25111971292- C.F.: 04523831214', codice_avviso = '02000600008017300', verbale = 'A25111971292', targa = 'GW980EP', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto)', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '1nf2X3WZkwiX03YsYf5b41XvmOX_tTs5d' order by id limit 1) and tipo = 'attestazione';
update public.pagopa_documenti set data_pagamento = '2026-01-21', importo = 170.50, totale = 170.50, esito = 'Pagamento eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: GG782PN - DATA: 03/12/2025 VERBALE N.: B25123429675- C.F.: 04523831214', codice_avviso = '02000600008017401', verbale = 'B25123429675', targa = 'GG782PN', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto)', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '1kRDORIpbCWELLeRG-p5Qp4y-cMdCKoQZ' order by id limit 1) and tipo = 'attestazione';
update public.pagopa_documenti set data_pagamento = '2026-01-30', importo = 29.40, totale = 29.40, esito = 'Pagamento eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: HB411GV - DATA: 30/01/2026 VERBALE N.: A26110181643- C.F.: 04523831214', codice_avviso = '02000600008089874', verbale = 'A26110181643', targa = 'HB411GV', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto)', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '1wpW-w67K5f-BnuSxngwx0VrVbH5St-oq' order by id limit 1) and tipo = 'attestazione';
update public.pagopa_documenti set data_pagamento = '2026-02-06', importo = 121.00, totale = 121.00, esito = 'Pagamento eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: GW980EP - DATA: 24/12/2025 VERBALE N.: B25123609980- C.F.: 04523831214', codice_avviso = '02000600008137990', verbale = 'B25123609980', targa = 'GW980EP', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto)', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '1f3pcqmNj47KC5w34_X5NlXziHxi6yUrM' order by id limit 1) and tipo = 'attestazione';
update public.pagopa_documenti set data_pagamento = '2026-03-12', importo = 34.90, totale = 34.90, esito = 'Pagamento eseguito', ente = 'COMUNE DI NAPOLI', oggetto = 'Violazione CdS - TARGA: GW980EP - DATA: 28/01/2026 VERBALE N.: B26120449023- C.F.: 04523831214', codice_avviso = '02000600008408304', verbale = 'B26120449023', targa = 'GW980EP', debitore_cf = '04523831214', personale = false, note = 'letto dal PDF originale (il testo salvato nel database era vuoto)', letto_il = now() where documento_id = (select documento_id from public.documenti_posizioni where drive_id = '1mRZMPFfcJim8LK8KtMfEqSrmo6XZcnmd' order by id limit 1) and tipo = 'attestazione';