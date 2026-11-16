// Apre i file .p7m (CMS/CAdES) elencati in p7m_da_estrarre e salva il contenuto in p7m_estratti. Sola lettura su Drive.
// Autenticazione: header x-chiave uguale a impostazioni.chiave_giro. Corpo: { limite }.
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

// ── lettore minimo di ASN.1 BER/DER ──
type T = { cons: boolean; tag: number; cls: number; body: number; len: number; end: number };
function tlv(b: Uint8Array, p: number): T {
  const t = b[p]; let q = p + 1; const tag = t & 0x1f;
  if (tag === 0x1f) { while (b[q] & 0x80) q++; q++; }
  const l = b[q++]; let len = 0; let indef = false;
  if (l === 0x80) indef = true;
  else if (l & 0x80) { const n = l & 0x7f; for (let i = 0; i < n; i++) len = len * 256 + b[q++]; } else len = l;
  let end = q + len;
  if (indef) { let c = q; while (!(b[c] === 0 && b[c + 1] === 0)) c = tlv(b, c).end; len = c - q; end = c + 2; }
  return { cons: !!(t & 0x20), tag, cls: t >> 6, body: q, len, end };
}
function figli(b: Uint8Array, t: T): T[] { const out: T[] = []; let c = t.body; const fine = t.body + t.len; while (c < fine) { const x = tlv(b, c); out.push(x); c = x.end; } return out; }
function ottetti(b: Uint8Array, t: T): Uint8Array {
  if (!t.cons) return b.subarray(t.body, t.body + t.len);
  const parti = figli(b, t).map((x) => ottetti(b, x)); const tot = parti.reduce((a, x) => a + x.length, 0);
  const out = new Uint8Array(tot); let o = 0; for (const x of parti) { out.set(x, o); o += x.length; } return out;
}
function contenutoP7m(dati: Uint8Array): Uint8Array {
  let b = dati;
  if (b[0] !== 0x30) { // forse base64 (testo)
    const s = new TextDecoder().decode(b).replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
    b = Uint8Array.from(atob(s), (c) => c.charCodeAt(0));
  }
  const ci = tlv(b, 0); const k = figli(b, ci);                    // ContentInfo: oid, [0]
  const sd = figli(b, k[1])[0]; const sk = figli(b, sd);            // SignedData
  const encap = sk.find((x, i) => i >= 2 && x.cls === 0 && x.tag === 16 && x.cons)!; // encapContentInfo
  const ek = figli(b, encap); if (ek.length < 2) throw new Error("busta senza contenuto");
  return ottetti(b, figli(b, ek[1])[0]);
}
const pr = (s: string, tag: string) => s.match(new RegExp(`<(?:\\w+:)?${tag}>([^<]*)</(?:\\w+:)?${tag}>`))?.[1] ?? null;

async function uno(token: string, f: { drive_id: string; nome: string }): Promise<string> {
  const riga: Record<string, unknown> = { drive_id: f.drive_id, nome: f.nome };
  try {
    const r = await fetch(`https://www.googleapis.com/drive/v3/files/${encodeURIComponent(f.drive_id)}?alt=media&supportsAllDrives=true`, { headers: { Authorization: `Bearer ${token}` } });
    if (!r.ok) throw new Error(`Drive ${r.status}`);
    const dati = new Uint8Array(await r.arrayBuffer());
    const c = contenutoP7m(dati);
    riga.lunghezza = c.length; riga.sha256 = hex(await crypto.subtle.digest("SHA-256", c));
    const testa = new TextDecoder().decode(c.subarray(0, 8));
    if (testa.startsWith("%PDF")) {
      riga.contenuto = "pdf";
      if (c.length < 3_000_000) { const pdf = await getDocumentProxy(new Uint8Array(c)); riga.testo = String((await extractText(pdf, { mergePages: true })).text ?? "").replace(/\u0000/g, "").replace(/[\uD800-\uDFFF]/g, ""); }
    } else {
      const s = new TextDecoder().decode(c).replace(/\u0000/g, "").replace(/[\uD800-\uDFFF]/g, "");
      if (/FatturaElettronica/.test(s.slice(0, 600))) {
        riga.contenuto = "fattura xml"; riga.xml = s;
        riga.numero = pr(s, "Numero"); riga.data_doc = pr(s, "Data"); riga.totale = pr(s, "ImportoTotaleDocumento");
        riga.piva_cedente = s.match(/CedentePrestatore>[\s\S]*?<(?:\w+:)?IdCodice>([^<]+)</)?.[1] ?? null;
      } else if (/xbrl/i.test(s.slice(0, 800))) { riga.contenuto = "bilancio xbrl"; riga.testo = s.slice(0, 200000); }
      else { riga.contenuto = "altro"; riga.testo = s.slice(0, 20000); }
    }
  } catch (e) { riga.errore = String((e as Error).message ?? e).slice(0, 300); }
  await db("p7m_estratti?on_conflict=drive_id", { method: "POST", body: JSON.stringify([riga]) }, "resolution=merge-duplicates,return=minimal");
  return riga.errore ? "errore" : String(riga.contenuto);
}
Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const c = await req.json().catch(() => ({}));
    const lista = await db(`p7m_da_estrarre?select=drive_id,nome&order=dimensione.asc&limit=${Math.min(Math.max(Number(c.limite ?? 10), 1), 40)}`);
    const token = await tokenGoogle(); const conteggi: Record<string, number> = {};
    for (let i = 0; i < lista.length; i += 3) {
      if (Date.now() - inizio > BUDGET_MS) break;
      for (const e of await Promise.all(lista.slice(i, i + 3).map((f: { drive_id: string; nome: string }) => uno(token, f)))) conteggi[e] = (conteggi[e] ?? 0) + 1;
    }
    return risposta({ ok: true, in_lista: lista.length, conteggi });
  } catch (e) { return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500); }
});
