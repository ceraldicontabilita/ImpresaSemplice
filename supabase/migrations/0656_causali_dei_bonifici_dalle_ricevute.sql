-- 0656: la causale dei bonifici ai dipendenti e ai soci si legge dalla ricevuta di bonifico (titolare 23/11/2026: «nelle causali c'è sempre scritto il motivo: dividendo, utili, prestito, rimborso»).
-- Nelle ricevute Banco BPM il testo della causale sta PRIMA dell'etichetta «CAUSALE CAUSALE AGGIUNTIVA DESCRIZIONE», e il lettore delle ricevute aveva scritto come causale
-- proprio l'etichetta («CAUSALE AGGIUNTIVA DESCRIZIONE»): per questo la causale mancava in 195 pagamenti. Qui si legge dal testo della ricevuta «per ordinante» (quella del nostro addebito)
-- e si scrive in pagamenti_riferimenti.causale solo dove è vuota (non si cambia una causale già scritta). Lavoro pianificato ogni 30 minuti (si ferma con cron.alter_job).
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

-- Pagamento 159 (Ceraldi Vincenzo, 27/12/2023, 3.000 €): la causale dice «conciliazione sindacale», come le altre conciliazioni già escluse dagli stipendi.
update public.partitario_stipendi set escluso = true, motivo_esclusione = 'conciliazione sindacale (causale del bonifico: «Ceraldi Vincenzo conciliazione sindacale»)' where id = 159 and not escluso;
