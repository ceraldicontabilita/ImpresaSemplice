// Esegue il pannello Ritenute con riscontri documentati e mesi senza quietanza.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const pagina = fs.readFileSync(path.join(__dirname, "../../src/js/17-ritenute-d-acconto.js"), "utf8");

function nodo(tag, attrs, ...figli) {
  return { tag, figli, append(...v) { this.figli.push(...v); }, replaceChildren(...v) { this.figli = v; }, addEventListener() {} };
}
async function prova(mesi, fatture = []) {
  const corpo = nodo("div"), tabelle = [];
  let cifre;
  const db = { from(tabella) { return { select() { return this; }, order() { return this; }, data: tabella === "ritenute_mese" ? mesi : fatture }; } };
  await vm.runInNewContext(pagina + "\ncaricaRitenute()", {
    db, $: () => corpo, el: nodo, euro: (v) => v == null ? "non indicato" : v + " €", data: (v) => v, avviso() {},
    tutteLePagine: (q) => q(), cifreGC: (v) => { cifre = Object.fromEntries(v); }, etichettaGC: (v) => v,
    tabellaGC: (col, righe, opzioni) => { tabelle.push({ col, righe, opzioni }); },
  });
  return { cifre, tab: tabelle[0], fatture: tabelle[1] };
}
(async () => {
  const aperto = { anno: 2026, mese: 10, ritenute_fatture: 210, differenza: null, versato_f24: null, protocolli: null,
    scadenza: "2026-11-16", fonte_scadenza: "Regola del gestionale per il 1040", esito: "Versamento da verificare" };
  const coperto = { ...aperto, mese: 6, versato_f24: 210, differenza: 0, esito: "Versato, torna", protocolli: ["PROVA-01"] };
  const uno = await prova([aperto]);
  assert.equal(uno.cifre["Mesi con versamento da verificare"], "1");
  assert.equal(uno.cifre["Versamenti con quietanza F24 1040"], "Nessuna quietanza abbinata");
  const cella = (tab, titolo, riga) => tab.col.find((c) => c.t === titolo).v(riga);
  assert.equal(cella(uno.tab, "Differenza", aperto), "Da verificare");
  assert.match(cella(uno.tab, "Scadenza", aperto), /2026-11-16.*Regola del gestionale/);
  const det = nodo("div"); uno.tab.opzioni.dettaglio(aperto, det);
  assert.match(JSON.stringify(det.figli), /Nessuna quietanza F24 abbinata/);
  const due = await prova([aperto, coperto]);
  assert.equal(due.cifre["Versamenti con quietanza F24 1040"], "210 €");
  assert.equal(cella(due.tab, "Differenza", coperto), "0 €");
  due.tab.opzioni.dettaglio(coperto, det);
  assert.match(JSON.stringify(det.figli), /PROVA-01/);
  const sospeso = {
    ...coperto, mese: 10, ritenute_fatture: null, differenza: null,
    n_fatture_da_verificare: 1, esito: "Attribuzione ritenute da verificare",
  };
  const parziale = {
    fornitore: "Professionista di prova", numero: "TEST-1", data: "2025-12-30",
    imponibile: 100, ritenuta: 20, netto_da_pagare: 102,
    pagata_il: null, stato_riscontro: "pagamento_parziale", importo_documentato: 51,
    ultima_data_documentata: "2026-10-12", mesi_riscontro: ["2026-10-01"],
  };
  const tre = await prova([sospeso], [parziale]);
  assert.equal(tre.cifre["Ritenute attribuite 2026"], "Nessuna attribuita");
  assert.equal(tre.cifre["Fatture con ritenuta da attribuire"], "1");
  assert.equal(cella(tre.tab, "Ritenute attribuite", sospeso), "Da verificare");
  assert.equal(cella(tre.tab, "Versato F24 1040", sospeso), "210 €");
  assert.equal(cella(tre.tab, "Differenza", sospeso), "Da verificare");
  assert.equal(cella(tre.tab, "Fatture", sospeso), "1 da verificare");
  assert.equal(cella(tre.fatture, "Riscontro pagamento", parziale), "pagamento parziale");
  tre.fatture.opzioni.dettaglio(parziale, det);
  assert.match(JSON.stringify(det.figli), /Pagamenti documentati: 51 €/);
  console.log("Ritenute: date, prove e differenze verificate");
})().catch((err) => { console.error(err); process.exitCode = 1; });
