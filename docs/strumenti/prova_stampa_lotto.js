const fs = require("fs");
const assert = require("node:assert/strict");
const { chromium } = require("playwright");
const stub = fs.readFileSync(__dirname + "/stub_righe.txt","utf8").replace('${JSON.stringify(modo)}','"vuoto"');
const extra = `
const factory = window.supabase.createClient;
window.supabase.createClient = () => {
  const c = factory(), from = c.from, rpc = c.rpc;
  const dati = {
    produzioni: [{id:1,ricetta_id:"a",ricetta:{nome:"Produzione di collaudo"},lotto_codice:"P-COLLAUDO",quantita:24,unita:"pz",modalita:"frigo",destinazione:"riserve",stato:"registrata",data_produzione:"2026-11-25",scadenza:"2026-11-26",ingredienti_registrati:[{testo:"Riso",esito:"scaricato"}]}],
    produzioni_origini: [{produzione_id:1,riga_id:11,lotto_codice:"P-COLLAUDO",fornitore:"Fornitore di prova",descrizione:"Riso da un kg",lotto_fornitore:"ABC123",fattura:"PROVA-10",data_fattura:"2026-11-23",quantita:1,unita:"PZ"}],
    produzioni_schede: [{produzione_id:1,schede:{allergeni:[],mancanti:[]}}],
    prodotti: [{ricetta_id:"a",allergeni_confermati:false}]
  };
  c.from = t=>{const q=from(t); if(dati[t]) q.then=(yes,no)=>Promise.resolve({data:dati[t],error:null}).then(yes,no);return q;};
  c.rpc=async(n,a)=>n==="etichetta_registra"?{data:{lotto:"P-COLLAUDO",tipo:"stampa"},error:null}:rpc(n,a);
  return c;
};
window.print=()=>{window.stampaAperta=true;};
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
  await p.locator('#et-lista summary').click();
  await p.locator('#et-modo').selectOption('epson');
  await p.locator('#et-lista').getByRole('button',{name:"Stampa dal browser",exact:true}).click();
  await p.waitForFunction(()=>window.stampaAperta===true);
  const testo=await p.locator('#et-stampa').textContent();
  for(const parola of ['ABC123','PROVA-10','1 PZ','P-COLLAUDO','DA CONFERMARE']) assert(testo.includes(parola),parola);
  const pdf = await p.pdf({preferCSSPageSize:true,printBackground:true});
  const struttura = pdf.toString("latin1");
  assert.equal((struttura.match(/\/Type\s*\/Page\b/g)||[]).length,1,"Una copia deve occupare una sola etichetta");
  const misure = struttura.match(/\/MediaBox\s*\[0 0 ([\d.]+) ([\d.]+)\]/);
  assert.ok(misure && Math.abs(Number(misure[1])*25.4/72-80)<0.5 && Math.abs(Number(misure[2])*25.4/72-210)<0.5,"Formato etichetta 80 × 210 mm");
  console.log('Archivio, origine, lotto fornitore, fattura e preparazione stampa verificati.');
 }finally{await b.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
