const fs=require('fs'),assert=require('node:assert/strict'),{chromium}=require('playwright');
const stub=fs.readFileSync(__dirname+'/stub_righe.txt','utf8').replace('${JSON.stringify(modo)}','"vuoto"');
let config={tasti:[],versione:'0'};let offline=false;
let stampante={ip:'192.168.1.66',dispositivo:'Stampante-Sala-Eaterna'};
const extra=`const factory=window.supabase.createClient;window.supabase.createClient=()=>{const c=factory(),rpc=c.rpc;c.rpc=(n,a)=>n.startsWith('cassa_')?window.cassaRPC(n,a):rpc(n,a);return c;};`;
const rpc=async(n,a)=>{
  if(offline)return {error:{message:'Connessione di prova assente'}};
  if(n==='cassa_stampante_leggi')return {data:stampante};
  if(n==='cassa_stampante_salva'){stampante={ip:a.p_ip,dispositivo:a.p_dispositivo};return {data:stampante};}
  if(n==='cassa_pasticceria_salva'){if(a.p_versione!==config.versione)return {error:{message:'Modificata da altra postazione'}};config={tasti:a.p_tasti,versione:String(Number(config.versione)+1)};}
  return {data:config};
};
(async()=>{const b=await chromium.launch();try{const p=await b.newPage();await p.exposeFunction('cassaRPC',rpc);const errors=[];p.on('pageerror',e=>errors.push(e.message));await p.route(/supabase-js|supabase\.min|@supabase/,r=>r.fulfill({contentType:'application/javascript',body:stub+extra}));let requests=[];await p.route('https://192.168.1.66/**',async r=>{requests.push(r.request().postData());await r.fulfill({contentType:'text/xml',body:'<response success="true"/>'});});
await p.goto('http://localhost:8790/index.html#/s14/cassa-pasticceria');await p.getByRole('button',{name:'Configura pulsanti',exact:true}).click();await p.locator('#cp-config').getByRole('button',{name:'Aggiungi pulsante',exact:true}).click();await p.getByLabel('Dicitura',{exact:true}).fill('Babà & crema');await p.getByLabel('Prezzo',{exact:true}).fill('2,50');await p.getByRole('button',{name:'Salva configurazione'}).click();await p.getByText('Pulsanti salvati nel gestionale.',{exact:true}).waitFor();await p.reload();await p.locator('.cp-tasto').click();await p.locator('.cp-tasto').click();assert.match(await p.locator('.cp-totale').innerText(),/5,00/);
await p.getByRole('button',{name:'Cifra 3',exact:true}).click();await p.locator('.cp-tasto').click();assert.match(await p.locator('.cp-totale').innerText(),/12,50/);
await p.getByRole('button',{name:'Diminuisci Babà & crema',exact:true}).click();assert.match(await p.locator('.cp-totale').innerText(),/10,00/);
for(const width of [390,840,1280,1600]){await p.setViewportSize({width,height:900});assert(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'overflow '+width);assert((await p.locator('.cp-tasto').boundingBox()).height>=68,'tasto touch '+width);assert((await p.getByRole('button',{name:'Cifra 1',exact:true}).boundingBox()).height>=44,'tastierino touch '+width);}
await p.evaluate(() => {
  window.testoStampato = [];
  const originale = CanvasRenderingContext2D.prototype.fillText;
  CanvasRenderingContext2D.prototype.fillText = function(t, ...args) {
    window.testoStampato.push([t, this.font]);
    return originale.call(this, t, ...args);
  };
});
await p.getByRole('button',{name:'Stampa',exact:true}).click();await p.waitForFunction(()=>document.querySelector('#avviso').textContent.includes('confermato'));assert.equal(requests.length,1);const testi = await p.evaluate(() => window.testoStampato);
assert(testi.some(([t]) => t === 'Babà & crema'));
assert(testi.some(([t]) => t === 'CONTO NON FISCALE'));
assert(testi.some(([t, font]) => t.includes('10,00') && font.includes('bold 54px')));
const immagini = [...requests[0].matchAll(/<image width="(\d+)" height="(\d+)"[^>]*>([^<]+)<\/image>/g)];
assert.equal(immagini.length, 3);
for (const [, w, h, encoded] of immagini) {
  const bytes = Buffer.from(encoded, 'base64');
  assert.equal(bytes.length, Number(w) / 8 * Number(h));
  for (let y = 0; y < Number(h); y++) assert(bytes[y * Number(w) / 8] & 2, 'cornice sinistra interrotta');
}
await p.unroute('https://192.168.1.66/**');await p.route('https://192.168.1.66/**',r=>r.abort());await p.getByRole('button',{name:'Stampa',exact:true}).click();await p.waitForFunction(()=>document.querySelector('#avviso').textContent.includes('conto è conservato'));assert.match(await p.locator('.cp-totale').innerText(),/10,00/);assert.deepEqual(errors,[]);
const altra=await b.newPage();await altra.exposeFunction('cassaRPC',rpc);await altra.route(/supabase-js|supabase\.min|@supabase/,r=>r.fulfill({contentType:'application/javascript',body:stub+extra}));await altra.goto('http://localhost:8790/index.html#/s14/cassa-pasticceria');await altra.locator('.cp-tasto').waitFor();assert.equal(await altra.evaluate(()=>localStorage.getItem('cassa_pasticceria_v1')),null);assert.match(await altra.locator('.cp-tasto').innerText(),/2,50/);
await altra.getByRole('button',{name:'Configura pulsanti',exact:true}).click();config.versione='99';await altra.getByRole('button',{name:'Salva configurazione',exact:true}).click();await altra.getByText(/Configurazione non salvata: Modificata/).waitFor();assert.equal(config.tasti.length,1);
await altra.reload();await altra.getByRole('button',{name:'Configura pulsanti',exact:true}).click();await altra.getByRole('button',{name:'Elimina',exact:true}).click();await altra.getByRole('button',{name:'Salva configurazione',exact:true}).click();await altra.getByText('Pulsanti salvati nel gestionale.',{exact:true}).waitFor();await altra.reload();await altra.getByText('La tua tastiera prodotti',{exact:true}).waitFor();assert.equal(config.tasti.length,0);
config = {versione:'peso', tasti:[['Zeppola',100],['Pasticceria a peso',100],['Babà',100],['Cannolo',90]].map(([nome,centesimi]) => ({nome, centesimi, categoria:'Pasticceria', colore:'#267548'}))};
await altra.reload();
await altra.locator('.cp-tasto').first().waitFor();
assert.deepEqual(await altra.locator('.cp-tasto strong').allTextContents(), ['Cannolo','Babà','Zeppola','Pasticceria a peso'],'ordine per prezzo, poi nome, importo libero in fondo');
const peso = altra.getByRole('button',{name:/Importo libero.*Pasticceria a peso/});
const dialogo = altra.getByRole('dialog');
async function digitaPrezzo(valore) {
  await peso.click();
  for (const cifra of valore) await dialogo.getByRole('button',{name:cifra,exact:true}).click();
}
await digitaPrezzo('20,50');
await dialogo.getByRole('button',{name:'Aggiungi al conto'}).click();
await digitaPrezzo('2,15');
await dialogo.getByRole('button',{name:'Aggiungi al conto'}).click();
await digitaPrezzo('8');
await dialogo.getByRole('button',{name:'Annulla'}).click();
assert.equal(await altra.locator('.cp-riga').count(),2);
assert.match(await altra.locator('.cp-totale').innerText(),/22,65/);
const ospite = await b.newPage();
let revocato = false;
const stampeOspite = [];
const token = 'a'.repeat(64);
await ospite.route('**/rpc/cassa_dipendente_leggi', route => {
  assert.equal(route.request().postDataJSON().p_token, token);
  return route.fulfill({status:revocato ? 400 : 200, contentType:'application/json',
    body:JSON.stringify({tasti:config.tasti,...stampante})});
});
await ospite.route(/https:\/\/192\.168\.1\.(66|77)\//, route => {
  stampeOspite.push({url:route.request().url(),xml:route.request().postData()});
  return route.fulfill({body:'<response success="true"/>'});
});
await ospite.goto('http://localhost:8790/cassa-dipendente.html#'+token);
await ospite.setViewportSize({width:600,height:850});
assert(await ospite.evaluate(() => {
  const stampa=document.querySelector('.cp-stampa').getBoundingClientRect();
  const conto=document.querySelector('.cp-righe').getBoundingClientRect();
  const numeri=document.querySelector('.cp-numeri').getBoundingClientRect();
  return document.documentElement.scrollHeight<=innerHeight && stampa.top<80 && conto.height>=50 && numeri.bottom<=innerHeight;
}), 'cassa tablet in una schermata con stampa, conto e tastierino');
await ospite.locator('.cp-tasto').first().click();
assert.equal(await ospite.getByRole('button',{name:'Configura pulsanti'}).count(),0);
await ospite.getByRole('button',{name:'Stampa',exact:true}).click();
await ospite.getByText('La stampante ha confermato il comando di stampa.').waitFor();
const prima = config;
await altra.getByRole('button',{name:'Stampante',exact:true}).click();
await altra.getByLabel('Indirizzo stampante').fill('192.168.1.77');
await altra.getByRole('textbox', { name: 'ID dispositivo ePOS', exact: true }).fill('Pasticceria-Prova');
await altra.getByRole('button',{name:'Salva stampante'}).click();
await altra.getByText('Stampante aggiornata anche per i link già condivisi.').waitFor();
assert.equal(config,prima);
await ospite.getByRole('button',{name:'Verifica stampante',exact:true}).click();
await ospite.getByText('La stampante ha confermato la prova.').waitFor();
assert.match(stampeOspite[0].url,/192\.168\.1\.66/);
assert.match(stampeOspite[1].url,/192\.168\.1\.77.*devid=Pasticceria-Prova/);
assert.match(stampeOspite[1].xml,/PROVA STAMPANTE CASSA - NON FISCALE/);
assert.equal(await ospite.locator('.cp-riga').count(),1);
await ospite.getByRole('button',{name:'Stampa',exact:true}).click();
await ospite.getByText('La stampante ha confermato il comando di stampa.').waitFor();
assert.match(stampeOspite[2].url,/192\.168\.1\.77/);
assert.match(stampeOspite[2].xml,/<image/);
const tablet=await b.newContext({viewport:{width:600,height:850},userAgent:'Mozilla/5.0 (Linux; Android 15; Tablet) AppleWebKit/537.36 Chrome/131.0 Mobile Safari/537.36'});
const android=await tablet.newPage();
await android.route('**/rpc/cassa_dipendente_leggi', route => route.fulfill({contentType:'application/json',body:JSON.stringify({tasti:[{nome:'Babà & crema',centesimi:120,categoria:'Pasticceria',colore:'#267548'}],...stampante})}));
const cdp=await tablet.newCDPSession(android);await cdp.send('Page.enable');let indirizzoCassa='';
cdp.on('Page.frameRequestedNavigation',e=>{if(e.url.startsWith('ceraldiscassa:')) indirizzoCassa=e.url;});
await android.goto('http://localhost:8790/cassa-dipendente.html#'+token);
await android.locator('.cp-tasto').click();await android.getByRole('button',{name:'Stampa',exact:true}).click();
await android.waitForFunction(()=>document.querySelector('#avviso').textContent.includes('Cassa Ceraldi'));
assert(indirizzoCassa.length>0 && indirizzoCassa.length<5000,'comando diretto leggero');
const ordine=JSON.parse(new URL(indirizzoCassa).searchParams.get('data'));
assert.equal(ordine.token,token);
assert.deepEqual(ordine.righe,[{nome:'Babà & crema',centesimi:120,quantita:1}]);
assert.equal(ordine.prova,undefined,'il conto normale non è una prova');
// Senza app installata Chrome resta sulla pagina: compare il riquadro con il download dell'APK.
await android.waitForFunction(()=>!document.querySelector('#cp-config').hidden && document.querySelector('#cp-config').textContent.includes('Scarica app'),null,{timeout:6000});
assert.equal(await android.locator('#cp-config a[href^="CassaCeraldi.apk"]').count(),1,'link di installazione app');
assert.equal(await android.locator('.cp-stampante a[href^="CassaCeraldi.apk"]').count(),1,'link app sempre visibile su Android');
indirizzoCassa='';await android.getByRole('button',{name:'Verifica stampante'}).click();
await android.waitForFunction(()=>true);await android.waitForTimeout(300);
assert.equal(JSON.parse(new URL(indirizzoCassa).searchParams.get('data')).prova,true,'la verifica arriva all\'app come prova');
await tablet.close();
revocato = true;
await ospite.getByRole('button',{name:'Stampa',exact:true}).click();
await ospite.getByText(/Link non valido o revocato/).waitFor();
assert.equal(stampeOspite.length,3);
offline=true;await altra.reload();await altra.getByRole('button',{name:'Riprova',exact:true}).waitFor();assert.equal(await altra.locator('.cp-tasto').count(),0);console.log('PASS cassa: configurazione, persistenza, centesimi, quattro larghezze, XML e errore stampa');}finally{await b.close();}})().catch(e=>{console.error(e);process.exit(1);});
