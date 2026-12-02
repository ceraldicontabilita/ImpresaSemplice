-- Riscontri puntuali già verificati sui documenti originali. Moduli AdER
-- AR071-812706 n. 07198308127062434004 (1–12, PEC originale del 05/12/2024)
-- e n. 07198308127062530701 (13–18, archivio). La rata 12 resta da riscontrare:
-- la pagina del modulo con il suo codice non era leggibile nell'anteprima.
-- Gli identificativi interni provengono dal codice CBILL e dall'impronta del PDF.
do $$
declare
  verificate integer;
  aggiornate integer;
  gia_collegate integer;
begin
  lock table public.riscossione_rate in share row exclusive mode;
  with prove(n, codice, scadenza, pagata_il, sha_contabile) as (
  values
    (1, '180071112083056107', date '2024-12-17', date '2024-12-18', '613003608a5913bf8d72aee7ed98c2e4e3a3fdf17224f343c58cca5ccfe2fb80'),
    (2, '180071112083057016', date '2025-01-17', date '2025-01-17', '208a0dc83aad774e2a3622b38d1444eb8be3a834cdae3b4866c46e94f1061e3c'),
    (3, '180071112083058127', date '2025-02-17', date '2025-02-17', 'a673148a0332891998ec979335f7981e5bf1e038101db9dd7593f7741557958e'),
    (4, '180071112083059945', date '2025-03-17', date '2025-03-17', 'b01d2eb157f6e81be887657d38194b92d38e9cedc43c703b6ae51f9e435e6756'),
    (5, '180071112083060753', date '2025-04-17', date '2025-04-17', 'dd75612bae9a594343209a39fe138eb793b7585615c373edb273341061961da0'),
    (6, '180071112083061561', date '2025-05-17', date '2025-05-06', 'e56b5efca35c444330bcc926c67ed008c9baa812b41f71e9bd2f261d31983181'),
    (7, '180071112083062369', date '2025-06-17', date '2025-05-30', '11ea9fccf2f02b19b06f63e9ef5f9bbac37889a01e58b309004e13484bafc86e'),
    (8, '180071112083063177', date '2025-07-17', date '2025-07-17', '819d19d42607d99210b4adfcff3a4a10ee0616c1d61e136acad2ef3c8a25b229'),
    (9, '180071112083064801', date '2025-08-17', date '2025-05-26', '6718789d6e1e58e0476965650044a05f3837ae8ab8a916d1e7ca3f5a00f6f06e'),
    (10, '180071112083065609', date '2025-09-17', date '2025-09-16', '5fcaf34311394eacb356e9561a13ea5641195711371e47cfde034446420fb13a'),
    (11, '180071112083066417', date '2025-10-17', date '2025-10-17', 'e3bcdf81c3a67afeded5a5a8c3445ed983d419fc9fe284ab45f0fdc058a39db4'),
    (13, '180071115977912982', date '2025-12-17', date '2025-12-15', '2b0eb6398adac1bcfcf86dcac762282de1b56431e906801e1631f00efb22a0e6'),
    (14, '180071115977913790', date '2026-01-17', date '2026-01-16', 'c3848ae96f07501f50882b0b8809b13560e50561d278143f2c85a584dd85f0aa'),
    (15, '180071115977914404', date '2026-02-17', date '2026-02-18', '3ac376ceedb53e4b99685bac7195af228b8de558744563a97a4c0d255ab23571'),
    (16, '180071115977915212', date '2026-03-17', date '2026-03-16', 'b3249d092cb077c3327c7d67356f55514fd7aca9787ad3d2563a71526ec98fcc'),
    (17, '180071115977916020', date '2026-04-17', date '2026-03-16', '1b2cfa4fbba5b92f1658c95f8fecf1276957bee4b67bbedeff90036e2f61bf0c'),
    (18, '180071115977917838', date '2026-05-17', date '2026-03-16', '6eda8cd9ac56f85bfc14a3936d24633ea3cf365b547760b65bffa549eb7310e1')
), verifiche as (
  select r.protocollo, r.n, r.stato, r.importo, p.pagata_il, p.codice, m.id as movimento_id, d.id as documento_id,
         (r.movimento_id = m.id and r.ricevuta_documento_id = d.id and
          r.importo_pagato = r.importo and r.pagata_il = p.pagata_il and r.f24_id is null
          and r.via = 'banca') as gia_collegata
  from prove p
  join public.riscossione_rate r on r.protocollo = '812706' and r.n = p.n and r.scadenza = p.scadenza
  join public.riscossione_rateizzi piano on piano.protocollo = r.protocollo
  join public.documenti_testo lettera on lettera.documento_id = piano.documento_id
  join lateral (
    select min(b.id) as id, count(*) as quanti
    from public.movimenti_banca b
    where b.descrizione ~ ('\y' || p.codice || '\y')
  ) identita on identita.quanti = 1
  join public.movimenti_banca m on m.id = identita.id
      and m.data_contabile = p.pagata_il and m.importo = -r.importo
      and m.descrizione ~* 'CBILL.*AGENZIA DELLE ENTRATE'
  join lateral (
    select (array_agg(c.id order by c.id))[1] as id, count(*) as quanti
    from public.documenti c
    where c.sha256 = p.sha_contabile and c.sottotipo = 'addebito_servizi_vari'
      and exists (select 1 from public.documenti_posizioni dp where dp.documento_id = c.id and nullif(dp.drive_id,'') is not null)
  ) d on d.quanti = 1
  join public.documenti_testo t on t.documento_id = d.id
  where r.importo > 0
    and lettera.testo ~* 'CERALDI GROUP'
    and t.testo ~* 'CERALDI GROUP'
    and t.testo ~* 'BENEFICIARIO[[:space:]]*-[[:space:]]*ADER'
    and t.testo like '%' || to_char(p.pagata_il, 'DD/MM/YYYY') || '%'
    and (regexp_match(t.testo, 'CBILL[[:space:]]*-[[:space:]]*([0-9]{18})'))[1] = p.codice
    and replace((regexp_match(t.testo, 'PAGAMENTO DI IMPORTO PARI A[[:space:]]+([0-9]+[.,][0-9]{2})'))[1], ',', '.')::numeric = r.importo
    and not exists (
      select 1 from public.riscossione_rate altra
      where (altra.protocollo, altra.n) <> (r.protocollo, r.n)
        and (altra.movimento_id = m.id or altra.ricevuta_documento_id = d.id)
    )
    and (
      p.n <= 11
      or exists (
        select 1
        from public.letture_riscossione l
        join public.documenti_testo modulo on modulo.documento_id = l.documento_id
        where l.codice_rateizzazione = r.protocollo
          and l.sottotipo = 'rateizzazione_modulo_pagamento'
          and l.codice_fiscale = '04523831214'
          and modulo.testo ~ (
            'BancoPosta[[:space:]]+' || p.n || '° RATA entro il[[:space:]]+' ||
            to_char(p.scadenza, 'DD/MM/YYYY') ||
            '(?:(?!BancoPosta)[\s\S])*?' || p.codice || '[[:space:]]+P1'
          )
      )
    )
), aggiornamenti as (
    update public.riscossione_rate r
    set stato = 'pagata', via = 'banca', pagata_il = v.pagata_il, importo_pagato = v.importo,
        movimento_id = v.movimento_id, ricevuta_documento_id = v.documento_id, collegata_il = now(),
        nota = concat_ws(' · ', nullif(r.nota,''),
          'Modulo AdER AR071-812706, rata ' || v.n || ', codice CBILL ' || v.codice ||
          '; riscontro su addebito e contabile Banco BPM. Commissione esclusa dalla rata.')
    from verifiche v
    where r.protocollo = v.protocollo and r.n = v.n and r.stato = 'da_associare'
      and r.movimento_id is null and r.ricevuta_documento_id is null and r.f24_id is null
      and r.pagata_il is null and r.importo_pagato is null and r.via is null
    returning r.n
  )
  select (select count(*) from verifiche),
         (select count(*) from aggiornamenti),
         (select count(*) from verifiche where stato = 'pagata' and gia_collegata)
    into verificate, aggiornate, gia_collegate;

  if verificate <> 17 or aggiornate + gia_collegate <> 17 then
    raise exception 'Riscontro rate 812706 fermato: attese 17 evidenze univoche, trovate %, aggiornate %, già collegate %',
      verificate, aggiornate, gia_collegate;
  end if;
end $$;
