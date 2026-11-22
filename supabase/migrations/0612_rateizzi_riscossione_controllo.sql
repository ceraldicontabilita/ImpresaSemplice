-- 0612: correzione del lettore dei piani di rateizzazione (0611). L'importo complessivo rateizzato della lettera
-- è capitale + mora + compensi di riscossione: gli interessi di dilazione si aggiungono alle singole rate.
-- Il controllo vecchio sommava anche gli interessi e rifiutava il piano 396164 (19.362,22 contro 17.450,66).
-- Ogni riga del piano deve quadrare (capitale + mora + interessi + compensi = importo rata), altrimenti il piano non si carica.

create or replace function public.riscossione_leggi_piani()
returns table(protocollo text, esito text)
language plpgsql security definer set search_path = public as $fn$
declare
  r record; t text; v_doc uuid; v_compl numeric; v_nrate int; v_righe int; v_somma numeric;
  v_prima text[]; v_cap numeric; v_mora numeric; v_dil numeric; v_comp numeric; v_spese numeric; v_dir numeric;
  v_imp1 numeric; v_scad1 date; v_ruolo numeric; v_moratot numeric; v_comptot numeric;
  v_cartelle text[]; v_istanza date; v_acc date; v_distinti int; v_base numeric; v_nonquadra int;
  pat text := '(?m)^(\d{1,3})\s+(\d{2}/\d{2}/\d{4})\s+€\s?([\d.,'']+)\s+€\s?([\d.,'']+)\s+€\s?([\d.,'']+)\s+€\s?([\d.,'']+)\s+€\s?([\d.,'']+)';
