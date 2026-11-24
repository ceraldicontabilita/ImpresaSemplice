// Scansione degli errori JavaScript di tutte le pagine (24/11/2026): apre ogni pagina, ogni scheda e le prime righe, con dati finti.
// Uso (server su public/, porta 8790): MODO=pieno node scansione_errori_pagine.js  (poi MODO=vuoto e MODO=errore). Deve stampare solo «pagine N».
const { chromium } = require('playwright'); const fs = require('fs');
const R = __dirname + '/../../';
const src = fs.readFileSync(R+'public/index.html','utf8')+fs.readFileSync(R+'public/app.js','utf8');
const routes=[]; let sez=null;
src.split('\n').forEach((l)=>{const m=l.match(/^\s*\{ id: "(s\d+)", nome:/); if(m) sez=m[1]; const re=/\{ id: "([a-z0-9-]+)", nome: "([^"]+)", pannell/g; let x; while((x=re.exec(l))) if(sez) routes.push('#/'+sez+'/'+x[1]);});
const base = fs.readFileSync(R+'docs/strumenti/stub_righe.txt','utf8').replace('${JSON.stringify(modo)}',JSON.stringify(process.env.MODO));
(async()=>{ const b=await chromium.launch(); const out={};
 const ctx=await b.newContext({viewport:{width:1280,height:900}}); const p=await ctx.newPage(); let cur='';
 p.on('pageerror',(e)=>{(out[cur]=out[cur]||new Set()).add(e.message.slice(0,140));});
 await p.route(/supabase-js|supabase\.min|@supabase/,(r)=>r.fulfill({contentType:'application/javascript',body:base}));
 await p.route(/functions\/v1\//,(r)=>r.fulfill({status:200,contentType:'application/json',headers:{'access-control-allow-origin':'*'},body:'{}'}));
 await p.goto('http://localhost:8790/index.html',{waitUntil:'domcontentloaded'}); await p.waitForTimeout(1500);
 for(const h of [...new Set(routes)]){ cur=h; await p.evaluate((h)=>{location.hash=h;},h); await p.waitForTimeout(600);
   const n=await p.evaluate(()=>[...document.querySelectorAll('main .tabs button, .pannello:not([hidden]) .tabs button, section:not([hidden]) .tabs button')].filter(b=>b.offsetParent).length);
   for(let i=0;i<n;i++){ await p.evaluate((i)=>{const bs=[...document.querySelectorAll('main .tabs button, .pannello:not([hidden]) .tabs button, section:not([hidden]) .tabs button')].filter(b=>b.offsetParent); if(bs[i]) bs[i].click();},i); await p.waitForTimeout(350); }
   await p.evaluate(()=>{ [...document.querySelectorAll('table.gc tbody tr')].filter(r=>r.offsetParent).slice(0,4).forEach(r=>{ const c=r.querySelector('td'); if(c) c.click(); }); }); await p.waitForTimeout(400); }
 console.log('pagine',new Set(routes).size);
 for(const k in out) console.log(k,'→',[...out[k]].join(' | '));
 await b.close(); if (Object.keys(out).length) process.exitCode = 1; })();
