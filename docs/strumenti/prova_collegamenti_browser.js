// QA isolato: server statico public/ su 8790, nessuna richiesta al database reale.
// Uso: node docs/strumenti/prova_collegamenti_browser.js [http://localhost:8790]
const fs=require('node:fs'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const base=process.argv[2]||'http://localhost:8790';
const read=name=>fs.readFileSync(__dirname+'/'+name,'utf8');
function routeFor(panel){
 let section=null;
 for(const line of read('../../src/js/69-sezioni-e-schede.js').split('\n')){
  const match=line.match(/^\s*\{ id: "(s\d+)", nome:/);if(match)section=match[1];
  for(const item of line.matchAll(/\{ id: "([a-z0-9-]+)", nome: "[^"]+", pannello: "([a-z0-9]+)"/g))if(item[2]===panel)return section+'/'+item[1];
 }
 throw new Error('Pannello senza route navigabile: '+panel);
}
(async()=>{
 const bancoRoute=routeFor('bancov');
 const browser=await chromium.launch();
 try{
  const context=await browser.newContext({viewport:{width:390,height:900},timezoneId:'Europe/Rome'});
  // Data fissa rende stabile il test anche quando cambia l'anno della macchina CI.
  await context.addInitScript(()=>{const RealDate=Date;window.Date=class extends RealDate{constructor(...a){super(...(a.length?a:['2026-12-01T10:00:00Z']));}static now(){return new RealDate('2026-12-01T10:00:00Z').getTime();}};});
  const stub=read('stub_righe.txt').replace('${JSON.stringify(modo)}','"pieno"')+'\n'+['fixture_missioni_presenze.js','fixture_hr_collegamenti.js','fixture_banco_lotti.js','fixture_incassi_cassa.js','fixture_fascicolo_paghe.js'].map(read).join('\n');
  await context.route(/supabase-js|supabase\.min|@supabase/,r=>r.fulfill({contentType:'application/javascript',body:stub}));
  await context.route(/https:\/\/[^/]+\.supabase\.co\//,r=>r.abort());
  const page=await context.newPage(),errors=[];page.setDefaultTimeout(15000);page.on('pageerror',e=>errors.push(e.message));
  page.on('dialog',d=>d.accept(d.type()==='prompt'?'Verifica QA documentata':undefined));
  const navigate=async route=>{await page.evaluate(hash=>{location.hash='#/'+hash;},route);};
  const changed=async(selector,value)=>{await page.locator(selector).fill(value);await page.locator(selector).dispatchEvent('change');};
  await page.goto(base+'/index.html#/s11/presenze');await changed('#hp-mese','2026-12');
  await navigate('s12/fascicolo-paghe');
  await page.getByRole('button',{name:'Partitario',exact:true}).click();
  const ottobre=page.locator('#fp-corpo tr.gc-r').filter({hasText:'ottobre 2026'});
  const novembre=page.locator('#fp-corpo tr.gc-r').filter({hasText:'novembre 2026'});
  assert.equal(await ottobre.locator('[data-l="Bonifici intestati"]').innerText(),'—');
  assert.match(await novembre.locator('[data-l="Bonifici intestati"]').innerText(),/109,00/);
  assert.match(await novembre.locator('[data-l="Di cui stipendi"]').innerText(),/89,00/);
  await page.getByRole('button',{name:'Apri novembre 2026',exact:true}).click();
  await page.locator('#fp-corpo').getByText(/Non stipendio/).waitFor();
  await page.locator('#fp-corpo').getByText('Natura da verificare',{exact:true}).waitFor();
  await page.locator('#fp-corpo').getByText('Stipendio da causale',{exact:true}).waitFor();
  await page.getByRole('button',{name:'Pagamenti effettuati',exact:true}).click();
  await page.locator('#fp-corpo tbody tr.gc-r').filter({hasText:'Natura da verificare'}).waitFor();
  await page.getByRole('button',{name:'Cedolini',exact:true}).click();
  const competenza=page.locator('#fp-corpo tbody td[data-l="Competenza"]');
  await competenza.waitFor();
  assert.match(await competenza.innerText(),/ottobre 2026/);
  assert.doesNotMatch(await page.locator('#fp-corpo thead').textContent(),/Bonifici/);
  assert.equal(await page.evaluate(()=>window.__chiamate.includes('cedolini_abbinamenti')),false);
  await navigate('s11/presenze');
  await page.locator('#hp-corpo .hp-grid').waitFor();
  await page.waitForFunction(()=>document.querySelectorAll('#hp-corpo .hp-grid thead th').length===4);
  await page.getByRole('button',{name:'Giorni successivi',exact:true}).click();
  await page.locator('#hp-corpo button[aria-label*="2026-12-04"]').waitFor();
  assert.equal(await page.locator('#hp-corpo button[aria-label*="2026-12-01"]').count(),0);
  await page.getByRole('button',{name:'Giorni precedenti',exact:true}).click();
  await page.locator('#hp-corpo button[aria-label*="2026-12-01"]').waitFor();
  await page.setViewportSize({width:1280,height:900});
  await page.waitForFunction(()=>document.querySelectorAll('#hp-corpo .hp-grid thead th').length===32);
  assert.match(await page.locator('#hp-corpo button[aria-label*="2026-12-01"]').innerText(),/Mi\?/);
  assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=document.documentElement.clientWidth+2),'desktop senza overflow pagina');
  // Timbratura notturna: conferma dal controllo ore, poi effetto nelle presenze e nell'invio.
  await navigate('s11/timbrature');await changed('#hb-giorno','2026-12-01');
  await page.locator('#hb-corpo').getByRole('button',{name:'Conferma in presenze',exact:true}).waitFor();
  assert.match(await page.locator('#hb-corpo').innerText(),/8 h 00 min/);
  await page.locator('#hb-corpo').getByRole('button',{name:'Conferma in presenze',exact:true}).click();
  await page.waitForFunction(()=>!!window.__hrConferma);
  await page.locator('#hb-corpo').getByText('Confermate in presenze',{exact:true}).waitFor();
  await changed('#hb-giorno','2026-12-03');
  await page.locator('#hb-corpo').getByText(/Sequenza incompleta\/non valida/).waitFor();
  assert.equal(await page.locator('#hb-corpo').getByRole('button',{name:'Conferma in presenze',exact:true}).count(),0);
  await navigate('s11/presenze');
  const first=page.locator('#hp-corpo button[aria-label*="2026-12-01"]');await first.waitFor();assert.match(await first.getAttribute('aria-label'),/presente/);assert.match(await first.getAttribute('title'),/8 ore confermate/);
  await page.locator('#hp-tabs').getByRole('button',{name:'Invii al consulente',exact:true}).click();
  await page.getByRole('textbox',{name:'Riepilogo da inviare'}).waitFor();assert.match(await page.getByRole('textbox',{name:'Riepilogo da inviare'}).inputValue(),/8 ore lavorate confermate/);
  // Revoca ferie: la causale collegata scompare e rimane la rettifica nel riepilogo.
  await navigate('s11/ferie');await page.locator('#hf-tabs').getByRole('button',{name:/^Richieste/}).click();
  await page.locator('#hf-corpo').getByLabel('Solo le richieste in attesa',{exact:true}).uncheck();
  const ferie=page.locator('#hf-corpo tbody tr').filter({hasText:'ferie'});await ferie.getByRole('button',{name:'Revoca',exact:true}).click();
  await page.waitForFunction(()=>window.__hrRevoca?.p_id===202);
  await page.locator('#hf-corpo').getByText('revocata',{exact:true}).waitFor();
  await navigate('s11/presenze');await page.locator('#hp-tabs').getByRole('button',{name:'Foglio',exact:true}).click();
  const fourth=page.locator('#hp-corpo button[aria-label*="2026-12-04"]');await fourth.waitFor();assert.doesNotMatch(await fourth.getAttribute('aria-label'),/ferie/);
  await page.locator('#hp-tabs').getByRole('button',{name:'Invii al consulente',exact:true}).click();
  await page.waitForFunction(()=>document.querySelector('[aria-label="Riepilogo da inviare"]')?.value.includes('202 REVOCATA'));
  // Trasferimento banco: due lotti reali della fixture, poi storno senza cancellare i legami storici.
  await navigate(bancoRoute);await page.locator('#bv-lista').getByText(/13 pz mandati/).waitFor();
  await page.getByRole('button',{name:'Manda al banco dalle riserve',exact:true}).click();
  await page.locator('#bv-cerca').fill('Cornetto di prova');await page.locator('#bv-q').fill('7');await page.locator('#bv-u').selectOption('pz');await page.locator('#bv-manda').click();
  await page.waitForFunction(()=>window.__bancoProva.invii.length===2);
  await page.locator('#bv-lista').getByText(/20 pz mandati/).waitFor();
  assert.deepEqual(await page.evaluate(()=>window.__bancoProva.legami.filter(x=>x.invio_id===2).map(x=>[x.produzione_id,x.quantita])),[[11,4],[12,3]]);
  const passaggio=page.locator('#bv-lista > div.m').filter({hasText:/Passaggio manuale:.*7 pz/});await passaggio.getByRole('button',{name:'Annulla',exact:true}).click();
  await page.waitForFunction(()=>!!window.__bancoProva.invii.find(x=>x.id===2)?.annullato_il);
  await page.locator('#bv-lista').getByText(/13 pz mandati/).waitFor();
  assert.equal(await page.evaluate(()=>window.__bancoProva.legami.filter(x=>x.invio_id===2).length),2);
  // Cassa: anno nuovo senza riporto e nessun saldo inventato, anche dopo salvataggio del solo iniziale.
  await navigate('s3/cassa');await page.getByRole('combobox',{name:'Esercizio di cassa',exact:true}).waitFor();
  assert.match(await page.locator('#cs-riporto > .row').innerText(),/Saldo: Da verificare/);
  await page.getByRole('combobox',{name:'Esercizio di cassa',exact:true}).selectOption('2027');
  await page.locator('#cs-riporto').getByText('Iniziale: da indicare',{exact:true}).waitFor();
  assert.match(await page.locator('#cs-riporto > .row').innerText(),/Saldo: non calcolabile/);
  assert.match(await page.locator('#mese-cassa').innerText(),/Nessun corrispettivo nell’esercizio/);
  await page.locator('#cs-riporto summary').click();await page.getByRole('textbox',{name:'Saldo iniziale verificato',exact:true}).fill('1234,50');
  await page.getByRole('button',{name:'Salva il riporto',exact:true}).click();await page.getByText('Indica il saldo e la sua fonte verificata.',{exact:true}).waitFor();
  assert.equal(await page.evaluate(()=>window.__incassiProva.rpcLog.filter(x=>x.n==='cassa_riporto_imposta').length),0);
  await page.getByRole('textbox',{name:'Fonte del saldo iniziale',exact:true}).fill('Conteggio fisico verificato QA');await page.getByRole('button',{name:'Salva il riporto',exact:true}).click();
  await page.waitForFunction(()=>window.__incassiProva.riporti.some(x=>x.anno===2027&&x.importo===1234.5));
  await page.waitForFunction(()=>document.querySelector('#cs-riporto > .row')?.textContent.replace(/[.\s\u00a0]/g,'').includes('1234,50'));
  assert.match(await page.locator('#cs-riporto > .row').innerText(),/Saldo: non calcolabile/);
  // Incasso Menu: data documentata prima del collegamento, quota sull'RT esistente.
  await navigate(routeFor('primanota'));await page.locator('#pn-registro').selectOption('incassi');
  const ordine=page.locator('#lista-pn tbody tr').filter({hasText:'Ordine #8'});
  await ordine.getByRole('button',{name:'Collega / rettifica',exact:true}).click();
  await page.getByRole('heading',{name:'Riscontro dell’incasso',exact:true}).waitFor();
  await page.getByRole('textbox',{name:'Fonte della data incasso',exact:true}).fill('Scontrino QA del 01/12/2026');
  await page.getByRole('button',{name:'Conferma la data',exact:true}).click();
  await page.waitForFunction(()=>window.__incassiProva.date.some(x=>x.ordine_id===101&&x.data_verificata==='2026-12-01'));
  const prova=page.getByRole('combobox',{name:'Documento o movimento da collegare',exact:true});
  await prova.selectOption('11111111-1111-4111-8111-111111111111');
  await page.getByRole('textbox',{name:'Quota da collegare',exact:true}).fill('42');
  await page.getByRole('textbox',{name:'Riferimento documentale',exact:true}).fill('Documento commerciale QA 18/8');
  await page.getByRole('button',{name:'Collega la quota',exact:true}).click();
  await page.waitForFunction(()=>window.__incassiProva.incassi.find(x=>x.ordine_id===101)?.stato==='riscontrato');
  assert.deepEqual(await page.evaluate(()=>window.__incassiProva.quote.map(x=>[x.ordine_id,x.corrispettivo_id,x.importo])),[[101,'11111111-1111-4111-8111-111111111111',42]]);
  await page.getByRole('button',{name:'Chiudi',exact:true}).click();
  await page.locator('#lista-pn').getByRole('combobox',{name:'Stato degli incassi',exact:true}).selectOption('tutti');
  await page.locator('#lista-pn tbody tr').filter({hasText:'Ordine #8'}).getByText('Riscontrato',{exact:true}).waitFor();
  await navigate('s3/cassa');await page.getByRole('combobox',{name:'Esercizio di cassa',exact:true}).selectOption('2026');
  await page.waitForFunction(()=>document.querySelector('#cs-riporto > .row')?.textContent.replace(/[.\s\u00a0]/g,'').includes('Saldo:3650,00'));
  assert.match(await page.locator('#cs-contanti').innerText(),/150,00/,'Il riscontro dei42 euro non incrementa di nuovo i150 euro RT');
  assert.deepEqual(errors,[],'nessun errore JavaScript');
  console.log('PASS browser: calendario mobile/desktop, timbrature→presenze→riepilogo, revoca ferie, banco FIFO/storno, cassa2027/riporto senza saldo presunto, data incasso e quota RT senza doppio incasso.');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
