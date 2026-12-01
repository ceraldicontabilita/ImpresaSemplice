// Solo collaudo con stub_righe.txt: dati sintetici e scritture esclusivamente in memoria.
(() => {
 const originale=window.supabase.createClient;
 const persona={id:'11111111-1111-4111-8111-111111111111',nominativo:'COLLABORATORE DI PROVA',attivo:true,assunzione:'2026-01-01',cessazione:null};
 const evento=(id,momento,tipo)=>({id,dipendente_id:persona.id,momento,tipo,fuori_raggio:false,annullata:false,fonte:'titolare',nota:null});
 const entrata=evento(501,'2026-12-01T22:00:00+01:00','entrata'),uscita=evento(502,'2026-12-02T06:00:00+01:00','uscita'),incompleta=evento(503,'2026-12-03T08:00:00+01:00','entrata');
 const giornate=[{dipendente_id:persona.id,nominativo:persona.nominativo,data:'2026-12-01',ore_rilevate:8,ore_confermate:null,anomalie:0,fuori_raggio:false,conflitto:false,confermata:false,da_rivedere:false,prova:[{evento:entrata,successivo:uscita}]},
 {dipendente_id:persona.id,nominativo:persona.nominativo,data:'2026-12-03',ore_rilevate:null,ore_confermate:null,anomalie:1,fuori_raggio:false,conflitto:false,confermata:false,da_rivedere:false,prova:[{evento:incompleta,successivo:null}]}];
 const richieste=[{id:201,dipendente_id:persona.id,nominativo:persona.nominativo,tipo:'permesso',dal:'2026-12-02',al:'2026-12-02',ore:2,stato:'approvata',creata_il:'2026-12-01',motivo:'Visita'},
 {id:202,dipendente_id:persona.id,nominativo:persona.nominativo,tipo:'ferie',dal:'2026-12-04',al:'2026-12-04',ore:null,stato:'approvata',creata_il:'2026-12-01',motivo:'Richiesta da revocare'}];
 const dati={anagrafica_collaboratori:[persona],presenze:[{id:1,dipendente_id:persona.id,data:'2026-12-04',voce:'ferie',nota:'richiesta n. 202',richiesta_assenza_id:202}],richieste_assenza:richieste,timbrature:[entrata,uscita,incompleta],sedi:[],presenze_invii:[],presenze_consulente_ultimo:[],presenze_codici:[]};
 window.supabase.createClient=(...args)=>{const c=originale(...args),from=c.from,rpc=c.rpc;
  c.from=t=>{if(!(t in dati))return from(t);const q={then:(r,e)=>Promise.resolve({data:dati[t],error:null}).then(r,e)};for(const m of ['select','order','limit','range','gte','lte','lt','eq','in'])q[m]=()=>q;return q;};
  c.rpc=async(n,a)=>{
   if(n==='timbrature_presenze_mese')return {data:giornate,error:null};
   if(n==='timbrature_conferma_presenza'){
    const g=giornate.find(x=>x.data===a.p_data&&x.dipendente_id===a.p_dip);
    if(!g||g.anomalie||g.conflitto||JSON.stringify(g.prova)!==JSON.stringify(a.p_prova_attesa))return {error:{message:'Prova non valida'}};
    g.confermata=true;g.ore_confermate=g.ore_rilevate;g.da_rivedere=false;
    dati.presenze.push({id:9,dipendente_id:g.dipendente_id,data:g.data,voce:'presente',nota:a.p_nota});window.__hrConferma=a;return {data:null,error:null};
   }
   if(n==='richiesta_assenza_revoca'){
    const r=richieste.find(x=>x.id===a.p_id);if(!r||!a.p_motivo)return {error:{message:'Motivo obbligatorio'}};
    r.stato='annullata';r.revocata_il='2026-12-01T12:00:00Z';r.revoca_motivo=a.p_motivo;
    dati.presenze=dati.presenze.filter(x=>x.richiesta_assenza_id!==r.id);window.__hrRevoca=a;return {data:1,error:null};
   }
   if(n==='timbratura_annulla'){
    const e=dati.timbrature.find(x=>x.id===a.p_id);if(e)e.annullata=true;
    const g=giornate.find(x=>x.prova.some(p=>p.evento?.id===a.p_id||p.successivo?.id===a.p_id));
    if(g){g.da_rivedere=g.confermata;g.confermata=false;g.ore_confermate=null;g.ore_rilevate=null;g.anomalie=1;}
    return {data:null,error:null};
   }
   if(n==='presenze_riepilogo_mese'){
    const base=await rpc(n,a);const ore=giornate.map(x=>x.data+': '+(x.confermata ? x.ore_confermate+' ore lavorate confermate' : 'ore escluse: da verificare')).join('\n');
    const revocate=richieste.filter(x=>x.revocata_il);
    return {data:{...(base.data&&typeof base.data==='object'&&!Array.isArray(base.data)?base.data:{}),mese:a.p_mese,versione:3,ha_dati:true,timbrature:giornate,richieste:richieste.filter(x=>x.stato==='approvata'&&x.ore),assenze_revocate:revocate,
      testo:'Presenze 12/2026 - Ceraldi Group\nORE DA TIMBRATURE\n'+ore+'\nRICHIESTE ORARIE\n2 ore per il periodo 02/12/2026'+revocate.map(x=>'\nRichiesta '+x.id+' REVOCATA: '+x.revoca_motivo).join('')},error:null};
   }
   return rpc(n,a);
  };return c;
 };
})();
