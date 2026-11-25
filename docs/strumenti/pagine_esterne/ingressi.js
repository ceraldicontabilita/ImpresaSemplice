const assert = require("node:assert/strict");
const { chromium } = require("playwright");

(async () => {
  const browser = await chromium.launch();
  try {
    const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
    const errori = [];
    page.on("pageerror", (e) => errori.push(e.message));
    let errore = false;
    await page.route("**/*", (route) => {
      const url = new URL(route.request().url());
      if (url.hostname === "localhost") return route.continue();
      let dati;
      if (url.pathname.includes("magazzino")) dati = { voci: [] };
      else if (url.pathname.endsWith("carta_pubblica")) dati = { categorie: [], allergeni: [], prodotti: [] };
      else if (url.pathname.endsWith("bb_ospite_apri")) dati = { esito: "ok", stato: "annullato", struttura: "Prova", camera: "1" };
      else return route.abort();
      return route.fulfill({ status: errore ? 503 : 200, contentType: "application/json",
        headers: { "access-control-allow-origin": "*" }, body: JSON.stringify(dati) });
    });
    const base = "http://localhost:8790/";
    await page.goto(base + "magazzino.html"); await page.locator("#vuota:visible").waitFor();
    await page.goto(base + "carta.html"); await page.getByText("La carta è in preparazione.").waitFor();
    await page.goto(base + "ospite.html"); await page.locator("#v-nonvalido:visible").waitFor();
    await page.goto(base + "ospite.html?c=PROVA1234"); await page.locator("#v-annullato:visible").waitFor();
    errore = true;
    await page.goto(base + "carta.html"); await page.getByText(/carta non è raggiungibile/).waitFor();
    await page.goto(base + "ospite.html?c=PROVA1234"); await page.getByText(/Non riesco a collegarmi/).waitFor();
    assert.deepEqual(errori, []);
    console.log("Ingressi magazzino, carta e ospite verificati a 390 px.");
  } finally { await browser.close(); }
})().catch((err) => { console.error(err); process.exitCode = 1; });
