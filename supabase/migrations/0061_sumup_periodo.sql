-- Rapporti SumUp: periodo. Nel testo gli orari di inizio e fine sono separati da caratteri spuri del font,
-- quindi il periodo si legge come «prima data dopo "Periodo resoconto" e data successiva entro pochi caratteri».
-- I rapporti rimasti «periodo non letto» vengono riletti.

create or replace function public.analizza_sumup(p_testo text) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  t text := replace(p_testo, E'\n', ' '); m text[]; v numeric[]; inizio date; fine date; ok boolean;
begin
  m := regexp_match(t, 'Periodo resoconto: *(\d{2}/\d{2}/\d{4}).{0,60}?(\d{2}/\d{2}/\d{4})');
  if m is null then
    return jsonb_build_object('ok', false, 'motivo', 'periodo non letto');
  end if;
  inizio := to_date(m[1], 'DD/MM/YYYY');
  fine := to_date(m[2], 'DD/MM/YYYY');
  m := regexp_match(t, '€([\d,]+\.\d{2}) €([\d,]+\.\d{2}) €([\d,]+\.\d{2}) €([\d,]+\.\d{2}) €([\d,]+\.\d{2})');
  if m is null then
    return jsonb_build_object('ok', false, 'motivo', 'testata con importi non letta');
  end if;
  v := array[
    replace(m[1], ',', '')::numeric, replace(m[2], ',', '')::numeric, replace(m[3], ',', '')::numeric,
    replace(m[4], ',', '')::numeric, replace(m[5], ',', '')::numeric];
  ok := v[1] - v[2] - v[3] - v[5] = v[4];
  return jsonb_build_object('ok', ok, 'tipo', case when inizio = fine then 'giorno' else 'mese' end,
    'periodo_inizio', inizio, 'periodo_fine', fine,
    'lordo', v[1], 'commissioni', v[2], 'rimborsi_detrazioni', v[3], 'depositato', v[4], 'in_attesa', v[5]);
end $$;

-- Riapre i rapporti non letti per il periodo.
update public.documenti set motivo = null
where motivo like 'non quadra: rapporto SumUp, periodo non letto%'
  and not exists (select 1 from public.sumup_rendiconti s where s.documento_id = documenti.id);
