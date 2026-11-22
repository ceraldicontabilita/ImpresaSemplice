// Legge e-mail (.eml), fogli di calcolo (.xlsx, .xls, .xlsm, .csv), documenti Word (.docx) e file di testo (.txt) elencati in altri_da_leggere
// e li salva come documenti (testo + posizione). Sola lettura su Drive. Autenticazione: header x-chiave uguale a impostazioni.chiave_giro. Corpo: { limite, salta }.
// I file si leggono uno dopo l'altro; per i fogli grandi si usa una chiamata per file (limite 1, salta = posizione in coda).
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";
import * as XLSX from "npm:xlsx@0.18.5";
import { unzipSync } from "npm:fflate@0.8.3";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUDGET_MS = 40_000;
const MAX_TESTO = 300_000;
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
const pulisci = (s: string) => s.replace(/\u0000/g, "").replace(/[\uD800-\uDFFF]/g, "");
const dec = (b: Uint8Array, cs?: string) => { try { return new TextDecoder(cs || "utf-8").decode(b); } catch { return new TextDecoder().decode(b); } };

// ── e-mail ──
function parteHeader(h: string): Record<string, string> {
  const out: Record<string, string> = {}; let ult = "";
  for (const riga of h.split(/\r?\n/)) {
    if (/^[ \t]/.test(riga) && ult) out[ult] += " " + riga.trim();
    else { const m = riga.match(/^([A-Za-z0-9-]+):\s*(.*)$/); if (m) { ult = m[1].toLowerCase(); out[ult] = m[2]; } }
  }
  return out;
}
function mime2047(s: string): string {
  return s.replace(/=\?([^?]+)\?([bBqQ])\?([^?]*)\?=/g, (_m, cs, enc, t) => {
    try {
      if (enc.toLowerCase() === "b") return dec(Uint8Array.from(atob(t), (c) => c.charCodeAt(0)), cs);
      const bytes = t.replace(/_/g, " ").replace(/=([0-9A-Fa-f]{2})/g, (_x: string, h: string) => String.fromCharCode(parseInt(h, 16)));
      return dec(Uint8Array.from(bytes, (c: string) => c.charCodeAt(0)), cs);
    } catch { return t; }
  });
}
function corpoDecodificato(corpo: string, enc: string, cs?: string): string {
  const e = (enc || "").toLowerCase();
  if (e.includes("base64")) { try { return dec(Uint8Array.from(atob(corpo.replace(/\s+/g, "")), (c) => c.charCodeAt(0)), cs); } catch { return corpo; } }
  if (e.includes("quoted")) {
    const s = corpo.replace(/=\r?\n/g, "").replace(/=([0-9A-Fa-f]{2})/g, (_x, h) => String.fromCharCode(parseInt(h, 16)));
    return dec(Uint8Array.from(s, (c) => c.charCodeAt(0) & 0xff), cs);
  }
  return corpo;
}
const senzaHtml = (h: string) => h.replace(/<(style|script)[\s\S]*?<\/\1>/gi, " ").replace(/<br\s*\/?>|<\/p>|<\/div>|<\/tr>/gi, "\n").replace(/<[^>]+>/g, " ").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/[ \t]+/g, " ");
function leggiParte(raw: string, testi: string[], allegati: string[], livello = 0) {
  const sep = raw.search(/\r?\n\r?\n/);
  const h = parteHeader(sep < 0 ? raw : raw.slice(0, sep)); const corpo = sep < 0 ? "" : raw.slice(sep).replace(/^\r?\n\r?\n/, "");
  const ct = h["content-type"] ?? "text/plain"; const cs = ct.match(/charset="?([^";\s]+)/i)?.[1];
  const nome = (h["content-disposition"]?.match(/filename\*?="?([^";]+)/i)?.[1] ?? ct.match(/name\*?="?([^";]+)/i)?.[1]);
  const bound = ct.match(/boundary="?([^";]+)"?/i)?.[1];
  if (/multipart\//i.test(ct) && bound && livello < 5) {
    for (const p of corpo.split("--" + bound).slice(1)) { if (p.startsWith("--")) break; leggiParte(p.replace(/^\r?\n/, ""), testi, allegati, livello + 1); }
  } else if (nome && !/^text\/(plain|html)/i.test(ct)) allegati.push(mime2047(nome));
  else if (/^text\/plain/i.test(ct)) testi.push(corpoDecodificato(corpo, h["content-transfer-encoding"] ?? "", cs));
  else if (/^text\/html/i.test(ct)) testi.push(senzaHtml(corpoDecodificato(corpo, h["content-transfer-encoding"] ?? "", cs)));
  else if (/message\/rfc822/i.test(ct) && livello < 5) { testi.push("--- messaggio allegato ---"); leggiParte(corpo, testi, allegati, livello + 1); }
  else if (nome) allegati.push(mime2047(nome));
}
function leggiEml(bytes: Uint8Array): string {
  const raw = new TextDecoder("latin1").decode(bytes);
  const sep = raw.search(/\r?\n\r?\n/); const h = parteHeader(sep < 0 ? raw : raw.slice(0, sep));
  const testi: string[] = []; const allegati: string[] = []; leggiParte(raw, testi, allegati);
  const intest = ["from", "to", "cc", "date", "subject"].filter((k) => h[k]).map((k) => `${k.toUpperCase()}: ${mime2047(h[k])}`).join("\n");
  return `${intest}\n${allegati.length ? "ALLEGATI: " + allegati.join("; ") + "\n" : ""}\n${testi.join("\n\n").replace(/\n{3,}/g, "\n\n")}`;
}

