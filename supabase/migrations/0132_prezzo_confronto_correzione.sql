-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Correzione di prezzo_confronto (0131): niente divisione per zero; un articolo a pezzi con la misura del pezzo nella descrizione (es. «MASCARPONE G.250», unità PZ)
-- si confronta per kg o per litro, non per pezzo (mascarpone 250 g a 1,65 € = 6,60 €/kg).
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113053406) ──
create or replace function public.prezzo_confronto(p_descr text, p_unita text, p_prezzo numeric) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare b jsonb; mp jsonb; v jsonb; m jsonb; x numeric;
begin
  if p_prezzo is null or p_prezzo <= 0 then return null; end if;
  -- unità a pezzi (PZ, NR): il prezzo è di un pezzo; se la descrizione dice la misura del pezzo (es. G.250) si confronta per kg o per litro
  if public.unita_famiglia(p_unita) = 'pezzi' then
    m := public.confezione_base(p_descr, 'CF');
    if m is not null and coalesce((m->>'massa')::numeric, 0) > 0 then return jsonb_build_object('valore', round(p_prezzo * (public.unita_fattore(p_unita)) / (m->>'massa')::numeric * 1000, 4), 'unita', '€/kg'); end if;
    if m is not null and coalesce((m->>'volume')::numeric, 0) > 0 then return jsonb_build_object('valore', round(p_prezzo / (m->>'volume')::numeric * 1000, 4), 'unita', '€/l'); end if;
    return jsonb_build_object('valore', round(p_prezzo, 4), 'unita', '€/pz');
  end if;
  b := public.lotto_base(p_descr, p_unita, 'massa');
  if b is not null and coalesce((b->>'base')::numeric, 0) > 0 then return jsonb_build_object('valore', round(p_prezzo / (b->>'base')::numeric * 1000, 4), 'unita', '€/kg'); end if;
  mp := public.lotto_base(p_descr, p_unita, 'pezzi'); v := public.lotto_base(p_descr, p_unita, 'volume');
  if v is not null and mp is not null and coalesce((mp->>'base')::numeric, 0) > 1 then return jsonb_build_object('valore', round(p_prezzo / (mp->>'base')::numeric, 4), 'unita', '€/pz'); end if;
  if v is not null and coalesce((v->>'base')::numeric, 0) > 0 then return jsonb_build_object('valore', round(p_prezzo / (v->>'base')::numeric * 1000, 4), 'unita', '€/l'); end if;
  if mp is not null and coalesce((mp->>'base')::numeric, 0) > 0 then return jsonb_build_object('valore', round(p_prezzo / (mp->>'base')::numeric, 4), 'unita', '€/pz'); end if;
  return null;
end $$;
