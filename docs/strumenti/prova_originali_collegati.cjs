const assert = require("node:assert/strict");
const {chromium} = require("playwright");
const fs = require("node:fs"), path = require("node:path");
function fixture(modo) {
  window.__download = [];
  window.supabase = {createClient: () => ({
    auth: {getSession: async () => ({data: {session: modo === "negato" ? null : {}}}), onAuthStateChange: () => {}},
    rpc: async () => ({data: true}),
    storage: {from: bucket => ({download: async percorso => {
      window.__download.push({bucket, percorso});
      return modo === "file_errore" ? {error: {message: "errore"}} : {data: new Blob(["<originale>verificato</originale>"], {type: "application/xml"})};
    }})},
    from: table => {
      let data = table === "documenti_posizioni" ? (modo === "ambiguo" ? [{documento_id: "uno"}, {documento_id: "due"}] : [{documento_id: "uno"}]) :
        table === "documenti_originali_storage" ? (modo === "mancante" ? [] : [{percorso: "fatture/impronta.xml"}]) :
        table === "documenti" ? [{nome_file: "quietanza-originale.xml"}] : [];
      const q = {select: () => q, eq: () => q, not: () => q, order: () => q, range: () => q,
        then: (yes, no) => Promise.resolve({data, error: modo === "db_errore" ? {message: "errore"} : null}).then(yes, no),
        maybeSingle: async () => ({data: data[0] || null, error: modo === "db_errore" ? {message: "errore"} : null})};
      return q;
    },
  })};
}
(async () => {
  const browser = await chromium.launch(process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE ? {executablePath: process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE} : {});
  try {
    for (const modo of ["ok", "mancante", "ambiguo", "db_errore", "file_errore", "negato"]) {
      const page = await browser.newPage({viewport: {width: 390, height: 900}});
      const errors = [];
      page.on("pageerror", e => errors.push(e.message));
      await page.route("http://localhost:8790/**", r => {
        const file = path.join(__dirname, "../../public", new URL(r.request().url()).pathname);
        const contentType = file.endsWith(".js") ? "application/javascript" : file.endsWith(".css") ? "text/css" : "text/html";
        r.fulfill({contentType, body: fs.readFileSync(file)});
      });
      await page.route(/supabase-js|supabase\.min/, r => r.fulfill({contentType: "application/javascript",
        body: "(" + fixture.toString() + ")(" + JSON.stringify(modo) + ");"}));
      await page.goto((process.argv[2] || "http://localhost:8790") + "/archivio-originali.html?origine=storico");
      if (modo === "ok") {
        await page.locator("#contenuto-file").getByText("<originale>verificato</originale>", {exact: true}).waitFor();
        await page.getByRole("button", {name: "Chiudi", exact: true}).click();
        const [download] = await Promise.all([page.waitForEvent("download"),
          page.getByRole("region", {name: "Originale collegato"}).getByRole("button", {name: "Scarica"}).click()]);
        assert.equal(download.suggestedFilename(), "quietanza-originale.xml");
        assert.deepEqual(await page.evaluate(() => window.__download), [
          {bucket: "archivio-originali", percorso: "fatture/impronta.xml"},
          {bucket: "archivio-originali", percorso: "fatture/impronta.xml"}]);
      } else {
        await page.getByText(modo === "negato" ? /riservato agli utenti ammessi/ :
          modo === "mancante" ? "Originale da recuperare in archivio." :
          modo === "ambiguo" ? "Originale da verificare: collegamento assente o non univoco." :
          modo === "db_errore" ? "Verifica del collegamento non disponibile. Riprova." : "Impossibile scaricare il documento.", {exact: true}).waitFor();
        assert.equal(await page.evaluate(() => window.__download.length), modo === "file_errore" ? 1 : 0);
      }
      assert.equal(await page.locator('a[href*="drive.google.com"]').count(), 0);
      for (const width of [390, 1280]) {
        await page.setViewportSize({width, height: 900});
        assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 2));
      }
      assert.deepEqual(errors, []);
      await page.close();
    }
    console.log("PASS originali collegati: Apri/Scarica da Storage, mancanti, ambigui, errori, accesso e layout.");
  } finally {await browser.close();}
})().catch(e => {console.error(e); process.exitCode = 1;});
