// Accessibile solo dal server della web app privata. La service-role non viene inviata al browser.
const EXPECTED_DIGEST='246db143ef1c50d165b3547e93f769dc95cb27d0826ec17926760b57dfbbee7c';
const URL_BASE=Deno.env.get('SUPABASE_URL')!;
const SERVICE=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const json=(value:unknown,status=200)=>new Response(JSON.stringify(value),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
Deno.serve(async(req:Request)=>{
 if(req.method!=='POST')return json({error:'Metodo non consentito'},405);
 const token=req.headers.get('x-lotti-server')||'';
 if(token.length<40||token.length>100)return json({error:'Accesso non consentito'},401);
 const digest=[...new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(token)))].map(n=>n.toString(16).padStart(2,'0')).join('');
 if(digest!==EXPECTED_DIGEST)return json({error:'Accesso non consentito'},401);
 try{
  if(Number(req.headers.get('content-length')||0)>17000000)return json({error:'Archivio troppo grande'},413);
  const text=await req.text();if(text.length>17000000)return json({error:'Archivio troppo grande'},413);
  const body=JSON.parse(text);let rpc:string,args:unknown;
  if(body.action==='bootstrap'){rpc='lotti_web_v32_bootstrap';args={};}
  else if(body.action==='invoices'){
   if(!/^\d{1,15}$/.test(String(body.after??0))||!Number.isSafeInteger(Number(body.after??0)))return json({error:'Cursore non valido'},400);
   const year=Number(body.year||new Date().getUTCFullYear());if(!Number.isInteger(year)||year<2019||year>new Date().getUTCFullYear())return json({error:'Anno non valido'},400);
   rpc='lotti_web_v32_fatture';args={p_dopo:Number(body.after??0),p_limite:200,p_anno:year};
  }else if(body.action==='save'){
   if(!Number.isSafeInteger(body.version)||body.version<0||!body.data)return json({error:'Archivio non valido'},400);
   rpc='lotti_web_v32_salva';args={p_versione:body.version,p_dati:body.data,p_operatore:String(body.actor||'Titolare').slice(0,200)};
  }else return json({error:'Operazione non consentita'},400);
  const r=await fetch(URL_BASE+'/rest/v1/rpc/'+rpc,{method:'POST',headers:{apikey:SERVICE,Authorization:'Bearer '+SERVICE,'Content-Type':'application/json'},body:JSON.stringify(args),signal:AbortSignal.timeout(45000)});
  const data=await r.json();
  if(!r.ok)return json({error:data.message||'Salvataggio non completato'},400);
  if(data?.conflitto)return json({error:'Archivio aggiornato su un altro dispositivo. Esporta le modifiche locali e ricarica.',conflict:true,version:data.versione},409);
  return json(data);
 }catch{return json({error:'Collegamento al database non disponibile. Nessuna conferma registrata.'},503);}
});
