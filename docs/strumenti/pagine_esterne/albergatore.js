const { chromium } = require('playwright');
const _l = console.log; console.log = (...a) => { if (/rotti: true|lat: [1-9]|errori JS: (?!nessuno)|JS: (?!ok|nessuno)/.test(a.join(' '))) process.exitCode = 1; _l(...a); }; // esce con errore se una prova fallisce
const now=new Date().toISOString(), dom=new Date(Date.now()+86400000).toISOString().slice(0,10);
const S={nome:"Hotel Napoli con un nome davvero molto lungo da provare",saldo:120.5,disponibile:98.5,impegnato:22,tagli:"50,100,200",offerte:"5,6.5,8",ricarica_min:20,ricarica_max:500,ritiro_entro:"12:00:00",
 menu:[{importo:5,principali:[{id:1,nome:"Cornetto",prezzo:1.5}],bevande:[{id:2,nome:"Cappuccino",prezzo:2}]}],
 ricariche:[{creato_il:now,metodo:"carta",importo:100,stato:"catturata"},{creato_il:now,metodo:"bonifico",importo:50,stato:"in_attesa"}],
 qr:[{codice:"ABC123",camera:"12",importo:5,supplemento:1,servizio:"tavolo",stato:"valido",scelta:"Dolce + cappuccino",creato_il:now},{codice:"DEF456",camera:"3",importo:5,supplemento:0,servizio:"banco",stato:"usato",scelta:null,creato_il:now},{codice:"GHI",camera:"7",importo:5,stato:"annullato",creato_il:now}],
 asporto_prodotti:[{id:1,nome:"Cornetto",prezzo:1.5,categoria:"Dolci"},{id:2,nome:"Cappuccino con nome lungo",prezzo:2,categoria:"Caffetteria"}],
 asporto:[{codice:"Z9",giorno:dom,ora:"08:00:00",stato:"ordinato",impegnato:7,addebitato:null,righe:[{nome:"Cornetto",quantita:2,consegnata:null}]},{codice:"Y8",giorno:dom,ora:"09:30:00",stato:"consegnato",impegnato:7,addebitato:5,righe:[{nome:"Cornetto",quantita:2,consegnata:1}]}],
 avvisi:[{creato_il:now,testo:"Un cliente ha ritirato meno del previsto: 2 € tornano nel credito."}]};
(async()=>{ const b=await chromium.launch(); for (const W of [390,768,1280]) { const p=await (await b.newContext({viewport:{width:W,height:800}})).newPage(); const err=[];
 p.on('pageerror',e=>err.push(e.message));
 await p.route(/qrcode/,(r)=>r.fulfill({contentType:'application/javascript',body:'window.qrcode=()=>({addData(){},make(){},createSvgTag:()=>"<svg width=60 height=60></svg>"});'}));
 await p.route(/rest\/v1\/rpc\/bb_alb_camere/,(r)=>r.fulfill({status:200,contentType:'application/json',headers:{'access-control-allow-origin':'*'},body:JSON.stringify([{nome:"1"},{nome:"2"}])}));
 await p.route(/functions\/v1\/bb-albergatore/,(r)=>{ const c=JSON.parse(r.request().postData()||'{}'); const j=c.azione==='accedi'?{esito:'ok',token:'t'}:(c.azione==='borsellino'||c.azione==='aggiorna')?S:{esito:'ok'}; r.fulfill({status:200,contentType:'application/json',headers:{'access-control-allow-origin':'*'},body:JSON.stringify(j)}); });
 await p.goto('http://localhost:8790/albergatore.html?s=00000000-0000-0000-0000-000000000001',{waitUntil:'domcontentloaded'}); await p.fill('#pin','123456'); await p.click('#entra'); await p.waitForTimeout(1200);
 const o=await p.evaluate(()=>({lat:document.documentElement.scrollWidth-document.documentElement.clientWidth, rotti:/undefined|NaN|\[object|Invalid/.test(document.body.innerText), t:document.body.innerText.replace(/\s+/g,' ').slice(0,120), righeQR:document.querySelectorAll('#qr-lista .qr, #qr .qr').length}));
 console.log(W,'| lat:',o.lat,'| rotti:',o.rotti,'| JS:',err.join('|')||'ok','|',W===390?o.t:''); if(W===390) await p.screenshot({path:require('os').tmpdir()+'/alb390.png',fullPage:true}); await p.close(); }
 await b.close(); })();
