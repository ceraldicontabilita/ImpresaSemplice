-- File personali e atti legali spostati (titolare, 19/11/2026: risposta al promemoria 48). Sul database: 0411 e 0411b.
-- Atti legali e contenzioso: cartella propria «07 Società/Atti legali e contenzioso» (prima la categoria non aveva una cartella)
-- e nome dal contenuto (categoria e tipo letto), come gli altri documenti.
create or replace function public.censimento_cartelle_atti_legali() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c
     set cartella = '07 Società/Atti legali e contenzioso', approvato_il = null,
         nome_nuovo = coalesce(c.nome_nuovo,
           case when d.mime ilike '%pdf%' and public.titolo_anomalia(d.motivo) is null
                then public.nome_pulito(d.categoria || coalesce(' - ' || d.sottotipo, '') || coalesce(' - anno ' || d.anno_riferimento, ''))
                     || ' [' || left(d.sha256, 6) || '].pdf' end)
  from public.documenti d
  where d.id = c.documento_id and d.categoria = 'Atti legali e contenzioso' and d.esito_lettura = 'conservato'
    and c.cartella is distinct from '07 Società/Atti legali e contenzioso';
  get diagnostics n = row_count; return n;
end $function$;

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
    'cartelle_ricevute_personali', public.censimento_cartelle_ricevute_personali(),
    'cartelle_atti_legali', public.censimento_cartelle_atti_legali(),
    'nomi_ricchi', public.censimento_nomi_ricchi(),
    'nomi_cu', public.censimento_nomi_cu(),
    'nomi_f24_modelli', public.censimento_nomi_f24_modelli());
end $function$;

-- spostamenti chiesti dal titolare: file personali (categorie «File personali - …») e atti legali
select public.censimento_giro(1500);
update public.censimento_contenuto c set approvato_il = now()
from public.censimento_confronto v join public.documenti d on d.id = v.documento_id
where v.documento_id = c.documento_id and c.approvato_il is null and v.stato = 'cartella diversa'
  and v.cartella_attuale is not null and v.cartella_attuale not like 'Cestino%' and c.coerente is not false
  and ((d.categoria like 'File personali - %' and c.cartella like '95 File personali%')
    or (d.categoria = 'Atti legali e contenzioso' and c.cartella = '07 Società/Atti legali e contenzioso'));
