// Solo collaudo: si applica al client simulato, mai al sito pubblico.
(() => {
 const originale=window.supabase.createClient;
 const persona={id:'11111111-1111-4111-8111-111111111111',nominativo:'COLLABORATORE DI PROVA',attivo:true,assunzione:'2026-01-01',cessazione:null};
 const missioni=[{id:101,dipendente_id:persona.id,nominativo:persona.nominativo,dal:'2026-11-30',al:'2026-12-02',destinazione:'Roma',stato:'programmata',spese:null,motivo:'Consegna',nota:'Documenti'},
 {id:102,dipendente_id:persona.id,nominativo:persona.nominativo,dal:'2026-12-03',al:'2026-12-03',destinazione:'Milano',stato:'conclusa',spese:25},
 {id:103,dipendente_id:persona.id,nominativo:persona.nominativo,dal:'2026-12-04',al:'2026-12-04',destinazione:'Torino',stato:'annullata'}];
 const testo='Presenze 12/2026 - Ceraldi Group\nMISSIONI\n101 Roma PROGRAMMATA dal 30/11 al 02/12\n102 Milano CONCLUSA\n103 Torino ANNULLATA\nPERMESSI MENSILI CONFERMATI\n26 ore';
 const rie={mese:'2026-12-01',testo,ha_dati:true,missioni,conflitti:[{data:'2026-12-01'}]};
 const dati={anagrafica_collaboratori:[persona],presenze:[{id:1,dipendente_id:persona.id,data:'2026-12-01',voce:'ferie',nota:'Causale da conservare'}],presenze_consulente_ultimo:[],presenze_codici:[],presenze_invii:[],missioni};
 window.supabase.createClient=(...args)=>{const c=originale(...args),from=c.from,rpc=c.rpc;
 c.from=t=>{if(!(t in dati))return from(t);const q={then:(r,e)=>Promise.resolve({data:dati[t],error:null}).then(r,e)};for(const m of ['select','order','limit','range','gte','lte','eq'])q[m]=()=>q;return q;};
 c.rpc=async(n,a)=>{if(n==='presenze_riepilogo_mese')return {data:rie,error:null};if(n==='presenze_invio_con_riepilogo'){window.__invioProva=a;return {data:9,error:null};}return rpc(n,a);};return c;};
})();
