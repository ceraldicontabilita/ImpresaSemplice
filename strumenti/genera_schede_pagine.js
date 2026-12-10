#!/usr/bin/env node
// Genera docs/PAGINE.md: una scheda per ogni pagina del gestionale (scopo, chi, dati, scaletta operativa).
// L'elenco delle pagine viene dal codice (src/js/69 e 71); il contenuto scritto a mano sta in docs/pagine/schede.json.
// Uso: node strumenti/genera_schede_pagine.js [--controlla]
const fs = require("fs"), path = require("path");
const radice = path.join(__dirname, "..");
const leggi = (p) => fs.readFileSync(path.join(radice, p), "utf8");
const sez = leggi("src/js/69-sezioni-e-schede.js"), nav = leggi("src/js/71-navigazione-gestionalecloud.js");

const aree = [...nav.matchAll(/\{ id: "(\w+)", nome: "([^"]+)", sezioni: \[([^\]]+)\] \}/g)]
  .map((m) => ({ id: m[1], nome: m[2], sezioni: [...m[3].matchAll(/"(s\d+)"/g)].map((x) => x[1]) }));
const sezioni = [];
let corrente = null;
for (const riga of sez.split("\n")) {
  const s = riga.match(/^\s*\{ id: "(s\d+)", nome: "([^"]+)"/);
  if (s) { corrente = { id: s[1], nome: s[2], schede: [] }; sezioni.push(corrente); }
  for (const m of riga.matchAll(/\{ id: "([a-z0-9-]+)", nome: "([^"]+)"(?:, pannello: "(\w+)")?/g)) {
    if (/^s\d+$/.test(m[1]) || !corrente) continue;
    if (!corrente.schede.some((x) => x.id === m[1])) corrente.schede.push({ id: m[1], nome: m[2], pannello: m[3] || null });
  }
}
const manuali = JSON.parse(leggi("docs/pagine/schede.json"));
const rotte = new Set(sezioni.flatMap((z) => z.schede.map((s) => z.id + "/" + s.id)));
const orfane = Object.keys(manuali).filter((k) => !rotte.has(k));
if (orfane.length) { console.error("Schede senza pagina nel codice: " + orfane.join(", ")); process.exit(1); }

const righe = (t) => (t.length ? t.map((x) => "`" + x + "`").join(", ") : "nessuno");
function scheda(z, s) {
  const k = z.id + "/" + s.id, m = manuali[k];
  const out = ["#### " + s.nome, "", "Indirizzo: `#/" + k + "`" + (s.pannello ? "" : " (pagina ancora senza pannello)"), ""];
  if (!m) { out.push("Stato: scheda da compilare (scopo, scaletta e dati si scrivono in `docs/pagine/schede.json` prima di cambiare la pagina).", ""); return out; }
  out.push("Scopo: " + m.scopo, "", "Chi la usa: " + m.chi, "");
  if (m.legge) out.push("Legge: " + righe(m.legge), "");
  if (m.scrive) out.push("Scrive: " + righe(m.scrive), "");
  out.push("Scaletta operativa:");
  m.scaletta.forEach((p, i) => out.push((i + 1) + ". " + p));
  out.push("");
  return out;
}
let totale = 0, compilate = 0;
const ancora = (t) => t.toLowerCase().replace(/[`*_]/g, "").split("").filter((c) => /[\p{L}\p{N} -]/u.test(c)).join("").replace(/ /g, "-");
const corpo = [];
const tabella = [];
for (const a of aree) {
  const titolo = "Pagine: " + a.nome;
  corpo.push("## " + titolo, "");
  let n = 0, c = 0;
  for (const id of a.sezioni) {
    const z = sezioni.find((x) => x.id === id); if (!z) continue;
    corpo.push("### " + z.nome, "");
    for (const s of z.schede) { totale++; n++; if (manuali[z.id + "/" + s.id]) { compilate++; c++; } corpo.push(...scheda(z, s)); }
  }
  tabella.push("| [" + a.nome + "](#" + ancora(titolo) + ") | " + c + " | " + n + " |");
}
const testa = ["# Schede delle pagine", "",
  "Ogni pagina del gestionale ha una scheda: scopo, chi la usa, dati letti e scritti, scaletta operativa. Si scrive prima di cambiare la pagina ([piano](PROGETTO.md#piano-di-implementazione-lordine-in-cui-si-costruisce)). [Regole comuni](AGENT_RULES.md).", "",
  "File generato da `strumenti/genera_schede_pagine.js`. Non si modifica a mano: si scrive in `docs/pagine/schede.json`.", "",
  "| Area | Schede compilate | Pagine |", "| --- | --- | --- |", ...tabella, "",
  "Totale: " + compilate + " schede compilate su " + totale + " pagine.", ""];
const file = { "docs/PAGINE.md": [...testa, ...corpo].join("\n").replace(/\n+$/, "\n") };

let ko = 0;
for (const [p, t] of Object.entries(file)) {
  const f = path.join(radice, p);
  if (process.argv.includes("--controlla")) {
    if (!fs.existsSync(f) || fs.readFileSync(f, "utf8") !== t) { console.error("Da rigenerare: " + p); ko = 1; }
  } else fs.writeFileSync(f, t);
}
console.log((process.argv.includes("--controlla") ? "controllato " : "scritto ") + "docs/PAGINE.md: " + compilate + "/" + totale + " schede compilate");
process.exit(ko);
