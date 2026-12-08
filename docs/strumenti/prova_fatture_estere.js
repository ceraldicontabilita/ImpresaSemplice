// Ricezione, fine periodo e addebito appartengono a prove distinte.
// Autofattura: stato, filtro, registrazione e ravvedimento proposto (08/12/2026).
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const sorgente = fs.readFileSync(path.join(__dirname, "../../src/js/58-fatture-estere.js"), "utf8");
function nodo(tag, attrs, ...figli) {
  return { tag, attrs, figli, dataset: {}, value: "", disabled: false,
    get childNodes() { return this.figli; },
    append(...v) { this.figli.push(...v); },
    replaceChildren(...v) { this.figli = v; },
    addEventListener(tipo, fn) { this["on" + tipo] = fn; } };
}
const testoDi = (n) => JSON.stringify(n, (k, v) => (k === "attrs" ? undefined : v));

(async () => {
  const elementi = new Map();
  const elemento = (id) => {
    if (!elementi.has(id)) elementi.set(id, nodo("div"));
    return elementi.get(id);
  };
  const anno = new Date().getFullYear();
  const fattura = {
    documento_id: "d1",
    data: anno + "-09-01", periodo_documento_dal: anno + "-08-01", periodo_documento_al: anno + "-09-01",
    data_ricezione: anno + "-08-20", fonte_ricezione: "PDF aziendale verificato",
    avviso_commercialista: "Promemoria per lo studio", data_promemoria_studio: null,
    scadenza_integrazione: anno + "-10-15", data_carta: anno + "-08-21",
    fornitore: "Fornitore di prova", valuta: "USD", totale: 29.41, tipo_proposto: "TD17 integrazione (servizi da fornitore UE)",
  };
  const seconda = { ...fattura, documento_id: "d2", numero: "N2", fornitore: "Secondo fornitore", avviso_commercialista: null };
  const controllo = [
    { documento_id: "d1", stato_autofattura: "scaduta: da emettere", scadenza_integrazione: anno + "-10-15", giorni_ritardo: 30 },
    { documento_id: "d2", stato_autofattura: "emessa in ritardo", scadenza_integrazione: anno + "-10-15", giorni_ritardo: 52,
      autofattura_numero: "AF01 9/26", autofattura_data: anno + "-12-06", autofattura_inviata_il: anno + "-12-06", autofattura_fonte: "dichiarazione" },
  ];
  const proposte = [{ fornitore: "Secondo fornitore", mese_liquidazione: anno + "-08-01", violazione_il: anno + "-10-15", fatture: 1, da_emettere: 0,
    riduzione: "1/9", lettera: "a-bis)", sanzione_ridotta: 55.56, anno_riferimento: anno, stato_proposta: "pronto per F24: da confermare con lo studio",
    numeri_fatture: ["N2"], autofatture: ["AF01 9/26"] }];
  const chiamate = [];
  const db = {
    from: (vista) => {
      const risultato = { data: vista === "fatture_estere_autofattura_controllo" ? controllo : proposte, error: null };
      const q = { select: () => q, order: () => q, then: (ok, ko) => Promise.resolve(risultato).then(ok, ko) };
      return q;
    },
    rpc: async (nome, parametri) => { chiamate.push([nome, parametri]); return { error: null }; },
  };
  const tabelle = [];
  const ctx = vm.createContext({
    $: elemento, el: nodo, data: (d) => d, euro: (v) => "€ " + Number(v).toFixed(2), db,
    avviso: () => {}, window: { prompt: () => "pagata con carta personale" },
    etichettaGC: (t, tipo) => nodo("span", { class: "tag " + tipo }, t),
    pulsanteGC: (t, fn) => { const b = nodo("button", {}, t); b.clic = () => fn(b); return b; },
    originaleArchivioUrl: String, originaleArchivioDocumentoUrl: String,
    listaCopia: async () => ({ data: [{ data: null }, fattura, seconda] }),
    tabellaGC: (colonne, righe, opzioni) => { tabelle.push({ colonne, righe, opzioni }); return nodo("table"); },
  });
  vm.runInContext(sorgente, ctx);
  await vm.runInContext("caricaEstere()", ctx);
  assert.equal(elemento("fe-anno").value, String(anno));
  const lista = tabelle[tabelle.length - 1];
  assert.equal(lista.righe.length, 2);
  assert.equal(lista.righe[0].af.stato_autofattura, "scaduta: da emettere");
  assert.match(lista.colonne.find((c) => c.t === "Data").v(lista.righe[0]), /fine periodo/);
  assert.match(testoDi(lista.colonne.find((c) => c.t === "Autofattura").v(lista.righe[1])), /AF01 9\/26/);
  assert.equal(elemento("fe-af").textContent, 1);
  // Ravvedimento proposto: tabella con sanzione e codice 8911.
  const rav = tabelle.find((t) => t.colonne.some((c) => c.t === "Sanzione F24"));
  assert.ok(rav, "tabella del ravvedimento mancante");
  assert.match(testoDi(elemento("fe-rav").figli), /8911/);
  assert.match(testoDi(rav.colonne.find((c) => c.t === "Sanzione F24").v(rav.righe[0])), /55\.56/);
  // Dettaglio: prove distinte e modulo dell'autofattura.
  const dettaglio = nodo("div");
  await lista.opzioni.dettaglio(lista.righe[0], dettaglio);
  const testo = testoDi(dettaglio.figli);
  assert.match(testo, /PDF aziendale verificato/);
  assert.match(testo, /Scadenza da verificare/);
  assert.ok(testo.includes(anno + "-08-21"));
  assert.match(testo, /Registra l'autofattura/);
  // «Non dovuta» chiama la funzione del database con il motivo.
  const trova = (n, t) => n && typeof n === "object" ? (n.tag === "button" && n.figli[0] === t ? n : (n.figli || []).map((f) => trova(f, t)).find(Boolean)) : null;
  const nonDovuta = dettaglio.figli.map((f) => trova(f, "Non dovuta")).find(Boolean);
  await nonDovuta.clic();
  assert.equal(JSON.stringify(chiamate[0]), JSON.stringify(["fattura_estera_autofattura_non_dovuta", { p_fattura: "d1", p_motivo: "pagata con carta personale" }]));
  // Filtro: solo le autofatture in ritardo.
  elemento("fe-filtro").value = "ritardo";
  vm.runInContext("disegnaEstere()", ctx);
  assert.equal(tabelle[tabelle.length - 1].righe.length, 2);
  elemento("fe-filtro").value = "autofattura";
  vm.runInContext("disegnaEstere()", ctx);
  assert.equal(tabelle[tabelle.length - 1].righe.length, 1);
  elemento("fe-filtro").value = "";
  elemento("fe-anno").value = "";
  await vm.runInContext("caricaEstere()", ctx);
  assert.equal(elemento("fe-anno").value, "");
  assert.equal(tabelle[tabelle.length - 1].righe[0].data, null);
  console.log("Fatture estere: anno, fonti delle date, autofattura, filtri e ravvedimento proposto verificati");
})().catch((err) => { console.error(err); process.exitCode = 1; });
