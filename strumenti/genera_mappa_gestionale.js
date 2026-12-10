// Mappa del gestionale: ogni pagina → cosa carica → quali tabelle, viste e funzioni del database legge o scrive.
// Legge il codice (src/js). La parte database NON si copia: è nelle viste vive mappa_* (vedi la fine di docs/MAPPA_GESTIONALE.md).
// Uso:  node strumenti/genera_mappa_gestionale.js          scrive docs/MAPPA_GESTIONALE.md e docs/mappa/pagine.json
//       node strumenti/genera_mappa_gestionale.js --controlla   non scrive: esce con errore se la mappa non è aggiornata col codice
const fs = require('fs'), path = require('path');
const radice = path.join(__dirname, '..');
const cartellaJs = path.join(radice, 'src/js');
const file = fs.readdirSync(cartellaJs).filter((f) => f.endsWith('.js')).sort();
const testi = Object.fromEntries(file.map((f) => [f, fs.readFileSync(path.join(cartellaJs, f), 'utf8')]));

// ── 1. funzioni del codice, con corpo e file ─────────────────────────────────
function fineBlocco(t, i) { // i = posizione della «{»; ritorna la posizione della «}» che la chiude (ignora stringhe, commenti, template)
  let p = 0, k = i;
  for (; k < t.length; k++) {
    const c = t[k], n = t[k + 1];
    if (c === '/' && n === '/') { k = t.indexOf('\n', k); if (k < 0) return t.length; continue; }
    if (c === '/' && n === '*') { k = t.indexOf('*/', k) + 1; continue; }
    if (c === '"' || c === "'") { for (k++; k < t.length && t[k] !== c; k++) if (t[k] === '\\') k++; continue; }
    if (c === '`') { for (k++; k < t.length && t[k] !== '`'; k++) { if (t[k] === '\\') k++; else if (t[k] === '$' && t[k + 1] === '{') { k = fineBlocco(t, k + 1); } } continue; }
    if (c === '{') p++;
    else if (c === '}') { p--; if (p === 0) return k; }
  }
  return k;
}
const funzioni = {}; // nome → { file, corpo }
const rxF = /(?:async\s+)?function\s+([A-Za-z_$][\w$]*)\s*\(|(?:const|let|var)\s+([A-Za-z_$][\w$]*)\s*=\s*(?:async\s*)?(?:function\s*)?\(?[^=;(){}]*\)?\s*=>\s*\{?/g;
for (const f of file) {
  const t = testi[f]; let m; rxF.lastIndex = 0;
  while ((m = rxF.exec(t))) {
    const nome = m[1] || m[2]; const ini = t.indexOf('{', m.index + m[0].length - (m[0].endsWith('{') ? 1 : 0));
    let fine;
    if (m[0].endsWith('{')) fine = fineBlocco(t, m.index + m[0].length - 1);
    else if (m[1]) fine = fineBlocco(t, t.indexOf('{', m.index + m[0].length));
    else { fine = t.indexOf('\n', m.index); if (fine < 0) fine = t.length; }
    if (!funzioni[nome]) funzioni[nome] = { file: f, corpo: '' };
    funzioni[nome].corpo += t.slice(m.index, fine + 1) + '\n';
    void ini;
  }
}
const nomi = Object.keys(funzioni);

// ── 2. oggetti del database toccati da un pezzo di codice ────────────────────
function oggetti(corpo) {
  const r = { leggeScrive: new Set(), rpc: new Set(), storage: new Set(), edge: new Set(), testi: new Set(), dinamici: 0 };
  for (const m of corpo.matchAll(/db\s*\.\s*from\(\s*(["'`])([\w]+)\1/g)) r.leggeScrive.add(m[2]);
  for (const m of corpo.matchAll(/(?<![\w.])(?:db\s*\.\s*)?rpc\(\s*(["'`])([\w]+)\1/g)) r.rpc.add(m[2]);
  for (const m of corpo.matchAll(/db\s*\.\s*storage\s*\.\s*from\(\s*(["'`])([\w-]+)\1/g)) r.storage.add(m[2]);
  for (const m of corpo.matchAll(/functions\/v1\/([\w-]+)/g)) r.edge.add(m[1]);
  for (const m of corpo.matchAll(/(?:tutteLePagine|listaCopia|pagina)\(\s*(?:db\.from\(\s*)?(["'`])([\w]+)\1/g)) r.leggeScrive.add(m[2]);
  for (const m of corpo.matchAll(/(["'`])([a-z][a-z0-9]*(?:_[a-z0-9]+)+)\1/g)) r.testi.add(m[2]);
  r.dinamici = [...corpo.matchAll(/db\s*\.\s*from\(\s*[^"'`\s)]/g)].length + [...corpo.matchAll(/(?<![\w.])rpc\(\s*[^"'`\s)]/g)].length;
  return r;
}
const diretti = {}; for (const n of nomi) diretti[n] = oggetti(funzioni[n].corpo);
const chiamate = {}; for (const n of nomi) { const s = new Set(); for (const m of funzioni[n].corpo.matchAll(/(?<![\w$.])([A-Za-z_$][\w$]*)\s*\(/g)) if (funzioni[m[1]] && m[1] !== n) s.add(m[1]); chiamate[n] = s; }
// scrittura vs lettura: il tipo di chiamata sulla tabella dopo db.from("x")
function scritture(corpo) {
  const w = new Set();
  for (const m of corpo.matchAll(/db\s*\.\s*from\(\s*(["'`])(\w+)\1\s*\)\s*\.\s*(insert|update|upsert|delete)/g)) w.add(m[2]);
  for (const m of corpo.matchAll(/db\s*\.\s*from\(\s*(["'`])(\w+)\1\s*\)\s*\n?\s*\.\s*(insert|update|upsert|delete)/g)) w.add(m[2]);
  return w;
}

const FILE_GENERALI = new Set(['00-antebase.js', '00-base.js', '69-sezioni-e-schede.js', '70-impaginazione-del-vecchio-sito.js', '71-navigazione-gestionalecloud.js']);
function raggiungibili(inizio, soloFile) { // funzioni raggiunte dal loader; con soloFile=false anche UN passo in altri file (non si segue la navigazione generale)
  const visti = new Set([inizio]), coda = [inizio], file0 = funzioni[inizio].file;
  while (coda.length) { const n = coda.pop(); if (funzioni[n].file !== file0) continue; // le funzioni di altri file si contano ma non si espandono
    for (const c of chiamate[n] || []) { if (visti.has(c)) continue; const fc = funzioni[c].file; if (fc !== file0 && (soloFile || FILE_GENERALI.has(fc))) continue; visti.add(c); coda.push(c); } }
  return visti;
}

// ── 3. pagine: sezioni, voci e caricatori ────────────────────────────────────
const f69 = testi['69-sezioni-e-schede.js'], f71 = testi['71-navigazione-gestionalecloud.js'];
const ini = f69.indexOf('const SEZIONI = ['); const finS = fineBlocco(f69, f69.indexOf('[', ini) - 0) ;
let SEZIONI = [];
try { const dentro = f69.slice(f69.indexOf('[', ini), (function () { let p = 0, k = f69.indexOf('[', ini); for (; k < f69.length; k++) { if (f69[k] === '[') p++; else if (f69[k] === ']') { p--; if (!p) break; } } return k + 1; })());
  SEZIONI = new Function('VUOTA', 'return ' + dentro)((titolo, cosa, fonte, stato) => ({ titolo, cosa, fonte, stato })); } catch (e) { console.error('SEZIONI non letto: ' + e.message); process.exit(1); }
void finS;
const caricatori = {};
const bloccoCar = f71.match(/const caricatori = \{([\s\S]*?)\};/);
if (bloccoCar) for (const m of bloccoCar[1].matchAll(/(?:"([\w-]+)"|([A-Za-z_$][\w$]*))\s*:\s*([A-Za-z_$][\w$]*)/g)) caricatori[m[1] || m[2]] = m[3];
for (const m of f71.matchAll(/s\.pannello === "([\w-]+)"\)\s*([A-Za-z_$][\w$]*)\(/g)) caricatori[m[1]] = m[2];

caricatori.fatture = caricatori.fatture || 'caricaMese'; caricatori.importa = caricatori.importa || 'preparaFileImporta';
const pagine = [];
for (const z of SEZIONI) for (const s of z.schede) {
  const chiave = z.id + '/' + s.id, car = s.pannello ? caricatori[s.pannello] : null;
  const p = { k: chiave, sezione: z.nome, nome: s.nome, pannello: s.pannello || null, caricatore: car || null, file: car && funzioni[car] ? funzioni[car].file : null, vuota: !!s.vuota };
  if (car && funzioni[car]) {
    const stessi = raggiungibili(car, true), tutti = raggiungibili(car, false);
    const agg = (insieme) => { const r = { tabelle: new Set(), rpc: new Set(), storage: new Set(), edge: new Set(), scrive: new Set(), testi: new Set(), dinamici: 0 }; for (const n of insieme) { const o = diretti[n]; o.leggeScrive.forEach((x) => r.tabelle.add(x)); o.rpc.forEach((x) => r.rpc.add(x)); o.storage.forEach((x) => r.storage.add(x)); o.edge.forEach((x) => r.edge.add(x)); o.testi.forEach((x) => r.testi.add(x)); scritture(funzioni[n].corpo).forEach((x) => r.scrive.add(x)); r.dinamici += o.dinamici; } return r; };
    const a = agg(stessi), b = agg(tutti);
    p.testo = [...a.testi].filter((x) => !a.tabelle.has(x) && !a.rpc.has(x)).sort(); p.legge = [...a.tabelle].sort(); p.rpc = [...a.rpc].sort(); p.scrive = [...a.scrive].sort(); p.storage = [...a.storage].sort(); p.edge = [...a.edge].sort(); p.dinamici = a.dinamici;
    p.altrove = { tabelle: [...b.tabelle].filter((x) => !a.tabelle.has(x)).sort(), rpc: [...b.rpc].filter((x) => !a.rpc.has(x)).sort() };
  }
  pagine.push(p);
}
const nuovoJson = JSON.stringify(pagine, null, 1) + '\n', fileJson = path.join(radice, 'docs/mappa/pagine.json');
if (process.argv.includes('--controlla')) {
  const vecchio = fs.existsSync(fileJson) ? fs.readFileSync(fileJson, 'utf8') : '';
  if (vecchio !== nuovoJson) { console.error('La mappa del gestionale (docs/mappa/pagine.json) non è aggiornata col codice.\nLancia: node strumenti/genera_mappa_gestionale.js  e committa docs/MAPPA_GESTIONALE.md, docs/mappa/pagine.json e public/mappa-pagine.json'); process.exit(1); }
  console.log('la mappa del gestionale è aggiornata'); process.exit(0);
}
fs.mkdirSync(path.join(radice, 'docs/mappa'), { recursive: true });
fs.writeFileSync(fileJson, nuovoJson);
fs.writeFileSync(path.join(radice, 'public/mappa-pagine.json'), JSON.stringify(pagine));

// ── 4. riepilogo ──────────────────────────────────────────────────────────────
const usati = new Set(); pagine.forEach((p) => { (p.legge || []).forEach((x) => usati.add(x)); (p.altrove ? p.altrove.tabelle : []).forEach((x) => usati.add(x)); });
const rpcUsate = new Set(); pagine.forEach((p) => { (p.rpc || []).forEach((x) => rpcUsate.add(x)); (p.altrove ? p.altrove.rpc : []).forEach((x) => rpcUsate.add(x)); });

let md = '# Mappa del gestionale\n\nGenerata da `node strumenti/genera_mappa_gestionale.js` (non si scrive a mano). Dice, per ogni pagina: quale funzione la carica, quali tabelle/viste/funzioni del database usa, quali scrive.\n\n';
md += 'Fonte: il codice in `src/js`. I dati per pagina sono in `docs/mappa/pagine.json` (e in `public/mappa-pagine.json`, da cui la pagina Sistema > Mappa li carica nel database).\n\n';
md += '**Come si legge.** «Legge» = tabelle o viste interrogate dalla pagina o dalle funzioni del suo stesso file. «Scrive» = tabelle con insert/update/upsert/delete. «Funzioni» = RPC chiamate. «Anche via» = oggetti raggiunti passando da funzioni di altri file (per esempio il clic che apre una fattura). `dinamico` = il nome è in una variabile e non si legge dal codice.\n\n';
md += `Pagine: ${pagine.length} · con caricatore: ${pagine.filter((p) => p.caricatore).length} · vuote (solo scheda): ${pagine.filter((p) => p.vuota).length} · oggetti del database usati dalle pagine: ${usati.size} · funzioni del database chiamate: ${rpcUsate.size}\n\n`;
let sez = '';
for (const p of pagine) {
  if (p.sezione !== sez) { sez = p.sezione; md += `\n## ${sez}\n\n`; }
  md += `### ${p.k} · ${p.nome}\n`;
  if (p.vuota) { md += '- Pagina ancora vuota (solo scheda).\n\n'; continue; }
  if (!p.caricatore) { md += '- Nessun caricatore trovato.\n\n'; continue; }
  md += `- Si apre con \`${p.caricatore}()\` in \`src/js/${p.file}\`\n`;
  if (p.legge.length) md += `- Legge: ${p.legge.map((x) => '`' + x + '`').join(', ')}\n`;
  if (p.scrive.length) md += `- Scrive: ${p.scrive.map((x) => '`' + x + '`').join(', ')}\n`;
  if (p.rpc.length) md += `- Funzioni: ${p.rpc.map((x) => '`' + x + '()`').join(', ')}\n`;
  if (p.storage.length) md += `- File (storage): ${p.storage.join(', ')}\n`;
  if (p.edge.length) md += `- Edge function: ${p.edge.join(', ')}\n`;
  if (p.testo && p.testo.length) md += `- Nomi citati nel codice (possibili tabelle o viste passate in una variabile): ${p.testo.map((x) => '`' + x + '`').join(', ')}\n`;
  if (p.dinamici) md += `- ${p.dinamici} accessi con nome dinamico\n`;
  const alt = [...p.altrove.tabelle.map((x) => '`' + x + '`'), ...p.altrove.rpc.map((x) => '`' + x + '()`')];
  if (alt.length) md += `- Anche via altre pagine: ${alt.join(', ')}\n`;
  md += '\n';
}

md += `
## Come collegare queste pagine al database (viste vive, sempre aggiornate)

Il database calcola da solo le relazioni; non si copiano a mano in nessun file. Dopo aver caricato la mappa (Sistema > Mappa > «Aggiorna la mappa dal codice») si interroga così:

- \`select * from mappa_tabelle where stato_pagine = 'nessuna pagina la mostra'\` → tabelle che nessuna pagina mostra
- \`select * from mappa_tabelle where stato_collegamenti = 'nessun collegamento'\` → tabelle senza nessun legame con altre
- \`select * from mappa_tabella_pagine where tabella = 'fatture'\` → quali pagine arrivano a una tabella e per che strada (diretta, vista, funzione)
- \`select * from mappa_collegamenti where da_tabella = 'fatture' or a_tabella = 'fatture'\` → chiavi esterne di una tabella
- \`select * from mappa_viste_dipendenze where vista = 'fatture_da_pagare'\` → da cosa dipende una vista
- \`select * from mappa_funzioni_oggetti where funzione = 'fattura_emessa_corrispettivi'\` → tabelle citate nel corpo di una funzione
- \`select * from mappa_pagine_oggetti_elenco where pagina = 's3/previsione'\` → cosa usa una pagina

Limiti: una funzione che ne chiama un'altra non è seguita; i nomi di tabella in variabile (\`dinamico\`) non si leggono dal codice.
`;
fs.writeFileSync(path.join(radice, 'docs/MAPPA_GESTIONALE.md'), md);
console.log(`pagine ${pagine.length} (con caricatore ${pagine.filter((p) => p.caricatore).length}), tabelle usate ${usati.size}, rpc ${rpcUsate.size}`);
const senza = pagine.filter((p) => !p.vuota && !p.caricatore).map((p) => p.k); if (senza.length) console.log('senza caricatore: ' + senza.join(', '));
