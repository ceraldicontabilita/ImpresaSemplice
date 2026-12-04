const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { chromium } = require("playwright");

const doc = (n) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
const link = (altro_tipo, altro_id, relazione, altro_documento_id) => ({ altro_tipo, altro_id, relazione, altro_documento_id });
const documenti = ["Documento di partenza", "Documento diretto", "Modello F24", "Fattura XML", "Estratto originale", "Prova della prima nota", "Fonte del credito", "Prova revocata"]
  .map((nome_file, i) => ({ id: doc(i + 1), nome_file, tipo: "documento" }));
const fixtures = {
  documenti,
  documenti_posizioni: documenti.map((d, i) => ({ documento_id: d.id, drive_id: `file-qa-${i + 1}`, percorso: d.nome_file })),
  documenti_originali_storage: [{ documento_id: doc(4), stato: "verificato", percorso: "fatture/fattura-qa.xml" }],
  documenti_riferimenti: [],
  documenti_testo: [],
  documenti_collegati: [
    link("documento", doc(2), "Documento collegato", doc(2)),
    link("f24", doc(90), "Delega", doc(3)),
    link("fattura", doc(91), "Copia della fattura", doc(4)),
    link("movimento", 60, "Ricevuta"),
    link("prima_nota", 61, "Registrazione collegata"),
    link("fascicolo_credito", "6099", "Credito usato"),
    link("movimento", 62, "Estratto non disponibile"),
    link("documento", doc(1), "Stesso documento", doc(1)),
  ].map((r) => ({ ...r, documento_id: doc(1) })),
  movimenti_banca: [{ id: 60, data_contabile: "2026-11-25", descrizione: "Pagamento esatto QA", importo: -25, estratto: { documento_id: doc(5) } }, { id: 62, descrizione: "Movimento senza file" }],
  prima_nota: [{ id: 61, registro: "banca", riferimento: "Registrazione esatta QA", movimento_id: 60 }],
  prima_nota_prove: [
    { prima_nota_id: 61, documento_id: doc(6), tipo: "Quietanza esatta", valido: true },
    { prima_nota_id: 61, documento_id: doc(8), tipo: "Prova revocata", valido: false },
  ],
  crediti_fascicoli: [{ codice: "6099", descrizione: "Credito esatto QA", documento_fonte: doc(7), documenti: [doc(7)] }],
  avvisi: [{ id: 75, tipo: "Avviso esatto QA", documento_id: doc(1) }],
  ravvedimenti_proposti: [{ id: 76, codice: "1001", stato: "proposto", avviso: { documento_id: doc(1) } }],
  collegamenti_bidirezionali: [
    { id: 1, tipo: "movimento", id_elemento: "60", ...link("documento", doc(1), "Ricevuta originale") },
    { id: 2, tipo: "avviso", id_elemento: "75", ...link("ravvedimento", "76", "Ravvedimento proposto") },
    { id: 2, tipo: "ravvedimento", id_elemento: "76", ...link("avviso", "75", "Avviso origine") },
  ],
};

function installaFixture(dati) {
  const crea = window.supabase.createClient;
  window.supabase.createClient = (...args) => {
    const client = crea(...args);
    const from = client.from;
    client.from = (tabella) => {
      if (!Object.hasOwn(dati, tabella)) return from(tabella);
      let righe = dati[tabella];
      const q = {
        select: () => q,
        eq: (c, v) => { righe = righe.filter((r) => String(r[c]) === String(v)); return q; },
        in: (c, v) => { righe = righe.filter((r) => v.includes(r[c])); return q; },
        ilike: (c, v) => { righe = righe.filter((r) => String(r[c]).toLowerCase().includes(v.slice(1, -1).toLowerCase())); return q; },
        order: () => q,
        limit: (n) => { righe = righe.slice(0, n); return q; },
        maybeSingle: async () => ({ data: righe[0] || null, error: null }),
        then: (ok, ko) => Promise.resolve({ data: righe, error: null }).then(ok, ko),
      };
      return q;
    };
    client.storage.from = (bucket) => ({
      createSignedUrl: async (percorso, durata) => {
        window.__originaleFirmato = { bucket, percorso, durata };
        return { data: { signedUrl: new URL("/originale-qa.xml", location.origin).href }, error: null };
      },
    });
    return client;
  };
}

