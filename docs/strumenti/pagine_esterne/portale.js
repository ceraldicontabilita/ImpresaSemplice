const { chromium } = require('playwright');
const _l = console.log; console.log = (...a) => { if (/rotti: true|lat: [1-9]|errori JS: (?!nessuno)|JS: (?!ok|nessuno)/.test(a.join(' '))) process.exitCode = 1; _l(...a); }; // esce con errore se una prova fallisce const fs=require('fs');
const oggi=new Date().toISOString().slice(0,10);
const DATI={ turni:[{data:oggi,turno:"Mattina",inizio:"06:00:00",fine:"13:00:00",per:null},{data:oggi,turno:"Chiusura con un nome di turno molto lungo per provare",inizio:"15:00:00",fine:"22:00:00",per:"Mario Rossi Bianchi Verdi"}],
 timbrature:[{tipo:"entrata",momento:new Date().toISOString(),fuori_raggio:true},{tipo:"uscita",momento:new Date(Date.now()-86400000).toISOString(),fuori_raggio:false}],
 richieste:[{tipo:"permesso non retribuito",stato:"approvata",dal:oggi,al:oggi,nota:"Nota molto lunga ".repeat(10)},{tipo:"ferie",stato:"rifiutata",dal:oggi,al:"2026-12-30",nota:null}],
 cedolini:[{tipo:"mensile",mese:10,anno:2026,id:"1"},{tipo:"quattordicesima",mese:7,anno:2025,id:"2"},{tipo:"tredicesima",mese:12,anno:2025,id:"3"}],
 documenti:[{gruppo:"Comunicazioni obbligatorie (Unilav)",nome:"UNILAV assunzione lunghissimo nome documento_2026_11_23.pdf",anno:2026,id:"a"},{gruppo:"Contratto",nome:"Contratto",anno:null,id:"b"}],
 rapporto:[{tipo:"assunzione",fonte:"UNILAV",dal:"2025-01-01",al:null,tipologia:"tempo indeterminato",orario:"part time 20 ore",qualifica:"5.1.2.3.0 - Addetto alle vendite",inviata_il:"2024-12-30"},{tipo:"proroga",al:"2026-12-31",tipologia:"tempo determinato"},{tipo:"trasformazione",data_evento:"2026-02-01",tipologia:"tempo indeterminato",orario:"tempo pieno"},{tipo:"cessazione",data_evento:"2026-11-01"}]};
(async()=>{ const b=await chromium.launch(); let tot=0;
 for (const W of [390,768,1280]) { const p=await (await b.newContext({viewport:{width:W,height:800}})).newPage(); const err=[];
  p.on('pageerror',e=>err.push(e.message));
  await p.route(/functions\/v1\/portale/,(r)=>{ const c=JSON.parse(r.request().postData()||'{}'); const corpo= c.azione==='entra'?{esito:'ok',token:'t',nome:'Anna Maria Esposito'}: c.azione==='dati'?DATI:{esito:'ok'}; r.fulfill({status:200,contentType:'application/json',headers:{'access-control-allow-origin':'*'},body:JSON.stringify(corpo)}); });
  await p.goto('http://localhost:8790/portale.html',{waitUntil:'domcontentloaded'});
  for (const c of '123456') await p.click('button:text-is("'+c+'")'); await p.waitForTimeout(1200);
  const schede=await p.evaluate(()=>[...document.querySelectorAll('#menu button')].map(x=>x.textContent.trim()));
  for (const s of schede) { await p.evaluate((s)=>{[...document.querySelectorAll('#menu button')].find(x=>x.textContent.trim()===s).click();},s); await p.waitForTimeout(300);
   const o=await p.evaluate(()=>({lat:document.documentElement.scrollWidth-document.documentElement.clientWidth, rotti:/undefined|NaN|\[object|Invalid/.test(document.body.innerText), t:document.querySelector('#vista').innerText.replace(/\s+/g,' ').slice(0,70)}));
   console.log(W,s.padEnd(10),'| lat:',o.lat,'| rotti:',o.rotti,'|',o.t); }
  console.log(W,'errori JS:',err.join('|')||'nessuno'); if(W===390) await p.screenshot({path:require('os').tmpdir()+'/portale390.png'}); await p.close(); }
 await b.close(); })();
