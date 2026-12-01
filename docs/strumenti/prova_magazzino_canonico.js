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
    window.decisioniProva = [];
    window.prelieviRichiesti = [];
    client.from = t => {
      const q = from(t);
      const righe = {lotti_coda:coda,nomi_nostri:[{id:"n1",nome:canonico}],magazzino_articoli:fonti,
        magazzino_saldi_canonici:[{nome_nostro_id:"n1",nome_nostro:canonico,unita_saldo:"kg",formato:"",giacenza:15,lotti:2,fornitori:2,righe:[100,101]}]}[t];
      if (righe) q.then = (ok,ko) => Promise.resolve({data:righe,count:righe.length,error:null}).then(ok,ko);
      return q;
    };
    client.rpc = async (nome,arg) => {
      if (nome === "lavagna_aggiungi") {
        window.prelieviRichiesti.push(arg);
        return {error:null};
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
      await page.goto("http://localhost:8790/index.html#/s14/associa");
      const righe = page.locator("#as-lista-p .inv");
      await righe.first().getByLabel("Nome nostro",{exact:true}).fill("Farina di mandorle");
      await righe.first().getByRole("button",{name:"Includi in Ricette e Lotti"}).click();
      await page.getByRole("button",{name:"Da decidere (1)",exact:true}).waitFor();
      await righe.last().getByRole("button",{name:"Escludi da Ricette e Lotti"}).click();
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
      await page.close();
    }
    console.log("Decisioni nuove referenze e saldo comune con entrambe le forniture verificati.");
  } finally { await browser.close(); }
})().catch(e=>{console.error(e);process.exitCode=1;});
