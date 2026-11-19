-- 0377: pagine «Bonifici» e «Regole banca» (19/11/2026, richiesta del titolare: «Sì, parti con Bonifici e Regole banca»).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire. Nessuna parola di cancellazione.
-- 1) bonifici_elenco: le operazioni bancarie già lette dai PDF (ricevute di bonifico Banco BPM, bonifici online, distinte e esiti degli stipendi, altre operazioni)
--    con il link all'originale. «trovato_in_banca» è vero se il codice MB della ricevuta compare tra i movimenti dell'estratto conto: è un controllo, non una modifica.
-- 2) banca_regole: regole che il titolare insegna per spiegare i movimenti della banca che il gestionale non riconosce (testo da cercare nella descrizione → categoria).
--    Una regola sbagliata si «annulla» (resta in tabella con la data), mai tolta. banca_regola_anteprima dice quanti movimenti spiegherebbe PRIMA di salvare.
--    banca_movimenti_spiegati usa le regole come ultima spiegazione, dopo quelle già esistenti (fattura, prima nota, F24, PayPal, POS, commissioni, stipendi): nulla di ciò che è già spiegato cambia.
create or replace view public.bonifici_elenco with (security_invoker = true) as
select b.documento_id, b.sottotipo, b.banca, b.direzione, b.data_operazione, b.data_valuta, b.importo, b.commissioni, b.controparte, b.iban_controparte, b.causale, b.riferimento, b.conto, b.completo,
  case
    when b.sottotipo in ('ricevuta_bonifico_banco_bpm', 'bonifico_online', 'dettaglio_disposizione_bonifico', 'copia_notifica_bonifico', 'elenco_disposizioni_bonifico') then 'Bonifici'
    when b.sottotipo in ('distinta_stipendi', 'esito_pagamento_stipendio', 'elenco_esiti_pagamento') then 'Stipendi: distinte ed esiti'
    else 'Altre operazioni' end as gruppo,
  exists (select 1 from public.ricevute_bonifico_mb r join public.movimenti_banca_mb m on m.mb = r.mb where r.documento_id = b.documento_id) as trovato_in_banca,
  (select x.drive_id from public.documenti_posizioni x where x.documento_id = b.documento_id order by x.id limit 1) as drive_id
from public.banca_documenti_letti b
where b.sottotipo in ('ricevuta_bonifico_banco_bpm', 'bonifico_online', 'dettaglio_disposizione_bonifico', 'copia_notifica_bonifico', 'elenco_disposizioni_bonifico', 'distinta_stipendi', 'esito_pagamento_stipendio', 'elenco_esiti_pagamento',
                      'avviso_operazione_banca', 'addebito_servizi_vari', 'dettaglio_movimento', 'ricevuta_operazione_conto_socio', 'bollettino_postale');

create table if not exists public.banca_regole (
  id bigint generated always as identity primary key,
  pattern text not null,
  categoria text not null,
  nota text,
  creata_il timestamptz not null default now(),
  annullata_il timestamptz
);
alter table public.banca_regole enable row level security;
do $p$ begin
  if not exists (select 1 from pg_policy where polrelid = 'public.banca_regole'::regclass and polname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.banca_regole for select using ((select public.ammesso()));
  end if;
end $p$;

create or replace function public.banca_regola_anteprima(p_pattern text) returns jsonb language plpgsql security definer set search_path to '' as $f$
declare v_n bigint; v_es jsonb;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if length(btrim(coalesce(p_pattern, ''))) < 3 then raise exception 'scrivi almeno 3 caratteri da cercare'; end if;
  begin perform '' ~* p_pattern; exception when others then raise exception 'il testo da cercare non è scritto bene (controlla le parentesi)'; end;
  select count(*) into v_n from public.banca_movimenti_spiegati where spiegazione is null and descrizione ~* p_pattern;
  select coalesce(jsonb_agg(jsonb_build_object('data', z.data_contabile, 'importo', z.importo, 'descrizione', left(z.descrizione, 160))), '[]'::jsonb) into v_es
    from (select data_contabile, importo, descrizione from public.banca_movimenti_spiegati where spiegazione is null and descrizione ~* p_pattern order by data_contabile desc limit 5) z;
  return jsonb_build_object('n', v_n, 'esempi', v_es);
end $f$;

create or replace function public.banca_regola_salva(p_pattern text, p_categoria text, p_nota text default null) returns bigint language plpgsql security definer set search_path to '' as $f$
declare v_id bigint;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if length(btrim(coalesce(p_pattern, ''))) < 3 or length(p_pattern) > 120 then raise exception 'il testo da cercare deve avere da 3 a 120 caratteri'; end if;
  if length(btrim(coalesce(p_categoria, ''))) < 2 or length(p_categoria) > 40 then raise exception 'la categoria deve avere da 2 a 40 caratteri'; end if;
  begin perform '' ~* p_pattern; exception when others then raise exception 'il testo da cercare non è scritto bene (controlla le parentesi)'; end;
  if exists (select 1 from public.banca_regole where lower(pattern) = lower(btrim(p_pattern)) and annullata_il is null) then raise exception 'esiste già una regola con questo testo'; end if;
  insert into public.banca_regole (pattern, categoria, nota) values (btrim(p_pattern), btrim(p_categoria), left(nullif(btrim(coalesce(p_nota, '')), ''), 300)) returning id into v_id;
  return v_id;
end $f$;

create or replace function public.banca_regola_annulla(p_id bigint) returns void language plpgsql security definer set search_path to '' as $f$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  update public.banca_regole set annullata_il = now() where id = p_id and annullata_il is null;
  if not found then raise exception 'regola non trovata o già annullata'; end if;
end $f$;

create or replace view public.banca_movimenti_spiegati with (security_invoker = true) as
 SELECT m.id,
    m.data_contabile,
    m.importo,
    m.descrizione,
        CASE
            WHEN (EXISTS ( SELECT 1 FROM public.banca_collegamenti b WHERE b.movimento_id = m.id AND b.annullato_il IS NULL)) THEN 'fattura'::text
            WHEN (EXISTS ( SELECT 1 FROM public.prima_nota p WHERE p.movimento_id = m.id AND p.annullato_il IS NULL)) THEN 'prima nota'::text
            WHEN (EXISTS ( SELECT 1 FROM public.f24 f WHERE m.importo = (- (f.totale_debito - f.totale_credito)) AND m.descrizione ~~* (('%DATA INCASSO '::text || to_char(f.data_versamento::timestamp with time zone, 'DD/MM/YYYY'::text)) || '%'::text))) THEN 'F24'::text
            WHEN (EXISTS ( SELECT 1 FROM public.paypal_movimenti p WHERE p.movimento_banca_id = m.id)) THEN 'PayPal'::text
            WHEN m.descrizione ~* 'sumup|numia|nexi|incasso pos|accredito pos'::text THEN 'incasso POS'::text
            WHEN m.descrizione ~* 'comm\.|commissioni|imposta di bollo|bollo|canone|competenze|spese tenuta|spese di'::text THEN 'commissioni e spese'::text
            WHEN m.descrizione ~* 'stipend'::text THEN 'stipendi'::text
            ELSE (SELECT r.categoria FROM public.banca_regole r WHERE r.annullata_il IS NULL AND m.descrizione ~* r.pattern ORDER BY r.id LIMIT 1)
        END AS spiegazione
   FROM public.movimenti_banca m
  WHERE m.data_contabile >= '2026-01-01'::date;
