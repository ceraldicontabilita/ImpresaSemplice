// Rilegge i PDF finiti in errore (drive_pdf.stato = 'errore'): scarica da Drive (sola lettura), toglie i caratteri nulli
// dal testo e salva documento, testo e posizione. Non cancella e non sposta niente.
// Autenticazione: header x-chiave uguale a impostazioni.chiave_giro. Corpo: { "limite": 5, "motivo": "database 400" }
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";
import { extractText, getDocumentProxy } from "npm:unpdf@0.12.1";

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
  const j = await r.json(); if (!j.access_token) throw new Error(`Google ha rifiutato la chiave: ${j.error ?? r.status}`); return j.access_token;
}
const hex = (b: ArrayBuffer) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");

async function uno(token: string, f: Record<string, any>): Promise<string> {
  const segna = (c: Record<string, unknown>) => db(`drive_pdf?drive_id=eq.${encodeURIComponent(f.drive_id)}`, { method: "PATCH", body: JSON.stringify(c) }, "return=minimal");
  try {
    const r = await fetch(`https://www.googleapis.com/drive/v3/files/${encodeURIComponent(f.drive_id)}?alt=media&supportsAllDrives=true`, { headers: { Authorization: `Bearer ${token}` } });
    if (!r.ok) { await segna({ motivo: `Drive download ${r.status}` }); return "errore_drive"; }
    const bytes = new Uint8Array(await r.arrayBuffer());
    const sha = hex(await crypto.subtle.digest("SHA-256", bytes));
    let testo = "";
    try {
      const pdf = await getDocumentProxy(new Uint8Array(bytes));
      const e = await extractText(pdf, { mergePages: true });
      testo = String(e.text ?? "").replace(/\u0000/g, "").replace(/[\uD800-\uDFFF]/g, "");
    } catch (e) { await segna({ motivo: `lettura PDF: ${String((e as Error).message ?? e).slice(0, 150)}` }); return "errore_pdf"; }
    const esiste = await db(`documenti?sha256=eq.${sha}&select=id`);
    let id: string; let nuovo = false;
    if (esiste.length) id = esiste[0].id;
    else {
      const ins = await db("documenti", { method: "POST", body: JSON.stringify([{ sha256: sha, tipo: "da_classificare", nome_file: f.nome, mime: "application/pdf", dimensione: bytes.length,
        letto_il: new Date().toISOString(), esito_lettura: "conservato", motivo: testo.trim() ? "conservato con testo e riferimenti: tipo da riconoscere" : "conservato senza testo (scansione)" }]) }, "return=representation");
      id = ins[0].id; nuovo = true;
      if (testo.trim()) await db("documenti_testo?on_conflict=documento_id", { method: "POST", body: JSON.stringify([{ documento_id: id, testo }]) }, "resolution=ignore-duplicates,return=minimal");
    }
    await db("documenti_posizioni?on_conflict=drive_id", { method: "POST", body: JSON.stringify([{ documento_id: id, drive_id: f.drive_id, percorso: f.parent_id, md5: f.md5 }]) }, "resolution=ignore-duplicates,return=minimal");
    await segna({ stato: "fatto", esito: nuovo ? "conservato" : "gia_presente", motivo: null });
    return nuovo ? "letto" : "gia_presente";
  } catch (e) { await segna({ motivo: String((e as Error).message ?? e).slice(0, 300) }).catch(() => {}); return "errore"; }
}

Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const c = await req.json().catch(() => ({}));
    const limite = Math.min(Math.max(Number(c.limite ?? 5), 1), 20);
    const filtro = c.motivo ? `&motivo=like.${encodeURIComponent(String(c.motivo) + "*")}` : "";
    const lista = await db(`drive_pdf?stato=eq.errore${filtro}&select=drive_id,nome,parent_id,md5&order=dimensione.asc&limit=${limite}`);
    const token = await tokenGoogle();
    const conteggi: Record<string, number> = {};
    for (let i = 0; i < lista.length; i += 3) {
      if (Date.now() - inizio > BUDGET_MS) break;
      for (const e of await Promise.all(lista.slice(i, i + 3).map((f: Record<string, any>) => uno(token, f)))) conteggi[e] = (conteggi[e] ?? 0) + 1;
    }
    return risposta({ ok: true, in_lista: lista.length, conteggi });
  } catch (e) { return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500); }
});
