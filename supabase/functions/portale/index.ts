// Portale collaboratori (19/11/2026, richiesta del titolare). Pagina pubblica portale.html: il collaboratore scrive il PIN personale (quello dell'Anagrafica)
// e vede solo i suoi dati. Azioni (POST, corpo JSON): entra {pin} · dati {token} · timbra {token, tipo, lat, lon} · richiesta {token, tipo, dal, al, ore, motivo}
// · documento {token, id} (restituisce il PDF) · esci {token}. Tutta la logica e i controlli stanno nelle funzioni del database (migrazione 0374):
// qui si passa solo la chiamata. Sessione di 30 minuti rinnovata a ogni uso; 10 PIN sbagliati in 15 minuti bloccano l'accesso.
// Il PDF si legge da Drive con l'account di servizio solo dopo che il database ha detto che il documento è della persona e di un tipo ammesso.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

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
function b64url(d: Uint8Array | string): string { const b = typeof d === "string" ? new TextEncoder().encode(d) : d; return encodeBase64(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
function leggiChiave(g: string): { client_email?: string; private_key?: string } {
  const t = g.trim(); const prove: string[] = [t];
  if ((t.startsWith('"') && t.endsWith('"')) || (t.startsWith("'") && t.endsWith("'"))) { prove.push(t.slice(1, -1)); try { const i = JSON.parse(t); if (typeof i === "string") prove.push(i); } catch { /* */ } }
  if (/^[A-Za-z0-9+/=_\-\s]+$/.test(t)) { try { prove.push(new TextDecoder().decode(Uint8Array.from(atob(t.replace(/\s+/g, "").replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0)))); } catch { /* */ } }
  for (const p of prove) { try { const j = JSON.parse(p); if (j && typeof j === "object") return j; } catch { /* */ } }
  throw new Error("chiave Google non leggibile");
}
async function tokenGoogle(): Promise<string> {
  const sa = leggiChiave(Deno.env.get("GOOGLE_DRIVE_SERVICE_ACCOUNT_JSON") ?? "");
  const ora = Math.floor(Date.now() / 1000);
  const f = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." + b64url(JSON.stringify({ iss: sa.client_email, scope: "https://www.googleapis.com/auth/drive.readonly", aud: "https://oauth2.googleapis.com/token", iat: ora, exp: ora + 3600 }));
  const pem = (sa.private_key ?? "").replace(/\\n/g, "\n").replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const k = await crypto.subtle.importKey("pkcs8", Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)), { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const s = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", k, new TextEncoder().encode(f)));
  const r = await fetch("https://oauth2.googleapis.com/token", { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" }, body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${f}.${b64url(s)}` }) });
  const j = await r.json(); if (!j.access_token) throw new Error("Google non risponde"); return j.access_token;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  let c: Record<string, any>;
  try { c = await req.json(); } catch { return risposta({ errore: "richiesta non valida" }, 400); }
  const token = String(c.token ?? "");
  try {
    if (c.azione === "entra") return risposta(await rpc("portale_entra", { p_pin: String(c.pin ?? "") }));
    if (c.azione === "esci") { await rpc("portale_esci", { p_token: token }); return risposta({ esito: "ok" }); }
    if (c.azione === "dati") return risposta(await rpc("portale_dati", { p_token: token }));
    if (c.azione === "timbra") {
      const lat = typeof c.lat === "number" ? c.lat : null; const lon = typeof c.lon === "number" ? c.lon : null;
      return risposta(await rpc("portale_timbra", { p_token: token, p_tipo: String(c.tipo ?? ""), p_lat: lat, p_lon: lon }));
    }
    if (c.azione === "richiesta") {
      const ore = c.ore === null || c.ore === undefined || c.ore === "" ? null : Number(c.ore);
      const id = await rpc("portale_richiesta", { p_token: token, p_tipo: String(c.tipo ?? ""), p_dal: String(c.dal ?? ""), p_al: String(c.al ?? ""), p_ore: ore, p_motivo: c.motivo ? String(c.motivo) : null });
      return risposta({ esito: "ok", id });
    }
    if (c.azione === "documento") {
      const driveId = String(await rpc("portale_documento", { p_token: token, p_documento_id: String(c.id ?? "") }));
      const g = await tokenGoogle();
      const r = await fetch(`https://www.googleapis.com/drive/v3/files/${encodeURIComponent(driveId)}?alt=media&supportsAllDrives=true`, { headers: { Authorization: `Bearer ${g}` } });
      if (!r.ok) return risposta({ esito: "errore", motivo: "il file non si apre in questo momento" }, 502);
      const tipo = r.headers.get("content-type") ?? "application/pdf";
      return new Response(r.body, { status: 200, headers: { "Content-Type": tipo, "Cache-Control": "no-store", ...CORS } });
    }
    return risposta({ errore: "azione sconosciuta" }, 400);
  } catch (e) {
    const m = String((e as Error).message);
    const scaduta = m.includes("sessione scaduta");
    return risposta({ esito: "errore", motivo: m, sessione_scaduta: scaduta }, scaduta ? 401 : 400);
  }
});
