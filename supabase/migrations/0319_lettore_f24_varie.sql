-- 0319: LETTORE degli ultimi documenti F24 di forma diversa (categoria «F24»). 18/11/2026.
-- Modelli F23 scaricati dal Cassetto fiscale, comunicazioni di anomalia IVA della Direzione Centrale, stampe di deleghe F24
-- con modifiche, ricevute di annullamento, rate di cartelle (moduli F24 precompilati), risoluzioni e documenti di istruzioni.
-- Legge il TESTO dei documenti (documenti_testo), MAI il nome del file. Una riga per documento in «f24_varie_lette».
-- Campo non trovato = NULL (non si inventa niente). Per ogni documento chiama public.imposta_sottotipo. Rieseguibile.
-- lv_data, lv_importo e li_data_lunga vengono dalle migrazioni 0289 e 0292. Nessuna parola di cancellazione.

create or replace function public.f24_varie_leggi(p_testo text) returns jsonb language plpgsql immutable set search_path = '' as $$
declare
  s text := regexp_replace(coalesce(p_testo, ''), '\s+', ' ', 'g');
  amt constant text := '(\d{1,3}(?:\.\d{3})*,\d{2})';
  v_sot text; v_data date; v_dv date; v_prot text; v_per text; v_imp numeric; v_imp2 numeric; v_num text; v_note text; v_ok boolean := false;
  x text; m text[];
