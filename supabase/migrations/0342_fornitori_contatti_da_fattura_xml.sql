-- 0342: i dati di contatto dei fornitori si leggono dalle fatture XML (richiesta del titolare, 18/11/2026).
-- 1) fornitore_contatti_da_xml(base64): legge telefono, email (o PEC, se l'indirizzo è di posta certificata) e IBAN
--    del cedente e riempie SOLO i campi vuoti dell'anagrafica; non sovrascrive mai un dato già scritto.
--    Nella fattura elettronica non ci sono l'agente né l'email per gli ordini: quelli restano da compilare a mano.
-- 2) carica_fattura_xml chiama il lettore a ogni fattura nuova.
-- 3) avviso «fornitore_da_completare» per il titolare quando nasce un fornitore nuovo con dati mancanti;
--    l'avviso si aggiorna e si chiude da solo quando la scheda è completa.
-- 4) coda e avvio per rileggere da Drive le fatture dei fornitori già presenti (funzione di servizio fornitori-contatti).

create table if not exists public.fornitori_contatti_letti (
  documento_id uuid primary key references public.documenti(id),
  soggetto_id uuid references public.soggetti(id),
  telefono text, email text, pec text, iban text,
  esito text not null,
  letto_il timestamptz not null default now()
);
alter table public.fornitori_contatti_letti enable row level security;
create policy lettura_ammessi on public.fornitori_contatti_letti for select using ((select public.ammesso()));
create index if not exists fornitori_contatti_letti_soggetto on public.fornitori_contatti_letti (soggetto_id);

create or replace function public.fornitore_contatti_da_xml(p_base64 text)
returns jsonb
language plpgsql
set search_path to ''
as $function$
declare
  v_bytes bytea := decode(p_base64, 'base64');
  v_sha text := encode(sha256(v_bytes), 'hex');
  v_txt text; v_doc xml; h record; v_soc text; v_sogg uuid; v_docid uuid;
  v_tel text; v_mail text; v_pec text; v_iban text; v_esito text := 'letto';
  a public.fornitori_anagrafica; v_na text[]; v_presi text[] := '{}';
