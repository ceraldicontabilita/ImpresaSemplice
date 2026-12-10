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
const BASE_URL = 'http://localhost:8790/index.html';
const attese = new Map();
const errori = [];
let paginaCorrente = 'avvio';

function inventarioConfigurato() {
  const sorgente = fs.readFileSync(R + 'src/js/69-sezioni-e-schede.js', 'utf8');
  const sezioni = [...sorgente.matchAll(/^\s*\{ id: "(s\d+)", nome: "([^"]+)"[^\n]*schede: \[([\s\S]*?)\]\s*\},?/gm)];
  if (sezioni.length !== 22) throw new Error('Configurazione menu: attese 22 sezioni, trovate ' + sezioni.length);
  const voci = [];
  const viste = new Set();
  for (const sezione of sezioni) {
    const schede = [...sezione[3].matchAll(/\{ id: "([a-z0-9-]+)", nome: "([^"]+)"([^}]*)\}/g)];
    for (const scheda of schede) {
      const id = sezione[1] + '/' + scheda[1];
      if (viste.has(id)) throw new Error('Scheda duplicata in src/: ' + id);
      viste.add(id);
      const dettagli = scheda[3];
      const pannello = (dettagli.match(/pannello:\s*"([^"]+)"/) || [])[1] || null;
      const vuota = /vuota:\s*VUOTA\(/.test(dettagli);
      if (!pannello && !vuota) throw new Error('Scheda senza pannello e senza stato vuoto: ' + id);
      voci.push({
        hash: '#/' + id,
        sezione: sezione[1],
        nome: scheda[2],
        pannello,
        vuota,
        nascosta: /nascosta:\s*true/.test(dettagli),
        gruppo: (dettagli.match(/gruppo:\s*"([^"]+)"/) || [])[1] || null
      });
    }
  }
  // La Vetrina è confluita nel Catalogo Menu; aggiunta Cassa pasticceria.
  const numeroSchedeAtteso = 129;
  if (voci.length !== numeroSchedeAtteso) throw new Error('Configurazione menu: attese ' + numeroSchedeAtteso + ' schede, trovate ' + voci.length);
  return voci;
}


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
    await page.goto(BASE_URL, { waitUntil: 'domcontentloaded' });
    await page.waitForSelector('#toplinks a[href^="#/"]', { timeout: 15000 });
    await page.waitForFunction(() => document.querySelectorAll('#toplinks a[href^="#/"]').length === 5, null, { timeout: 10000 });

    const aree = await page.locator('#toplinks a[href^="#/"]').evaluateAll(links =>
      links.map(a => ({ nome: a.textContent.trim(), href: a.getAttribute('href') })));
    async function apriArea(href) {
      const voce = page.locator('#toplinks a[href="' + href + '"]');
      if (await voce.getAttribute('aria-current') !== 'page') await voce.click();
      await page.locator('#toplinks a[href="' + href + '"][aria-current="page"]').waitFor({ timeout: 5000 });
    }
    const rotte = new Map();
    for (const area of aree) {
      paginaCorrente = area.nome + ' / menu';
      await apriArea(area.href);
      await page.waitForFunction(() => document.querySelectorAll('#menu-lat a[href^="#/s"]').length > 0, null, { timeout: 10000 });
      const voci = await page.locator('#menu-lat a[href^="#/s"]').evaluateAll(links =>
        links.map(a => ({ href: a.getAttribute('href'), nome: a.textContent.trim() }))
          .filter(x => /^#\/s\d+\/[a-z0-9-]+$/i.test(x.href || '')));
      if (!voci.length) errori.push(area.nome + ': menu senza pagine raggiungibili');
      for (const voce of voci) rotte.set(voce.href, { nome: voce.nome, areaHref: area.href });
    }
    if (aree.length !== 5) errori.push('Menu aree: attese 5, trovate ' + aree.length);
    if (!rotte.size) throw new Error('Nessuna pagina trovata nei menu');

    const inventario = inventarioConfigurato();
    const gruppiMenu = new Set();
    const atteseMenu = inventario.filter(voce => {
      if (!voce.pannello || voce.nascosta) return false;
      if (!voce.gruppo) return true;
      const chiave = voce.sezione + ':' + voce.gruppo;
      if (gruppiMenu.has(chiave)) return false;
      gruppiMenu.add(chiave);
      return true;
    });
    const menuAtteso = new Set(atteseMenu.map(voce => voce.hash));
    const menuTrovato = new Set(rotte.keys());
    for (const hash of menuAtteso) if (!menuTrovato.has(hash)) errori.push('Voce configurata assente dal menu: ' + hash);
    for (const hash of menuTrovato) if (!menuAtteso.has(hash)) errori.push('Voce menu non presente nella configurazione: ' + hash);
    // Richieste e Confronto prezzi sono schede interne di Ordini. Catalogo, Carta e Ordini condividono la voce Menu.
    const numeroVociMenuAtteso = 107;
    if (atteseMenu.length !== numeroVociMenuAtteso || rotte.size !== numeroVociMenuAtteso) {
      errori.push('Conteggio menu: attese ' + numeroVociMenuAtteso + ' voci visibili dalla configurazione, trovate ' + rotte.size);
    }

    for (const [hash, voce] of rotte) {
      const nome = voce.nome;
      paginaCorrente = nome + ' (' + hash + ')';
      try {
        // Il cambio di area ricostruisce il menu in hashchange. Apri il gruppo del menu già aggiornato.
        await apriArea(voce.areaHref);
        const selettore = 'a[href="' + hash + '"]';
        const link = page.locator('#menu-lat ' + selettore);
        const gruppo = page.locator('#menu-lat details:not([open])').filter({ has: page.locator(selettore) });
        if (await gruppo.count()) await gruppo.locator('summary').click();
        await link.click({ timeout: 5000 });
        await page.locator('#menu-lat ' + selettore + '[aria-current="page"]').waitFor({ timeout: 5000 });
        if (!(await link.isVisible())) throw new Error('Il gruppo della pagina attiva deve restare aperto');
        await page.waitForFunction(() => {
          const pannelli = [...document.querySelectorAll('main [id^="p-"]')];
          return pannelli.some(el => !el.hidden && el.getClientRects().length > 0);
        }, null, { timeout: 2500 });
        const stato = await page.evaluate(() => {
          const pannelli = [...document.querySelectorAll('main [id^="p-"]')]
            .filter(el => !el.hidden && el.getClientRects().length > 0);
          const contenuto = (document.querySelector('#main-content')?.innerText || '').trim();
          return { pannelli: pannelli.map(el => el.id), testoVisibile: contenuto.length };
        });
        if (!stato.pannelli.length) throw new Error('Nessun pannello visibile');
        if (!stato.testoVisibile) throw new Error('Pagina senza contenuto visibile');
        if (hash === '#/s2/atti' && modo === 'pieno') {
          await page.waitForFunction(() => document.querySelector('#at-tipo').options.length > 1, null, { timeout: 2500 });
        }

        // La rotta corrente è stata aperta dal menu; non attiva azioni sulle righe.
      } catch (e) {
        errori.push(paginaCorrente + ': ' + e.message);
      }
    }

    paginaCorrente = 'Ex Archivio Dolce';
    try {
      await page.goto(BASE_URL + '#/s14/archivio-dolce', { waitUntil: 'domcontentloaded' });
      await page.waitForURL('**/s14/ricette', { timeout: 5000 });
      await page.locator('#p-ricette').waitFor({ state: 'visible', timeout: 5000 });
    } catch (e) {
      errori.push(paginaCorrente + ': ' + e.message);
    }

    paginaCorrente = 'Ex Vetrina Menu';
    try {
      await page.goto(BASE_URL + '#/s18/vetrina', { waitUntil: 'domcontentloaded' });
      await page.waitForURL('**/s18/prodotti', { timeout: 5000 });
      await page.locator('#p-prodotti').waitFor({ state: 'visible', timeout: 5000 });
      if (await page.locator('#pr-filtro').inputValue() !== 'prezzi') throw new Error('Filtro prezzi mancanti non attivo');
    } catch (e) {
      errori.push(paginaCorrente + ': ' + e.message);
    }

    // Prova tutte le rotte dichiarate in src/, incluse schede interne e placeholder.
    for (const voce of inventario) {
      paginaCorrente = voce.nome + ' (' + voce.hash + ')';
      try {
        await page.goto(BASE_URL + voce.hash, { waitUntil: 'domcontentloaded' });
        if (voce.pannello) {
          const idPannello = 'p-' + voce.pannello;
          await page.waitForFunction(id => {
            const el = document.getElementById(id);
            return el && !el.hidden && el.getClientRects().length > 0;
          }, idPannello, { timeout: 5000 });
          const stato = await page.evaluate(id => {
            const el = document.getElementById(id);
            const testo = (el?.innerText || '').trim();
            const righe = testo.split(/\r?\n/).map(x => x.trim());
            const avviso = document.querySelector('#avviso');
            const erroreVisibile = !!avviso && !avviso.hidden && avviso.getClientRects().length > 0 && avviso.innerText.trim().length > 0;
            return {
              visibile: !!el && !el.hidden && el.getClientRects().length > 0,
              testo: testo.length,
              erroreVisibile,
              bloccato: righe.some(x => /^Carico(?:\.{3}|…)?$/i.test(x))
            };
          }, idPannello);
          if (!stato.visibile) throw new Error('Pannello atteso non visibile: ' + idPannello);
          if (!stato.testo && !stato.erroreVisibile) throw new Error('Pannello senza contenuto, stato vuoto o errore leggibile');
          if (stato.bloccato) throw new Error('Caricamento ancora bloccato');
        } else {
          await page.waitForFunction(() => {
            const el = document.querySelector('#p-vuota');
            return el && !el.hidden && el.getClientRects().length > 0;
          }, null, { timeout: 5000 });
          const titolo = await page.locator('#p-vuota h1').innerText();
          if (titolo.trim() !== voce.nome) throw new Error('Placeholder senza titolo atteso: ' + voce.nome);
        }
      } catch (e) {
        errori.push(paginaCorrente + ': ' + e.message);
      }
    }

    console.log('aree', aree.length, '| voci menu', rotte.size, '| schede configurate', inventario.length, '| modo', modo);
    for (const [pagina, problemi] of attese) {
      for (const problema of problemi) console.log(pagina + ' → ' + problema);
    }
    for (const errore of errori) console.log('ERRORE → ' + errore);
    if (attese.size || errori.length) process.exitCode = 1;
  } finally {
    await browser.close();
  }
})().catch(e => { console.error(e); process.exitCode = 1; });
