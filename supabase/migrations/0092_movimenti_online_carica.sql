-- Caricamento dei movimenti «on line» della banca (elenchi provvisori, non estratti trimestrali), in qualunque formato
-- (PDF di «Saldo e movimenti C/C - On line», CSV con virgola o con punto e virgola): la funzione riceve righe già normalizzate.
-- Regole:
--  • si aggiungono solo i movimenti dopo l'ultimo estratto ufficiale del conto; quelli prima servono da controllo (stesso numero e
--    stessa somma per mese: se non coincidono lo dice nel risultato);
--  • un movimento già presente (stessa data contabile e stesso importo, contati) non si duplica: si può ricaricare l'elenco più volte;
--  • se il file dichiara il saldo contabile e il saldo calcolato non è uguale al centesimo, non entra nulla;
--  • senza conto indicato, il conto si riconosce dai movimenti già presenti (almeno 95% in comune);
--  • il provvisorio si sostituisce quando arriva l'estratto ufficiale (estratti.provvisorio / sostituito_il).
create or replace function public.movimenti_online_carica(
  p_nome_file text, p_sha256 text, p_righe jsonb, p_conto_id uuid default null, p_saldo_contabile numeric default null)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_conto uuid := p_conto_id;
  v_fine date; v_saldo_uff numeric; v_saldo_dopo numeric; v_saldo_fine numeric;
  v_doc uuid; v_est uuid; v_riga integer; v_nuove integer := 0; v_tot_new numeric := 0;
  v_min date; v_max date; v_diff jsonb;
  v_best uuid; v_best_score numeric := 0; c record; v_score numeric; v_n integer;