begin
  select id into v_docid from public.documenti where sha256 = v_sha;
  v_txt := ltrim(public.testo_da_bytes(v_bytes), U&'\FEFF' || E' \r\n\t');
  if left(v_txt, 1) <> '<' then return jsonb_build_object('esito', 'non_xml'); end if;
  begin
    v_doc := xmlparse(document v_txt);
  exception when others then
    return jsonb_build_object('esito', 'xml_non_leggibile');
  end;
  if (xpath('local-name(/*)', v_doc))[1]::text <> 'FatturaElettronica' then
    return jsonb_build_object('esito', 'non_fattura');
  end if;

  select * into h from xmltable(
    ('/' || public.xp('FatturaElettronica/FatturaElettronicaHeader')) passing v_doc columns
    ced_piva text path (public.xp('CedentePrestatore/DatiAnagrafici/IdFiscaleIVA/IdCodice')),
    ced_cf   text path (public.xp('CedentePrestatore/DatiAnagrafici/CodiceFiscale')),
    tel      text path (public.xp('CedentePrestatore/Contatti/Telefono')),
    mail     text path (public.xp('CedentePrestatore/Contatti/Email'))) limit 1;
  if not found then return jsonb_build_object('esito', 'senza_intestazione'); end if;

  select valore into v_soc from public.impostazioni where chiave = 'partita_iva_societa';
  if h.ced_piva is not null and h.ced_piva = v_soc then return jsonb_build_object('esito', 'fattura_emessa'); end if;

  select id into v_sogg from public.soggetti where partita_iva = h.ced_piva order by creato_il limit 1;
  if v_sogg is null and h.ced_cf is not null then
    select id into v_sogg from public.soggetti where codice_fiscale = h.ced_cf order by creato_il limit 1;
  end if;
  if v_sogg is null then return jsonb_build_object('esito', 'fornitore_non_trovato'); end if;

  v_tel := nullif(btrim(regexp_replace(coalesce(h.tel, ''), '\s+', ' ', 'g')), '');
  if v_tel is not null and v_tel !~ '[0-9]{5,}' then v_tel := null; end if;
  v_mail := nullif(lower(btrim(coalesce(h.mail, ''))), '');
  if v_mail is not null and v_mail !~ '^[^@\s]+@[^@\s]+\.[a-z]{2,}$' then v_mail := null; end if;
  if v_mail ~ '(@pec\.|\.pec\.|pec\.it$|legalmail|postecert|arubapec|pecimprese|@cert\.|\.cert\.|sicurezzapostale|registerpec|mypec|pec-legal|gigapec|cgn\.legal)' then
    v_pec := v_mail; v_mail := null;
  end if;
  v_iban := nullif(upper(regexp_replace(coalesce(
    (xpath('//' || public.xp('DatiPagamento/DettaglioPagamento/IBAN') || '/text()', v_doc))[1]::text, ''), '\s+', '', 'g')), '');
  if v_iban is not null and v_iban !~ '^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$' then v_iban := null; end if;

  select * into a from public.fornitori_anagrafica where soggetto_id = v_sogg;
  if not found then
    v_esito := 'fornitore_senza_scheda';
  else
    v_na := coalesce(a.non_applicabile, '{}');
    if v_tel  is not null and nullif(btrim(coalesce(a.telefono, '')), '') is null and not ('telefono' = any(v_na)) then v_presi := v_presi || 'telefono'; else v_tel := null; end if;
    if v_mail is not null and nullif(btrim(coalesce(a.email, '')), '') is null and not ('email' = any(v_na)) then v_presi := v_presi || 'email'; else v_mail := null; end if;
    if v_pec  is not null and nullif(btrim(coalesce(a.pec, '')), '') is null and not ('pec' = any(v_na)) then v_presi := v_presi || 'pec'; else v_pec := null; end if;
    if v_iban is not null and nullif(btrim(coalesce(a.iban, '')), '') is null then v_presi := v_presi || 'iban'; else v_iban := null; end if;
    if cardinality(v_presi) > 0 then
      update public.fornitori_anagrafica
         set telefono = coalesce(v_tel, telefono), email = coalesce(v_mail, email),
             pec = coalesce(v_pec, pec), iban = coalesce(v_iban, iban),
             aggiornato_il = now(), aggiornato_da = 'fattura XML'
       where chiave = a.chiave;
      v_esito := 'riempito';
    else
      v_esito := 'niente_di_nuovo';
    end if;
  end if;

  if v_docid is not null then
    insert into public.fornitori_contatti_letti (documento_id, soggetto_id, telefono, email, pec, iban, esito)
    values (v_docid, v_sogg, v_tel, v_mail, v_pec, v_iban, v_esito)
    on conflict (documento_id) do update set esito = excluded.esito, letto_il = now(),
      telefono = coalesce(excluded.telefono, public.fornitori_contatti_letti.telefono),
      email = coalesce(excluded.email, public.fornitori_contatti_letti.email),
      pec = coalesce(excluded.pec, public.fornitori_contatti_letti.pec),
      iban = coalesce(excluded.iban, public.fornitori_contatti_letti.iban);
  end if;
  return jsonb_build_object('esito', v_esito, 'soggetto_id', v_sogg, 'presi', v_presi);
end
$function$;

comment on function public.fornitore_contatti_da_xml(text) is
  'Legge telefono, email o PEC e IBAN del fornitore da una fattura XML e riempie solo i campi vuoti dell''anagrafica. Senza privilegi propri: funziona solo per chi può già scrivere l''anagrafica (funzioni di servizio).';

-- aggancio al caricamento di ogni fattura: una riga aggiunta prima del risultato finale, senza riscrivere la funzione
do $do$
declare v_def text; v_segno text := E'\n  return jsonb_build_object(''esito'', v_esito, ''motivo'', v_motivo, ''documento_id'', v_docid,';
begin
  select pg_get_functiondef(p.oid) into strict v_def from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'carica_fattura_xml';
  if position('fornitore_contatti_da_xml' in v_def) > 0 then return; end if;
  if (length(v_def) - length(replace(v_def, v_segno, ''))) / length(v_segno) <> 1 then
    raise exception 'carica_fattura_xml: punto di aggancio non trovato una sola volta';
  end if;
  execute replace(v_def, v_segno,
    E'\n  begin perform public.fornitore_contatti_da_xml(p_base64); exception when others then null; end;\n' || v_segno);
