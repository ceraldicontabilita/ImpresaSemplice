const fs=require('node:fs');const vm=require('node:vm');const assert=require('node:assert/strict');
const calls=[],tables=[],messages=[];let answer='Verifica completata',reloads=0;
const node=()=>({children:[],append(...x){this.children.push(...x)},replaceChildren(...x){this.children=x},addEventListener(){}});
const c={console,Map,Date,Number,String,Math,el:node,$:node,cifreGC:node,hrData:x=>x,
 tabellaGC:(cols,rows,opts)=>{tables.push({cols,rows,opts});return node()},pulsanteGC:(label,click)=>({label,click}),
 prompt:()=>answer,avviso:x=>messages.push(x),db:{rpc:async(name,args)=>{calls.push({name,args});return {data:null}}}};
vm.createContext(c);vm.runInContext(fs.readFileSync(__dirname+'/../../src/js/34-hr-timbrature.js','utf8'),c);c.reloaded=()=>reloads++;vm.runInContext('caricaHrTimb = async()=>reloaded()',c);
(async()=>{
 const proof=[{evento:{id:5,momento:'2026-12-01T22:00:00Z',tipo:'entrata'},successivo:{id:6,momento:'2026-12-02T06:00:00Z',tipo:'uscita'}}];
 const r={dipendente_id:'test',data:'2026-12-01',nominativo:'Test',ore_rilevate:8,prova:proof,anomalie:0,conflitto:false,confermata:false};
 c.hbOreVista(node(),[r]);const table=tables.pop(),actions=table.cols.find(x=>x.t==='Azioni');
 assert.equal(actions.v({...r,anomalie:1}),'—');assert.equal(actions.v({...r,conflitto:true}),'—');assert.equal(actions.v({...r,confermata:true}),'—');
 answer=null;await actions.v(r).click();assert.equal(calls.length,0);
 answer='Controllate';await actions.v(r).click();assert.equal(calls[0].name,'timbrature_conferma_presenza');assert.deepEqual(calls[0].args.p_prova_attesa,proof);assert.equal(calls[0].args.p_data,'2026-12-01');assert.equal(reloads,1);
 assert.match(table.cols.find(x=>x.t==='Esito').v({...r,da_rivedere:true}),/Conferma da rifare/);
 // Il dettaglio include anche l'uscita del giorno successivo.
 const detail=node();table.opts.dettaglio(r,detail);assert.equal(detail.children.length,2);
 for(const name of ['31-hr-foglio-presenze.js','33-hr-ferie-e-permessi.js','34-hr-timbrature.js'])new vm.Script(fs.readFileSync(__dirname+'/../../src/js/'+name,'utf8'));
 console.log('PASS JS: conferma esplicita, annullamento dialogo, prova attesa, giorni incompleti/conflitto bloccati, stato rettifica, dettaglio notturno, sintassi31/33/34');
})().catch(e=>{console.error(e);process.exit(1)});
