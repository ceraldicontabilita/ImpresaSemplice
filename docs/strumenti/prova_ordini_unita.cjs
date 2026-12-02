const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const sorgente = fs.readFileSync(path.join(__dirname, "../../src/js/13-ordini-ai-fornitori-sul-database-di-im.js"), "utf8");
const fineFunzioni = sorgente.indexOf("  // nome del prodotto senza misure e confezioni");
assert.ok(fineFunzioni > 0);

const righe = [
  { soggetto_id: "saima", chiave: "saima-1", prezzo_per_kg: 8.187 },
  { soggetto_id: "rondinella", chiave: "mandolpan-15kg", prezzo_per_kg: 3.5152, prezzo_per_confezione: 52.72727,
    prezzo_acquisto: 52.72727, unita_acquisto: "Cf", articolo_fornitore: "MANDOLPAN 15 kg", fattura: "1601", data_fattura: "2026-08-24" },
  { soggetto_id: "mepa", chiave: "mandorlita-2kg", prezzo_per_kg: 7.315, prezzo_per_confezione: 14.63 },
  { soggetto_id: "cessato", chiave: "fuori-catalogo", prezzo_per_kg: 1 },
].map(riga => ({ ...riga, nome_nostro_id: "pasta-di-mandorla", fornitore: riga.soggetto_id }));

function el(tipo, attributi, ...figli) {
  return {
    tipo, figli, ...attributi, disabled: Object.hasOwn(attributi ?? {}, "disabled"),
    append(...nodi) { this.figli.push(...nodi); },
    addEventListener(evento, funzione) { this[evento] = funzione; },
  };
}

const chiamate = [];
const db = {
  async rpc(nome, argomenti) { chiamate.push({ nome, argomenti }); return {}; },
  from() { return { select: () => ({ is: () => ({ is: () => ({ order: async () => ({ data: [] }) }) }) }) }; },
};

(async () => {
  const contesto = {
    assert, righe, el, db, euro: String, data: String, disegnaCarrelloOrdini() {},
    $: () => ({ querySelectorAll: () => [] }),
  };
  await vm.runInNewContext(sorgente.slice(0, fineFunzioni) + `
    (async () => {
      orForn = righe.slice(0, 3);
      orConfrontoAll = righe;
      const blocco = bloccoOrdinePrezzo(righe[0]);
      assert.equal(blocco.unita, "€/kg");
      assert.equal(blocco.migliore.chiave, "mandolpan-15kg");
      assert.equal(bloccoOrdinePrezzo(righe[1]), null);
      const articolo = rigaArticolo({ ...righe[1], descrizione: "MANDOLPAN 15 kg", prezzo_unitario: 52.72727 }, false);
      const rigaComandi = articolo.figli.find(nodo => nodo.tipo === "div");
      const pulsante = rigaComandi.figli.find(nodo => nodo.tipo === "button");
      assert.equal(pulsante.figli[0], "+ Carrello");
      assert.equal(pulsante.disabled, false);
      assert.equal(differenzaPrezzo(righe[1], "prezzo_per_confezione", righe).minimo, 14.63);
      assert.equal(bloccoOrdinePrezzo(righe[2]).migliore.soggetto_id, "rondinella");
      const scheda = sceltaFornitoreConveniente(blocco);
      const comandi = scheda.figli.find(nodo => nodo.tipo === "div");
      comandi.figli.find(nodo => nodo.tipo === "input").value = "2";
      await comandi.figli.find(nodo => nodo.tipo === "button").click();
    })()
  `, contesto);

  assert.deepEqual(JSON.parse(JSON.stringify(chiamate)), [{
    nome: "ordini_carrello_aggiungi",
    argomenti: {
      p_soggetto: "rondinella", p_chiave: "mandolpan-15kg", p_descrizione: "MANDOLPAN 15 kg",
      p_unita: "Cf", p_quantita: 2, p_prezzo: 52.72727, p_nota: null,
    },
  }]);
  console.log("Prezzi Ordini: alternativa selezionabile e quantità nella sua unità di acquisto");
})().catch(errore => { console.error(errore); process.exitCode = 1; });