end
$do$;

-- avvisi per i fornitori nuovi con dati mancanti
alter table public.avvisi add column if not exists soggetto_id uuid references public.soggetti(id);
create unique index if not exists avvisi_tipo_soggetto on public.avvisi (tipo, soggetto_id) where soggetto_id is not null;

create or replace function public.fornitore_avviso_aggiorna(p_soggetto uuid, p_crea boolean)
returns void
language plpgsql
set search_path to ''
as $function$
declare s record; v_testo text;
begin
  if p_soggetto is null then return; end if;
  select denominazione, partita_iva, mancanti into s from public.fornitori_scheda where soggetto_id = p_soggetto;
  if not found then return; end if;
  if coalesce(cardinality(s.mancanti), 0) = 0 then
    update public.avvisi set stato = 'chiuso', chiuso_il = now()
     where tipo = 'fornitore_da_completare' and soggetto_id = p_soggetto and stato = 'aperto';
    return;
  end if;
  v_testo := 'Fornitore ' || coalesce(s.denominazione, '(senza nome)') || coalesce(' (P.IVA ' || s.partita_iva || ')', '')
          || ': dati da completare nella scheda. Mancano: ' || array_to_string(s.mancanti, ', ')
          || '. Dalla fattura XML non si sono potuti leggere.';
  update public.avvisi set testo = v_testo
   where tipo = 'fornitore_da_completare' and soggetto_id = p_soggetto and stato = 'aperto' and testo is distinct from v_testo;
  if p_crea and not exists (select 1 from public.avvisi where tipo = 'fornitore_da_completare' and soggetto_id = p_soggetto) then
    insert into public.avvisi (tipo, per, soggetto_id, testo, stato)
    values ('fornitore_da_completare', 'titolare', p_soggetto, v_testo, 'aperto');
  end if;
end
$function$;

create or replace function public.trg_fornitore_avviso()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  perform public.fornitore_avviso_aggiorna(new.soggetto_id, tg_op = 'INSERT' and new.origine = 'fattura');
  return new;
end
$function$;

create trigger fornitori_anagrafica_avviso
  after insert or update on public.fornitori_anagrafica
  for each row execute function public.trg_fornitore_avviso();

-- coda: per ogni fornitore con telefono, email o IBAN vuoti, l'ultima fattura ricevuta non ancora riletta (al massimo 3 per fornitore)
create or replace view public.fornitori_contatti_da_leggere with (security_invoker = true) as
select a.soggetto_id, x.documento_id, x.drive_id, x.data
from public.fornitori_anagrafica a
cross join lateral (
  select f.documento_id, max(f.data) as data,
         (select dp.drive_id from public.documenti_posizioni dp where dp.documento_id = f.documento_id
           order by dp.visto_il desc nulls last, dp.id desc limit 1) as drive_id
  from public.fatture f
  where f.soggetto_id = a.soggetto_id and f.verso = 'ricevuta'
    and not exists (select 1 from public.fornitori_contatti_letti l where l.documento_id = f.documento_id)
    and exists (select 1 from public.documenti_posizioni dp where dp.documento_id = f.documento_id)
  group by f.documento_id
  order by max(f.data) desc
  limit 1) x
where a.soggetto_id is not null
  and (nullif(btrim(coalesce(a.telefono, '')), '') is null or nullif(btrim(coalesce(a.email, '')), '') is null
       or nullif(btrim(coalesce(a.iban, '')), '') is null)
  and (select count(*) from public.fornitori_contatti_letti l where l.soggetto_id = a.soggetto_id) < 3;

create or replace function public.avvia_contatti_fornitori(p_limite integer default 40)
returns bigint
language plpgsql
security definer
set search_path to ''
as $function$
declare v_chiave text; v_id bigint;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato';
  end if;
  select valore into strict v_chiave from public.impostazioni where chiave = 'chiave_giro';
  select net.http_post(
    url := 'https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/fornitori-contatti',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-chiave', v_chiave),
    body := jsonb_build_object('limite', p_limite),
    timeout_milliseconds := 120000
  ) into v_id;
  return v_id;
end
$function$;
