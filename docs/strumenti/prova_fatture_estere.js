// Ricezione, fine periodo e addebito appartengono a prove distinte.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const sorgente = fs.readFileSync(path.join(__dirname, "../../src/js/58-fatture-estere.js"), "utf8");
function nodo(tag, attrs, ...figli) {
  return { tag, attrs, figli, dataset: {}, value: "",
    append(...v) { this.figli.push(...v); },
    replaceChildren(...v) { this.figli = v; },
    addEventListener() {} };
}

(async () => {
  const elementi = new Map();
  const elemento = (id) => {
    if (!elementi.has(id)) elementi.set(id, nodo("div"));
    return elementi.get(id);
  };
  const anno = new Date().getFullYear();
  const fattura = {
    data: anno + "-09-01", periodo_documento_dal: anno + "-08-01", periodo_documento_al: anno + "-09-01",
    data_ricezione: anno + "-08-20", fonte_ricezione: "PDF aziendale verificato",
    avviso_commercialista: "Promemoria per lo studio", data_promemoria_studio: null,
    scadenza_integrazione: anno + "-10-15", data_carta: anno + "-08-21",
    fornitore: "Fornitore di prova", valuta: "USD", totale: 29.41,
  };
  let tabella;
  const ctx = vm.createContext({
    $: elemento, el: nodo, data: (d) => d, euro: String,
    listaCopia: async () => ({ data: [{ data: null }, fattura] }),
    tabellaGC: (colonne, righe, opzioni) => { tabella = { colonne, righe, opzioni }; return nodo("table"); },
  });
  vm.runInContext(sorgente, ctx);
  await vm.runInContext("caricaEstere()", ctx);
  assert.equal(elemento("fe-anno").value, String(anno));
  assert.deepEqual(Array.from(tabella.righe), [fattura]);
  assert.match(tabella.colonne.find((c) => c.t === "Data").v(fattura), /fine periodo/);
  const dettaglio = nodo("div");
  await tabella.opzioni.dettaglio(fattura, dettaglio);
  const testo = JSON.stringify(dettaglio.figli);
  assert.match(testo, /PDF aziendale verificato/);
  assert.match(testo, /Scadenza da verificare/);
  assert.ok(testo.includes(anno + "-08-21"));
  assert.ok(!testo.includes(anno + "-10-15"));
  elemento("fe-anno").value = "";
  await vm.runInContext("caricaEstere()", ctx);
  assert.equal(elemento("fe-anno").value, "");
  assert.equal(tabella.righe[0].data, null);
  console.log("Fatture estere: anno, fonti delle date e promemoria verificati");
})().catch((err) => { console.error(err); process.exitCode = 1; });
