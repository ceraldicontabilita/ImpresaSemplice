// Il browser usa solo dati di prova. Dalla scheda ricetta fino alla ricevuta e all'etichetta.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const { chromium } = require("playwright");
const stub = fs.readFileSync(__dirname + "/stub_righe.txt", "utf8").replace('${JSON.stringify(modo)}', '"vuoto"');
const scenario = `
const origine = window.supabase.createClient;
window.supabase.createClient = () => {
  const client = origine();
  const ricetta = {id:"prova", nome:"Impasto prova", porzioni:24, dosi_base:1, ingredienti:1, righe:[{testo:"Riso Arborio",nome:"Riso",nome_nostro_id:"riso",q:100,u:"g"}]};
  const bagna = {id:"bagna", nome:"Bagna per dolci", ingredienti:1, catalogo:{card:true, unita:"l", procedure:[{testo:"Sciogliere lo zucchero.",tipo:"direct"}]}};
  const variante = {id:"vaniglia", nome:"Bagna alla vaniglia", ingredienti:1, catalogo:{padre:"bagna", etichetta:"Vaniglia", unita:"l"}};
  const lettura = client.from;
  client.from = t => {
    const q = lettura(t);
    if (["ricette","ricette_elenco"].includes(t)) q.then = (ok,ko) => Promise.resolve({data:[ricetta,bagna,variante],error:null}).then(ok,ko);
    return q;
  };
  const rpc = client.rpc;
  window.scrittureProduzione = [];
  window.lettureFatture = [];
  client.rpc = async (nome,arg) => {
    if (nome === "ricetta_fatture_ingrediente") {
      window.lettureFatture.push(arg);
      return {data:[
        {riga_id:8,fattura_id:"a",numero:"A-38",data_fattura:"2026-10-24",fornitore:"Alfa",descrizione:"RISO ARBORIO KG.1",quantita:2,unita_misura:"KG"},
        {riga_id:7,fattura_id:"b",numero:"B-17",data_fattura:"2026-10-18",fornitore:"Beta",descrizione:"RISO PER RISOTTO KG.1",quantita:2,unita_misura:"KG"}
      ],error:null};
    }
    if (nome === "produzione_piano") {
      const q = arg.p_scelte.burro?.quantita || 100;
      return {data:{dosi:1,impronta:"piano-"+q,scadenza:{stato:"da_definire"},ingredienti:[
        {chiave:"burro",testo:"Burro",nome_nostro:"Burro",famiglia:"massa",previsto_base:100,richiesto_base:q,esito:"scaricato",modificabile:true,
          lotti:[{riga:2,descrizione:"Burro",fornitore:"Latteria",lotto:"L22",fattura:"F2",data:"2026-11-23",disponibile:1000}],prelievi:[{riga:2,base:q}]},
        {chiave:"pane",testo:"Pangrattato",esito:"senza_nome",lotti:[],prelievi:[]},
        {chiave:"pelati",testo:"Pomodori pelati",esito:"insufficiente",famiglia:"massa",richiesto_base:400,disponibile_base:0,
          formati_da_verificare:[{descrizione:"PELATI TORRENTE",unita:"CT",fornitore:"Fiorentino",fattura:"1/13894",data:"2026-11-24"}],lotti:[],prelievi:[]}]},error:null};
    }
    if (nome === "produzione_conferma_piano") { window.scrittureProduzione.push(arg); return {data:{lotto:"P-PROVA",esito:"registrata"},error:null}; }
    return rpc(nome,arg);
  };
  return client;
};`;
(async () => {
  const browser = await chromium.launch();
  try {
    for (const larghezza of [390, 1280]) {
      const p = await browser.newPage({ viewport: { width: larghezza, height: 850 } });
      const errori = []; p.on("pageerror", e => errori.push(e.message));
      await p.route(/supabase-js|supabase\.min|@supabase/, r => r.fulfill({contentType:"application/javascript",body:stub+scenario}));
      await p.goto("http://localhost:8790/index.html#/s14/ricette");
      const cerca = p.getByRole("searchbox", {name:"Cerca ricetta", exact:true});
      const impasto = p.locator(".sc-ric").filter({hasText:"Impasto prova"});
      await impasto.waitFor();
      const sfondo = await impasto.evaluate(b => getComputedStyle(b).backgroundColor);
      await impasto.hover();
      assert.equal(await impasto.evaluate(b => getComputedStyle(b).backgroundColor), sfondo,
        "Il passaggio del mouse deve mantenere lo sfondo chiaro della scheda");
      assert.equal(await cerca.getAttribute("autocomplete"), "off");
      await cerca.fill("account@example.com");
      assert.equal(await cerca.inputValue(), "");
      assert.equal(await impasto.isVisible(), true);
      await cerca.fill("riso");
      assert.equal(await impasto.isVisible(), true);
      assert.equal(await p.locator(".sc-ric").count(), 1);
      await cerca.fill("ricetta inesistente");
      await p.getByRole("button", {name:"Svuota ricerca", exact:true}).click();
      assert.equal(await p.locator(".sc-ric").count(), 2);
      await impasto.click();
      await p.getByRole("button",{name:"Fatture per Riso",exact:true}).click();
      const fatture=p.getByRole("dialog",{name:"Fatture per Riso"});
      await fatture.getByRole("button",{name:/A-38/}).waitFor();
      await fatture.getByRole("button",{name:/B-17/}).waitFor();
      assert.deepEqual(await p.evaluate(()=>window.lettureFatture),[{p_nome:"riso"}]);
      await fatture.getByRole("button",{name:"Chiudi",exact:true}).click();
      await p.getByRole("button",{name:"Produci questa ricetta"}).click();
      await p.waitForFunction(() => document.getElementById("pr-q").value === "24");
      assert.equal(await p.locator("#pr-ricetta").inputValue(),"prova");
      assert.equal(await p.locator("#prezzi-fab").isVisible(), false);
      await p.locator("#pr-u").selectOption("kg");
      await p.locator("#pr-misurate").fill("1");
      await p.locator("#pr-q").fill("2");
      await p.locator("#pr-dest").selectOption("riserve");
      await p.locator("#pr-conservazione-numero").selectOption("3");
      await p.locator("#pr-calcola").click();
      const registra = p.getByRole("button",{name:"Registra produzione"});
      await registra.waitFor();
      assert.equal(await registra.isDisabled(),true);
      await p.getByText("Conversione mancante",{exact:true}).waitFor();
      await p.getByText("Confezioni da verificare",{exact:true}).click();
      await p.getByText("PELATI TORRENTE · CT · Fiorentino · Fattura 1/13894 del 24/11/2026",{exact:true}).waitFor();
      await p.getByText("Dosi e lotti selezionati",{exact:true}).click();
      await p.getByText("Quantità effettiva e lotto").click();
      await p.getByLabel("Quantità usata (g)").fill("90");
      await p.getByLabel("Primo lotto usato").selectOption("2");
      await p.getByText("Ricalcola con questi dati").click();
      await p.getByText("Dosi e lotti selezionati",{exact:true}).click();
      await p.getByText(/90 g · Burro · Latteria/).waitFor();
      assert.equal(await p.evaluate(() => window.scrittureProduzione.length),0);
      await p.locator("#pr-anteprima input[type=checkbox]").check();
      await registra.click();
      await p.getByText("Produzione registrata · P-PROVA",{exact:true}).waitFor();
      await p.getByText("Senza scarico: Pangrattato, Pomodori pelati.",{exact:true}).waitFor();
      const [chiamata] = await p.evaluate(() => window.scrittureProduzione);
      assert.equal(chiamata.p_dosi_misurate,1);
      assert.equal(chiamata.p_impronta,"piano-90");
      assert.deepEqual(chiamata.p_scelte.burro,{quantita:90,lotto:"2"});
      assert.equal(chiamata.p_scelte.__conservazione,"3");
      await p.getByText("Apri etichetta",{exact:true}).click();
      await p.waitForURL("**/s15/etichette");
      assert.equal(await p.locator("#et-cerca").inputValue(),"P-PROVA");
      await p.waitForFunction(() => document.querySelector("#et-w")?.value === "80");
      assert.equal(await p.locator("#et-w").inputValue(),"80");
      await p.goto("http://localhost:8790/index.html#/s14/ricette");
      await p.locator(".sc-ric").filter({hasText:"Bagna per dolci"}).click();
      assert.equal(await p.locator(".sc-ric").filter({hasText:"Bagna alla vaniglia"}).count(),0);
      await p.getByText("Sciogliere lo zucchero.",{exact:true}).waitFor();
      await p.getByRole("button",{name:"Produci Vaniglia"}).click();
      await p.waitForFunction(() => document.getElementById("pr-q").previousElementSibling.textContent.includes("litri"));
      assert.equal(await p.locator("#pr-ricetta").inputValue(),"vaniglia");
      await p.locator("#pr-mod").selectOption("ambiente");
      assert.equal(await p.locator("#pr-conservazione-numero").isVisible(),false);
      await p.locator("#pr-q").fill("3");
      await p.locator("#pr-resa-litri").fill("2");
      await p.locator("#pr-calcola").click();
      await p.getByText(/Anteprima · 3 l/).waitFor();
      assert.deepEqual(errori,[]);
      await p.close();
    }
    console.log("Produzione dalla ricetta, dosi, quantità, lotto, conferma e apertura etichette verificate a 390 e 1280 px.");
  } finally { await browser.close(); }
})().catch(e => { console.error(e); process.exitCode=1; });
