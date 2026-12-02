-- Rata 12 verificata sulla pagina finale dell'originale AdER AR071-812706
-- (modulo n. 07198308127062434004, e-mail AdER 05/12/2024). Il codice avviso
-- 180071112083067225 compare nel modulo, nella contabile BPM e nell'addebito.
do $$
declare
  codice constant text := '180071112083067225';
  addebito bigint;
  contabile uuid;
  rata public.riscossione_rate%rowtype;
begin
  lock table public.riscossione_rate in share row exclusive mode;
  select * into strict rata from public.riscossione_rate
  where protocollo = '812706' and n = 12 and scadenza = date '2025-11-17' and importo = 781.60;

  select b.id into strict addebito from public.movimenti_banca b
  where b.descrizione ~ ('\y' || codice || '\y');
  if not exists (
    select 1 from public.movimenti_banca b
    where b.id = addebito and b.data_contabile = date '2025-11-13' and b.importo = -rata.importo
      and b.descrizione ~* 'CBILL.*AGENZIA DELLE ENTRATE'
  ) then raise exception 'Il movimento della rata 12 non è coerente con il pagamento'; end if;

  select d.id into strict contabile
  from public.documenti d join public.documenti_testo t on t.documento_id = d.id
  where d.sha256 = 'e0bca3d8774e3ea8e61be6d67a67b5fa1fa1b1a61d1c2b715a8924b6b1d2a8ec'
    and d.sottotipo = 'addebito_servizi_vari'
    and exists (select 1 from public.documenti_posizioni dp where dp.documento_id = d.id and nullif(dp.drive_id,'') is not null)
    and (regexp_match(t.testo, 'CBILL[[:space:]]*-[[:space:]]*([0-9]{18})'))[1] = codice
    and replace((regexp_match(t.testo, 'PAGAMENTO DI IMPORTO PARI A[[:space:]]+([0-9]+[.,][0-9]{2})'))[1], ',', '.')::numeric = rata.importo
    and t.testo like '%13/11/2025%'
    and t.testo ~* 'CERALDI GROUP'
    and t.testo ~* 'BENEFICIARIO[[:space:]]*-[[:space:]]*ADER';

  if exists (
    select 1 from public.riscossione_rate r
    where (r.protocollo, r.n) <> (rata.protocollo, rata.n)
      and (r.movimento_id = addebito or r.ricevuta_documento_id = contabile)
  ) then raise exception 'La prova della rata 12 risulta già associata a un’altra rata'; end if;

  if rata.stato = 'pagata' and rata.via = 'banca'
      and rata.pagata_il = date '2025-11-13' and rata.importo_pagato = rata.importo
      and rata.movimento_id = addebito and rata.ricevuta_documento_id = contabile and rata.f24_id is null
  then return; end if;

  update public.riscossione_rate r
  set stato = 'pagata', via = 'banca', pagata_il = date '2025-11-13', importo_pagato = r.importo,
      movimento_id = addebito, ricevuta_documento_id = contabile, collegata_il = now(),
      nota = concat_ws(' · ', nullif(r.nota,''),
        'Modulo AdER AR071-812706, rata 12, codice CBILL ' || codice ||
        '; riscontro su addebito e contabile Banco BPM. Commissione esclusa dalla rata.')
  where r.protocollo = rata.protocollo and r.n = rata.n and r.stato = 'da_associare'
    and r.movimento_id is null and r.ricevuta_documento_id is null and r.f24_id is null
    and r.pagata_il is null and r.importo_pagato is null and r.via is null;

  if not found then raise exception 'La rata 12 ha già un riscontro diverso'; end if;
end $$;
