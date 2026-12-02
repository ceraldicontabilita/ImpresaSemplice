const assert = require("node:assert/strict");
const { chromium } = require("playwright");

(async () => {
  const browser = await chromium.launch();
  try {
    const page = await browser.newPage({ viewport: { width: 768, height: 900 } });
    const azioni = [], voci = [];
    let richiesteFallite = 0, associazione = null;
    const headers = { "access-control-allow-origin": "*", "access-control-allow-headers": "content-type", "access-control-allow-methods": "POST, OPTIONS" };
    await page.route("https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/magazzino-tablet", async route => {
      if (route.request().method() === "OPTIONS") { await route.fulfill({ status: 204, headers }); return; }
      const c = route.request().postDataJSON();
      azioni.push(c);
      let json;
      switch (c.azione) {
        case "pin":
          json = { esito: "ok", token: "prova", nome: "Operatore prova",
            prodotti: [{ nome_nostro_id:"yoga", nome:"Yoga ACE 200 ml" },{ nome_nostro_id: "cornetto", nome: "Cornetto crema e amarena" },
              { nome_nostro_id: "amarena", nome: "Amarena" }, { nome_nostro_id: "caffe", nome: "Caffè" },
              { nome_nostro_id: "visciola", nome: "amarene visciola" }] };
          break;
        case "barcode":
          json=associazione||{esito:"sconosciuto"};break;
        case "associa_barcode":
          associazione={esito:"ok",prodotto:c.prodotto,pezzi:c.pezzi};json=associazione;break;
        case "saldo":
          json = { esito: "ok", saldi: c.prodotto==="yoga" ? [{unita:"pz",disponibile:48}] : c.prodotto === "visciola"
            ? [{ unita: "kg", disponibile: 39 }, { unita: "pz", disponibile: 3 }]
            : [{ unita: "kg", disponibile: c.prodotto === "caffe" ? 5 : 0 }] };
          break;
        case "richiedi":
          if (richiesteFallite++ === 0) { await route.abort(); return; }
          voci.push({ id: 1, testo: "Amarena", quantita: c.quantita, unita: c.unita });
          json = { esito: "aggiunto_lavagna", id: 1, nome: "Operatore prova" };
          break;
        case "preleva":
          json = { esito: "scaricato", nome: "Operatore prova" };
          break;
        case "lavagna":
          json = { voci };
          break;
        default: throw new Error("Azione inattesa: " + c.azione);
      }
      await route.fulfill({ json, headers });
    });
    const pagina = "http://127.0.0.1:8790/magazzino.html";
    await page.goto(pagina + "?modo=prelievo");
    const pin = async () => {
      await page.getByRole("button", { name: "Inserisci PIN operatore" }).click();
      const pannello = page.getByRole("dialog", { name: "PIN personale HR" });
      for (const n of "123456") await pannello.getByRole("button", { name: n, exact: true }).click();
      await page.getByRole("searchbox", { name: "Cerca prodotto" }).waitFor();
    };
    await pin();
    assert.deepEqual(azioni.map(c => c.azione), ["pin"]);
    const ricerca = page.getByRole("searchbox", { name: "Cerca prodotto" });
    await ricerca.fill("amarena 1 kg");
    assert.equal(await page.locator("#tablet-elenco button").first().getAttribute("aria-label"), "Scegli Amarena");
    await page.getByRole("button", { name: "Scegli Amarena", exact: true }).click();
    assert.equal(await page.getByLabel("Quantità", { exact: true }).inputValue(), "1");
    assert.equal(await page.getByLabel("Unità di misura").inputValue(), "kg");
    await page.getByText("Disponibile per il prelievo: 0 kg").waitFor();
    assert.equal(await page.getByRole("button", { name: "Conferma prelievo" }).isEnabled(), false);
    await page.getByRole("button", { name: "Aggiungi alla lavagna" }).click();
    await page.getByText(/Connessione interrotta/).waitFor();
    await page.getByRole("button", { name: "Aggiungi alla lavagna" }).click();
    await page.getByText(/Aggiunto alla lavagna: 1 kg di Amarena/).waitFor();
    const [prima, seconda] = azioni.filter(c => c.azione === "richiedi");
    assert.equal(seconda.chiave, prima.chiave);
    assert.deepEqual([seconda.prodotto, seconda.unita, seconda.quantita], ["amarena","kg",1]);
    assert.ok(!azioni.some(c => c.azione === "preleva"));
    await page.getByRole("link", { name: "Apri lavagna" }).click();
    await page.getByText("Amarena", { exact: true }).waitFor();
    await page.getByText("1 kg", { exact: true }).waitFor();

    await page.goto(pagina + "?modo=prelievo");
    await pin();
    await ricerca.fill("caffe 1,5 kg");
    await page.getByRole("button", { name: "Scegli Caffè" }).click();
    await page.getByText("Disponibile per il prelievo: 5 kg").waitFor();
    await page.getByRole("button", { name: "Conferma prelievo" }).click();
    await page.getByText(/Prelevati 1,5 kg di Caffè/).waitFor();
    assert.equal(azioni.find(c => c.azione === "preleva").quantita, 1.5);
    assert.equal(voci.length, 1);

    await pin();
    await ricerca.fill("amarene visciola");
    await page.getByRole("button", { name: "Scegli amarene visciola" }).click();
    await page.getByText("Disponibile per il prelievo: 39 kg · 3 pz interi").waitFor();
    assert.equal(await page.getByLabel("Unità di misura").inputValue(), "kg");
    await page.goto(pagina+"?modo=prelievo");await pin();
    await page.locator("#bc-codice").fill("8000000000000");await page.locator("#bc-cerca").click();
    await page.getByText(/Codice nuovo/).waitFor();
    await ricerca.fill("Yoga ACE");await page.getByRole("button",{name:"Scegli Yoga ACE 200 ml"}).click();
    await page.locator("#bc-pezzi").fill("24");page.once("dialog",d=>d.accept());
    await page.locator("#bc-salva").click();await page.getByText("Confezione · 24 pezzi",{exact:true}).waitFor();
    assert.equal(azioni.filter(x=>x.azione==="preleva").length,1);
    await page.locator("#tablet-indietro").click();await page.locator("#bc-cerca").click();
    await page.getByText("Residuo previsto: 24 pz").waitFor();
    await page.locator("#tablet-quantita").fill("5");await page.getByText("Residuo previsto: 43 pz").waitFor();
    await page.locator("#tablet-conferma").evaluate(b=>{b.click();b.click();});
    await page.getByText(/Prelevati 5 pz di Yoga ACE/).waitFor();
    assert.equal(azioni.filter(x=>x.azione==="preleva" && x.prodotto==="yoga").length,1);
    console.log("Tablet: ricerca con quantità, richiesta senza giacenza, ripetizione sicura e FIFO diretto OK.");
  } finally { await browser.close(); }
})().catch(err => { console.error(err); process.exitCode = 1; });
