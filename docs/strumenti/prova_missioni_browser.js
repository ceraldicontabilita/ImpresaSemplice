const fs=require('node:fs'),assert=require('node:assert/strict'),{chromium}=require('playwright');
(async()=>{const b=await chromium.launch();try{
 const p=await b.newPage({viewport:{width:840,height:900}}),errors=[];p.on('pageerror',e=>errors.push(e.message));
 const stub=fs.readFileSync(__dirname+'/stub_righe.txt','utf8').replace('${JSON.stringify(modo)}','"pieno"')+'\n'+fs.readFileSync(__dirname+'/fixture_missioni_presenze.js','utf8');
 await p.route(/supabase-js|supabase\.min|@supabase/,r=>r.fulfill({contentType:'application/javascript',body:stub}));
 await p.goto('http://localhost:8790/index.html#/s11/presenze');
 await p.locator('#hp-mese').fill('2026-12');await p.locator('#hp-mese').dispatchEvent('change');
 const cell=p.locator('#hp-corpo button[aria-label*="2026-12-01"]');await cell.waitFor();assert.match(await cell.innerText(),/F\s*Mi\?/);
 await p.getByRole('button',{name:'Invii al consulente',exact:true}).click();
 const area=p.getByRole('textbox',{name:'Riepilogo da inviare'});assert.match(await area.inputValue(),/26 ore/);assert.match(await area.inputValue(),/103 Torino ANNULLATA/);assert.equal(await area.getAttribute('readonly'),'readonly');
 p.on('dialog',d=>d.accept());await p.getByRole('button',{name:'Segna come inviato',exact:true}).click();
 await p.waitForFunction(()=>window.__invioProva);assert.match((await p.evaluate(()=>window.__invioProva)).p_testo_atteso,/101 Roma/);
 for(const width of [390,840,1280]){await p.setViewportSize({width,height:900});assert.ok(await p.evaluate(()=>document.documentElement.scrollWidth<=document.documentElement.clientWidth+2));}
 assert.deepEqual(errors,[]);console.log('Missioni: griglia e riepilogo consulente verificati nel browser simulato.');
}finally{await b.close();}})().catch(e=>{console.error(e);process.exitCode=1;});