begin
  for r in select distinct l.codice_rateizzazione as prot
           from public.letture_riscossione l
           where l.sottotipo = 'rateizzazione_accoglimento' and l.codice_rateizzazione ~ '^\d+$'
           order by 1
  loop
    protocollo := r.prot;
    if exists (select 1 from public.riscossione_rateizzi x where x.protocollo = r.prot) then
      esito := 'già caricato'; return next; continue;
    end if;
    select count(distinct substring(dt.testo from '(?i)Importo complessivo rateizzato:?\s*€\s*([\d.,'']+)')), min(d.id::text)::uuid
      into v_distinti, v_doc
      from public.letture_riscossione l join public.documenti d on d.id = l.documento_id
      join public.documenti_testo dt on dt.documento_id = d.id
      where l.sottotipo = 'rateizzazione_accoglimento' and l.codice_rateizzazione = r.prot;
    if v_distinti > 1 then
      esito := 'documenti diversi con importi diversi: da guardare'; return next; continue;
    end if;
    select dt.testo into t from public.documenti_testo dt where dt.documento_id = v_doc;
    v_compl := replace(replace(replace(substring(t from '(?i)Importo complessivo rateizzato:?\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_ruolo := replace(replace(replace(substring(t from '(?i)iscritto a ruolo:?\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_moratot := replace(replace(replace(substring(t from '(?i)di cui mora:?\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_comptot := replace(replace(replace(substring(t from '(?i)compensi di riscossione:?\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_prima := regexp_match(t, 'Prima Rata\s*€\s*([\d.,'']+)\s+(\d{2}/\d{2}/\d{4})');
    if v_compl is null or v_prima is null then
      esito := 'formato diverso: da leggere a mano'; return next; continue;
    end if;
    v_imp1 := replace(replace(replace(v_prima[1], '''', ''), '.', ''), ',', '.')::numeric;
    v_scad1 := to_date(v_prima[2], 'DD/MM/YYYY');
    v_cap  := replace(replace(replace(substring(t from 'Quota capitale\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_mora := replace(replace(replace(substring(t from 'Quota interessi di mora\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_dil  := replace(replace(replace(substring(t from 'Quota interessi di dilazione\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_comp := replace(replace(replace(substring(t from 'Quota compensi di\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric;
    v_spese := coalesce(replace(replace(replace(substring(t from 'Spese esecutive\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric, 0);
    v_dir := coalesce(replace(replace(replace(substring(t from 'Diritti di notifica dei\s*€\s*([\d.,'']+)'), '''', ''), '.', ''), ',', '.')::numeric, 0);
    select count(*), coalesce(sum(replace(replace(replace((m)[7], '''', ''), '.', ''), ',', '.')::numeric), 0),
           coalesce(sum(replace(replace(replace((m)[3], '''', ''), '.', ''), ',', '.')::numeric + replace(replace(replace((m)[4], '''', ''), '.', ''), ',', '.')::numeric + replace(replace(replace((m)[6], '''', ''), '.', ''), ',', '.')::numeric), 0),
           count(*) filter (where round(replace(replace(replace((m)[3], '''', ''), '.', ''), ',', '.')::numeric + replace(replace(replace((m)[4], '''', ''), '.', ''), ',', '.')::numeric
                 + replace(replace(replace((m)[5], '''', ''), '.', ''), ',', '.')::numeric + replace(replace(replace((m)[6], '''', ''), '.', ''), ',', '.')::numeric, 2)
                 <> replace(replace(replace((m)[7], '''', ''), '.', ''), ',', '.')::numeric)
      into v_righe, v_somma, v_base, v_nonquadra from regexp_matches(t, pat, 'g') m;
    v_nrate := (select l.numero_rate from public.letture_riscossione l where l.codice_rateizzazione = r.prot and l.sottotipo = 'rateizzazione_accoglimento' and l.numero_rate is not null limit 1);
    if v_cap is null or v_mora is null or v_dil is null or v_comp is null then
      esito := 'prima rata non leggibile'; return next; continue;
    end if;
    if v_righe + 1 <> v_nrate then
      esito := format('righe lette %s ma le rate sono %s', v_righe + 1, v_nrate); return next; continue;
    end if;
    if round(v_cap + v_mora + v_dil + v_comp + v_spese + v_dir, 2) <> v_imp1 then
      esito := 'la prima rata non quadra'; return next; continue;
    end if;
    if v_nonquadra > 0 then
      esito := format('%s righe del piano non quadrano (capitale + mora + interessi + compensi)', v_nonquadra); return next; continue;
    end if;
    -- l'importo complessivo rateizzato è capitale + mora + compensi di riscossione; gli interessi di dilazione si aggiungono alle rate
    if round(v_base + v_cap + v_mora + v_comp, 2) <> v_compl then
      esito := format('capitale + mora + compensi delle rate %s diversi dal totale %s', round(v_base + v_cap + v_mora + v_comp, 2), v_compl); return next; continue;
    end if;
    select coalesce(array_agg(distinct x[1]), '{}') into v_cartelle
      from regexp_matches(substring(t from '(?s)Documento n\.(.*?)Le comunichiamo'), '(\d{17,20})', 'g') x;
    v_istanza := to_date(substring(t from '(?i)protocollo n\.\s*\d+\s+del\s*(\d{2}/\d{2}/\d{4})'), 'DD/MM/YYYY');
    v_acc := to_date(substring(t from '(?i)NAPOLI,\s*(\d{2}/\d{2}/\d{4})'), 'DD/MM/YYYY');
    insert into public.riscossione_rateizzi(protocollo, data_istanza, data_accoglimento, n_rate, importo_rateizzato, di_cui_ruolo, di_cui_mora, di_cui_compensi, cartelle, documento_id)
      values (r.prot, v_istanza, v_acc, v_nrate, v_compl, v_ruolo, v_moratot, v_comptot, v_cartelle, v_doc);
    insert into public.riscossione_rate(protocollo, n, scadenza, quota_capitale, quota_mora, quota_interessi, quota_compensi, spese, importo)
      values (r.prot, 1, v_scad1, v_cap, v_mora, v_dil, v_comp, v_spese + v_dir, v_imp1);
    insert into public.riscossione_rate(protocollo, n, scadenza, quota_capitale, quota_mora, quota_interessi, quota_compensi, importo)
      select r.prot, (m)[1]::int, to_date((m)[2], 'DD/MM/YYYY'),
             replace(replace(replace((m)[3], '''', ''), '.', ''), ',', '.')::numeric,
             replace(replace(replace((m)[4], '''', ''), '.', ''), ',', '.')::numeric,
             replace(replace(replace((m)[5], '''', ''), '.', ''), ',', '.')::numeric,
             replace(replace(replace((m)[6], '''', ''), '.', ''), ',', '.')::numeric,
             replace(replace(replace((m)[7], '''', ''), '.', ''), ',', '.')::numeric
      from regexp_matches(t, pat, 'g') m;
    esito := format('caricato: %s rate, totale %s', v_nrate, v_compl); return next;
  end loop;
end $fn$;

-- elenco dei piani con lo stato delle rate
