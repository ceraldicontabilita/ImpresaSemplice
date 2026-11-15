// Porta in ImpresaSemplice i file di una cartella del vecchio Drive che il database non conosce (elenco in drive_inventario).
// Sposta (addParents/removeParents): non cancella e non copia. Corpo: { radice, destinazione (percorso in cartelle_drive), limite }.
// Autenticazione: header x-chiave uguale a impostazioni.chiave_giro.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUDGET_MS = 45_000;
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });
async function db(path: string, init: RequestInit = {}, prefer?: string) {
  const headers: Record<string, string> = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" };
  if (prefer) headers["Prefer"] = prefer;
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, { ...init, headers });
  const t = await r.text();
  if (!r.ok) throw new Error(`database ${r.status}: ${t.slice(0, 300)}`);
  return t ? JSON.parse(t) : null;
}
async function impostazione(chiave: string): Promise<string | null> {
  const r = await db(`impostazioni?chiave=eq.${encodeURIComponent(chiave)}&select=valore`);
  return r.length ? r[0].valore : null;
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
  const f = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." + b64url(JSON.stringify({ iss: sa.client_email, scope: "https://www.googleapis.com/auth/drive", aud: "https://oauth2.googleapis.com/token", iat: ora, exp: ora + 3600 }));
  const pem = (sa.private_key ?? "").replace(/\\n/g, "\n").replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const k = await crypto.subtle.importKey("pkcs8", Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)), { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const s = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", k, new TextEncoder().encode(f)));
  const r = await fetch("https://oauth2.googleapis.com/token", { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" }, body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${f}.${b64url(s)}` }) });
  const j = await r.json(); if (!j.access_token) throw new Error(`Google ha rifiutato la chiave: ${j.error ?? r.status}`); return j.access_token;
}
Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const c = await req.json().catch(() => ({}));
    const dest = await db(`cartelle_drive?percorso=eq.${encodeURIComponent(String(c.destinazione))}&select=drive_id`);
    if (!dest.length) return risposta({ ok: false, errore: "cartella di destinazione sconosciuta" }, 400);
    const limite = Math.min(Math.max(Number(c.limite ?? 60), 1), 200);
    const lista = await db(`da_portare_dentro?radice=eq.${encodeURIComponent(String(c.radice))}&select=drive_id,parent_id&limit=${limite}`);
    const token = await tokenGoogle();
    const conteggi = { spostati: 0, errori: 0 };
    const uno = async (f: { drive_id: string; parent_id: string }) => {
      if (Date.now() - inizio > BUDGET_MS) return;
      const segna = (x: Record<string, unknown>) => db(`drive_inventario?drive_id=eq.${encodeURIComponent(f.drive_id)}`, { method: "PATCH", body: JSON.stringify(x) }, "return=minimal");
      try {
        const p = new URLSearchParams({ addParents: dest[0].drive_id, removeParents: f.parent_id, supportsAllDrives: "true", fields: "id" });
        const r = await fetch(`https://www.googleapis.com/drive/v3/files/${encodeURIComponent(f.drive_id)}?${p}`, { method: "PATCH", headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" }, body: "{}" });
        if (!r.ok) throw new Error(`Drive ${r.status}: ${(await r.text()).slice(0, 150)}`);
        await segna({ spostato_in: String(c.destinazione), spostato_il: new Date().toISOString(), errore: null });
        conteggi.spostati++;
      } catch (e) { await segna({ errore: String((e as Error).message ?? e).slice(0, 300) }); conteggi.errori++; }
    };
    for (let i = 0; i < lista.length; i += 8) { if (Date.now() - inizio > BUDGET_MS) break; await Promise.all(lista.slice(i, i + 8).map(uno)); }
    return risposta({ ok: true, in_lista: lista.length, ...conteggi });
  } catch (e) { return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500); }
});
