// Esegue la UI con fonti simulate: niente scritture o invii reali.
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
class Nodo {
 constructor(tag,attrs={},children=[]){this.tag=tag;this.attrs=attrs;this.children=children;this.value=attrs.value||'';this.events={};this.dataset={};this.classList={toggle(){}};}
 append(...n){this.children.push(...n);} replaceChildren(...n){this.children=n;} addEventListener(k,f){this.events[k]=f;}
 setAttribute(k,v){this.attrs[k]=v;} getAttribute(k){return this.attrs[k];} scrollIntoView(){}
}
const nodes={},$=id=>nodes[id]??=new Nodo('div');
const el=(tag,attrs,...children)=>new Nodo(tag,attrs,children);
const walk=n=>n instanceof Nodo?[n,...n.children.flatMap(walk)]:[];
const label=n=>n.children.filter(x=>typeof x==='string').join('');
const persone=[{id:'p1',nominativo:'Persona test',attivo:true}];
let richieste=[],fail=false;
const missioni=[{id:1,dipendente_id:'p1',nominativo:'Persona test',dal:'2026-11-30',al:'2026-12-02',destinazione:'Roma',stato:'programmata',spese:null},
{id:2,dipendente_id:'p1',nominativo:'Persona test',dal:'2026-12-03',al:'2026-12-03',destinazione:'Milano',stato:'conclusa',spese:0},
{id:3,dipendente_id:'p1',nominativo:'Persona test',dal:'2026-12-04',al:'2026-12-04',destinazione:'Torino',stato:'annullata'}];
const testo='Presenze 12/2026\nMissione #1 Roma programmata\nPermessi confermati: 26 ore\nNota presente: trasporto documenti';
const rie={mese:'2026-12-01',testo,ha_dati:true,missioni,conflitti:[{data:'2026-12-01'}]};
const tables={anagrafica_collaboratori:persone,presenze:[{dipendente_id:'p1',data:'2026-12-01',voce:'ferie',nota:'ferie già confermate'}],presenze_consulente_ultimo:[],presenze_codici:[],presenze_invii:[{mese:'2026-12-01',inviato_il:'2026-12-01T10:00:00Z',canale:'email',riepilogo:{testo:'versione precedente'}}]};
function query(t){const q={then:r=>Promise.resolve({data:tables[t]||[],error:null}).then(r)};for(const m of ['select','order','limit','gte','lte'])q[m]=()=>q;return q;}
const db={from:query,rpc:async(n,args)=>{richieste.push({n,args});return n==='presenze_riepilogo_mese'?{data:rie,error:fail?{message:'offline'}:null}:{data:7,error:null};}};
const ctx={window:{innerWidth:1280},$,el,db,Date,Map,Set,String,Number,console,hrOggi:()=> '2026-12-01',hrData:s=>s,euro:x=>String(x),nomeMese:s=>s,tutteLePagine:f=>f(),avviso(){},confirm:()=>true,vaiA(){},tabellaGC:(c,r)=>new Nodo('table',{},r.map(x=>new Nodo('tr',{},c.map(y=>y.v(x))))),pulsanteGC:(t,f)=>{const n=el('button',{},t);n.events.click=f;return n;},navigator:{clipboard:{writeText:async()=>{}}}};
vm.createContext(ctx);vm.runInContext(fs.readFileSync(__dirname+'/../../src/js/31-hr-foglio-presenze.js','utf8'),ctx);
(async()=>{
 $('hp-mese').value='2026-12';await vm.runInContext('caricaHrPresenze()',ctx);
 const buttons=walk($('hp-corpo')).filter(n=>n.tag==='button'&&n.attrs['aria-label']);
 const first=buttons.find(n=>n.attrs['aria-label'].includes('2026-12-01'));
 assert.equal(label(first),'F');assert.equal(label(first.children.find(n=>n instanceof Nodo&&n.tag==='small')),'Mi?');
 assert.match(first.attrs['aria-label'],/ferie.*Missione #1/);
 assert.equal(buttons.find(n=>n.attrs['aria-label'].includes('2026-12-03')).children.find(n=>n instanceof Nodo)?.children[0],'Mi');
 assert.equal(buttons.find(n=>n.attrs['aria-label'].includes('2026-12-04')).children.filter(n=>n instanceof Nodo&&n.tag==='small').length,0);
 ctx.window.innerWidth=390;vm.runInContext('disegnaHrPresenze()',ctx);
 const giorni=()=>walk($('hp-corpo')).filter(n=>n.tag==='button'&&/2026-12-/.test(n.attrs['aria-label']||''));
 assert.equal(giorni().length,3);assert.ok(giorni()[0].attrs['aria-label'].includes('2026-12-01'));
 walk($('hp-corpo')).find(n=>n.attrs['aria-label']==='Giorni successivi').events.click();
 assert.equal(giorni().length,3);assert.ok(giorni()[0].attrs['aria-label'].includes('2026-12-04'));
 walk($('hp-corpo')).find(n=>n.attrs['aria-label']==='Giorni precedenti').events.click();
 assert.ok(giorni()[0].attrs['aria-label'].includes('2026-12-01'));ctx.window.innerWidth=1280;
 vm.runInContext('hpVista="invii"; disegnaHrPresenze()',ctx);
 const area=walk($('hp-corpo')).find(n=>n.tag==='textarea');assert.equal(area.value,testo);assert.equal(area.attrs.readonly,'readonly');
 assert.ok(walk($('hp-corpo')).some(n=>label(n).includes('dati sono cambiati')));
 const segna=walk($('hp-corpo')).find(n=>n.tag==='button'&&label(n)==='Segna come inviato');await segna.events.click();
 const invio=richieste.find(x=>x.n==='presenze_invio_con_riepilogo');assert.equal(invio.args.p_testo_atteso,testo);assert.equal(invio.args.p_mese,'2026-12-01');
 assert.ok(!richieste.some(x=>x.n==='presenza_imposta'));
 fail=true;await vm.runInContext('caricaHrPresenze()',ctx);assert.equal($('hp-corpo').children.length,0);
 console.log('Missioni in presenze: periodi, stati, causali conservate, riepilogo canonico, versione inviata ed errore verificati.');
})().catch(e=>{console.error(e);process.exitCode=1;});
