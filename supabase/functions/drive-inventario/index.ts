// Inventario di una cartella di Drive, in sola lettura. Dal 22/11/2026 un nuovo giro AGGIORNA le righe già viste (nome, md5, percorso, visto_il) e riporta sparito_il a vuoto. Azioni: avvia {radice} | passo {cartelle}.
// Autenticazione: header x-chiave uguale a impostazioni.chiave_giro. Non sposta e non cancella niente.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUDGET_MS = 45_000;
const CARTELLA = "application/vnd.google-apps.folder";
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

async function avvia(radice: string) {
  const token = await tokenGoogle();
  const r = await fetch(`https://www.googleapis.com/drive/v3/files/${encodeURIComponent(radice)}?fields=id,name,mimeType&supportsAllDrives=true`, { headers: { Authorization: `Bearer ${token}` } });
  if (!r.ok) return { ok: false, errore: `Drive ${r.status}: la cartella non è visibile al servizio` };
  const f = await r.json();
  await db("drive_inventario_cartelle?on_conflict=drive_id", { method: "POST", body: JSON.stringify([{ drive_id: radice, percorso: f.name, radice }]) }, "resolution=ignore-duplicates,return=minimal");
  return { ok: true, radice: f.name };
}
async function passo(inizio: number, quante: number) {
  const token = await tokenGoogle();
  const conteggi = { cartelle_viste: 0, file: 0, sottocartelle: 0, errori: 0 };
  // si ripete finché ci sono cartelle da vedere e c'è tempo: ogni giro scende di un livello
  while (Date.now() - inizio < BUDGET_MS) {
  const lista = await db(`drive_inventario_cartelle?stato=eq.da_vedere&select=drive_id,percorso,radice&limit=${quante}`);
  if (!lista.length) break;
  const una = async (c: { drive_id: string; percorso: string; radice: string }) => {
    if (Date.now() - inizio > BUDGET_MS) return;
    try {
      let pageToken: string | undefined; const file: unknown[] = []; const sotto: unknown[] = [];
      do {
        const p = new URLSearchParams({ q: `'${c.drive_id}' in parents and trashed=false`, pageSize: "1000", supportsAllDrives: "true", includeItemsFromAllDrives: "true",
          fields: "nextPageToken,files(id,name,mimeType,md5Checksum,size)" });
        if (pageToken) p.set("pageToken", pageToken);
        const r = await fetch(`https://www.googleapis.com/drive/v3/files?${p}`, { headers: { Authorization: `Bearer ${token}` } });
        const j = await r.json();
        if (!r.ok) throw new Error(`Drive ${r.status}: ${String(j?.error?.message ?? "").slice(0, 150)}`);
        for (const f of j.files ?? []) {
          const per = `${c.percorso}/${f.name}`;
          file.push({ drive_id: f.id, nome: f.name, mime: f.mimeType, md5: f.md5Checksum ?? null, dimensione: f.size ? Number(f.size) : null, parent_id: c.drive_id, percorso: per, radice: c.radice, e_cartella: f.mimeType === CARTELLA, visto_il: new Date().toISOString(), sparito_il: null });
          if (f.mimeType === CARTELLA) sotto.push({ drive_id: f.id, percorso: per, radice: c.radice });
        }
        pageToken = j.nextPageToken;
      } while (pageToken && Date.now() - inizio < BUDGET_MS + 10_000);
      for (let i = 0; i < file.length; i += 500) await db("drive_inventario?on_conflict=drive_id", { method: "POST", body: JSON.stringify(file.slice(i, i + 500)) }, "resolution=merge-duplicates,return=minimal");
      for (let i = 0; i < sotto.length; i += 500) await db("drive_inventario_cartelle?on_conflict=drive_id", { method: "POST", body: JSON.stringify(sotto.slice(i, i + 500)) }, "resolution=ignore-duplicates,return=minimal");
      await db(`drive_inventario_cartelle?drive_id=eq.${encodeURIComponent(c.drive_id)}`, { method: "PATCH", body: JSON.stringify({ stato: "fatto", visto_il: new Date().toISOString(), errore: null }) }, "return=minimal");
      conteggi.cartelle_viste++; conteggi.file += file.length - sotto.length; conteggi.sottocartelle += sotto.length;
    } catch (e) {
      conteggi.errori++;
      await db(`drive_inventario_cartelle?drive_id=eq.${encodeURIComponent(c.drive_id)}`, { method: "PATCH", body: JSON.stringify({ stato: "errore", errore: String((e as Error).message ?? e).slice(0, 300) }) }, "return=minimal");
    }
  };
  for (let i = 0; i < lista.length; i += 10) { if (Date.now() - inizio > BUDGET_MS) break; await Promise.all(lista.slice(i, i + 10).map(una)); }
  }
  return { ok: true, ...conteggi };
}
Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const c = await req.json().catch(() => ({}));
    if (c.azione === "avvia") return risposta(await avvia(String(c.radice)));
    if (c.azione === "passo") return risposta(await passo(inizio, Math.min(Math.max(Number(c.cartelle ?? 15), 1), 200)));
    return risposta({ ok: false, errore: "azione non valida" }, 400);
  } catch (e) { return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500); }
});
