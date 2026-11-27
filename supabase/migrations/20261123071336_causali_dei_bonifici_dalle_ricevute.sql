create or replace function public.causali_da_ricevute() returns integer
language plpgsql security definer set search_path = public as $fn$
declare v_n integer;
begin
  with r as (
    select b.documento_id, substring(regexp_replace(t.testo, '\s+', ' ', 'g') from '(MB[0-9A-Z]{10})') mb,
           btrim(substring(regexp_replace(t.testo, '\s+', ' ', 'g') from 'PRESSO NAPOLI - PIAZZA CARITA. (.+?) CAUSALE CAUSALE AGGIUNTIVA')) causale,
           regexp_replace(t.testo, '\s+', ' ', 'g') ~ 'RICEVUTA PER ORDINANTE' ordinante
    from public.documenti_testo t join public.banca_documenti_letti b on b.documento_id = t.documento_id where b.sottotipo = 'ricevuta_bonifico_banco_bpm'),
  u as (select distinct on (mb) mb, causale from r where ordinante and mb is not null and causale is not null and causale <> '' order by mb, documento_id),
  agg as (
    update public.pagamenti_riferimenti p set causale = u.causale,
           fonti = case when p.fonti like '%ricevuta di bonifico%' then p.fonti else concat_ws(' + ', nullif(p.fonti, ''), 'ricevuta di bonifico') end
    from u where u.mb = substring(p.riferimento from '(MB[0-9A-Z]{10})') and coalesce(p.causale, '') = ''
    returning 1)
  select count(*) into v_n from agg;
  return v_n;
end $fn$;
revoke all on function public.causali_da_ricevute() from public, anon, authenticated;
select public.causali_da_ricevute();
select cron.schedule('causali-da-ricevute', '12,42 * * * *', $$select public.causali_da_ricevute()$$);