begin
  create temporary table if not exists tmp_online (ord integer, dc date, dv date, imp numeric(12,2), descr text) on commit drop;
  truncate pg_temp.tmp_online;
  insert into pg_temp.tmp_online (ord, dc, dv, imp, descr)
  select (r.ord)::integer, (r.v->>'dc')::date, nullif(r.v->>'dv','')::date, (r.v->>'imp')::numeric, r.v->>'descr'
  from jsonb_array_elements(p_righe) with ordinality as r(v, ord);
  select count(*) into v_n from pg_temp.tmp_online;
  if v_n = 0 then return jsonb_build_object('esito','vuoto','motivo','nessun movimento letto'); end if;

  if v_conto is null then
    for c in select id from public.conti loop
      select count(*)::numeric / greatest(count(*) filter (where t.dc <= coalesce((select max(data_contabile) from public.movimenti_banca where conto_id = c.id), date '1900-01-01')), 1)
        into v_score
        from pg_temp.tmp_online t
        where exists (select 1 from public.movimenti_banca m where m.conto_id = c.id and m.data_contabile = t.dc and m.importo = t.imp);
      if v_score > v_best_score then v_best_score := v_score; v_best := c.id; end if;
    end loop;
    if v_best is null or v_best_score < 0.95 then
      return jsonb_build_object('esito','conto_non_riconosciuto','motivo','i movimenti non coincidono con nessun conto: indicare il conto');
    end if;
    v_conto := v_best;
  end if;

  select e.data_fine, e.saldo_finale into v_fine, v_saldo_uff
  from public.estratti e where e.conto_id = v_conto and not e.provvisorio order by e.data_fine desc limit 1;
  if v_fine is null then return jsonb_build_object('esito','scartato','motivo','il conto non ha un estratto ufficiale da cui partire'); end if;

  -- controllo: prima dell'ultimo estratto ufficiale numero e somma per mese devono coincidere
  select coalesce(jsonb_agg(jsonb_build_object('mese', mese, 'file_n', fn, 'file_somma', fs, 'banca_n', bn, 'banca_somma', bs)), '[]'::jsonb)
    into v_diff
  from (
    select coalesce(f.mese, d.mese) mese, f.n fn, f.s fs, d.n bn, d.s bs
    from (select to_char(dc,'YYYY-MM') mese, count(*) n, sum(imp) s from pg_temp.tmp_online where dc <= v_fine group by 1) f
    full join (select to_char(data_contabile,'YYYY-MM') mese, count(*) n, sum(importo) s from public.movimenti_banca
               where conto_id = v_conto and data_contabile <= v_fine
                 and data_contabile >= (select min(dc) from pg_temp.tmp_online) group by 1) d on d.mese = f.mese
    where f.n is distinct from d.n or f.s is distinct from d.s
  ) x;

  -- movimenti nuovi: per (data, importo) quelli del file in più rispetto a quelli già presenti dopo l'ultimo estratto ufficiale
  create temporary table if not exists tmp_nuovi (ord integer, dc date, dv date, imp numeric(12,2), descr text) on commit drop;
  truncate pg_temp.tmp_nuovi;
  insert into pg_temp.tmp_nuovi
  select t.ord, t.dc, t.dv, t.imp, t.descr
  from (select t.*, row_number() over (partition by t.dc, t.imp order by t.ord) as k from pg_temp.tmp_online t where t.dc > v_fine) t
  left join (select data_contabile, importo, count(*) as n from public.movimenti_banca
             where conto_id = v_conto and data_contabile > v_fine group by 1, 2) e
         on e.data_contabile = t.dc and e.importo = t.imp
  where t.k > coalesce(e.n, 0);
  select count(*), coalesce(sum(imp),0), min(dc), max(dc) into v_nuove, v_tot_new, v_min, v_max from pg_temp.tmp_nuovi;
  if v_nuove = 0 then
    return jsonb_build_object('esito','nulla_di_nuovo','conto_id',v_conto,'controllo_mesi_diversi',v_diff);
  end if;

  select v_saldo_uff + coalesce(sum(importo),0) into v_saldo_dopo from public.movimenti_banca where conto_id = v_conto and data_contabile > v_fine;
  v_saldo_fine := v_saldo_dopo + v_tot_new;
  if p_saldo_contabile is not null and p_saldo_contabile <> v_saldo_fine then
    return jsonb_build_object('esito','scartato','motivo', format('non quadra: saldo calcolato %s, saldo contabile del file %s', v_saldo_fine, p_saldo_contabile),
                              'controllo_mesi_diversi', v_diff);
  end if;

  insert into public.documenti (sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura)
  values (p_sha256, 'estratto_conto', p_nome_file, 'text/csv', null, now(), 'letto')
  on conflict (sha256) do update set letto_il = now() returning id into v_doc;

  select id into v_est from public.estratti where conto_id = v_conto and data_fine = v_max;
  if v_est is null then
    insert into public.estratti (documento_id, conto_id, data_inizio, data_fine, saldo_iniziale, saldo_finale, indice, provvisorio)
    values (v_doc, v_conto, v_min, v_max, v_saldo_dopo, v_saldo_fine, coalesce((select max(indice)+1 from public.estratti where documento_id = v_doc), 0), true)
    returning id into v_est;
  else
    update public.estratti set saldo_finale = saldo_finale + v_tot_new, data_inizio = least(data_inizio, v_min) where id = v_est and provvisorio;
  end if;
  select coalesce(max(riga), 0) into v_riga from public.movimenti_banca where estratto_id = v_est;
  insert into public.movimenti_banca (estratto_id, conto_id, riga, data_contabile, data_valuta, importo, descrizione)
  select v_est, v_conto, v_riga + row_number() over (order by dc, ord), dc, dv, imp, descr from pg_temp.tmp_nuovi;

  return jsonb_build_object('esito','caricato','conto_id',v_conto,'nuovi',v_nuove,'somma_nuovi',v_tot_new,
    'dal',v_min,'al',v_max,'saldo_calcolato',v_saldo_fine,'quadra', case when p_saldo_contabile is null then null else true end,
    'controllo_mesi_diversi',v_diff);
end;
$$;
revoke all on function public.movimenti_online_carica(text, text, jsonb, uuid, numeric) from public, anon, authenticated;
