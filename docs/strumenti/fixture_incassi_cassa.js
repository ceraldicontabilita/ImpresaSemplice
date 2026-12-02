// Solo QA: appendere a stub_righe.txt prima dell'app; mai nel sito pubblico.
(() => {
 const originale=window.supabase.createClient;
 const giorno=new Intl.DateTimeFormat('sv-SE',{timeZone:'Europe/Rome'}).format(new Date()),anno=Number(giorno.slice(0,4)),mese=giorno.slice(0,7);
 const rt='11111111-1111-4111-8111-111111111111',bb='22222222-2222-4222-8222-222222222222';
 const incassi=[{chiave:'menu:101',origine:'Menu',ordine_id:101,ricarica_id:null,data:null,descrizione:'Ordine #8 del '+giorno,importo:42,metodo:'contanti',anomalia:'Data incasso da verificare',riscontrato:0,da_riscontrare:42,stato:'da_verificare'},
 {chiave:'bb:'+bb,origine:'B&B',ordine_id:null,ricarica_id:bb,data:giorno,descrizione:'Anticipo B&B · Hotel di prova',importo:100,metodo:'bonifico',anomalia:null,riscontrato:0,da_riscontrare:100,stato:'da_riscontrare'}];
 const quote=[],date=[],riporti=[{id:1,anno,importo:3500,nota:'Conteggio verificato',annullato_il:null}],rpcLog=[];
 const dati=t=>({incassi_operativi:incassi,incassi_riscontri:quote,incassi_date_storico:date,cassa_riporti:riporti,
 corrispettivi_mesi:[{mese,chiusure:1,giorni:1,venduto:250,contanti:150,elettronico:100,da_verificare:0}],
 corrispettivi:[{id:rt,data:giorno,dispositivo:'RT-PROVA',progressivo:18,pagato_contanti:150,pagato_elettronico:100}],
 corrispettivi_elenco:[{id:rt,data:giorno,progressivo:18,venduto:250,contanti_effettivi:150,pagato_contanti:150,pagato_elettronico:100,documenti_commerciali:12,gravita:'ok'}],
 prima_nota:[],prima_nota_scarti:[],fatture_emesse_corrispettivo:[],corrispettivi_iva:[],
 cassa_saldo_giornaliero:[{data:giorno,saldo:incassi[0].stato==='riscontrato'?3650:null}],
 prima_nota_cassa_libro:[{seq:1,data:giorno,tipo:'corrispettivi',fornitore:null,dettaglio:'Corrispettivi contanti',entrata:150,uscita:0,saldo:incassi[0].stato==='riscontrato'?3650:null,nota:null,esito:null}],
 movimenti_banca:[{id:701,data_contabile:giorno,importo:100,descrizione:'Bonifico HOTEL DI PROVA ricarica borsellino'}]})[t];
 const ricalcola=()=>incassi.forEach(x=>{x.riscontrato=quote.filter(q=>!q.annullato_il&&(q.ordine_id===x.ordine_id&&q.ricarica_id===x.ricarica_id)).reduce((s,q)=>s+q.importo,0);x.da_riscontrare=x.importo-x.riscontrato;x.stato=x.anomalia?'da_verificare':x.da_riscontrare===0?'riscontrato':x.riscontrato?'parziale':'da_riscontrare';});
 window.__incassiProva={incassi,quote,date,riporti,rpcLog,giorno,anno};
 window.supabase.createClient=(...args)=>{const c=originale(...args),from=c.from,rpc=c.rpc;
 c.from=t=>{if(dati(t)===undefined)return from(t);const fs=[];let limite=null,inizio=0,fine=null;
 const q={then:(r,e)=>{let righe=dati(t).filter(x=>fs.every(f=>f(x)));if(fine!==null)righe=righe.slice(inizio,fine+1);if(limite!==null)righe=righe.slice(0,limite);return Promise.resolve({data:righe,error:null}).then(r,e);}};
 q.select=q.order=()=>q;q.limit=n=>{limite=n;return q;};q.range=(a,b)=>{inizio=a;fine=b;return q;};
 q.in=(k,vs)=>{fs.push(x=>vs.some(v=>String(x[k])===String(v)));return q;};
 q.eq=(k,v)=>{fs.push(x=>String(x[k])===String(v));return q;};q.is=(k,v)=>{fs.push(x=>x[k]===v);return q;};q.gt=(k,v)=>{fs.push(x=>x[k]>v);return q;};q.gte=(k,v)=>{fs.push(x=>x[k]>=v);return q;};q.lt=(k,v)=>{fs.push(x=>x[k]<v);return q;};q.lte=(k,v)=>{fs.push(x=>x[k]<=v);return q;};return q;};
 c.rpc=async(n,a)=>{if(!['incasso_menu_data','incasso_collega','incasso_scollega','cassa_riporto_imposta'].includes(n))return rpc(n,a);rpcLog.push({n,a});
 const errore=message=>({data:null,error:{message}});
 if(n==='incasso_menu_data'){const x=incassi.find(x=>x.ordine_id===a.p_ordine);date.push({ordine_id:a.p_ordine,data_precedente:x.data,data_verificata:a.p_data,motivo:a.p_motivo});x.data=a.p_data;x.anomalia=null;}
 if(n==='incasso_collega'){const x=incassi.find(x=>x.ordine_id===a.p_ordine&&x.ricarica_id===a.p_ricarica);if(a.p_importo>x.da_riscontrare)return errore('Quota superiore al residuo');quote.push({id:quote.length+1,ordine_id:a.p_ordine,ricarica_id:a.p_ricarica,corrispettivo_id:a.p_corrispettivo,movimento_id:a.p_movimento,importo:a.p_importo,riferimento:a.p_riferimento,annullato_il:null});}
 if(n==='incasso_scollega'){const q=quote.find(q=>q.id===a.p_id);q.annullato_il=new Date().toISOString();q.annullato_motivo=a.p_motivo;}
 if(n==='cassa_riporto_imposta'){if(!a.p_nota)return errore('Indica fonte verificata');riporti.forEach(r=>{if(r.anno===a.p_anno)r.annullato_il=new Date().toISOString();});riporti.push({anno:a.p_anno,importo:a.p_importo,nota:a.p_nota,annullato_il:null});}
 ricalcola();return {data:quote.length,error:null};};return c;};
})();
