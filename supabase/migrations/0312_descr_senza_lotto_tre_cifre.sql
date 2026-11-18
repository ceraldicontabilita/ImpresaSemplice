-- 0312: il codice di lotto con sole 3 cifre («L.372», «L.289», «L.910/ FRI») non è più letto come litri (prima la regola chiedeva 4 cifre).
-- I volumi veri a una o due cifre («L.25», «L.5», «LT.10») restano. Nessuna parola di cancellazione.
create or replace function public.descr_senza_lotto(p_descr text) returns text language sql immutable set search_path = '' as $$
  select btrim(regexp_replace(coalesce(p_descr, ''), '\mL\.? ?(\d{3,}\S*|\d{1,3}[-/+]\S+|\d+[A-WYZ]\S*|FATT\S*)', '', 'gi'))
$$;
