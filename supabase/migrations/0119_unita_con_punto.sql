-- «NR.» e simili con il punto finale sono la stessa unità di «NR»: si tolgono punti e spazi ai bordi prima di confrontare.
create or replace function public.unita_famiglia(u text) returns text language sql immutable set search_path = '' as $$
  select case lower(btrim(coalesce(u, ''), '. '))
    when 'kg' then 'massa' when 'kgm' then 'massa' when 'g' then 'massa' when 'gr' then 'massa' when 'grammi' then 'massa'
    when 'l' then 'volume' when 'lt' then 'volume' when 'litri' then 'volume' when 'ml' then 'volume' when 'cl' then 'volume' when 'dl' then 'volume'
    when 'pz' then 'pezzi' when 'pezzi' then 'pezzi' when 'pezzo' then 'pezzi' when 'nr' then 'pezzi' when 'n' then 'pezzi'
    else null end
$$;
create or replace function public.unita_fattore(u text) returns numeric language sql immutable set search_path = '' as $$
  select case lower(btrim(coalesce(u, ''), '. '))
    when 'kg' then 1000 when 'kgm' then 1000 when 'g' then 1 when 'gr' then 1 when 'grammi' then 1
    when 'l' then 1000 when 'lt' then 1000 when 'litri' then 1000 when 'ml' then 1 when 'cl' then 10 when 'dl' then 100
    when 'pz' then 1 when 'pezzi' then 1 when 'pezzo' then 1 when 'nr' then 1 when 'n' then 1
    else null end
$$;
