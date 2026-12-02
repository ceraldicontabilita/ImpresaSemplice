const fs = require("fs");
const assert = require("node:assert/strict");
const { chromium } = require("playwright");
const stub = fs.readFileSync(__dirname + "/stub_righe.txt","utf8").replace('${JSON.stringify(modo)}','"vuoto"');
const extra = `
const factory = window.supabase.createClient;
window.supabase.createClient = () => {
  const c = factory(), from = c.from, rpc = c.rpc;
  const dati = {
    produzioni: [{id:1,ricetta_id:"a",ricetta:{nome:"Produzione di collaudo"},lotto_codice:"P-COLLAUDO",quantita:24,unita:"pz",modalita:"frigo",destinazione:"riserve",stato:"registrata",data_produzione:"2026-11-25",scadenza:"2026-11-26",ingredienti_registrati:[{testo:"Riso",esito:"scaricato",nome_nostro_id:"riso"},{testo:"riso",esito:"scaricato",nome_nostro_id:"riso"}]}],
    produzioni_origini: [
      {produzione_id:1,riga_id:11,lotto_codice:"P-COLLAUDO",fornitore:"Alfa Srl",descrizione:"Riso da un kg",lotto_fornitore:"ABC123",fattura:"PROVA-10",data_fattura:"2026-11-23",quantita:1,unita:"PZ",nome_nostro_id:"riso",nome_nostro:"Riso"},
      {produzione_id:1,riga_id:12,lotto_codice:"P-COLLAUDO",fornitore:"Beta Srl",descrizione:"Riso Arborio da due kg",lotto_fornitore:"XYZ456",fattura:"PROVA-11",data_fattura:"2026-11-24",quantita:1,unita:"PZ",nome_nostro_id:"riso",nome_nostro:"Riso"}
    ],
    produzioni_schede: [{produzione_id:1,schede:{allergeni:[],mancanti:[]}}],
    prodotti: [{ricetta_id:"a",allergeni_confermati:false}],
    ricette_elenco: [{id:"a",nome:"Produzione di collaudo",catalogo:{card:true}}],
    ricette_ingredienti: [{id:9,testo:"Riso",quantita:25,unita:"g",nome_nostro_id:"riso"}],
    nomi_nostri: [{id:"riso",nome:"Riso"}]
  };
  c.from = t=>{const q=from(t); if(dati[t]) {
    q.then=(yes,no)=>Promise.resolve({data:dati[t],error:null}).then(yes,no);
    q.maybeSingle=async()=>({data:dati[t][0]||null,error:null});
  } return q;};
  c.rpc=async(n,a)=>{
    if(n==="etichetta_registra")return {data:{lotto:"P-COLLAUDO",tipo:"stampa"},error:null};
    if(n==="ricettario_scheda_modifica"){window.ricettaSalvata=a;return {error:null};}
    return rpc(n,a);
  };
  return c;
};
window.print=()=>{window.stampaAperta=true;};
const fetchOriginale=window.fetch;
window.fetch=(url,opzioni)=>String(url).includes("/cgi-bin/epos/service.cgi")
  ? Promise.resolve(new Response('<response success="true"/>')) : fetchOriginale(url,opzioni);
const canvasTesto=CanvasRenderingContext2D.prototype.fillText;
window.etichetteEpsonTesto=[];
CanvasRenderingContext2D.prototype.fillText=function(testo,...argomenti){
  window.etichetteEpsonTesto.push(testo);
  return canvasTesto.call(this,testo,...argomenti);
};
`;
(async()=>{
 const b=await chromium.launch();
 try {
  const p=await b.newPage({viewport:{width:390,height:844}});
  await p.route(/supabase-js|supabase\.min|@supabase/,r=>r.fulfill({contentType:"application/javascript",body:stub+extra}));
  await p.goto('http://localhost:8790/index.html#/s15/archivio');
  await p.getByText('P-COLLAUDO · Produzione di collaudo',{exact:true}).click();
  await p.getByText(/Riso da un kg.*PROVA-10.*ABC123/).waitFor();
  await p.goto('http://localhost:8790/index.html#/s15/etichette');
  await p.locator('#et-lista > details > summary').click();
  await p.locator('#et-modo').selectOption('epson');
  await p.getByText('Materie prime e lotti fornitore',{exact:true}).click();
  await p.getByText(/Riso da un kg.*lotto ABC123.*fattura PROVA-10/).waitFor();
  await p.locator('#et-lista').getByRole('button',{name:"Stampa dal browser",exact:true}).click();
  await p.waitForFunction(()=>window.stampaAperta===true);
  const testo=await p.locator('#et-stampa').textContent();
  for(const parola of ['Ingredienti','Lotto','P-COLLAUDO','DA CONFERMARE','Conservazione']) assert(testo.includes(parola),parola);
  assert.equal((testo.match(/riso/gi)||[]).length,1);
  assert.match(testo,/Alfa Srl.*fattura n\. PROVA-10.*ABC123/);
  assert.match(testo,/Beta Srl.*fattura n\. PROVA-11.*XYZ456/);
  assert.doesNotMatch(testo,/Riso Arborio da due kg|Riso da un kg/);
  const pdf = await p.pdf({preferCSSPageSize:true,printBackground:true});
  const struttura = pdf.toString("latin1");
  assert.equal((struttura.match(/\/Type\s*\/Page\b/g)||[]).length,1,"Una copia deve occupare una sola etichetta");
  const misure = struttura.match(/\/MediaBox\s*\[0 0 ([\d.]+) ([\d.]+)\]/);
  assert.ok(misure && Math.abs(Number(misure[1])*25.4/72-80)<0.5 && Math.abs(Number(misure[2])*25.4/72-210)<0.5,"Formato etichetta 80 × 210 mm");
  await p.evaluate(()=>window.dispatchEvent(new Event("afterprint")));
  const lotto=p.locator('#et-lista > details');
  if(!await lotto.evaluate(d=>d.open))await lotto.locator(':scope > summary').click();
  await lotto.getByRole('button',{name:"Stampa",exact:true}).click();
  await p.getByText(/Stampa inviata alla Epson/).waitFor();
  const termica=(await p.evaluate(()=>window.etichetteEpsonTesto)).join(' ');
  assert.equal((termica.match(/\briso\b/gi)||[]).length,1);
  assert.match(termica,/Alfa Srl.*fattura n\. PROVA-10.*ABC123/);
  assert.match(termica,/Beta Srl.*fattura n\. PROVA-11.*XYZ456/);
  if(!await lotto.evaluate(d=>d.open))await lotto.locator(':scope > summary').click();
  await lotto.getByRole('button',{name:"Modifica ricetta",exact:true}).click();
  const dialogo=p.getByRole('dialog',{name:"Modifica ricetta"});
  const quantita=dialogo.getByRole('spinbutton',{name:"Quantità"});
  await quantita.fill("30");
  await dialogo.getByRole('button',{name:"Salva modifiche",exact:true}).click();
  await p.getByText("Ricetta aggiornata.",{exact:true}).waitFor();
  assert.equal((await p.evaluate(()=>window.ricettaSalvata)).p_righe[0].q,30);
  console.log('Stampa browser ed Epson, tracciabilità e modifica ricetta verificate.');
 }finally{await b.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