// ── documenti Word (.docx) ──
function leggiDocx(bytes: Uint8Array): string {
  const z = unzipSync(bytes, { filter: (f) => f.name === "word/document.xml" || /^word\/(header|footer)\d*\.xml$/.test(f.name) });
  const parti: string[] = [];
  for (const [nome, dati] of Object.entries(z)) {
    const x = new TextDecoder().decode(dati);
    const t = x.replace(/<w:tab\/>/g, "\t").replace(/<\/w:p>/g, "\n").replace(/<w:br\/>/g, "\n").replace(/<[^>]+>/g, "")
      .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&apos;/g, "'");
    parti.push(nome === "word/document.xml" ? t : `[${nome.replace("word/", "")}] ${t}`);
  }
  return parti.join("\n").replace(/\n{3,}/g, "\n\n");
}

// ── fogli di calcolo ──
function leggiExcel(bytes: Uint8Array): string {
  // sheetRows limita le righe lette per foglio: i fogli molto grandi superano le risorse della funzione
  const wb = XLSX.read(bytes, { type: "array", cellDates: true, sheetRows: 1500, cellStyles: false, cellFormula: false, cellHTML: false, bookVBA: false });
  const out: string[] = [];
  for (const nome of wb.SheetNames) {
    const ws = wb.Sheets[nome]; const ref = ws["!ref"] ?? "";
    const csv = XLSX.utils.sheet_to_csv(ws, { blankrows: false });
    out.push(`## FOGLIO «${nome}» (${ref})\n${csv}`);
    if (out.join("\n").length > MAX_TESTO) break;
  }
  return out.join("\n\n");
}

async function uno(token: string, f: { drive_id: string; nome: string; tipo: string }): Promise<string> {
  const errore = async (m: string) => {
    const g = await db(`altri_errori?drive_id=eq.${encodeURIComponent(f.drive_id)}&select=tentativi`);
    await db("altri_errori?on_conflict=drive_id", { method: "POST", body: JSON.stringify([{ drive_id: f.drive_id, tentativi: (g[0]?.tentativi ?? 0) + 1, errore: m.slice(0, 300), aggiornato_il: new Date().toISOString() }]) }, "resolution=merge-duplicates,return=minimal");
    return "errore";
  };
  try {
    const r = await fetch(`https://www.googleapis.com/drive/v3/files/${encodeURIComponent(f.drive_id)}?alt=media&supportsAllDrives=true`, { headers: { Authorization: `Bearer ${token}` } });
    if (!r.ok) return await errore(`Drive ${r.status}`);
    const bytes = new Uint8Array(await r.arrayBuffer());
    const sha = hex(await crypto.subtle.digest("SHA-256", bytes));
    let testo = "";
    if (f.tipo === "eml") testo = leggiEml(bytes);
    else if (f.tipo === "csv" || f.tipo === "txt") testo = dec(bytes);
    else if (f.tipo === "docx") testo = leggiDocx(bytes);
    else testo = leggiExcel(bytes);
    testo = pulisci(testo).slice(0, MAX_TESTO);
    const mime = f.tipo === "eml" ? "message/rfc822" : f.tipo === "csv" ? "text/csv" : f.tipo === "txt" ? "text/plain" : f.tipo === "docx" ? "application/vnd.openxmlformats-officedocument.wordprocessingml.document" : "application/vnd.ms-excel";
    const esiste = await db(`documenti?sha256=eq.${sha}&select=id`);
    let id: string;
    if (esiste.length) id = esiste[0].id;
    else {
      const ins = await db("documenti", { method: "POST", body: JSON.stringify([{ sha256: sha, tipo: "da_classificare", nome_file: f.nome, mime, dimensione: bytes.length, letto_il: new Date().toISOString(),
        esito_lettura: "conservato", motivo: testo.trim() ? "conservato con testo e riferimenti: tipo da riconoscere" : "conservato senza testo" }]) }, "return=representation");
      id = ins[0].id;
      if (testo.trim()) await db("documenti_testo?on_conflict=documento_id", { method: "POST", body: JSON.stringify([{ documento_id: id, testo }]) }, "resolution=ignore-duplicates,return=minimal");
    }
    const pad = await db(`drive_inventario?drive_id=eq.${encodeURIComponent(f.drive_id)}&select=parent_id`);
    await db("documenti_posizioni?on_conflict=drive_id", { method: "POST", body: JSON.stringify([{ documento_id: id, drive_id: f.drive_id, percorso: pad[0]?.parent_id ?? null }]) }, "resolution=ignore-duplicates,return=minimal");
    return esiste.length ? "gia_presente" : "letto";
  } catch (e) { return await errore(String((e as Error).message ?? e)); }
}
Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const c = await req.json().catch(() => ({}));
    const salta = Math.max(Number(c.salta ?? 0), 0);
    const lista = await db(`altri_da_leggere?select=drive_id,nome,tipo&order=dimensione.asc,drive_id.asc&limit=${Math.min(Math.max(Number(c.limite ?? 15), 1), 40)}&offset=${salta}`);
    const token = await tokenGoogle(); const conteggi: Record<string, number> = {};
    for (const f of lista as Array<{ drive_id: string; nome: string; tipo: string }>) {
      if (Date.now() - inizio > BUDGET_MS) break;
      const e = await uno(token, f); conteggi[e] = (conteggi[e] ?? 0) + 1;
    }
    return risposta({ ok: true, in_lista: lista.length, conteggi });
  } catch (e) { return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500); }
});
