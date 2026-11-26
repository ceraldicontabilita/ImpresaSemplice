// Collaudo delle pagine effettivamente raggiungibili dalla navigazione (26/11/2026).
// Avviare il server su public/ alla porta 8790 e ripetere con MODO=pieno, vuoto, errore.
// Il test ricava le aree e le pagine dal menu renderizzato, verifica che ciascuna apra un pannello
// visibile e che il caricamento termini; fallisce se un'area o una pagina non viene raggiunta.
'use strict';
const { chromium } = require('playwright');
const fs = require('fs');
const R = __dirname + '/../../';
const stubBase = fs.readFileSync(R + 'docs/strumenti/stub_righe.txt', 'utf8');
const modo = process.env.MODO || 'pieno';
const stub = stubBase.replace('${JSON.stringify(modo)}', JSON.stringify(modo));
const URL = 'http://localhost:8790/index.html';
const attese = new Map();
const errori = [];
let paginaCorrente = 'avvio';

function registra(tipo, dettaglio) {
  const lista = attese.get(paginaCorrente) || [];
  lista.push(tipo + ': ' + String(dettaglio).slice(0, 180));
  attese.set(paginaCorrente, lista);
}

(async () => {
  const browser = await chromium.launch();
  const context = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const page = await context.newPage();
  page.on('pageerror', e => registra('eccezione JS', e.message));
  page.on('console', msg => { if (msg.type() === 'error') registra('console', msg.text()); });
  page.on('requestfailed', req => {
    if (new URL(req.url()).origin === 'http://localhost:8790') registra('richiesta fallita', req.url() + ' ' + (req.failure()?.errorText || ''));
  });
  page.on('response', res => {
    if (new URL(res.url()).origin === 'http://localhost:8790' && res.status() >= 400) registra('HTTP ' + res.status(), res.url());
  });
  await page.route(/supabase-js|supabase\.min|@supabase/, route => route.fulfill({ contentType: 'application/javascript', body: stub }));
  await page.route(/functions\/v1\//, route => route.fulfill({
    status: 200, contentType: 'application/json',
    headers: { 'access-control-allow-origin': '*' }, body: '{}'
  }));
  try {
    await page.goto(URL, { waitUntil: 'domcontentloaded' });
    await page.waitForSelector('#toplinks a[href^="#/"]', { timeout: 15000 });
    await page.waitForFunction(() => document.querySelectorAll('#toplinks a[href^="#/"]').length === 5, null, { timeout: 10000 });

    const aree = await page.locator('#toplinks a[href^="#/"]').evaluateAll(links =>
      links.map(a => ({ nome: a.textContent.trim(), href: a.getAttribute('href') })));
    const rotte = new Map();
    for (const area of aree) {
      paginaCorrente = area.nome + ' / menu';
      await page.locator('#toplinks a').filter({ hasText: area.nome }).first().click();
      await page.locator('#b-menu').click();
      await page.waitForFunction(() => document.querySelectorAll('#menu-lat a[href^="#/s"]').length > 0, null, { timeout: 10000 });
      const voci = await page.locator('#menu-lat a[href^="#/s"]').evaluateAll(links =>
        links.map(a => ({ href: a.getAttribute('href'), nome: a.innerText.trim() }))
          .filter(x => /^#\/s\d+\/[a-z0-9-]+$/i.test(x.href || '')));
      if (!voci.length) errori.push(area.nome + ': menu senza pagine raggiungibili');
      for (const voce of voci) rotte.set(voce.href, voce.nome);
    }
    if (aree.length !== 5) errori.push('Menu aree: attese 5, trovate ' + aree.length);
    if (!rotte.size) throw new Error('Nessuna pagina trovata nei menu');

    for (const [hash, nome] of rotte) {
      paginaCorrente = nome + ' (' + hash + ')';
      try {
        await page.evaluate(h => { location.hash = h; }, hash);
        await page.waitForFunction(() => {
          const pannelli = [...document.querySelectorAll('main [id^="p-"]')];
          return pannelli.some(el => !el.hidden && el.getClientRects().length > 0);
        }, null, { timeout: 12000 });
        const stato = await page.evaluate(() => {
          const pannelli = [...document.querySelectorAll('main [id^="p-"]')]
            .filter(el => !el.hidden && el.getClientRects().length > 0);
          const contenuto = (document.querySelector('#main-content')?.innerText || '').trim();
          return { pannelli: pannelli.map(el => el.id), testoVisibile: contenuto.length };
        });
        if (!stato.pannelli.length) throw new Error('Nessun pannello visibile');
        if (!stato.testoVisibile) throw new Error('Pagina senza contenuto visibile');

        // Apre le schede accessibili della pagina e prova le prime righe, senza salvare dati.
        const n = await page.locator('#schede button').count();
        for (let i = 0; i < n; i++) {
          await page.locator('#schede button').nth(i).click();
          await page.waitForFunction(() => [...document.querySelectorAll('main [id^="p-"]')]
            .some(el => !el.hidden && el.getClientRects().length > 0), null, { timeout: 8000 });
        }
        await page.evaluate(() => {
          [...document.querySelectorAll('table.gc tbody tr')].filter(r => r.offsetParent).slice(0, 4)
            .forEach(r => { const c = r.querySelector('td'); if (c) c.click(); });
        });
      } catch (e) {
        errori.push(paginaCorrente + ': ' + e.message);
      }
    }

    console.log('aree', aree.length, '| pagine da menu', rotte.size, '| modo', modo);
    for (const [pagina, problemi] of attese) {
      for (const problema of problemi) console.log(pagina + ' → ' + problema);
    }
    for (const errore of errori) console.log('ERRORE → ' + errore);
    if (attese.size || errori.length) process.exitCode = 1;
  } finally {
    await browser.close();
  }
})().catch(e => { console.error(e); process.exitCode = 1; });
