const assert = require("node:assert/strict");
const { readFileSync } = require("node:fs");
const { chromium } = require("playwright");

const stub = readFileSync(__dirname + "/stub_righe.txt", "utf8")
  .replace("${JSON.stringify(modo)}", '"pieno"');
const fixture = `
const precedente = window.supabase.createClient;
const prodotto = {
  id: 51, nome: "Prodotto prova", categoria_id: 1, categoria: "Dolci",
  codice: "P051", visibilita: "sempre", prezzo_banco: null, prezzo_tavolo: null,
  sala: true, asporto: true, bb: false, allergeni: null, allergeni_confermati: false,
  aggiornato_il: "versione-0", da_completare: [], ricetta_id: null,
};
window.salvataggi = [];
window.fallisci = false;
window.supabase.createClient = (...args) => {
  const client = precedente(...args);
  const from = client.from;
  const rpc = client.rpc;
  const tabelle = {
    menu_prodotti_elenco: () => [{...prodotto}],
    menu_categorie: () => [{id: 1, nome: "Dolci"}, {id: 2, nome: "Salati"}],
    allergeni: () => [{codice: "GLU", nome: "Glutine", ordine: 1}],
    ricette_elenco: () => [],
  };
  client.from = nome => {
    if (nome === "prodotti") return {
      select: () => ({ eq: () => ({ single: async () => ({data: {...prodotto}, error: null}) }) }),
    };
    if (!tabelle[nome]) return from(nome);
    const q = {then: (accetta, rifiuta) => Promise.resolve({data: tabelle[nome](), error: null}).then(accetta, rifiuta)};
    for (const m of ["select", "order", "range", "eq"]) q[m] = () => q;
    return q;
  };
  client.rpc = async (nome, args) => {
    if (nome === "controllo_giornaliero_avanzamento") return {data: {
      storage: {fatti: 95, totale: 100, flussi: [{tipo: "originale_particolarmente_lungo_da_verificare", verificati: 95, totale: 100}]},
      menu: {fatti: 0, totale: 0}, rate: {fatti: 24, totale: 204},
    }, error: null};
    if (nome === "menu_importati_qromo") return {data: [{prodotto_id: 51, esito: "inserito"}], error: null};
    if (nome === "menu_salva_prodotto") {
      window.salvataggi.push(args);
      if (window.fallisci) return {data: null, error: {message: "Rete indisponibile"}};
      if (args.p_letto !== prodotto.aggiornato_il) return {data: null, error: {message: "Versione precedente"}};
      Object.assign(prodotto, args.p_campi);
      prodotto.aggiornato_il = "versione-" + window.salvataggi.length;
      return {data: prodotto.aggiornato_il, error: null};
    }
    return rpc(nome, args);
  };
  return client;
};
`;

async function verificaDimensioni(page, contenitore, bersagli) {
  for (const width of [320, 340, 360, 390, 768, 820, 1024]) {
    await page.setViewportSize({width, height: 900});
    const misure = await contenitore.evaluate((box, selettori) => {
      const limite = box.getBoundingClientRect();
      const fuori = [...box.querySelectorAll(selettori)].map(elemento => {
        const r = elemento.getBoundingClientRect();
        return {nome: elemento.textContent.trim(), larghezza: r.width, altezza: r.height,
          fuori: r.left < limite.left - 1 || r.right > Math.min(limite.right, innerWidth) + 1};
      }).filter(r => r.larghezza > 0 && (r.fuori || r.altezza < 43.5 || r.larghezza < 43.5));
      return {fuori, orizzontale: document.documentElement.scrollWidth - document.documentElement.clientWidth};
    }, bersagli);
    assert.ok(misure.orizzontale <= 2, `Scorrimento a ${width} px`);
    assert.deepEqual(misure.fuori, [], `Comandi fuori misura a ${width} px`);
  }
}

(async () => {
  const browser = await chromium.launch({args: [
    "--proxy-server=http://127.0.0.1:9", "--proxy-bypass-list=localhost;127.0.0.1",
  ]});
  try {
    const page = await browser.newPage({viewport: {width: 390, height: 900}});
    const errori = [];
    const origine = "http://localhost:8790";
    page.on("pageerror", e => errori.push(e.message));
    await page.route("**/*", r => new URL(r.request().url()).origin === origine ? r.continue() : r.abort());
    await page.route(/supabase-js|supabase\.min|@supabase/, r =>
      r.fulfill({contentType: "application/javascript", body: stub + "\n" + fixture}));
    await page.goto(origine + "/index.html#/s1/cose-da-guardare");
    const avanzamento = page.getByRole("region", {name: "Avanzamento delle verifiche"});
    await avanzamento.waitFor();
    assert.match(await avanzamento.innerText(), /95%/);
    assert.match(await avanzamento.innerText(), /11,8%/);
    assert.match(await avanzamento.innerText(), /—/);
    await avanzamento.getByText("Originali per tipo di documento").click();
    await avanzamento.getByText(/originale particolarmente lungo/).waitFor();
    await verificaDimensioni(page, avanzamento, "summary");

    await page.evaluate(() => { location.hash = "#/s18/prodotti"; });
    await page.locator("#pr-lista").getByText("Prodotto prova", {exact: true}).first().click();
    const nome = page.getByLabel("Nome nel Menu");
    await nome.waitFor();
    assert.deepEqual(await page.evaluate(() => window.salvataggi), []);
    await nome.fill("Prodotto aggiornato");
    await page.getByText("Metadati salvati.", {exact: true}).waitFor();
    assert.deepEqual(await page.evaluate(() => window.salvataggi[0].p_campi), {nome: "Prodotto aggiornato"});
    await page.evaluate(() => { window.fallisci = true; });
    await page.locator("#pp-cat").selectOption("2");
    await page.getByText(/Modifica conservata/).waitFor();
    assert.equal(await page.locator("#pp-cat").inputValue(), "2");
    await page.evaluate(() => { window.fallisci = false; });
    await page.getByRole("button", {name: "Riprova il salvataggio dei metadati"}).click();
    await page.getByText("Metadati salvati.", {exact: true}).waitFor();
    assert.deepEqual(await page.evaluate(() => window.salvataggi.at(-1).p_campi), {categoria_id: "2"});
    await page.locator("#pp-vis").selectOption("nascosto");
    assert.equal(await page.evaluate(() => window.salvataggi.length), 3);
    const prodotto = page.locator("#v-prodotto");
    await verificaDimensioni(page, prodotto, "#pp-salva, #pp-cat-nuova");
    await page.locator("#pp-salva").click();
    await page.waitForFunction(() => window.salvataggi.length === 4);
    assert.equal(await page.evaluate(() => window.salvataggi.at(-1).p_campi.visibilita), "nascosto");
    assert.deepEqual(errori, []);
    console.log("Avanzamento, salvataggi del Menu e larghezze da 320 a 1024 px verificati.");
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
