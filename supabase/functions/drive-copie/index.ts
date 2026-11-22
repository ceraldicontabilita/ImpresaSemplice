// Mette nel CESTINO di Drive le copie doppie elencate in drive_copie_da_cestinare, tenendo la copia collegata al gestionale
// (la prima posizione del documento: è quella che le pagine aprono). Titolare 22/11/2026: «cestina le copie doppie tenendo quella collegata».
// Prima di ogni cestino controlla IN DIRETTA su Drive: la copia esiste e non è già nel cestino, ha lo stesso md5 registrato,
// e la copia che resta esiste, non è nel cestino e ha lo stesso md5. Se qualcosa non torna, il file resta dov'è e si scrive il motivo.
// Non cancella mai per sempre: il cestino lo fa lo script Apps Script del titolare (azione «cestina», setTrashed). Autenticazione: header x-chiave uguale a impostazioni.chiave_giro.
// Azioni: {azione:"cestina", limite?:100, prova?:true}  (prova = solo controlli, niente cestino)
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUDGET_MS = 40_000;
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
const b64url = (d: Uint8Array | string) => encodeBase64(typeof d === "string" ? new TextEncoder().encode(d) : d).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
function leggiChiave(grezzo: string): { client_email?: string; private_key?: string } {
  const t = grezzo.trim(); const prove: string[] = [t];
  if ((t.startsWith('"') && t.endsWith('"')) || (t.startsWith("'") && t.endsWith("'"))) { prove.push(t.slice(1, -1)); try { const i = JSON.parse(t); if (typeof i === "string") prove.push(i); } catch { /* */ } }
  if (/^[A-Za-z0-9+/=_\-\s]+$/.test(t)) { try { prove.push(new TextDecoder().decode(Uint8Array.from(atob(t.replace(/\s+/g, "").replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0)))); } catch { /* */ } }
  for (const p of prove) { try { const j = JSON.parse(p); if (j && typeof j === "object") return j; } catch { /* */ } }
  throw new Error("chiave Google non leggibile");
}
async function tokenGoogle(): Promise<string> {
  const sa = leggiChiave(Deno.env.get("GOOGLE_DRIVE_SERVICE_ACCOUNT_JSON") ?? "");
  const ora = Math.floor(Date.now() / 1000);
  const daFirmare = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." + b64url(JSON.stringify({ iss: sa.client_email, scope: "https://www.googleapis.com/auth/drive", aud: "https://oauth2.googleapis.com/token", iat: ora, exp: ora + 3600 }));
  const pem = (sa.private_key ?? "").replace(/\\n/g, "\n").replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const chiave = await crypto.subtle.importKey("pkcs8", Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)), { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const firma = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", chiave, new TextEncoder().encode(daFirmare)));
  const r = await fetch("https://oauth2.googleapis.com/token", { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" }, body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${daFirmare}.${b64url(firma)}` }) });
  const j = await r.json(); if (!j.access_token) throw new Error(`Google ha rifiutato la chiave: ${j.error ?? r.status}`); return j.access_token;
}
class ErroreDrive extends Error { constructor(public stato: number, m: string) { super(m); } }
async function drive(token: string, path: string, init: RequestInit = {}) {
  const r = await fetch(`https://www.googleapis.com/drive/v3/${path}`, { ...init, headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" } });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) throw new ErroreDrive(r.status, `Drive ${r.status}: ${String(j?.error?.message ?? "").slice(0, 200)}`);
  return j;
}
// Il cestino lo fa lo script Apps Script del titolare (gira col suo account, proprietario dei file): l'account di servizio può solo leggere (403 se prova a cestinare).
let SCRIPT: { url: string; token: string } | null = null;
async function cestinaConScript(id: string) {
  if (!SCRIPT) {
    const url = await impostazione("drive_script_url"), token = await impostazione("drive_script_token");
    if (!url || !token) throw new ErroreDrive(500, "script Drive non configurato");
    SCRIPT = { url, token };
  }
  const r = await fetch(SCRIPT.url, { method: "POST", headers: { "Content-Type": "text/plain" }, body: JSON.stringify({ token: SCRIPT.token, azione: "cestina", id }), redirect: "follow" });
  const j = await r.json().catch(() => null);
  if (!j) throw new ErroreDrive(r.status >= 400 ? r.status : 502, `script Drive: risposta non leggibile (${r.status})`);
  if (!j.ok || !j.cestinato) throw new Error(`script Drive: ${String(j.errore ?? "non cestinato").slice(0, 150)}`);
}
const meta = (token: string, id: string) => drive(token, `files/${encodeURIComponent(id)}?fields=id,trashed,md5Checksum&supportsAllDrives=true`);

async function cestina(limite: number, prova: boolean) {
  const inizio = Date.now(); const token = await tokenGoogle();
  const lista = await db(`drive_copie_da_cestinare?cestinato_il=is.null&esito=is.null&select=drive_id,tenuta_drive_id,md5&order=drive_id&limit=${limite}`);
  const tenute = new Map<string, Promise<string>>(); // esito del controllo della copia che resta, una volta per file
  const controllaTenuta = (id: string, md5: string) => {
    if (!tenute.has(id)) tenute.set(id, meta(token, id).then((m) => (m.trashed ? "tenuta nel cestino" : m.md5Checksum !== md5 ? "tenuta con contenuto diverso" : "ok"), (e) => (e instanceof ErroreDrive && e.stato === 404 ? "tenuta non trovata" : Promise.reject(e))));
    return tenute.get(id)!;
  };
  const conteggi: Record<string, number> = {}; let fermato = "";
  const segna = async (id: string, campi: Record<string, unknown>) => db(`drive_copie_da_cestinare?drive_id=eq.${encodeURIComponent(id)}`, { method: "PATCH", body: JSON.stringify({ controllato_il: new Date().toISOString(), ...campi }) }, "return=minimal");
  const uno = async (v: { drive_id: string; tenuta_drive_id: string; md5: string }): Promise<string> => {
    try {
      const m = await meta(token, v.drive_id).catch((e) => { if (e instanceof ErroreDrive && e.stato === 404) return null; throw e; });
      if (!m) { await segna(v.drive_id, { esito: "non trovata su Drive" }); return "non trovata"; }
      if (m.trashed) { await segna(v.drive_id, { esito: "già nel cestino" }); return "già nel cestino"; }
      if (m.md5Checksum !== v.md5) { await segna(v.drive_id, { esito: "contenuto diverso: lasciata" }); return "contenuto diverso"; }
      const t = await controllaTenuta(v.tenuta_drive_id, v.md5);
      if (t !== "ok") { await segna(v.drive_id, { esito: `${t}: lasciata` }); return t; }
      if (prova) return "da cestinare (prova)";
      await cestinaConScript(v.drive_id);
      await segna(v.drive_id, { cestinato_il: new Date().toISOString(), esito: "nel cestino" }); return "nel cestino";
    } catch (e) {
      if (e instanceof ErroreDrive && (e.stato === 429 || e.stato >= 500 || (e.stato === 403 && /rate|quota/i.test(e.message)))) { fermato = e.message; return "fermato (limite di Drive)"; }
      const msg = String((e as Error).message ?? e).slice(0, 180);
      if (!prova) await segna(v.drive_id, { esito: `errore: ${msg}` }).catch(() => null);
      return `errore: ${msg.slice(0, 60)}`;
    }
  };
  for (let i = 0; i < lista.length && !fermato; i += 4) {
    if (Date.now() - inizio > BUDGET_MS) break;
    for (const e of await Promise.all(lista.slice(i, i + 4).map(uno))) conteggi[e] = (conteggi[e] ?? 0) + 1;
  }
  return { ok: true, prova, in_lista: lista.length, conteggi, fermato: fermato || undefined, ms: Date.now() - inizio };
}

Deno.serve(async (req: Request) => {
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const corpo = await req.json().catch(() => ({}));
    if (String(corpo.azione ?? "") === "cestina") return risposta(await cestina(Math.min(Math.max(Number(corpo.limite ?? 100), 1), 300), corpo.prova === true));
    return risposta({ ok: false, errore: "azione non valida" }, 400);
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500);
  }
});
