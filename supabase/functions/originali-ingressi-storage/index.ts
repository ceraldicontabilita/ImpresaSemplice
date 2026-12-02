import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const base = Deno.env.get("SUPABASE_URL")!;
const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const admin = {apikey:service,Authorization:`Bearer ${service}`};
type Allegato = {sha256:string; percorso:string; nome_file:string; preso_il:string; tentativi:number;};

async function db<T>(path:string, method="GET", body?:unknown, prefer?:string):Promise<T> {
  const headers: Record<string,string> = {...admin,"Content-Type":"application/json"};
  if (prefer) headers.Prefer = prefer;
  const r = await fetch(`${base}/rest/v1/${path}`, {method,headers,
    body:body===undefined?undefined:JSON.stringify(body),signal:AbortSignal.timeout(15000)});
  if (!r.ok) throw new Error(`Database: HTTP ${r.status}`);
  const testo = await r.text();
  return testo ? JSON.parse(testo) : undefined as T;
}

async function elabora(a:Allegato, chiave:string) {
  let stato = "attesa", motivo:string|null = null, documento:string|null = null;
  try {
    const pdf = a.percorso.endsWith(".pdf");
    const r = await fetch(`${base}/functions/v1/${pdf?"drive-estratti":"fatture-carica"}`, {
      method:"POST", headers:{...admin,"x-chiave":chiave,"Content-Type":"application/json"},
      body:JSON.stringify(pdf?{azione:"leggi_storage",percorso:a.percorso,nome:a.nome_file}:
        {percorso_storage:a.percorso,nome:a.nome_file}), signal:AbortSignal.timeout(70000),
    });
    const risultato = await r.json().catch(() => ({}));
    if (r.status === 422) {
      stato = "da_verificare";
      motivo = risultato.errore ?? "impronta dell’originale da verificare";
    } else {
      if (!r.ok || !risultato.esito || ["errore","errore_tecnico"].includes(risultato.esito)) {
        throw new Error(String(risultato.motivo ?? risultato.errore ?? `Lettore HTTP ${r.status}`).slice(0,200));
      }
      documento = risultato.documento_id ?? null;
      motivo = risultato.motivo ?? risultato.nota ?? null;
      stato = ["letto","gia_presente"].includes(risultato.esito) ? "registrato" : "conservato";
      if (documento) {
        const docs = await db<Array<{sha256:string; tipo:string}>>(`documenti?id=eq.${encodeURIComponent(documento)}&select=sha256,tipo`);
        if (docs[0]?.sha256 === a.sha256) {
          // Entrambi i lettori verificano l’impronta scaricando i byte da Storage.
          await db("documenti_originali_storage?on_conflict=documento_id","POST",{
            documento_id:documento,stato:"verificato",percorso:a.percorso,
            priorita:docs[0].tipo==="estratto_conto"?0:1,verificato_il:new Date().toISOString(),
          },"resolution=ignore-duplicates,return=minimal");
        }
      }
    }
  } catch (e) {
    stato = a.tentativi >= 5 ? "da_verificare" : "attesa";
    motivo = (e as Error).message.slice(0,200);
  }
  const filtro = new URLSearchParams({sha256:`eq.${a.sha256}`,preso_il:`eq.${a.preso_il}`,stato:"eq.prenotato"});
  await db(`posta_storage_inbox?${filtro}`,"PATCH",{
    stato,motivo,documento_id:documento,preso_il:null,aggiornato_il:new Date().toISOString(),
    riprova_il:new Date(Date.now()+120000).toISOString(),
  });
  return stato;
}

Deno.serve(async (req:Request) => {
  if (req.method !== "POST") return Response.json({errore:"usare POST"},{status:405});
  try {
    const chiave = req.headers.get("x-chiave");
    if (!chiave) return Response.json({errore:"accesso non consentito"},{status:403});
    const attesa = (await db<Array<{valore:string}>>("impostazioni?chiave=eq.chiave_giro&select=valore"))[0]?.valore;
    if (!attesa || chiave !== attesa) return Response.json({errore:"accesso non consentito"},{status:403});
    const richiesta = await req.json().catch(() => ({}));
    const allegati = await db<Allegato[]>("rpc/posta_storage_prendi","POST",{p_limite:Math.min(3,Number(richiesta.limite)||1)});
    const esiti: Record<string,number> = {};
    for (const a of allegati) {
      const esito = await elabora(a,chiave);
      esiti[esito] = (esiti[esito]??0)+1;
    }
    return Response.json({presi:allegati.length,esiti});
  } catch (e) {
    return Response.json({errore:(e as Error).message.slice(0,160)},{status:503});
  }
});
