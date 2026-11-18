-- 0292: LETTORE delle comunicazioni INPS (categoria «INPS - comunicazioni»). 17/11/2026.
-- Legge il TESTO dei documenti (documenti_testo), MAI il nome del file. Una riga per documento in «inps_comunicazioni_lette».
-- Tipi riconosciuti: ticket del Cassetto, assegno ordinario FIS (concessione, reiezione, autorizzazione), note di rettifica
-- delle denunce mensili (DM10), inviti a regolarizzare (regolarita contributiva), ricevute UniEmens, diffide, comunicazioni di
-- pagamento su avviso di addebito, fascicolo elettronico, elenchi del Cassetto previdenziale (solo il tipo), PEC e lettere varie.
-- Campo non trovato nel testo = NULL (non si inventa niente). Per ogni documento chiama public.imposta_sottotipo.
-- Tipo e categoria non cambiano. Rieseguibile. Le funzioni lv_data e lv_importo vengono dalla migrazione 0289.

create or replace function public.li_data_lunga(t text) returns date language plpgsql immutable set search_path = '' as $$
declare m text[]; mesi text[] := array['gennaio','febbraio','marzo','aprile','maggio','giugno','luglio','agosto','settembre','ottobre','novembre','dicembre'];
begin
  m := regexp_match(lower(coalesce(t, '')), '(\d{1,2}) (gennaio|febbraio|marzo|aprile|maggio|giugno|luglio|agosto|settembre|ottobre|novembre|dicembre) (\d{4})');
  if m is null then return null; end if;
  return make_date(m[3]::int, array_position(mesi, m[2]), m[1]::int);
exception when others then return null;
end $$;

create or replace function public.inps_comunicazione_leggi(p_testo text) returns jsonb language plpgsql immutable set search_path = '' as $$
declare
  s text := regexp_replace(coalesce(p_testo, ''), '\s+', ' ', 'g');
  v_sot text; v_prot text; v_data date; v_ogg text; v_can text; v_sta text; v_num text; v_per text;
  v_imp numeric; v_cre numeric; v_sca date; v_esi text; v_note text; v_ok boolean := false;
  x text; m text[];
