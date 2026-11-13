// Caricamento manuale di fatture elettroniche XML (per esempio l'esportazione «Fatture ricevute» dell'Agenzia delle Entrate).
// Solo un utente ammesso (JWT + ammesso()). {file: [{nome, base64}]} → per ogni file l'esito della lettura (carica_fattura_xml):
// stesso file già letto = «gia_presente», nulla si duplica; un file che non è una fattura resta registrato con il motivo, nulla si scarta in silenzio.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const ORIGINE = "https://impresasemplice.onrender.com";
const CORS = { "Access-Control-Allow-Origin": ORIGINE, "Access-Control-Allow-Headers": "content-type, authorization, apikey", "Access-Control-Allow-Methods": "POST, OPTIONS", "Vary": "Origin" };
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json", ...CORS } });

async function ammesso(auth: string): Promise<boolean> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/ammesso`, { method: "POST", headers: { apikey: ANON_KEY, Authorization: auth, "Content-Type": "application/json" }, body: "{}" });
  return r.ok && (await r.json()) === true;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  if (!(await ammesso(req.headers.get("Authorization") || ""))) return risposta({ errore: "accesso non consentito" }, 403);
  let c: Record<string, any>;
  try { c = await req.json(); } catch { return risposta({ errore: "corpo non valido" }, 400); }
  const file = Array.isArray(c.file) ? c.file.slice(0, 8) : [];
  if (!file.length) return risposta({ errore: "nessun file" }, 400);
  const esiti: Record<string, unknown>[] = [];
  for (const f of file) {
    const nome = String(f?.nome ?? "").slice(0, 200);
    const base64 = String(f?.base64 ?? "");
    if (!nome || !base64) { esiti.push({ nome, esito: "errore", motivo: "file vuoto" }); continue; }
    try {
      const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/carica_fattura_xml`, { method: "POST",
        headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" },
        body: JSON.stringify({ p_nome: nome, p_base64: base64, p_drive_id: null, p_percorso: null }) });
      const j = await r.json().catch(() => ({}));
      if (!r.ok) esiti.push({ nome, esito: "errore", motivo: String(j?.message ?? r.status).slice(0, 200) });
      else esiti.push({ nome, esito: j.esito, motivo: j.motivo ?? null });
    } catch (e) { esiti.push({ nome, esito: "errore", motivo: String((e as Error).message).slice(0, 200) }); }
  }
  return risposta({ ok: true, esiti });
});
