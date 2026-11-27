// Esercita la stessa unione usata nella pagina. La coincidenza di importo non collega una fattura.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const sorgente = fs.readFileSync(path.join(__dirname, "../../src/js/37-hr-assunzione-e-contratti.js"), "utf8");
const pannello = sorgente.slice(sorgente.indexOf("  // PayPal:"), sorgente.indexOf("  // SOCI ("));
const contesto = vm.createContext({});
vm.runInContext(pannello, contesto);
assert.equal(vm.runInContext("ppAnno", contesto), "2026");
const base = { transaction_id: "T1", data: "2026-10-27", valuta: "EUR", lordo: -25,
  finanziamento_id: "F0", movimento_banca_id: 11, drive_id: "pdf-pp", fonte: "estratto" };
const completata = { transaction_id: "T1", valuta: "EUR", lordo: -25, data: base.data,
  codice_evento: "T0006", stato: "S", incide_saldo: true, info: { invoice_id: "ordine-25" } };
const sospesa = { ...completata, codice_evento: "T1330", stato: "P", incide_saldo: false };
const fatture = [{ paypal_id: "ALTRO", numero: "25", totale: 25 }];
const banca = new Map([[31, { id: 31, estratto_id: 4, drive_id: "pdf-banca" }]]);
const riscontri = [{ pagamento_id: "T1", valuta_pagamento: "EUR", finanziamento_id: "F1", mezzo: "conto", movimento_id: 31 }];
const unisci = contesto.ppUnisci;
base.info = { transaction_event_code: "T0006" };
const r = unisci([base], [completata, sospesa], fatture, banca, riscontri);
assert.equal(r.length, 2);
const s = r.find((x) => x.stato === "S"), p = r.find((x) => x.stato === "P");
assert.equal(s.finanziamento_id, "F1");
assert.equal(s.storico_fondi, "F0");
assert.equal(s.storico_banca, 11);
assert.equal(s.banche[0].drive_id, "pdf-banca");
assert.equal(s.invoice_id, "ordine-25");
assert.equal(s.fatture.length, 0);
assert.equal(s.contabile, true);
assert.equal(p.contabile, false);
assert.equal(p.banche.length, 0);
assert.equal(p.drive_id, undefined);
assert.equal(p.finanziamento_id, "");
const storico = unisci([base], [], [], banca, [])[0];
assert.equal(storico.finanziamento_id, "");
assert.equal(storico.banche.length, 0);
assert.equal(storico.drive_id, "pdf-pp");
console.log("PayPal: anno iniziale, eventi, sospesi, provvista, originale e riferimenti storici verificati.");
