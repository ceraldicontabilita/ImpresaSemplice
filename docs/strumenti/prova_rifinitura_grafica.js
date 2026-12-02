// Regressioni dei percorsi spostati nei riquadri richiudibili; nessuna scrittura sul DB.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  try {
    const p = await b.newPage({ viewport: { width:390, height:844 } });
    const errors = []; p.on('pageerror', e => errors.push(e.message));
    const stub = fs.readFileSync(__dirname+'/stub_righe.txt','utf8').replace('${JSON.stringify(modo)}','"pieno"').replace('ingredienti_registrati: []', 'ingredienti_registrati: [], in_carnet: false, primo: "000123", ultimo: "000125"');
    await p.route(/supabase-js|supabase\.min|@supabase/, r=>r.fulfill({contentType:'application/javascript',body:stub}));
    await p.goto('http://localhost:8790/index.html#/s12/fascicolo-paghe');
    const filters = p.locator('#p-fascpaghe .filtri-adattivi');
    await filters.waitFor();
    assert.equal(await filters.evaluate(e=>e.open),false);
    await filters.locator('summary').click();
    await p.locator('#fp-dip').waitFor({state:'visible'});
    await p.setViewportSize({width:1280,height:900});
    await p.waitForFunction(()=>document.querySelector('#p-fascpaghe .filtri-adattivi').open);
    await p.setViewportSize({width:390,height:844});
    await p.waitForFunction(()=>!document.querySelector('#p-fascpaghe .filtri-adattivi').open);
    for (const [route,id,input] of [['s14/scorte','modulo-scorte','sc-min'],['s14/lavagna','modulo-lavmag','lm-nome'],['s1/inserisci','modulo-inserisci','ins-importo']]) {
      await p.evaluate(h=>location.hash='#/'+h,route);
      await p.locator('#'+id+' > summary').click();
      await p.locator('#'+input).waitFor({state:'visible'});
      await p.locator('#'+input).fill('2');
      await p.locator('#'+id+' > summary').click();
      await p.locator('#'+id+' > summary').click();
      assert.equal(await p.locator('#'+input).inputValue(),'2');
    }
    await p.evaluate(()=>location.hash='#/s3/carnet');
    const precompila=p.getByRole('button',{name:'Compila il modulo',exact:true});
    await precompila.first().click();
    assert.equal(await p.locator('#cn-corpo details.modulo-compatto').evaluate(e=>e.open),true);
    assert.equal(await p.locator('#cn-primo').inputValue(),'000123');
    await p.evaluate(()=>location.hash='#/s3/assegni');
    const dateAssegni = p.locator('#p-assegni :is(#lista-assegni-aperti, #lista-assegni) td[data-l="Data"]');
    await dateAssegni.first().waitFor();
    for (const width of [390,768,840,1024,1280,1600,1920]) {
      await p.setViewportSize({width,height:900});
      await p.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))));
      const dates=await dateAssegni.evaluateAll(es=>es.map(e=>{
        const range=document.createRange(); range.selectNodeContents(e);
        const rects=[...range.getClientRects()].filter(r=>r.width>0);
        return {text:e.textContent,lines:new Set(rects.map(r=>Math.round(r.top))).size,fits:e.scrollWidth<=e.clientWidth+1};
      }));
      assert.ok(dates.length>0);
      for(const date of dates) { assert.match(date.text,/^\d{2}\/\d{2}\/\d{4}$/); assert.equal(date.lines,1,'Data spezzata a '+width); assert.ok(date.fits,'Data tagliata a '+width); }
    }
    assert.deepEqual(errors,[]);
    console.log('Filtri al cambio larghezza, moduli e precompilazione carnet verificati.');
  } finally { await b.close(); }
})().catch(e=>{console.error(e);process.exitCode=1;});
