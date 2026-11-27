const { chromium } = require('playwright');
const _l = console.log; console.log = (...a) => { if (/rotti: true|lat: [1-9]|errori JS: (?!nessuno)|JS: (?!ok|nessuno)/.test(a.join(' '))) process.exitCode = 1; _l(...a); }; // esce con errore se una prova fallisce
const assert = require('node:assert/strict');
const ULT=[{struttura:"Hotel Napoli lungo nome di struttura",camera:"12",servizio:"tavolo",scelta:"Colazione dolce",usato_il:new Date().toISOString()},{struttura:"B&B Mare",camera:"3",servizio:"banco",scelta:null,usato_il:new Date().toISOString()}];
const ASP={esito:"ordinato",struttura:"Hotel Napoli",codice:"BBA:X1",giorno:"2026-11-25",ora:"08:00:00",impegnato:12,righe:[{id:1,nome:"Cornetto",prezzo:1.5,quantita:2},{id:2,nome:"Cappuccino con un nome molto lungo da provare",prezzo:2,quantita:3}]};
(async()=>{ const b=await chromium.launch(); for (const W of [390,768,1280]) { const p=await (await b.newContext({viewport:{width:W,height:800}})).newPage(); const err=[]; let rispostaConsegna = { esito: 'consegnato', addebitato: 0, tornano: 12 }; const invii = [];
 p.on('pageerror',e=>err.push(e.message));
 await p.route(/functions\/v1\/bb-banco-tablet/,(r)=>{ const c=JSON.parse(r.request().postData()||'{}'); let j; switch(c.azione){case 'accedi': j={esito:'ok',token:'t'};break; case 'ultime': j=ULT;break; case 'leggi': j=c.codice.startsWith('OK')?{esito:'consumato',scelta:'Colazione dolce',struttura:'Hotel',camera:'4',importo:5,supplemento:1,servizio:'tavolo'}:{esito:'sconosciuto'};break; case 'asporto_apri': j=c.codice.startsWith('BBA')?ASP:{esito:'sconosciuto'};break; case 'asporto_consegna': invii.push(c.consegnate); j=rispostaConsegna;break; default: j={esito:'ok'}; } r.fulfill({status:200,contentType:'application/json',headers:{'access-control-allow-origin':'*'},body:JSON.stringify(j)}); });
 await p.goto('http://localhost:8790/banco.html',{waitUntil:'domcontentloaded'}); await p.fill('#pin','123456'); await p.click('#entra'); await p.waitForTimeout(800);
 const passi=[];
 for (const cod of ['OK123','ZZZ','BBA:X1']) { await p.fill('#codice',cod); await p.click('#leggi'); await p.waitForTimeout(600); passi.push(cod+': '+(await p.evaluate(()=>document.querySelector('#esito').innerText.replace(/\s+/g,' ').slice(0,80)))); }
 const bottone = p.getByRole('button', {name:'Conferma la consegna'});
 const quantita = p.locator('#esito input');
 await bottone.waitFor();
 for (const valore of ['', '-1', '1.5', '3']) {
   await quantita.first().fill(valore);
   assert.equal(await bottone.isDisabled(), true, 'quantità ammessa per errore: '+valore);
 }
 await quantita.first().fill('1'); await quantita.nth(1).fill('2');
 rispostaConsegna = {esito:'consegnato', addebitato:5.5, tornano:6.5};
 await bottone.click();
 await p.getByText(/Addebitati 5,50/).waitFor();
 assert.match(await p.locator('#esito').innerText(), /6,50/);
 assert.deepEqual(invii, [[{riga_id:1,quantita:1},{riga_id:2,quantita:2}]]);
 for (const [esito, testo] of [['consegnato','Asporto già ritirato'], ['annullato','Ordine annullato'], ['non_ritirato','Ordine scaduto (non ritirato)'], ['sconosciuto','QR non riconosciuto']]) {
   rispostaConsegna = {esito};
   await p.fill('#codice','BBA:X1'); await p.click('#leggi');
   await bottone.click(); await p.getByText(testo,{exact:true}).waitFor();
   assert.doesNotMatch(await p.locator('#esito').innerText(), /Addebitati/);
 }
 const o=await p.evaluate(()=>({lat:document.documentElement.scrollWidth-document.documentElement.clientWidth, rotti:/undefined|NaN|\[object|Invalid/.test(document.body.innerText), ult:document.querySelector('#ultime')?document.querySelector('#ultime').innerText.replace(/\s+/g,' ').slice(0,80):''}));
 console.log(W,'| lat:',o.lat,'| rotti:',o.rotti,'| JS:',err.join('|')||'ok'); if(W===390){ passi.forEach(x=>console.log('   ',x)); console.log('    ultime:',o.ult); } await p.close(); }
 await b.close(); })();
