-- Finanziaria e Controllo mensile (sezione 4). Sola lettura.
create or replace function public.finanziaria_riepilogo()
returns jsonb
language sql stable security invoker set search_path = public
as $$
  select jsonb_build_object(
    'registri', (select coalesce(jsonb_agg(t order by t.registro), '[]'::jsonb) from (
        select registro, coalesce(sum(importo) filter (where importo > 0), 0) entrate, coalesce(-sum(importo) filter (where importo < 0), 0) uscite, coalesce(sum(importo), 0) saldo
        from prima_nota where annullato_il is null and data >= date '2026-01-01' group by registro) t),
    'saldo_totale', (select coalesce(sum(importo), 0) from prima_nota where annullato_il is null and data >= date '2026-01-01')
  );
$$;

create or replace function public.controllo_mensile()
returns jsonb
language sql stable security invoker set search_path = public
as $$
  select coalesce(jsonb_agg(x order by x->>'mese'), '[]'::jsonb) from (
    select jsonb_build_object(
      'mese', m.mese,
      'venduto_corrispettivi', coalesce((select sum(c.venduto) from corrispettivi c where to_char(c.data, 'YYYY-MM') = m.mese), 0),
      'pos_totale', coalesce((select sum(p.pos_totale) from coerenza_pos_giornaliera p where to_char(p.data, 'YYYY-MM') = m.mese), 0),
      'differenza_pos', coalesce((select sum(p.differenza) from coerenza_pos_giornaliera p where to_char(p.data, 'YYYY-MM') = m.mese), 0),
      'banca_entrate', coalesce((select sum(b.importo) from movimenti_banca b where to_char(b.data_contabile, 'YYYY-MM') = m.mese and b.importo > 0), 0),
      'banca_uscite', coalesce((select -sum(b.importo) from movimenti_banca b where to_char(b.data_contabile, 'YYYY-MM') = m.mese and b.importo < 0), 0)
    ) x
    from (select distinct to_char(d, 'YYYY-MM') mese from generate_series(date '2026-01-01', current_date, interval '1 month') d) m
  ) t;
$$;

grant execute on function public.finanziaria_riepilogo() to authenticated;
grant execute on function public.controllo_mensile() to authenticated;
revoke execute on function public.finanziaria_riepilogo() from anon;
revoke execute on function public.controllo_mensile() from anon;
