const { chromium } = require('playwright');
(async()=>{ const b=await chromium.launch();
 for (const pg of ['portale','banco','magazzino','albergatore','ospite','privacy','cookie']) for (const W of [390,768,1280]) {
  const p=await (await b.newContext({viewport:{width:W,height:800}})).newPage(); const err=[], bad=[];
  p.on('pageerror',e=>err.push(e.message)); p.on('response',r=>{if(r.status()>=400) bad.push(r.status()+' '+r.url().slice(0,70));});
  await p.goto('https://impresasemplice.onrender.com/'+pg+'.html',{waitUntil:'domcontentloaded',timeout:60000}); await p.waitForTimeout(1500);
  const o=await p.evaluate(()=>({t:document.body.innerText.replace(/\s+/g,' ').slice(0,90), larg:document.documentElement.scrollWidth-document.documentElement.clientWidth, rotti:/undefined|NaN|\[object/.test(document.body.innerText), piccoli:[...document.querySelectorAll('button,input,select,a')].filter(x=>x.offsetParent&&(x.getBoundingClientRect().height<32&&x.getBoundingClientRect().height>0)&&x.tagName!=='A').length}));
  console.log(pg.padEnd(11),W,'| JS:',err.join('|')||'ok','| rete:',bad.join(';')||'ok','| lat:',o.larg,'| rotti:',o.rotti,'| ',o.t); await p.close(); }
 await b.close(); })();
