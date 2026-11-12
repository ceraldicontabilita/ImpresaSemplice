// Lettore automatico da Drive dei «Movimenti C/C - On line» in CSV (sola lettura su Drive).
// Cerca i file «MovimentiCC_OnLine*.csv» (virgola o punto e virgola), li legge e li carica come estratto provvisorio con
// movimenti_online_carica: si aggiunge solo ciò che manca, quindi due esportazioni dello stesso giorno non duplicano nulla.
// Ogni file resta registrato in drive_csv_movimenti con l'esito; nulla si scarta in silenzio. Chiamata dal giro pianificato (x-chiave).
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";
import { leggiCsv } from "./lettore.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const risposta = (obj: unknown, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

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
function b64url(dati: Uint8Array | string): string {
  const bytes = typeof dati === "string" ? new TextEncoder().encode(dati) : dati;
  return encodeBase64(bytes).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
function leggiChiave(grezzo: string): { client_email?: string; private_key?: string } {
  const t = grezzo.trim();
  const prove: string[] = [t];
  if ((t.startsWith('"') && t.endsWith('"')) || (t.startsWith("'") && t.endsWith("'"))) {
    prove.push(t.slice(1, -1));
    try { const i = JSON.parse(t); if (typeof i === "string") prove.push(i); } catch { /* */ }
  }
  if (/^[A-Za-z0-9+/=_\-\s]+$/.test(t)) {
    try { prove.push(new TextDecoder().decode(Uint8Array.from(atob(t.replace(/\s+/g, "").replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0)))); } catch { /* */ }
  }
  for (const p of prove) { try { const j = JSON.parse(p); if (j && typeof j === "object") return j; } catch { /* */ } }
  throw new Error("chiave Google non leggibile");
}
async function tokenGoogle(): Promise<string> {
  const sa = leggiChiave(Deno.env.get("GOOGLE_DRIVE_SERVICE_ACCOUNT_JSON") ?? "");
  const ora = Math.floor(Date.now() / 1000);
  const daFirmare = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." + b64url(JSON.stringify({
    iss: sa.client_email, scope: "https://www.googleapis.com/auth/drive.readonly", aud: "https://oauth2.googleapis.com/token", iat: ora, exp: ora + 3600 }));
  const pem = (sa.private_key ?? "").replace(/\\n/g, "\n").replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const chiave = await crypto.subtle.importKey("pkcs8", Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)), { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const firma = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", chiave, new TextEncoder().encode(daFirmare)));
  const r = await fetch("https://oauth2.googleapis.com/token", { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${daFirmare}.${b64url(firma)}` }) });
  const j = await r.json();
  if (!j.access_token) throw new Error(`Google ha rifiutato la chiave: ${j.error ?? r.status}`);
  return j.access_token;
}
const esadecimale = (b: ArrayBuffer) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");

Deno.serve(async (req: Request) => {
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const token = await tokenGoogle();
    const p = new URLSearchParams({ q: "trashed=false and name contains 'MovimentiCC_OnLine'", pageSize: "100", orderBy: "createdTime",
      fields: "files(id,name,md5Checksum,createdTime,parents)", supportsAllDrives: "true", includeItemsFromAllDrives: "true" });
    const el = await fetch(`https://www.googleapis.com/drive/v3/files?${p}`, { headers: { Authorization: `Bearer ${token}` } });
    const ej = await el.json();
    if (!el.ok) throw new Error(`Drive elenco ${el.status}: ${JSON.stringify(ej.error?.message ?? ej).slice(0, 200)}`);
    const csv = (ej.files ?? []).filter((f: Record<string, any>) => /\.csv$/i.test(f.name));
    const gia = new Set((await db("drive_csv_movimenti?select=drive_id,md5")).map((r: Record<string, any>) => `${r.drive_id}|${r.md5 ?? ""}`));
    const esiti: Record<string, unknown>[] = [];
    for (const f of csv) {
      if (gia.has(`${f.id}|${f.md5Checksum ?? ""}`)) continue;
      let esito: Record<string, any>; let stato = "fatto";
      try {
        const r = await fetch(`https://www.googleapis.com/drive/v3/files/${encodeURIComponent(f.id)}?alt=media&supportsAllDrives=true`, { headers: { Authorization: `Bearer ${token}` } });
        if (!r.ok) throw new Error(`Drive download ${r.status}`);
        const testo = await r.text();
        const righe = leggiCsv(testo);
        const sha = esadecimale(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(testo)));
        const c = await fetch(`${SUPABASE_URL}/rest/v1/rpc/movimenti_online_carica`, { method: "POST",
          headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" },
          body: JSON.stringify({ p_nome_file: f.name, p_sha256: sha, p_righe: righe, p_conto_id: null, p_saldo_contabile: null }) });
        esito = await c.json();
        if (!c.ok) { stato = "errore"; esito = { esito: "errore", dettaglio: esito }; }
        else if (["scartato", "conto_non_riconosciuto", "vuoto"].includes(esito.esito)) stato = "da_vedere";
      } catch (e) { stato = "errore"; esito = { esito: "errore", motivo: String((e as Error).message) }; }
      await db("drive_csv_movimenti?on_conflict=drive_id", { method: "POST", body: JSON.stringify([{ drive_id: f.id, nome: f.name, md5: f.md5Checksum ?? null, stato, esito: esito.esito, dettaglio: esito, letto_il: new Date().toISOString() }]) }, "resolution=merge-duplicates,return=minimal");
      esiti.push({ nome: f.name, stato, esito: esito.esito, nuovi: esito.nuovi ?? 0 });
    }
    return risposta({ ok: true, trovati: csv.length, nuovi_file: esiti.length, esiti });
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error).message) }, 500);
  }
});
