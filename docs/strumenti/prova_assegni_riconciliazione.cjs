const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const assert = require("node:assert/strict");

const leggi = (nome) => fs.readFileSync(path.join(__dirname, "../../src/js", nome), "utf8");
const registro = leggi("37-hr-assunzione-e-contratti.js");
const banca = leggi("38-assegni.js");

const el = (tag, attrs = {}, ...figli) => ({
  tag, attrs, figli,
  append(...elementi) { this.figli.push(...elementi); },
  replaceChildren(...elementi) { this.figli = elementi; },
  addEventListener() {},
});
const elementi = new Map();
const $ = (id) => {
  if (!elementi.has(id)) elementi.set(id, el("div", { id }));
  return elementi.get(id);
};
const tabellaGC = (colonne, righe, opzioni) => ({ colonne, righe, opzioni });
const c = vm.createContext({ el, $, tabellaGC, cifreGC: () => el("div"), oggiRoma: () => "2026-12-01",
  euro: String, data: String, etichettaGC: (testo) => testo });
const carica = (s) => vm.runInContext(s, c);
carica(registro.slice(registro.indexOf("  const AS_STATI"), registro.indexOf("  /* COLLEGAMENTI e AUTO")));
carica(banca);

const movimento = (id, stato, opzioni = {}) => ({ assegno_id: id, movimento_id: "m-" + id, stato,
  numero: id, data: "2026-01-05", importo: 100, ...opzioni });
const chiuso = movimento("0200000001", "riconciliato");
const aperto = movimento("0200000002", "registrato_da_collegare");
const parziale = movimento("0200000003", "collegato_in_parte", { fatture_fornitori: "Fornitore A" });
const inConferma = movimento("0200000004", "riconciliato");
const storico = movimento("0200000005", "registrato_da_collegare", { data: "2025-12-31" });
const conferma = { movimento_id: inConferma.movimento_id, confermato_il: null };
const rigaRegistro = (x) => ({ id: x.assegno_id, movimento_id: x.movimento_id, numero: x.numero,
  stato_ciclo: "da_verificare", data_emissione: "2025-12-30", origine: "banca", fornitore_fattura: x.fatture_fornitori });
Object.assign(c, { movimenti: [chiuso, aperto, parziale, inConferma], storico, conferma,
  schede: [chiuso, aperto, parziale, inConferma, storico].map(rigaRegistro) });

carica(`
  assegniBanca = movimenti;
  assegniConferme = asMappaConferme([conferma]);
  disegnaAssegni();
  asMovimentiRegistro = new Map([...movimenti, storico].map((x) => [x.assegno_id, [x]]));
  asConfermeRegistro = assegniConferme;
  asReg = schede;
  aggiornaListaRegistro();
`);
const apertiBanca = $("lista-assegni-aperti").figli[0];
assert.deepEqual(Array.from(apertiBanca.righe), [aperto, parziale, inConferma]);
assert.deepEqual(Array.from($("lista-assegni").figli[0].righe), [chiuso]);
assert.equal(apertiBanca.opzioni.classe(aperto), "giallo");
const dettaglio = apertiBanca.colonne.find((x) => x.t === "Dettaglio");
assert.match(dettaglio.v(aperto).figli[1].figli[0], /copia dell’assegno o la matrice del carnet/);
assert.equal(dettaglio.v(parziale).figli[0].figli[0], "Fornitore A");
const azioni = apertiBanca.colonne.find((x) => x.t === "Azioni");
assert.equal(azioni.v(aperto).figli[0].attrs.href, "#/s3/registro-assegni/" + aperto.assegno_id);

const [, sezioneAperti, sezioneAltri] = $("rg-lista").figli;
assert.equal(sezioneAperti.figli[0].figli[0], "Assegni da riconciliare");
assert.deepEqual(Array.from(sezioneAperti.figli[1].righe, (x) => x.id), [aperto, parziale, inConferma].map((x) => x.assegno_id));
assert.deepEqual(Array.from(sezioneAltri.figli[1].righe, (x) => x.id), [chiuso.assegno_id]);
assert.equal(carica("asStatoRegistro(schede[0])"), "Riconciliato in banca");
assert.equal(carica("asStatoRegistro(schede[3])"), "Associazione da confermare");
carica('asFiltro.verificare = true; aggiornaListaRegistro()');
assert.equal($("rg-lista").figli.length, 2);
conferma.confermato_il = "2026-12-02";
carica("disegnaAssegni(); aggiornaListaRegistro()");
assert.equal($("as-aperti").textContent, 2);
assert.equal($("rg-lista").figli[1].figli[1].righe.length, 2);

console.log("Assegni: addebiti aperti evidenziati, conferme pendenti, documento del beneficiario e filtro per data di addebito.");
