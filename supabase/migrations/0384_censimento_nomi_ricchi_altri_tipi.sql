-- Nomi ricchi anche per gli altri tipi generici (19/11/2026). Sul database: 0383_censimento_nomi_ricchi_altri_tipi e 0383b.
-- Dettagli letti dal contenuto (una riga per documento, la fonte più precisa vince)
create or replace view public.censimento_dettagli with (security_invoker = true) as
select distinct on (documento_id) documento_id, dett from (
  select documento_id, 1 p, concat_ws(' - ', fornitore, data::text, 'n. ' || nullif(numero::text, ''), public.euro_testo(totale) || ' ' || coalesce(valuta, 'EUR')) dett from public.fatture_estere
  union all select documento_id, 1, concat_ws(' - ', coalesce(data_verbale, data_violazione)::text, 'n. ' || nullif(numero_verbale::text, ''), 'targa ' || nullif(targa, ''), public.euro_testo(importo_dovuto) || ' EUR') from public.verbali_letti
  union all select documento_id, 1, concat_ws(' - ', 'imposta ' || anno_imposta, nullif(periodo::text, ''), 'presentata ' || data_presentazione, 'prot. ' || nullif(protocollo, '')) from public.dichiarazioni_lette
  union all select documento_id, 1, concat_ws(' - ', 'CU ' || min(anno_cu), case when count(*) = 1 then min(nome) else count(*) || ' percipienti' end) from public.cu_percipienti group by documento_id
  union all select documento_id, 1, concat_ws(' - ', 'carta ' || nullif(carta::text, ''), 'chiusura ' || chiusura, public.euro_testo(addebito) || ' EUR') from public.carte_estratti
  union all select documento_id, 1, concat_ws(' - ', 'estratto ' || data_estratto, 'saldo ' || public.euro_testo(saldo_attuale) || ' EUR') from public.carte_bnl_estratti
  union all select documento_id, 1, concat_ws(' - ', nullif(esercente::text, ''), nullif(periodo::text, ''), public.euro_testo(importo) || ' EUR') from public.pos_estratti
  union all select documento_id, 1, concat_ws(' - ', 'dal ' || periodo_inizio || ' al ' || periodo_fine, 'netto ' || public.euro_testo(netto) || ' EUR') from public.pos_nexi_estratti
  union all select documento_id, 1, concat_ws(' - ', 'dal ' || periodo_inizio || ' al ' || periodo_fine, 'netto ' || public.euro_testo(netto) || ' EUR') from public.satispay_mesi
  union all select documento_id, 1, concat_ws(' - ', 'giorno ' || giorno, public.euro_testo(totale) || ' EUR') from public.satispay_chiusure_giornaliere
  union all select documento_id, 1, concat_ws(' - ', 'dal ' || periodo_inizio || ' al ' || periodo_fine, 'depositato ' || public.euro_testo(depositato) || ' EUR') from public.sumup_rendiconti
  union all select documento_id, 1, concat_ws(' - ', 'dal ' || periodo_inizio || ' al ' || periodo_fine, 'netto ' || public.euro_testo(netto) || ' EUR') from public.sumup_versamenti_resoconti
  union all select documento_id, 1, concat_ws(' - ', 'dal ' || periodo_dal || ' al ' || periodo_al, 'versato ' || public.euro_testo(importo_versato) || ' EUR') from public.sumup_resoconti_versamenti
  union all select documento_id, 1, concat_ws(' - ', coalesce(data_pagamento, data_ricevuta)::text, 'a ' || nullif(left(beneficiario, 40), ''), public.euro_testo(importo) || ' EUR') from public.sumup_bonifici_inviati
  union all select documento_id, 1, concat_ws(' - ', 'dal ' || dal || ' al ' || al, 'saldo finale ' || public.euro_testo(saldo_finale) || ' EUR') from public.paypal_estratti
  union all select documento_id, 1, concat_ws(' - ', 'versamento ' || data_versamento, 'saldo ' || public.euro_testo(saldo) || ' EUR') from public.f24_barcode_letti
  union all select documento_id, 1, concat_ws(' - ', 'esercizio ' || esercizio, 'al ' || periodo_al) from public.bilanci_4sezioni
  union all select documento_id, 1, concat_ws(' - ', 'anno ' || anno_dettaglio, public.euro_testo(importo_riepilogo) || ' EUR') from public.inps_f24_documenti
  union all select documento_id, 1, concat_ws(' - ', min(evento), 'dal ' || min(data_inizio)) from public.rapporto_eventi group by documento_id
  union all select documento_id, 1, concat_ws(' - ', to_char(min(data), 'YYYY-MM'), count(distinct dipendente_id) || ' dipendenti') from public.presenze_consulente group by documento_id
  union all select documento_id, 1, concat_ws(' - ', min(anno) || '-' || lpad(min(mese)::text, 2, '0'), count(distinct dipendente) || ' dipendenti') from public.lul_vecchi_netti group by documento_id
  union all select documento_id, 2, concat_ws(' - ', coalesce(data_versamento, data_documento)::text, nullif(periodo::text, ''), 'prot. ' || nullif(protocollo::text, ''), public.euro_testo(importo) || ' EUR') from public.f24_varie_lette
  union all select documento_id, 2, concat_ws(' - ', data_documento::text, nullif(periodo::text, ''), 'n. ' || nullif(numero::text, ''), public.euro_testo(importo) || ' EUR') from public.pos_varie_lette
  union all select documento_id, 3, concat_ws(' - ', data_documento::text, nullif(periodo::text, ''), 'n. ' || nullif(numero::text, ''), public.euro_testo(importo) || ' EUR') from public.documenti_tipo_letto
) x where documento_id is not null and dett is not null and dett <> ''
order by documento_id, p;

create or replace function public.censimento_nomi_ricchi() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer; m integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  -- bonifici e bollette
  update public.censimento_contenuto c set nome_nuovo = p.nome_ricco
  from public.censimento_nomi_ricchi_proposta p
  where p.documento_id = c.documento_id and p.nome_ricco is distinct from c.nome_nuovo;
  get diagnostics n = row_count;
  -- altri tipi: tipo letto + dettagli letti (solo dove il nome è ancora quello generico, che comincia con la categoria)
  update public.censimento_contenuto c set nome_nuovo = y.nuovo
  from (
    select c2.documento_id,
           public.nome_pulito(upper(left(coalesce(d.sottotipo, d.categoria), 1)) || left(substr(coalesce(d.sottotipo, d.categoria), 2), 69) || ' - ' || x.dett)
           || substring(c2.nome_nuovo from ' \[[0-9a-f]{6}\][^\]]*$') nuovo
    from public.censimento_contenuto c2
    join public.censimento_dettagli x on x.documento_id = c2.documento_id
    join public.documenti d on d.id = c2.documento_id
    where c2.nome_nuovo ~ ' \[[0-9a-f]{6}\][^\]]*$'
      and (c2.nome_nuovo like d.categoria || ' - %' or c2.nome_nuovo like d.categoria || ' [%')
      and not exists (select 1 from public.censimento_nomi_ricchi_proposta p where p.documento_id = c2.documento_id)
  ) y
  where y.documento_id = c.documento_id and y.nuovo is distinct from c.nome_nuovo;
  get diagnostics m = row_count;
  return n + m;
end $function$;
