// Misura lo scorrimento laterale DENTRO le tabelle (.gc-tw, .tw, .ced-tw) oltre a quello della pagina
const { chromium } = require('playwright'); const fs = require('fs');
const routes = JSON.parse(fs.readFileSync(__dirname + '/menu_routes.json', 'utf8'));
const W = Number(process.argv[2] || 1600), H = Number(process.argv[3] || 900);
const stub = fs.readFileSync(__dirname + '/stub_righe.txt', 'utf8').replace('${JSON.stringify(modo)}', '"vuoto"');
(async () => { const b = await chromium.launch(); const p = await (await b.newContext({ viewport: { width: W, height: H } })).newPage();
 await p.route(/supabase-js|supabase\.min|@supabase/, (r) => r.fulfill({ contentType: 'application/javascript', body: stub }));
 await p.route(/functions\/v1\//, (r) => r.fulfill({ status: 200, contentType: 'application/json', headers: { 'access-control-allow-origin': '*' }, body: '{}' }));
 await p.goto('http://localhost:8790/index.html', { waitUntil: 'domcontentloaded' }); await p.waitForTimeout(1500);
 const out = [];
 for (const [sez, id, nome, pann] of routes) {
   await p.evaluate((h) => { location.hash = h; }, '#/' + sez + '/' + id); await p.waitForTimeout(450);
   const r = await p.evaluate((pn) => { const e = document.getElementById('p-' + pn); if (!e || e.hidden) return null;
     return [...e.querySelectorAll('.gc-tw, .tw, .ced-tw, table')].filter((x) => x.getBoundingClientRect().width > 0).map((x) => ({ el: x.className || x.tagName, eccesso: x.scrollWidth - x.clientWidth, larg: x.clientWidth })).filter((x) => x.eccesso > 2); }, pann);
   if (r && r.length) out.push({ route: '#/' + sez + '/' + id, nome, tabelle: r });
 }
 console.log(W + 'px: pagine con scorrimento laterale dentro le tabelle:', out.length);
 out.forEach((x) => console.log(x.route.padEnd(36), x.nome.padEnd(30), x.tabelle.map((t) => t.el + '+' + t.eccesso).join(', ')));
 fs.writeFileSync(__dirname + '/tab_' + W + '.json', JSON.stringify(out, null, 1)); await b.close(); })();
