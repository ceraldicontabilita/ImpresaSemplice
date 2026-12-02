// Dall'import al dizionario e dalla giacenza canonica alle sue forniture.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const {chromium} = require("playwright");
const stub = fs.readFileSync(__dirname + "/stub_righe.txt", "utf8").replace('${JSON.stringify(modo)}','"vuoto"');
function scenario() {
  const originale = window.supabase.createClient;
  window.supabase.createClient = () => {
    const client = originale();
    const from = client.from, rpc = client.rpc;
    const coda = ["Riga nuova A","Riga nuova B"].map((descrizione,id)=>({
      id,descrizione,fornitore:"Molino",prima_data:"2026-11-20",ultima_data:"2026-11-20",righe:1,proposte:[]
    }));
    const canonico = "Farina di mandorle";
    const fonti = ["Molino A","Molino B"].map((fornitore,i)=>({
      soggetto_id:"f"+i, fornitore, chiave:"farina"+i, descrizione:"Farina variante "+i,
      nome_nostro:canonico,nome_nostro_id:"n1",unita:"kg",giacenza:i?5:10,lotti:1,
      righe:[100+i],prima_data:"2026-11-18",ultima_data:"2026-11-18",in_carrello:0
    }));
    const lottoConta = {riga_id:100,descrizione:"Farina variante 0",fornitore:"Molino A",numero:"F-1",
      data_fattura:"2026-11-18",lotto_fornitore:"L-1",unita:"kg",giacenza:10};
    window.conteggiProva = [];
    window.decisioniProva = [];
    window.prelieviRichiesti = [];
    client.from = t => {
      const q = from(t);
      const righe = {lotti_coda:coda,nomi_nostri:[{id:"n1",nome:canonico},{id:"n2",nome:"Zucchero"},{id:"n3",nome:"Acqua"}],magazzino_articoli:fonti,
        magazzino_saldi_canonici:[{nome_nostro_id:"n1",nome_nostro:canonico,unita_saldo:"kg",formato:"",giacenza:lottoConta.giacenza+5,lotti:2,fornitori:2,righe:[100,101]}],
        magazzino_lotti:[lottoConta]}[t];
      if (righe) q.then = (ok,ko) => Promise.resolve({data:righe,count:righe.length,error:null}).then(ok,ko);
      return q;
    };
    client.rpc = async (nome,arg) => {
      if (nome === "lotti_riepilogo_import") {
        window.impronteControllate = arg.p_impronte;
        return {data:{articoli:[0],fornitori:1},error:null};
      }
      if (nome === "lavagna_aggiungi") {
        window.prelieviRichiesti.push(arg);
        return {error:null};
      }
      if (nome === "magazzino_conta_fisica") {
        window.conteggiProva.push(arg);
        const differenza = arg.p_contata - lottoConta.giacenza;
        lottoConta.giacenza = arg.p_contata;
        return {data:{esito:"ok",giacenza:arg.p_contata,differenza},error:null};
      }
      if (!["lotti_associa","lotti_escludi"].includes(nome)) return rpc(nome,arg);
      window.decisioniProva.push([nome,arg]);
      coda.splice(coda.findIndex(x=>x.id===arg.p_articolo),1);
      return {error:null};
    };
    return client;
  };
}
(async () => {
  const browser = await chromium.launch();
  try {
    for (const width of [390,1280]) {
      const page = await browser.newPage({viewport:{width,height:850}});
      await page.route(/supabase-js|supabase\.min|@supabase/,r=>r.fulfill({contentType:"application/javascript",body:stub+";("+scenario.toString()+")()"}));
      await page.route("**/functions/v1/fatture-carica", async (r) => {
        const headers = {"Access-Control-Allow-Origin":"*", "Access-Control-Allow-Headers":"authorization,content-type"};
        if (r.request().method() === "OPTIONS") { await r.fulfill({status:204,headers}); return; }
        assert.deepEqual(r.request().postDataJSON().file.map((f) => f.nome), ["nuova.xml", "firmata.p7m", "vecchia.xml"]);
        await r.fulfill({headers,json:{esiti:[
          {nome:"nuova.xml",categoria:"fatture",esito:"letto",impronta_xml:"impronta-nuova"},
          {nome:"firmata.p7m",categoria:"fatture",esito:"gia_presente",impronta_xml:"impronta-xml-interno"},
          {nome:"vecchia.xml",categoria:"fatture",esito:"fuori_periodo"}
        ]}});
      });
      await page.goto("http://localhost:8790/index.html#/s2/fatture");
      await page.locator("#p-fatture").getByRole("link",{name:"Importa fatture"}).click();
      await page.locator("#im-file").setInputFiles(["nuova.xml","firmata.p7m","vecchia.xml"].map((name) =>
        ({name,mimeType:"application/octet-stream",buffer:Buffer.from(name)})));
      await page.getByRole("button",{name:"Importa file",exact:true}).click();
      await page.getByText("Registrati 1 · Già presenti 1 · Fuori periodo 1",{exact:true}).waitFor();
      assert.deepEqual(await page.evaluate(()=>window.impronteControllate),["impronta-nuova","impronta-xml-interno"]);
      await page.getByText("Dettagli dei file",{exact:true}).click();
      await page.getByText(/anteriore al 1° gennaio 2026/).waitFor();
      assert.equal(await page.locator("#p-importa").evaluate((p)=>p.scrollWidth-p.clientWidth),0);
      await page.getByRole("button",{name:"Classifica fornitori (1)",exact:true}).click();
      await page.getByRole("button",{name:"Fornitori",pressed:true,exact:true}).waitFor();
      await page.evaluate(()=>{location.hash="#/s1/importa"});
      await page.getByRole("button",{name:"Decidi i prodotti (1)",exact:true}).click();
      const righe = page.locator("#as-lista-p .inv");
      await righe.first().getByText("Riga nuova A",{exact:true}).waitFor();
      assert.equal(await righe.count(),1);
      await righe.first().getByLabel("Nome canonico",{exact:true}).fill("Farina di mandorle");
      await righe.first().getByRole("button",{name:"Associa",exact:true}).click();
      await page.getByRole("button",{name:"Da decidere (1)",exact:true}).waitFor();
      await page.getByRole("button",{name:"Mostra tutti",exact:true}).click();
      await righe.last().getByRole("button",{name:"Escludi",exact:true}).click();
      await page.getByRole("button",{name:"Da decidere (0)",exact:true}).waitFor();
      assert.deepEqual(await page.evaluate(()=>window.decisioniProva),[["lotti_associa",{p_articolo:0,p_nome_nostro:"n1"}],["lotti_escludi",{p_articolo:1}]]);
      await page.evaluate(()=>{location.hash="#/s14/magazzino"});
      const lista=page.locator("#lista-mg");
      await lista.getByText("Farina di mandorle",{exact:true}).waitFor();
      await page.locator("#mg-cerca").fill("Molino A");
      await lista.getByText("15 kg",{exact:true}).waitFor();
      await lista.getByRole("button",{name:"Vedi forniture"}).click();
      await lista.getByText("Molino B",{exact:true}).waitFor();
      await lista.getByText("5 kg",{exact:true}).waitFor();
      await lista.getByRole("button",{name:"Invia alla lavagna"}).click();
      await page.waitForURL("**/s14/lavagna");
      await page.locator("#lm-saldo").waitFor();
      assert.equal(await page.locator("#lm-saldo").textContent(),"15 kg");
      assert.equal(await page.locator("#lm-nome").inputValue(),"Farina di mandorle");
      assert.equal(await page.locator("#lm-u").inputValue(),"kg");
      await page.locator("#lm-q").fill("2");
      await page.getByRole("button",{name:"Aggiungi alla lavagna",exact:true}).click();
      await page.waitForFunction(()=>window.prelieviRichiesti.length===1);
      assert.deepEqual(await page.evaluate(()=>window.prelieviRichiesti),[{p_nome:"n1",p_testo:null,p_quantita:2,p_unita:"kg"}]);
      await page.evaluate(()=>{location.hash="#/s14/magazzino"});
      const inLinea = lista.locator(".mg-conta-in-linea [data-mg-quantita]").first();
      await inLinea.fill("9");
      await inLinea.press("Enter");
      await lista.getByText("14 kg",{exact:true}).waitFor();
      assert.equal(await page.locator("#mg-conta").isVisible(),false);
      await page.locator("#mg-tab").getByRole("button",{name:"Conta fisica",exact:true}).click();
      const conta = page.locator("#mg-conta");
      await conta.getByRole("button",{name:/^Farina di mandorle/}).click();
      await conta.getByText("L-1",{exact:true}).waitFor();
      const catalogo = conta.locator("#mg-conta-risultati");
      await catalogo.getByRole("button",{name:/^Acqua/}).waitFor();
      assert.equal(await catalogo.locator("button b").first().textContent(),"Acqua");
      await conta.getByLabel("Ordina per",{exact:true}).selectOption("categoria");
      await catalogo.getByRole("heading",{name:"Bevande e caffè",exact:true}).waitFor();
      await conta.getByLabel("Categoria",{exact:true}).selectOption("Farine, pasta e cereali");
      await catalogo.getByRole("button",{name:/^Farina di mandorle/}).waitFor();
      assert.equal(await catalogo.getByRole("button",{name:/^Acqua/}).count(),0);
      const q = conta.getByLabel("Quantità contata (kg)",{exact:true});
      await conta.getByRole("button",{name:"Scrivi 0",exact:true}).click();
      assert.equal(await q.inputValue(),"0");
      assert.equal(await page.evaluate(()=>window.conteggiProva.length),1);
      await q.fill("8");
      await q.press("Enter");
      await conta.getByText("Giacenza: 8 kg",{exact:true}).waitFor();
      const [inline,registrata] = await page.evaluate(()=>window.conteggiProva);
      assert.equal(inline.p_attesa,10);
      assert.equal(inline.p_contata,9);
      assert.equal(registrata.p_riga,100);
      assert.equal(registrata.p_attesa,9);
      assert.equal(registrata.p_contata,8);
      assert.match(registrata.p_chiave,/^[0-9a-f-]{36}$/);
      await page.locator("#mg-tab").getByRole("button",{name:"Giacenze per prodotto",exact:true}).click();
      await lista.getByText("13 kg",{exact:true}).waitFor();
      await page.close();
    }
    console.log("Decisioni nuove referenze e saldo comune con entrambe le forniture verificati.");
  } finally { await browser.close(); }
})().catch(e=>{console.error(e);process.exitCode=1;});
