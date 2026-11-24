// Prova a tappeto della fluidità (22/11/2026): tutte le pagine a più larghezze, con righe finte lunghe (stub_righe.txt). Cerca bottoni spezzati lettera per lettera, tabelle che scorrono di lato, tabelle collassate e pagine più larghe dello schermo.
// Uso (server su public/ sulla porta 8790): node prova_fluida.js index.html 390,768,840,1024,1280,1600  (una larghezza per volta se serve tempo)
const { chromium } = require('playwright'); const fs = require('fs');
const src = fs.readFileSync(__dirname + '/../../public/index.html', 'utf8') + fs.readFileSync(__dirname + '/../../public/app.js', 'utf8'); // dal 23/11/2026 il codice sta in public/app.js (costruito da src/js)
// routes da SEZIONI
const routes = []; let sez = null;
src.split('\n').forEach((l) => { const m = l.match(/^\s*\{ id: "(s\d+)", nome:/); if (m) sez = m[1]; const re = /\{ id: "([a-z0-9-]+)", nome: "([^"]+)", pannello: "([a-z0-9]+)"/g; let k; while (sez && (k = re.exec(l))) routes.push([sez, k[1], k[2]]); });
const base = fs.readFileSync(__dirname + '/stub_righe.txt', 'utf8').replace('${JSON.stringify(modo)}', '"pieno"');
const pagina = process.argv[2] || 'index.html'; const larghezze = (process.argv[3] || '390,768,840,1024,1280,1600').split(',').map(Number);
(async () => { const b = await chromium.launch(); const tot = {};
 for (const W of larghezze) { const ctx = await b.newContext({ viewport: { width: W, height: W < 600 ? 800 : 800 } }); const p = await ctx.newPage();
  await p.route(/supabase-js|supabase\.min|@supabase/, (r) => r.fulfill({ contentType: 'application/javascript', body: base }));
  await p.route(/functions\/v1\//, (r) => r.fulfill({ status: 200, contentType: 'application/json', headers: { 'access-control-allow-origin': '*' }, body: '{}' }));
  await p.goto('http://localhost:8790/' + pagina, { waitUntil: 'domcontentloaded' }); await p.waitForTimeout(1200);
  const probl = [];
  for (const [s, id, nome] of routes) { await p.evaluate((h) => { location.hash = h; }, '#/' + s + '/' + id); await p.waitForTimeout(350);
   const r = await p.evaluate(() => { const v = document.querySelector('#v-elenco'); const out = { lettere: 0, scorre: 0, zero: 0, alte: 0, pag: document.documentElement.scrollWidth - document.documentElement.clientWidth };
    document.querySelectorAll('.gc-tw').forEach((t) => { const r = t.getBoundingClientRect(); if (r.width === 0 && t.offsetParent !== null && t.querySelector('table')) out.zero++; if (t.scrollWidth - t.clientWidth > 2 && r.width > 0) out.scorre++; });
    document.querySelectorAll('.gc-tw td button, .gc-tw td a.btn').forEach((e) => { const r = e.getBoundingClientRect(); const t = (e.textContent || '').trim(); if (r.width > 0 && t.length >= 6 && r.height > 130) out.alte++; if (r.width > 0 && t.length >= 6 && r.width < 46) out.lettere++; });
    return out; });
   if (r.lettere || r.scorre || r.zero || r.alte || r.pag > 2) probl.push(nome + ' ' + JSON.stringify(r)); }
  tot[W] = probl; console.log(W + 'px:', probl.length, 'pagine con problemi', probl.slice(0, 6).join(' | ')); await ctx.close(); }
 await b.close(); if (Object.values(tot).some((v) => v.length)) process.exitCode = 1; })();
