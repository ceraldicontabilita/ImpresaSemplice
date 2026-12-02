// Verifica le viste delle ritenute su un database isolato con soli dati sintetici.
const fs = require("node:fs");
const assert = require("node:assert/strict");

const { join } = require("node:path");

const migrazione = join(__dirname, "../../supabase/migrations/20261202023943_ritenute_pagamenti_documentati.sql");
const migration = fs.readFileSync(process.argv[2] || migrazione, "utf8");
function vista(nome) {
  const inizio = "create or replace view public." + nome + "\nwith (security_invoker = true) as\n";
  const comandi = migration.split(inizio);
  assert.equal(comandi.length, 2, "Definizione non univoca di " + nome);
  return comandi[1].split(";\n\n")[0]
    .replace(/public\.scadenza_ritenuta\(m\.mese, m\.anno, '1040'\)/g, "make_date(m.anno, m.mese, 16)")
    .replace(/public\./g, "fixture_");
}

const fixture = `
fixture_fatture as (
  select i as id, 1 as soggetto_id, 'F-' || i as numero, date '2025-11-02' as data,
         100::numeric as imponibile, 120::numeric as totale, 20::numeric as ritenuta,
         100::numeric as netto_da_pagare, 'EUR' as divisa, 'ricevuta' as verso, false as nota_credito
  from generate_series(1, 13) i
), fixture_soggetti(id, denominazione, partita_iva) as (values (1, 'Professionista prova', 'IT00000000000')),
fixture_banca_collegamenti(id, movimento_id, fattura_id, importo, fonte, esito, data_pagamento, annullato_il) as (
  select id, movimento_id, fattura_id, importo, 'banca', 'titolare', data_pagamento,
         annullato_il::timestamp
  from (values
    (1, 11, 1, 100::numeric, null::date, null::date),
    (2, 12, 2, 40, null, null), (3, 13, 2, 60, null, null),
    (4, 14, 3, 40, null, null), (5, 15, 3, 60, null, null),
    (6, 16, 4, 40, null, null),
    (7, 17, 7, 100, null, null), (8, 17, 8, 100, null, null),
    (9, 18, 9, 40, null, date '2026-03-16'),
    (10, 19, 10, 100, date '2026-03-31', null),
    (11, 20, 11, 100, null, null), (12, 20, 12, 100, null, null)
  ) t(id, movimento_id, fattura_id, importo, data_pagamento, annullato_il)
), fixture_movimenti_banca(id, data_contabile, importo) as (values
  (11, date '2026-02-02', -100::numeric),
  (12, date '2026-02-01', -40), (13, date '2026-02-28', -60),
  (14, date '2025-12-30', -40), (15, date '2026-01-02', -60),
  (16, date '2026-02-05', -40),
  (17, date '2026-03-01', -200), (18, date '2026-03-15', -40),
  (19, date '2026-04-01', -100), (20, date '2026-03-10', -120)
), fixture_prima_nota(id, fattura_id, data, importo, registro, riferimento, annullato_il, fonte, movimento_id) as (values
  (21, 1, date '2026-02-02', -100::numeric, 'banca', null::text, null::timestamp, 'Rapporto interno', 11),
  (22, 5, date '2026-02-11', -100, 'sumup', 'PROVA-SUMUP', null, 'Rapporto interno', null),
  (23, 6, date '2026-02-11', -100, 'sumup', null, null, 'Rapporto interno', null),
  (24, 13, date '2026-06-11', -100, 'cassa', null, null, 'metodo del fornitore (anagrafica)', null)
), fixture_movimenti_sumup(codice, data, importo) as (values ('PROVA-SUMUP', date '2026-02-11', -100::numeric)),
fixture_prima_nota_prove(prima_nota_id, tipo, valido) as (values (22, 'Pagamento dal conto SumUp', true)),
fixture_banca_verifiche_documentali as (
  select null::integer as collegamento_id, null::integer as dichiarazione_sovrapposta_id where false
), fixture_fatture_compensate as (
  select null::integer as fattura_id, null::numeric as importo, false as valido where false
), fixture_pagamenti_carte_personali as (
  select null::integer as fattura_id, null::numeric as importo, null::date as data, null::timestamp as annullato_il where false
), fixture_assegni_fatture as (
  select null::integer as fattura_id, null::integer as assegno_id, null::numeric as importo where false
), fixture_assegni as (
  select null::integer as id, null::date as data_addebito, null::text as stato, null::text as stato_ciclo,
         null::integer as movimento_id where false
), fixture_tributi_dovuto_versato(codice, anno, mese, dovuto, pagato, quietanze, ultimo_versamento, stato, ravvedimento, protocolli, scadenza) as (
  values ('1040', 2026, 2, 60::numeric, 60::numeric, 1::bigint, date '2026-03-16',
          'Pagato (quietanza)', false, array['QUIETANZA-TEST']::text[], date '2026-03-16')
)`;

const attesi = `
attesi(id, stato, data_saldo, documentato) as (values
  (1, 'saldo_documentato', date '2026-02-02', 100::numeric),
  (2, 'saldo_documentato', date '2026-02-28', 100),
  (3, 'riparto_da_documentare', null, 100),
  (4, 'pagamento_parziale', null, 40),
  (5, 'saldo_documentato', date '2026-02-11', 100),
  (6, 'prova_da_verificare', null, null),
  (7, 'saldo_documentato', date '2026-03-01', 100),
  (8, 'saldo_documentato', date '2026-03-01', 100),
  (9, 'senza_riscontro', null, null),
  (10, 'prova_da_verificare', null, null),
  (11, 'prova_da_verificare', null, null),
  (12, 'prova_da_verificare', null, null),
  (13, 'senza_riscontro', null, null)
), errori as (
  select f.fattura_id
  from fixture_ritenute_fatture f full join attesi a on a.id = f.fattura_id
  where (f.stato_riscontro, f.pagata_il, f.importo_documentato)
        is distinct from (a.stato, a.data_saldo, a.documentato)
)`;

const query = `with ${fixture},
fixture_ritenute_fatture as (${vista("ritenute_fatture")}),
fixture_ritenute_mese as (${vista("ritenute_mese")}),
${attesi}
select (select count(*) from errori) as errori_fatture,
       (select anno = 2026 and ritenute_fatture = 60 and versato_f24 = 60
               and n_fatture_da_verificare = 2 and differenza is null
               and esito = 'Attribuzione ritenute da verificare'
        from fixture_ritenute_mese where anno = 2026 and mese = 2) as confronto_febbraio_ok,
       (select count(*) = 2 and bool_and(ritenute_fatture is null and n_fatture_da_verificare = 1)
        from fixture_ritenute_mese where (anno, mese) in ((2025, 12), (2026, 1))) as confine_anno_ok,
       (select n_fatture = 2 and ritenute_fatture = 40 and n_fatture_da_verificare = 3
        from fixture_ritenute_mese where anno = 2026 and mese = 3) as riparti_movimenti_ok;
`;

async function prova() {
  const { PGlite } = await import("@electric-sql/pglite");
  const db = new PGlite();
  try {
    const { rows: [esito] } = await db.query(query);
    assert.equal(Number(esito.errori_fatture), 0);
    assert.equal(esito.confronto_febbraio_ok, true);
    assert.equal(esito.confine_anno_ok, true);
    assert.equal(esito.riparti_movimenti_ok, true);
    console.log("Ritenute: saldi, parziali, passaggio d'anno e prove verificati.");
  } finally {
    await db.close();
  }
}

prova().catch((errore) => {
  console.error(errore);
  process.exitCode = 1;
});