(async () => {
  const base = process.argv[2] || "http://localhost:8790";
  const baseStub = fs.readFileSync(path.join(__dirname, "stub_righe.txt"), "utf8").replace("${JSON.stringify(modo)}", '"vuoto"');
  const stub = baseStub + `\n(${installaFixture.toString()})(${JSON.stringify(fixtures)});`;
  const browser = await chromium.launch(process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE ? { executablePath: process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE } : {});
  try {
    const pagina = await browser.newPage({ viewport: { width: 390, height: 900 } });
    const errori = [];
    pagina.on("pageerror", (e) => errori.push(e.message));
    await pagina.route(/supabase-js|supabase\.min|@supabase/, (r) => r.fulfill({ contentType: "application/javascript", body: stub }));
    await pagina.route(/https:\/\/[^/]+\.supabase\.co\//, (r) => r.abort());
    await pagina.goto(base + "/index.html#/s2/protocollo", { waitUntil: "domcontentloaded" });
    const cerca = pagina.locator("#pr-cerca-doc");
    const scheda = pagina.locator("#pr-scheda");
    const apri = async (nome) => {
      await cerca.fill(nome);
      await pagina.locator("#pr-risultati").getByRole("button", { name: new RegExp(nome) }).click();
      await scheda.getByRole("heading", { name: nome, exact: true }).waitFor();
    };
    const originale = () => scheda.getByRole("link", { name: "Recupera originale da Drive", exact: true });
    await apri("Documento di partenza");
        assert.equal(await originale().count(), 0);
        await scheda.getByText("Originale da recuperare in archivio.", {exact: true}).waitFor();
    assert.equal(await scheda.getByText("Stesso documento", { exact: false }).count(), 0);

    const diretti = [["Documento diretto", 2], ["Modello F24", 3], ["Fattura XML", 4]];
    for (const [nome, n] of diretti) {
      await scheda.getByRole("button", { name: new RegExp(nome) }).click();
      await scheda.getByRole("heading", { name: nome, exact: true }).waitFor();
      if (n === 4) {
        assert.equal(await originale().count(), 0);
        await pagina.context().route("**/originale-qa.xml", (r) => r.fulfill({ contentType: "text/plain", body: "Originale verificato" }));
        const [finestra] = await Promise.all([
          pagina.waitForEvent("popup"),
          scheda.getByRole("button", { name: "Apri originale", exact: true }).click(),
        ]);
        await finestra.getByText("Originale verificato").waitFor();
        assert.deepEqual(await pagina.evaluate(() => window.__originaleFirmato), {
          bucket: "archivio-originali", percorso: "fatture/fattura-qa.xml", durata: 90,
        });
        await finestra.close();
      } else {
        assert.equal(await originale().count(), 0);
        await scheda.getByText("Originale da recuperare in archivio.", {exact: true}).waitFor();
      }
      await apri("Documento di partenza");
    }

    const dettagli = (nome) => scheda.locator("summary").filter({ hasText: nome });
    await dettagli("Movimento bancario · Ricevuta").click();
    await scheda.getByText("Pagamento esatto QA", { exact: true }).waitFor();
    await scheda.getByRole("button", { name: "Estratto conto del movimento", exact: true }).click();
    await scheda.getByRole("heading", { name: "Estratto originale", exact: true }).waitFor();
    await apri("Documento di partenza");

    await dettagli("Prima nota · Registrazione collegata").click();
    await scheda.getByText("Registrazione esatta QA", { exact: true }).waitFor();
    assert.equal(await scheda.getByRole("button", { name: "Prova revocata", exact: true }).count(), 0);
    await scheda.getByRole("button", { name: "Quietanza esatta", exact: true }).click();
    await scheda.getByRole("heading", { name: "Prova della prima nota", exact: true }).waitFor();
    await apri("Documento di partenza");

    await dettagli("Fascicolo credito · Credito usato").click();
    await scheda.getByText("Credito esatto QA", { exact: true }).waitFor();
    assert.equal(await scheda.getByRole("button", { name: "Documento fonte del credito", exact: true }).count(), 1);
    await scheda.getByRole("button", { name: "Documento fonte del credito", exact: true }).click();
    await scheda.getByRole("heading", { name: "Fonte del credito", exact: true }).waitFor();
    await apri("Documento di partenza");

    await dettagli("Avviso · Avviso di questo documento").click();
    await scheda.getByText("Avviso esatto QA", { exact: true }).waitFor();
    await dettagli("Ravvedimento · Ravvedimento proposto").click();
    await scheda.getByText("1001", { exact: true }).waitFor();
    assert.equal(await dettagli("Avviso · Avviso origine").count(), 0);
    await dettagli("Movimento bancario · Estratto non disponibile").click();
    await scheda.getByText("Movimento senza file", { exact: true }).waitFor();
    assert.ok(await scheda.getByText("Nessun altro documento collegato.", { exact: true }).count() >= 1);
    for (const width of [390, 1280]) {
      await pagina.setViewportSize({ width, height: 900 });
      assert.ok(await pagina.evaluate(() => document.documentElement.scrollWidth <= document.documentElement.clientWidth + 2), `pagina senza scorrimento orizzontale a ${width} px`);
    }
    assert.deepEqual(errori, []);
    console.log("PASS Protocollo: apertura degli otto tipi, originali Supabase e mancanti senza link Drive, prove valide, collegamenti senza file e layout mobile/desktop.");
  } finally {
    await browser.close();
  }
})().catch((e) => { console.error(e); process.exitCode = 1; });
