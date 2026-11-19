-- Ricevute di bonifico dei conti personali nei file personali (titolare, 19/11/2026). Sul database: 0408_ricevute_conti_personali_nei_file_personali.
-- Il file va nella cartella dell'intestatario dentro «95 File personali».
-- La categoria del documento NON cambia: le ricevute restano lette in banca_documenti_letti e 46 sono prove dei pagamenti degli stipendi.
-- L'intestatario viene dal numero del conto letto nella ricevuta (5459: Ceraldi Vincenzo; 5471: Ceraldi Valerio).
create or replace function public.censimento_cartelle_ricevute_personali() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c
     set cartella = x.cartella_giusta, approvato_il = null
  from (
    select b.documento_id,
           '95 File personali/' || case b.conto when '5459' then 'Ceraldi Vincenzo' when '5471' then 'Ceraldi Valerio' end cartella_giusta
    from public.banca_documenti_letti b
    where b.sottotipo = 'ricevuta_bonifico_banco_bpm' and b.conto in ('5459', '5471')
  ) x
  where x.documento_id = c.documento_id and c.cartella is distinct from x.cartella_giusta;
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
    'nomi_ricchi', public.censimento_nomi_ricchi(),
    'nomi_cu', public.censimento_nomi_cu(),
    'nomi_f24_modelli', public.censimento_nomi_f24_modelli());
end $function$;

-- spostamento chiesto dal titolare il 19/11/2026: approvazione delle 260 ricevute
select public.censimento_cartelle_ricevute_personali();
update public.censimento_contenuto c set approvato_il = now()
where c.approvato_il is null and c.coerente is true
  and c.cartella in ('95 File personali/Ceraldi Vincenzo', '95 File personali/Ceraldi Valerio')
  and c.documento_id in (select b.documento_id from public.banca_documenti_letti b where b.sottotipo = 'ricevuta_bonifico_banco_bpm' and b.conto in ('5459', '5471'));
