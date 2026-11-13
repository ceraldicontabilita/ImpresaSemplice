// B&B · banco da tablet condiviso (pagina pubblica banco.html). PIN del banco impostato dal titolare, sessione di 10 ore, 5 errori = blocco di 15 minuti.
// Azioni: accedi {pin} · leggi {token, codice} · ultime {token} · asporto_apri {token, codice} · asporto_consegna {token, codice, consegnate?} · esci {token}. Il tablet legge i QR e non vede altro.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ORIGINE = "https://impresasemplice.onrender.com";
const CORS = { "Access-Control-Allow-Origin": ORIGINE, "Access-Control-Allow-Headers": "content-type, authorization, apikey", "Access-Control-Allow-Methods": "POST, OPTIONS", "Vary": "Origin" };
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json", ...CORS } });

async function rpc(nome: string, args: Record<string, unknown>) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${nome}`, { method: "POST", headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" }, body: JSON.stringify(args) });
  const t = await r.text();
  if (!r.ok) { let m = t.slice(0, 300); try { m = JSON.parse(t).message ?? m; } catch { /* */ } throw new Error(m); }
  return t ? JSON.parse(t) : null;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  let c: Record<string, any>;
  try { c = await req.json(); } catch { return risposta({ errore: "richiesta non valida" }, 400); }
  try {
    if (c.azione === "accedi") return risposta(await rpc("bb_banco_accedi", { p_pin: String(c.pin ?? "") }));
    const token = String(c.token ?? "");
    if (c.azione === "esci") { await rpc("bb_banco_esci", { p_token: token }); return risposta({ esito: "ok" }); }
    if (c.azione === "leggi") return risposta(await rpc("bb_banco_leggi", { p_token: token, p_codice: String(c.codice ?? "") }));
    if (c.azione === "ultime") return risposta(await rpc("bb_banco_ultime", { p_token: token }));
    if (c.azione === "asporto_apri") return risposta(await rpc("bb_banco_asporto_apri", { p_token: token, p_codice: String(c.codice ?? "") }));
    if (c.azione === "asporto_consegna") return risposta(await rpc("bb_banco_asporto_consegna", { p_token: token, p_codice: String(c.codice ?? ""), p_consegnate: c.consegnate ?? null }));
    return risposta({ errore: "azione sconosciuta" }, 400);
  } catch (e) {
    const m = String((e as Error).message);
    return risposta({ esito: "errore", motivo: m, sessione_scaduta: m.includes("sessione scaduta") }, m.includes("sessione scaduta") ? 401 : 400);
  }
});