begin
  if s = '' then return null; end if;

  if s ~ '^DETTAGLIO TICKET' then
    v_sot := 'ticket INPS';
    v_num := substring(s from 'TICKET N° (\d+)');
    v_prot := substring(s from 'Protocollo: (\S+)');
    v_data := public.lv_data(substring(s from 'Aperta il: (\d{2}/\d{2}/\d{4})'));
    v_can := substring(s from 'Canale: (.*?) Stato:');
    v_sta := substring(s from 'Stato: (\S+)');
    x := substring(s from 'Stato: (.*) Oggetto: SOGGETTO');
    v_ogg := nullif(trim(regexp_replace(coalesce(x, ''), '^\S+( il [0-9/]+ [0-9.]+)? ', '')), '');
    if v_ogg = v_sta then v_ogg := null; end if;
    v_note := substring(s from 'NOTE OGGETTO (.*?) TESTO');
    v_ok := v_num is not null and v_prot is not null and v_data is not null and v_ogg is not null;

  elsif s ~ '^Sede di NAPOLI \(codice:510000\)' then
    v_prot := substring(s from 'Data Protocollo [0-9/]+ Protocollo (\S+)');
    v_data := public.lv_data(substring(s from 'Data Protocollo (\d{2}/\d{2}/\d{4})'));
    v_ogg := substring(s from 'Fondo (FIS AC/ASO|d.integrazione salariale)');
    v_num := substring(s from '(FIS[0-9]+-[0-9]{4})');
    if s ~* 'reiezione|stata respinta' then v_sot := 'assegno ordinario FIS: reiezione'; v_esi := 'respinta';
    elsif s ~* 'autorizza il pagamento' then v_sot := 'assegno ordinario FIS: concessione e autorizzazione'; v_esi := 'concessa';
    elsif s ~* 'stata accolta|provvedimento di concessione' then v_sot := 'assegno ordinario FIS: concessione'; v_esi := 'accolta';
    else v_sot := 'assegno ordinario FIS: comunicazione'; end if;
    m := regexp_match(s, 'per il periodo dal (\d{2}/\d{2}/\d{4}) al (\d{2}/\d{2}/\d{4})');
    if m is not null then v_per := m[1] || ' - ' || m[2]; end if;
    v_imp := public.lv_importo(substring(s from 'pari a € ([0-9.,]+)'));
    v_ok := v_prot is not null and v_data is not null and v_esi is not null;

  elsif s ~* 'nota di rettifica' and s ~ 'DMRA' then
    v_sot := 'nota di rettifica denuncia mensile (DM10)';
    v_data := public.lv_data(substring(s from 'emessa il (\d{2}/\d{2}/\d{4})'));
    v_per := substring(s from 'competenza (\d{2}/\d{4})');
    v_imp := public.lv_importo(substring(s from 'Importo totale a debito dell. azienda € ([0-9.,]+)'));
    v_cre := public.lv_importo(substring(s from 'Importo totale a credito dell. azienda € ([0-9.,]+)'));
    v_sca := public.lv_data(substring(s from 'Da versare entro il (\d{2}/\d{2}/\d{4})'));
    v_esi := case when v_imp is not null then 'a debito' when v_cre is not null then 'a credito' end;
    v_ok := v_data is not null and v_per is not null and (v_imp is not null or v_cre is not null);

  elsif s ~* 'diffida' then
    v_sot := 'diffida INPS';
    v_num := substring(s from 'Codice diffida (\S+)');
    v_data := public.li_data_lunga(s);
    v_ok := v_data is not null;

  elsif s ~* 'invito a regolarizzare' then
    v_sot := 'invito a regolarizzare (regolarità contributiva)';
    v_data := public.lv_data(substring(s from 'Invito a regolarizzare del (\d{2}/\d{2}/\d{4})'));
    v_num := substring(s from 'Protocollo Numero (INPS_[0-9]+)');
    v_per := substring(s from 'Inadempienza Aperta (\d{6})');
    v_imp := public.lv_importo(substring(s from 'Totale gestione: ([0-9.,]+)'));
    v_ok := v_data is not null and v_imp is not null;

  elsif s ~ 'ID Trasmissione' then
    v_sot := 'ricevuta di trasmissione UniEmens';
    v_num := substring(s from 'ID Trasmissione: (\d+)');
    v_data := public.lv_data(substring(s from 'Data trasmissione: (\d{2}/\d{2}/\d{4})'));
    v_per := substring(s from 'PERIODO:(\d{4}-\d{2})');
    v_imp := public.lv_importo(substring(s from 'Tot\.Somma a Debito:€([0-9.]+)'));
    v_cre := public.lv_importo(substring(s from 'Tot\.Somma a Credito:€([0-9.]+)'));
    v_ok := v_num is not null and v_data is not null and v_per is not null;

  elsif s ~* 'Comunicazione di pagamento su AVVISO DI ADDEBITO' then
    v_sot := 'comunicazione di pagamento su avviso di addebito';
    v_prot := substring(s from 'Rif: (\S+)');
    v_data := public.lv_data(substring(s from 'Rif: \S+ Data (\d{2}/\d{2}/\d{4})'));
    m := regexp_match(s, '(\d{4}) (\d{2}/\d{4}) (\d{2}/\d{4}) ([0-9.,]+) ([0-9.,]+) ([0-9.,]+)');
    if m is not null then
      v_per := m[2]; v_imp := public.lv_importo(m[6]);
      v_note := 'richiesto ' || m[4] || '; versato ' || m[5] || '; residuo dovuto ' || m[6];
    end if;
    v_ok := v_prot is not null and v_data is not null and m is not null;

  elsif s ~ '^Fascicolo Elettronico' then
    v_sot := 'fascicolo elettronico INPS (richiesta)';
    v_prot := substring(s from 'Numero Protocollo (\S+)');
    v_data := public.lv_data(substring(s from 'Aperta il (\d{2}/\d{2}/\d{4})'));
    v_sta := substring(s from 'Stato Corrente (\S+)');
    v_can := substring(s from 'Canale (\S+)');
    v_ogg := substring(s from 'Oggetto (.*?) Note Oggetto');
    v_ok := v_prot is not null and v_data is not null;

  elsif s ~ '^INPS-CPC Lista' then
    v_sot := 'cassetto previdenziale: lista ' || lower(coalesce(substring(s from '^INPS-CPC Lista (Inadempienze|F24|Aliquote Contributive|Commitenti|Fondi Interprofessionali|Info Camere)'), 'varia'));
    v_note := 'righe dell''elenco non lette (solo il tipo)';

  elsif s ~* '^Ceraldi <.*POSTA CERTIFICATA: Sede INPS' then v_sot := 'PEC INPS';
  elsif s ~* '^COMUNICAZIONE A VALORE LEGALE INPS' then v_sot := 'comunicazione a valore legale (notifica digitale)';
  elsif s ~* '^Sede INPS: NAPOLI Si attesta' then v_sot := 'attestazione INPS';
  elsif s ~* '^Assistenza Contatti Dichiarazioni di accessibilit' then v_sot := 'stampa del sito INPS';
  elsif s ~* '^DATI RELATIVI ALLE ORE EFFETTUATE' then v_sot := 'dati ore lavorate (settimanali)';
  elsif s ~* '^Il sottoscritto/a' then v_sot := 'dichiarazione del sottoscritto';
  elsif s ~* '^FROM: (Posta Certificata|INPS)' then v_sot := 'e-mail PEC INPS';
  elsif s ~* '^(Sede di NAPOLI Spettabile|CM7S NAPOLI|NAPOLI VIA ALCIDE|Istituto Nazionale Previdenza)' then v_sot := 'lettera INPS';
  else return null;
  end if;

  return jsonb_build_object('sottotipo', v_sot, 'protocollo', v_prot, 'data_documento', v_data, 'oggetto', v_ogg,
    'canale', v_can, 'stato', v_sta, 'numero', v_num, 'periodo', v_per, 'importo', v_imp, 'importo_credito', v_cre,
    'scadenza', v_sca, 'esito', v_esi, 'note', v_note, 'completo', v_ok);
