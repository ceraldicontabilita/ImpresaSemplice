const assert = require("node:assert/strict");
const fs = require("node:fs");
const {chromium} = require("playwright");
const stub = fs.readFileSync(__dirname+"/stub_righe.txt","utf8").replace('${JSON.stringify(modo)}','"vuoto"');
function scenario() {
  const crea=window.supabase.createClient;
  window.supabase.createClient=()=>{
    const c=crea(),from=c.from,rpc=c.rpc;
    c.from=t=>{
      const q=from(t);
      const ricette=[{id:"r1",nome:"Ricetta con base di prova",dosi_base:1,porzioni:10,ingredienti:1,righe:[{testo:"Farina di mandorle",nome:"Farina di mandorle",q:100,u:"g"}]}];
      const fonti=[{referenze:[{riga_matrice:12,descrizione:"Prodotto B",fornitore:"Fornitore B",presenti:["soia"],tracce:["latte"],da_verificare:[],stati:{soia:"Presente",latte:"Tracce"},stato_fonte:"Documento aziendale",fonte:"Scheda B"}]}];
      if(t==="nomi_nostri") q.maybeSingle=async()=>({data:{allergeni_matrice:fonti[0]},error:null});
      const esiti={ricette,ricette_elenco:ricette};
      if(esiti[t]) q.then=(ok,ko)=>Promise.resolve({data:esiti[t],error:null}).then(ok,ko);
      return q;
    };
    c.rpc=async(n,args)=> n==="ricetta_riscontro_allergeni" ? {data:{ingredienti:[
      {nome_nostro_id:"c1",nome:"Cioccolato di prova",no:true,si:false,presenti:["soia"],tracce:["latte"],verifica:[]}
    ],senza_riscontro:["Ingrediente da verificare"]},error:null}:rpc(n,args);
    return c;
  };
}
(async()=>{
  const b=await chromium.launch();
  try {
    const p=await b.newPage({viewport:{width:390,height:850}});
    await p.route(/supabase-js|supabase\.min|@supabase/,r=>r.fulfill({contentType:"application/javascript",body:stub+";("+scenario.toString()+")()"}));
    await p.goto("http://localhost:8790/index.html#/s14/ricette");
    await p.locator(".sc-ric").first().click();
    const scheda=p.locator("details").filter({has:p.getByText("Allergeni degli ingredienti e delle basi",{exact:true})});
    await scheda.locator("summary").click();
    await scheda.getByText("Il documento segnala una presenza",{exact:true}).waitFor();
    await scheda.getByRole("button",{name:"Vedi referenze"}).click();
    await scheda.getByText("Fornitore B",{exact:true}).waitFor();
    await scheda.getByText("Possibili tracce · Latte",{exact:true}).waitFor();
    await scheda.getByText("Vedi le 14 categorie della matrice",{exact:true}).click();
    assert.equal(await scheda.locator("dl dt").count(),14);
    assert.ok((await scheda.innerText()).includes("Ingrediente da verificare"));
    console.log("Allergeni per canonico: presenza documentata, tracce, discordanza e provenienza verificate.");
  } finally {await b.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