begin
  if s = '' then return null; end if;

  if s ~ '^Direzione Centrale Servizi Fiscali' and s ~ 'anomalia nel versamento' then
    v_sot := 'comunicazione di anomalia nel versamento IVA (Agenzia delle Entrate)';
    v_per := coalesce(substring(s from 'relativ[ao] al ((?:I|II|III|IV) trimestre (?:19|20)\d{2})'), substring(s from 'relativ[ao] al (mese di [a-z]+ (?:19|20)\d{2})'));
    v_imp := public.lv_importo(substring(s from 'dovuta pari a € ' || amt));
    v_imp2 := public.lv_importo(substring(s from 'modello F24 per € ' || amt));
    v_note := 'importo = imposta dovuta (rigo VP14), importo2 = versato con F24';
    v_ok := v_per is not null and v_imp is not null and v_imp2 is not null;

  elsif s ~ '^stampa del \d{2}-\d{2}-\d{4} STAMPA DELEGA F24' then
    v_sot := 'stampa di delega F24 con modifiche (CIVIS)';
    m := regexp_match(s, 'protocollo CIVIS n° (\d+) del (\d{2}-\d{2}-\d{4})');
    if m is not null then v_prot := m[1]; begin v_data := to_date(m[2], 'DD-MM-YYYY'); exception when others then v_data := null; end; end if;
    begin v_dv := to_date(substring(s from 'Data versamento : (\d{2}-\d{2}-\d{4})'), 'DD-MM-YYYY'); exception when others then v_dv := null; end;
    x := substring(s from 'Saldo : ([0-9,]+\.\d{2})');
    if x is not null then v_imp := replace(x, ',', '')::numeric; end if;
    v_note := 'stato delega: ' || coalesce(substring(s from 'Stato delega : (\w+)'), 'non letto') || '; righe tributo non lette';
    v_ok := v_prot is not null and v_dv is not null and v_imp is not null;

  elsif s ~ '^Annullamento ' then
    v_sot := case when s ~ 'scartata' then 'ricevuta di scarto di una richiesta di annullamento (Agenzia delle Entrate)' else 'ricevuta di annullamento di un pagamento (Agenzia delle Entrate)' end;
    v_data := coalesce(public.lv_data(substring(s from 'In data (\d{2}/\d{2}/\d{4}) alle ore')), public.lv_data(substring(s from 'Li, (\d{2}/\d{2}/\d{4})')));
    v_prot := substring(s from 'con protocollo (\d+) prog');
    v_num := coalesce(substring(s from 'Protocollo telematico: (\d+) prog'), substring(s from 'del pagamento: Protocollo: (\d+) prog'));
    v_dv := public.lv_data(substring(s from 'ANNULLATO IN DATA (\d{2}/\d{2}/\d{4})'));
    v_note := 'protocollo = richiesta di annullamento, numero = protocollo telematico del pagamento annullato, data versamento = data dell''annullamento';
    v_ok := v_num is not null and v_data is not null and (s ~ 'scartata' or (v_prot is not null and v_dv is not null));
    if s ~ 'scartata' then v_note := 'richiesta scartata, il pagamento NON e annullato; motivo: ' || coalesce(substring(s from 'seguente motivo: (.*?) Codice di riscontro'), 'non letto'); end if;

  elsif s ~ '^N\. rata: \d+ /\d+ Scadenza rata:' then
    v_sot := 'rata di cartella (modulo F24 precompilato)';
    m := regexp_match(s, '^N\. rata: (\d+) /(\d+) Scadenza rata: (\d{2}/\d{2}/\d{4})');
    v_num := m[1] || '/' || m[2];
    v_data := public.lv_data(m[3]);
    v_imp := public.lv_importo(substring(s from '(\d{1,3}(?:\.\d{3})*,\d{2}) \1 \1'));
    v_per := substring(s from ' 9001 ((?:19|20)\d{2}) ');
    v_note := 'importo = importo della rata; periodo = anno del tributo (codice atto 9001)';
    v_ok := m is not null and v_imp is not null;

  elsif s ~ '^Data: \d{2}/\d{2}/\d{4} - Ore: .{0,120}Mod\. F23' then
    v_sot := 'modello F23 (copia dal Cassetto fiscale)';
    v_data := public.lv_data(substring(s from '^Data: (\d{2}/\d{2}/\d{4})'));
    x := regexp_replace(coalesce(substring(s from 'COMPLESSIVO DI EURO (.*?) EURO \(lettere\)'), ''), ' ', '', 'g');
    m := regexp_match(x, '^(\d+),+(\d{2})$');
    if m is not null then v_imp := (m[1] || '.' || m[2])::numeric; end if;
    v_ok := v_data is not null and v_imp is not null;
  elsif s ~ '^Data: \d{2}/\d{2}/\d{4} - Ore: .{0,120}Utente' and s ~ 'F23' then
    v_sot := 'modello F23 (copia dal Cassetto fiscale)';
    v_data := public.lv_data(substring(s from '^Data: (\d{2}/\d{2}/\d{4})'));
  elsif s ~ 'M od \. F 2 3' then v_sot := 'modello F23 (modulo)';
  elsif s ~ '^AVVERTENZE PER LA COMPILAZIONE DEL MODELLO F23' then v_sot := 'istruzioni del modello F23';

  elsif s ~ '^\d{1,3}(?:\.\d{3})*,\d{2} B\d{16} \d+ ' then
    v_sot := 'modello F24 con codice a barre (solo intestazione)';
    m := regexp_match(s, '^(\d{1,3}(?:\.\d{3})*,\d{2}) B(\d{5})(\d{5})(\d{6}) (\d+) ');
    if m is not null then
      v_imp := public.lv_importo(m[1]); v_num := m[5];
      begin v_data := make_date(2000 + substr(m[4], 5, 2)::int, substr(m[4], 3, 2)::int, substr(m[4], 1, 2)::int); exception when others then v_data := null; end;
    end if;
    v_note := 'righe tributo non presenti nel testo';
  elsif s ~ '^genzia ntrate B\d{16,18} ' then
    v_sot := 'modello F24 con codice a barre (testo rovinato)';
    v_note := 'cifre spezzate: saldo e righe non leggibili dal testo';

  elsif s ~ '^RISOLUZIONE N\. \d+/E' then
    v_sot := 'risoluzione dell''Agenzia delle Entrate';
    v_num := substring(s from '^RISOLUZIONE N\. (\d+/E)');
    v_data := public.li_data_lunga(s);
    v_ok := v_num is not null and v_data is not null;
  elsif s ~ 'PAGAMENTO DIRITTO ANNUALE (19|20)\d{2} IMPRESE' then
    v_sot := 'istruzioni del diritto annuale (Camera di Commercio)';
    v_per := substring(s from 'PAGAMENTO DIRITTO ANNUALE ((?:19|20)\d{2}) IMPRESE');
    v_ok := v_per is not null;
  elsif s ~ '^RISCOSSIONE TRAMITE MODELLO F24 TRACCIATO' then v_sot := 'tracciato tecnico F24 (tributi comunali)';
  elsif s ~ '^Riservato alla Banca o alla Poste italiane' then v_sot := 'istruzioni di compilazione del modello F24';
  elsif s ~ '^ERARIO TRIBUTO ANNO VERSATO' then v_sot := 'elenco storico di versamenti per tributo';
  elsif s ~ '^DETTAGLIO TICKET' then v_sot := 'ticket INPS';
  elsif s ~ '^(Edizione di |la 1/4 sviluppo)' then v_sot := 'normativa, articoli e circolari';
  else return null;
  end if;

  return jsonb_build_object('sottotipo', v_sot, 'data_documento', v_data, 'data_versamento', v_dv, 'protocollo', v_prot, 'periodo', v_per,
    'importo', v_imp, 'importo2', v_imp2, 'numero', v_num, 'note', v_note, 'completo', v_ok);