end $$;

create table if not exists public.inps_comunicazioni_lette (
  documento_id uuid primary key,
  sottotipo text,
  protocollo text,
  data_documento date,
  oggetto text,
  canale text,
  stato text,
  numero text,
  periodo text,
  importo numeric,
  importo_credito numeric,
  scadenza date,
  esito text,
  note text,
  completo boolean,
  letto_il timestamptz default now()
);
comment on table public.inps_comunicazioni_lette is 'Comunicazioni INPS lette dal CONTENUTO dei PDF (documenti_testo). Una riga per documento. Scritta da leggi_inps_comunicazioni(). importo = debito (nota di rettifica, invito, UniEmens) o residuo (avviso di addebito) o importo concesso (assegno ordinario); importo_credito = credito UniEmens o nota a credito. Campo non trovato = vuoto.';
alter table public.inps_comunicazioni_lette enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'inps_comunicazioni_lette' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.inps_comunicazioni_lette for select to authenticated using ((select public.ammesso()));
  end if;
end $$;

create or replace function public.leggi_inps_comunicazioni()
returns table(letti integer, riconosciuti integer, completi integer, residui integer)
language plpgsql set search_path = '' as $$
declare r record; j jsonb; n_letti int := 0; n_ric int := 0; n_comp int := 0; n_res int := 0;
begin
  for r in
    select d.id, tt.testo from public.documenti d join public.documenti_testo tt on tt.documento_id = d.id
     where d.categoria = 'INPS - comunicazioni' and (d.sottotipo is null or d.motivo ilike '%tipo da riconoscere%')
  loop
    n_letti := n_letti + 1;
    j := public.inps_comunicazione_leggi(r.testo);
    if j is null then n_res := n_res + 1; continue; end if;
    n_ric := n_ric + 1;
    insert into public.inps_comunicazioni_lette (documento_id, sottotipo, protocollo, data_documento, oggetto, canale, stato, numero, periodo,
      importo, importo_credito, scadenza, esito, note, completo)
    values (r.id, j->>'sottotipo', j->>'protocollo', (j->>'data_documento')::date, j->>'oggetto', j->>'canale', j->>'stato', j->>'numero', j->>'periodo',
      (j->>'importo')::numeric, (j->>'importo_credito')::numeric, (j->>'scadenza')::date, j->>'esito', j->>'note', (j->>'completo')::boolean)
    on conflict (documento_id) do update set sottotipo = excluded.sottotipo, protocollo = excluded.protocollo,
      data_documento = excluded.data_documento, oggetto = excluded.oggetto, canale = excluded.canale, stato = excluded.stato,
      numero = excluded.numero, periodo = excluded.periodo, importo = excluded.importo, importo_credito = excluded.importo_credito,
      scadenza = excluded.scadenza, esito = excluded.esito, note = excluded.note, completo = excluded.completo, letto_il = now();
    if (j->>'completo')::boolean then n_comp := n_comp + 1; end if;
    perform public.imposta_sottotipo(r.id, j->>'sottotipo');
  end loop;
  return query select n_letti, n_ric, n_comp, n_res;
end $$;
