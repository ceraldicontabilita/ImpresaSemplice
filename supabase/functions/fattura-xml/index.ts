// Lettura dell'XML originale verificato in Supabase Storage, per utenti ammessi.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
const base = Deno.env.get("SUPABASE_URL")!;
const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const anon = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
const cors = {"Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info"};
const risposta = (testo: string, status: number) => new Response(testo, {status, headers: cors});
async function db(path: string) {
  const r = await fetch(base + "/rest/v1/" + path, {headers: {apikey: service, Authorization: "Bearer " + service}, signal: AbortSignal.timeout(12000)});
  if (!r.ok) throw new Error("Lettura del registro non disponibile");
  return await r.json();
}
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, {headers: cors});
  if (req.method !== "GET") return risposta("usare GET", 405);
  const auth = req.headers.get("authorization");
  if (!auth) return risposta("accesso negato", 401);
  try {
    const ammesso = await fetch(base + "/rest/v1/rpc/ammesso", {
      method: "POST", headers: {apikey: anon, Authorization: auth, "Content-Type": "application/json"},
      body: "{}", signal: AbortSignal.timeout(12000),
    }).then(r => r.ok ? r.json() : false);
    if (ammesso !== true) return risposta("accesso negato", 401);
    const parametri = new URL(req.url).searchParams;
    let id = parametri.get("documento_id");
    if (id && !/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(id)) return risposta("documento non valido", 400);
    if (!id) {
      const origine = parametri.get("drive_id") || "";
      if (!/^[A-Za-z0-9_-]{10,}$/.test(origine)) return risposta("riferimento non valido", 400);
      const pos = await db("documenti_posizioni?select=documento_id&drive_id=eq." + encodeURIComponent(origine));
      const ids = [...new Set(pos.map((p: {documento_id: string}) => p.documento_id))];
      if (!ids.length) return risposta("documento non registrato", 404);
      if (ids.length !== 1) return risposta("collegamento non univoco", 409);
      id = ids[0] as string;
    }
    const [copie, documenti] = await Promise.all([
      db("documenti_originali_storage?select=percorso&stato=eq.verificato&documento_id=eq." + id),
      db("documenti?select=sha256,dimensione&id=eq." + id),
    ]);
    if (copie.length !== 1 || documenti.length !== 1) return risposta("originale da recuperare in archivio", 404);
    const percorso = copie[0].percorso, d = documenti[0];
    if (!/^(fatture|corrispettivi|altri)\/[0-9a-f]{64}\.xml$/.test(percorso)) return risposta("originale non XML", 415);
    if (d.dimensione < 1 || d.dimensione > 25000000) return risposta("dimensione non valida", 409);
    const r = await fetch(base + "/storage/v1/object/archivio-originali/" + percorso, {
      headers: {apikey: anon, Authorization: auth}, signal: AbortSignal.timeout(18000),
    });
    if (!r.ok) {await r.body?.cancel(); return risposta("originale non disponibile", r.status === 404 ? 404 : 503);}
    const bytes = await r.arrayBuffer();
    const hash = Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256", bytes)), b => b.toString(16).padStart(2, "0")).join("");
    if (bytes.byteLength !== Number(d.dimensione) || hash !== d.sha256) return risposta("originale da verificare", 409);
    return new Response(bytes, {headers: {...cors, "Content-Type": "application/xml; charset=utf-8", "Cache-Control": "no-store"}});
  } catch {
    return risposta("lettura dell'originale temporaneamente non disponibile", 503);
  }
});
