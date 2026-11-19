-- 0434: documenti attesi riconfrontati con gli F24 ora letti (19/11/2026).
-- Le attese «quietanza NNNN» per un periodo (famiglia ritenute e simili) erano state segnate «non trovato» il 15-17/11/2026, quando molti F24 non erano ancora letti.
-- Ora gli F24 sono tutti letti: per ogni attesa ancora «non trovato» o «da chiedere» si cerca un F24 con lo stesso codice e lo stesso periodo (mese/anno)
-- e, se esiste ed ha il documento su Drive, l'attesa diventa «candidato» con quei documenti (resta da confermare: nessuna attesa è chiusa da sola).
create or replace function public.attese_documentali_aggiorna() returns integer language plpgsql security definer set search_path = public as $$
declare n integer := 0;
begin
  if not (auth.role() = 'service_role' or public.ammesso()) then raise exception 'non autorizzato'; end if;
  with a as (
    select id, substring(attesa from '^quietanza (\d{4})$') as cod, substr(periodo, 1, 4)::int as anno, substr(periodo, 6, 2)::int as mese
    from public.attese_documentali
    where esito in ('non_trovato','da_chiedere') and attesa ~ '^quietanza \d{4}$' and periodo ~ '^\d{4}-\d{2}$'
  ), t as (
    select a.id,
           array_agg(distinct f.documento_id) as docs,
           min(f.data_versamento) as dal, max(f.data_versamento) as al
    from a join public.f24_righe r on r.codice = a.cod and r.mese = a.mese and r.anno = a.anno and r.debito > 0
           join public.f24 f on f.id = r.f24_id
    where f.documento_id is not null and exists (select 1 from public.documenti_posizioni p where p.documento_id = f.documento_id)
    group by a.id
  ), u as (
    update public.attese_documentali x set
      esito = 'candidato', candidati = t.docs,
      note = coalesce(x.note || ' ', '') || '[19/11/2026: ritrovato un F24 con lo stesso codice e lo stesso periodo, pagato ' ||
             case when t.dal = t.al then 'il ' || to_char(t.dal, 'DD/MM/YYYY') else 'tra il ' || to_char(t.dal, 'DD/MM/YYYY') || ' e il ' || to_char(t.al, 'DD/MM/YYYY') end ||
             ': da confermare.]'
    from t where x.id = t.id returning 1
  )
  select count(*) into n from u;
  return n;
end $$;
revoke all on function public.attese_documentali_aggiorna() from public, anon;
grant execute on function public.attese_documentali_aggiorna() to authenticated, service_role;
-- Dopo l'applicazione si lancia: select public.attese_documentali_aggiorna();  (con l'accesso del titolare)
