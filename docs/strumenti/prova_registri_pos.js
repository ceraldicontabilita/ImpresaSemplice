// Verifica resa di una vendita mista, di un importo nullo e di una chiusura RT a zero.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const source = fs.readFileSync(path.join(__dirname, "../../src/js/03-coerenza-pos.js"), "utf8");
const context = vm.createContext({ euro: (x) => Number(x).toFixed(2), tabellaGC: (columns) => columns });
const table = vm.runInContext(source + "\ntabellaCoerenza([])", context);
const value = (name, row) => table.find((x) => x.t === name).v(row);
const mixed = { numia_letto: 867.30, sumup_letto: 721.30, pos_totale: 1588.60, xml_elettronico: 1629.50, differenza: 40.90 };
assert.equal(value("Numia",mixed),"867.30");
assert.equal(value("SumUp POS",mixed),"721.30");
assert.equal(value("POS confrontato",mixed),"1588.60");
assert.equal(value("Differenza",mixed),"40.90");
assert.equal(value("Elettronico XML",{ xml_elettronico:null }),"XML assente");
assert.equal(value("Elettronico XML",{ xml_elettronico:0 }),"0.00");
assert.equal(value("POS confrontato",{ pos_totale:0 }),"—");
assert.equal(value("POS confrontato",{ pos_totale:0, sumup_letto:0 }),"0.00");
assert.equal(value("Differenza",{ differenza:null }),"—");
console.log("Coerenza POS: circuiti, scarto, copertura assente e zero documentato verificati.");

async function verificaPrimaNota() {
  const elementi = new Map(), totali = {};
  const $ = (id) => {
    if (!elementi.has(id)) elementi.set(id, { value: "", addEventListener() {}, closest: () => totali, replaceChildren(...figli) { this.figli = figli; } });
    return elementi.get(id);
  };
  const righe = [
    { data: "2026-08-03", circuito: "NUMIA", importo: 867.30 },
    { data: "2026-08-03", circuito: "SUMUP", importo: 721.30 },
  ];
  const contesto = vm.createContext({
    $, euro: String, nomeMese: String, el: () => ({}), tabellaGC: (colonne, giorni) => giorni,
    db: { from(vista) {
      assert.equal(vista, "pos_registri_giorni");
      return { select() { return this; }, eq(campo, valore) {
        assert.equal(campo, "circuito");
        return { order() { return { data: righe.filter((x) => x.circuito === valore) }; } };
      } };
    } },
    tutteLePagine: async (query) => query(), scartiPrimaNota() {},
    NOTA_REGISTRO: {}, LIBRI_PN: {}, pnSequenza: 0, pnRegPrec: null,
  });
  const src = fs.readFileSync(path.join(__dirname, "../../src/js/40-provvisori.js"), "utf8");
  vm.runInContext(src, contesto);
  for (const [registro, circuito] of [["pos_numia","NUMIA"],["pos_sumup","SUMUP"]]) {
    $("pn-registro").value = registro;
    await vm.runInContext("disegnaPrimaNota()", contesto);
    assert.equal($("lista-pn").figli[0].length, 1);
    assert.equal($("lista-pn").figli[0][0].circuito, circuito);
    assert.equal(totali.hidden, true);
  }
}
verificaPrimaNota().catch((e) => { console.error(e); process.exitCode = 1; });
