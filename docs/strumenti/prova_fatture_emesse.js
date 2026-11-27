// Esegue la pagina e il lettore paginato reali con risposte isolate.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const src = path.join(__dirname, "../../src/js");
const sorgenti = fs.readdirSync(src).filter((p) => p.endsWith(".js")).map((p) => fs.readFileSync(path.join(src, p), "utf8"));
const helper = sorgenti.join("\n").match(/  async function tutteLePagine\([\s\S]*?\n  \}/)[0];
const pagina = fs.readFileSync(path.join(src, "81-fatture-emesse.js"), "utf8");
function nodo(tag, attrs, ...figli) {
  return { tag, figli, append(...nuovi) { this.figli.push(...nuovi); }, replaceChildren(...nuovi) { this.figli = nuovi; } };
}
async function prova(n, erroreDopo) {
  const righe = Array.from({ length: n }, (_, i) => ({ id: i, soggetto_id: i === n - 1 ? "ultimo" : "primo",
    cessionario_nome: i === n - 1 ? "Ultimo cliente" : "Primo cliente", importo_totale: i === n - 1 ? 7 : 1 }));
  const box = nodo("div"), intervalli = [];
  const db = { from() { return { select() { return this; }, order() { return this; }, range(da, a) {
    intervalli.push(da); return da === erroreDopo ? { error: { message: "interruzione" } } : { data: righe.slice(da, a + 1) };
  } }; } };
  const ctx = { db, $: () => box, el: nodo, soldi: String, cifreGC: (v) => v, tabellaGC: (_, r) => r,
    pulsanteGC: (nome, click) => ({ nome, click }) };
  await vm.runInNewContext(helper + "\n" + pagina + "\ncaricaEmesse()", ctx);
  if (erroreDopo !== undefined) {
    assert.match(box.textContent, /interruzione/); assert.equal(box.figli.length, 0); return;
  }
  assert.equal(box.figli[0][0][1], String(n + 6)); assert.equal(box.figli[0][1][1], String(n));
  const elenco = box.figli[1], visitati = [];
  while (true) {
    visitati.push(...elenco.figli[0].map((x) => x.id));
    const avanti = elenco.figli[1].figli[2];
    if (avanti.disabled) break;
    avanti.click();
  }
  assert.deepEqual(visitati, righe.map((x) => x.id));
  assert.equal(box.figli[3].find((x) => x.nome === "Ultimo cliente").tot, 7);
  if (n > 1000) assert.deepEqual(intervalli, [0, 1000]);
}
(async () => {
  await prova(501); await prova(1001); await prova(1001, 1000);
  console.log("Fatture emesse: importi, clienti, pagine complete e interruzione verificati.");
})().catch((err) => { console.error(err); process.exitCode = 1; });