end $$;

create table if not exists public.f24_varie_lette (
  documento_id uuid primary key,
  sottotipo text,
  data_documento date,
  data_versamento date,
  protocollo text,
  periodo text,
  importo numeric,
  importo2 numeric,
  numero text,
  note text,
  completo boolean,
  letto_il timestamptz default now()
);
comment on table public.f24_varie_lette is 'Documenti F24 di forma diversa (F23, anomalie IVA, stampe di deleghe, annullamenti, rate di cartelle, istruzioni) letti dal CONTENUTO. Una riga per documento. Il significato di importo, importo2, numero e data_versamento dipende dal sottotipo ed e scritto in note. Scritta da leggi_f24_varie().';
alter table public.f24_varie_lette enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'f24_varie_lette' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.f24_varie_lette for select to authenticated using ((select public.ammesso()));
  end if;
end $$;

create or replace function public.leggi_f24_varie()
returns table(letti integer, riconosciuti integer, completi integer, residui integer)
language plpgsql set search_path = '' as $$
declare r record; j jsonb; n_letti int := 0; n_ric int := 0; n_comp int := 0; n_res int := 0;
begin
  for r in
    select d.id, tt.testo from public.documenti d join public.documenti_testo tt on tt.documento_id = d.id
     where d.categoria = 'F24' and d.motivo ilike '%tipo da riconoscere%'
  loop
    n_letti := n_letti + 1;
    j := public.f24_varie_leggi(r.testo);
    if j is null then n_res := n_res + 1; continue; end if;
    n_ric := n_ric + 1;
    insert into public.f24_varie_lette (documento_id, sottotipo, data_documento, data_versamento, protocollo, periodo, importo, importo2, numero, note, completo)
    values (r.id, j->>'sottotipo', (j->>'data_documento')::date, (j->>'data_versamento')::date, j->>'protocollo', j->>'periodo',
            (j->>'importo')::numeric, (j->>'importo2')::numeric, j->>'numero', j->>'note', (j->>'completo')::boolean)
    on conflict (documento_id) do update set sottotipo = excluded.sottotipo, data_documento = excluded.data_documento, data_versamento = excluded.data_versamento,
      protocollo = excluded.protocollo, periodo = excluded.periodo, importo = excluded.importo, importo2 = excluded.importo2, numero = excluded.numero,
      note = excluded.note, completo = excluded.completo, letto_il = now();
    if (j->>'completo')::boolean then n_comp := n_comp + 1; end if;
    perform public.imposta_sottotipo(r.id, j->>'sottotipo');
  end loop;
  return query select n_letti, n_ric, n_comp, n_res;
end $$;
