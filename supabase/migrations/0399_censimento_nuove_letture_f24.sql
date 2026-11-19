-- Il censimento si accorge quando un F24 viene letto dopo essere stato censito (19/11/2026).
-- Sul database: 0398_censimento_si_accorge_delle_nuove_letture_f24.
-- Prima ricensiva solo se cambiava la categoria, e un F24 letto più tardi restava con il tipo vecchio.
create or replace function public.censimento_giro(p_limite integer default 1500) returns jsonb language plpgsql security definer set search_path to '' as $function$
declare v_riletti integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c set categoria_vista = '(da ricensire)'
  where c.categoria_vista is distinct from '(da ricensire)'
    and (exists (select 1 from public.f24 f where f.documento_id = c.documento_id and f.creato_il > c.censito_il)
      or exists (select 1 from public.f24_modelli m where m.documento_id = c.documento_id and m.creato_il > c.censito_il));
  get diagnostics v_riletti = row_count;
  return jsonb_build_object(
    'f24_letti_dopo', v_riletti,
    'censiti', public.censisci_contenuto(p_limite),
    'cartelle_f24', public.censimento_cartelle_f24(),
    'cartelle_riscossione', public.censimento_cartelle_riscossione(),
    'nomi_ricchi', public.censimento_nomi_ricchi(),
    'nomi_cu', public.censimento_nomi_cu());
end $function$;

-- spostamenti approvati a mano il 19/11/2026: F24 letti che vanno nella sottocartella dell'anno della stessa cartella
update public.censimento_contenuto c set approvato_il = now()
from public.censimento_confronto v join public.documenti d on d.id = v.documento_id
where v.documento_id = c.documento_id and c.approvato_il is null and c.coerente is true
  and d.tipo = 'f24' and d.esito_lettura = 'letto' and v.stato = 'cartella diversa' and c.cartella ~ '/\d{4}$'
  and ((v.cartella_attuale in ('04 Tributi e contributi/F24/Modelli', '95 File personali/F24 modelli') and c.cartella like v.cartella_attuale || '/%')
    or (v.cartella_attuale = '04 Tributi e contributi/Varie' and c.cartella like '04 Tributi e contributi/F24/Modelli/%'));
