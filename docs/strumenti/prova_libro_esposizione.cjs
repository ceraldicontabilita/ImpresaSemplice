const { chromium }=require("playwright");
const fs=require("node:fs"),path=require("node:path"),assert=require("node:assert/strict");
(async()=>{
  const browser=await chromium.launch();
  try{
    const page=await browser.newPage();
    await page.setContent('<button id="al-stampa">Bozza interna</button><button id="al-esponi">Libro da esporre</button><div id="al-lista"></div><input id="al-cerca"><input id="al-stato"><input id="al-con"><input id="al-vista">');
    await page.evaluate(()=>{
      window.$=id=>document.getElementById(id);
      window.el=(tag,attrs,...children)=>{const e=document.createElement(tag);for(const [k,v] of Object.entries(attrs))e.setAttribute(k,v);e.append(...children);return e;};
      window.db={from:n=>({select:()=>({order:()=>({order:()=>({n}),n})})})};
      window.dati={menu_prodotti_elenco:[{id:1,nome:"Completo",visibilita:"sempre",allergeni:[],tracce:[],allergeni_fonte:"Etichetta",allergeni_confermati:true,aggiornato_il:"1"},{id:2,nome:"Incompleto",visibilita:"sempre",allergeni:null,tracce:null,aggiornato_il:"1"},{id:3,nome:"Nascosto",visibilita:"nascosto",aggiornato_il:"1"}],
        prodotti:[{id:1,ingredienti_libro:"Acqua",aggiornato_il:"1"},{id:2,ingredienti_libro:null,aggiornato_il:"1"}]};
      window.tutteLePagine=async f=>({data:dati[f().n]});window.leggiImportatiQromo=async()=>new Map();
      window.nelCatalogoMenu=()=>true;window.avviso=t=>window.errore=t;
      window.print=()=>{window.stampe=(window.stampe||0)+1;};window.caricaCategorie=async()=>{};window.apriProdotto=x=>window.aperto=x.id;
      window.importatiQromo=new Map();
    });
    const sorgente=fs.readFileSync(path.join(__dirname,"../../src/js/07-libro-allergeni.js"),"utf8");
    await page.addScriptTag({content:"(()=>{"+sorgente+"\nalAll=[{codice:'A',nome:'Allergene'}];})();"});
    await page.fill("#al-cerca","Completo");
    await page.click("#al-esponi");await page.getByText("Libro da esporre · 1 schede da completare").waitFor();
    assert.equal(await page.evaluate(()=>window.stampe||0),0);
    await page.getByRole("button",{name:"Apri scheda"}).click();assert.equal(await page.evaluate(()=>window.aperto),2);
    await page.click("#al-stampa");await page.getByText(/Bozza interna · Ingredienti/).waitFor();
    assert.equal(await page.evaluate(()=>window.stampe),1);assert.match(await page.locator("#al-lista").innerText(),/Da completare/);
    await page.evaluate(()=>{dati.menu_prodotti_elenco[1].visibilita="nascosto";});
    await page.click("#al-esponi");await page.getByText("Ceraldi Caffè · Libro ingredienti e allergeni").waitFor();
    assert.equal(await page.evaluate(()=>window.stampe),2);assert.doesNotMatch(await page.locator("#al-lista").innerText(),/Etichetta|Incompleto|Nascosto/);
    await page.evaluate(()=>{dati.prodotti[0].aggiornato_il="2";});
    await page.click("#al-esponi");await page.waitForFunction(()=>window.errore?.includes("cambiata"));assert.equal(await page.evaluate(()=>window.stampe),2);
    console.log("Bozza, blocco globale con filtro, scheda puntuale, esclusione dei nascosti, conferma senza allergeni e cambio di revisione OK.");
  }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
