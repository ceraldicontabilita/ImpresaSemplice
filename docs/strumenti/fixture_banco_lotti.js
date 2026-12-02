// Solo collaudo: aggiungere dopo stub_righe.txt, mai al sito pubblico.
(() => {
 const originale=window.supabase.createClient;
 const giorno=new Intl.DateTimeFormat('sv-SE',{timeZone:'Europe/Rome'}).format(new Date());
 const ricetta='11111111-1111-4111-8111-111111111111';
 const lotti=[{produzione_id:11,ricetta_id:ricetta,lotto_codice:'PROVA-RISERVA-001',data_produzione:giorno,scadenza:null,scadenza_stato:'da_definire',unita:'pz',quantita:7,disponibile:4},
 {produzione_id:12,ricetta_id:ricetta,lotto_codice:'PROVA-RISERVA-002',data_produzione:giorno,scadenza:'2099-12-31',scadenza_stato:'calcolata',unita:'pz',quantita:6,disponibile:6}];
 const invii=[{id:1,data:giorno,ricetta_id:ricetta,quantita:3,unita:'pz',origine:'riserve',annullato_il:null,chiave:'22222222-2222-4222-8222-222222222222'}];
 const legami=[{invio_id:1,produzione_id:11,quantita:3}],chiavi=new Map();let chiusura=null;
 window.__bancoProva={invii,legami,lotti,chiamate:[],giorno};
 const disponibili=()=>lotti.map(l=>({...l,disponibile:l.quantita-legami.filter(a=>a.produzione_id===l.produzione_id&&invii.find(i=>i.id===a.invio_id&&!i.annullato_il)).reduce((s,a)=>s+a.quantita,0)}));
 const mandati=()=>10+invii.filter(i=>!i.annullato_il).reduce((s,i)=>s+i.quantita,0); // 10 prodotti direttamente al banco
 const dati=t=>({ricette:[{id:ricetta,nome:'Cornetto di prova',semilavorato:false,nascosta:false}],
 banco_lotti_disponibili:disponibili(),banco_invii:invii,
 banco_giornata_elenco:[{data:giorno,ricetta_id:ricetta,ricetta:'Cornetto di prova',unita:'pz',mandati:mandati(),chiuso:!!chiusura,...chiusura}],
 banco_invio_lotti:legami.map(a=>({...a,invio:{data:giorno},produzione:lotti.find(l=>l.produzione_id===a.produzione_id)}))})[t];
 window.supabase.createClient=(...args)=>{const c=originale(...args),from=c.from,rpc=c.rpc;
 c.from=t=>{if(!['ricette','banco_lotti_disponibili','banco_invii','banco_giornata_elenco','banco_invio_lotti'].includes(t))return from(t);
 const filtri=[],q={then:(r,e)=>Promise.resolve({data:dati(t).filter(x=>filtri.every(f=>f(x))),error:null}).then(r,e)};
 for(const m of ['select','order','limit','range'])q[m]=()=>q;
 q.eq=(k,v)=>{filtri.push(x=>k==='invio.data'?x.invio.data===v:x[k]===v);return q;};
 q.is=(k,v)=>{filtri.push(x=>x[k]===v);return q;};q.gt=(k,v)=>{filtri.push(x=>Number(x[k])>v);return q;};
 q.lte=(k,v)=>{filtri.push(x=>x[k]<=v);return q;};return q;};
 c.rpc=async(n,a)=>{if(!['banco_invia','banco_invio_annulla','banco_chiusura_registra'].includes(n))return rpc(n,a);
 window.__bancoProva.chiamate.push({n,a});
 const errore=message=>({data:null,error:{message}});
 if(n==='banco_invia'){
  const {p_chiave,...payload}=a,impronta=JSON.stringify(payload);
  if(chiavi.has(p_chiave)){const old=chiavi.get(p_chiave);return old.impronta===impronta?{data:{esito:old.invio.annullato_il?'gia_annullato':'gia_registrato',id:old.invio.id},error:null}:errore('Chiave diversa');}
  if(chiusura)return errore('Giornata già chiusa');
  const candidati=disponibili().filter(l=>l.unita===a.p_unita&&l.ricetta_id===a.p_ricetta);
  if(candidati.reduce((s,l)=>s+l.disponibile,0)<a.p_quantita)return errore('Riserve insufficienti');
  const invio={id:invii.length+1,data:a.p_data,ricetta_id:a.p_ricetta,unita:a.p_unita,quantita:a.p_quantita,origine:a.p_origine,annullato_il:null};
  invii.push(invio);chiavi.set(p_chiave,{impronta,invio});let residuo=a.p_quantita;
  for(const l of candidati){const q=Math.min(residuo,l.disponibile);if(q>0)legami.push({invio_id:invio.id,produzione_id:l.produzione_id,quantita:q});residuo-=q;}
  if(window.__bancoErroreReteSimula){window.__bancoErroreReteSimula=false;throw new Error('Risposta persa dopo il salvataggio (prova)');}
  return {data:{esito:'registrato',id:invio.id},error:null};
 }
 if(n==='banco_invio_annulla'){if(chiusura)return errore('Giornata già chiusa');const i=invii.find(x=>x.id===a.p_id);if(i)i.annullato_il=new Date().toISOString();return {data:null,error:null};}
 if(a.p_venduti>mandati())return errore('Venduti superiori ai mandati');
 chiusura={venduti:a.p_venduti,scarto:mandati()-a.p_venduti};return {data:{...chiusura,mandati:mandati()},error:null};
 };return c;};
})();
