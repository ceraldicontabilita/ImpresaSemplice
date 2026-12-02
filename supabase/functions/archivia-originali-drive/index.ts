import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const base = Deno.env.get("SUPABASE_URL")!;
const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const admin = { apikey: service, Authorization: `Bearer ${service}` };
const bucket = `${base}/storage/v1/object/archivio-originali`;
const massimo = 25_000_000;

type Originale = {
  documento_id: string; nome_file: string; mime: string | null; tipo: string;
  dimensione: number; sha256: string; drive_ids: string[]; preso_il: string; tentativi: number;
};

async function db<T>(path: string, method = "GET", data?: unknown): Promise<T> {
  const r = await fetch(`${base}/rest/v1/${path}`, {
    method, signal: AbortSignal.timeout(12000),
    headers: { ...admin, "Content-Type": "application/json" },
    body: data === undefined ? undefined : JSON.stringify(data),
  });
  if (!r.ok) throw new Error(`Database: HTTP ${r.status}`);
  const body = await r.text();
  return body ? JSON.parse(body) : undefined as T;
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
    iss: sa.client_email, scope: "https://www.googleapis.com/auth/drive.readonly",
    aud: "https://oauth2.googleapis.com/token", iat: ora, exp: ora + 3600 }));
  const pem = (sa.private_key ?? "").replace(/\\n/g, "\n").replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const chiave = await crypto.subtle.importKey("pkcs8", Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const firma = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", chiave, new TextEncoder().encode(daFirmare)));
  const r = await fetch("https://oauth2.googleapis.com/token", { method: "POST", signal: AbortSignal.timeout(12000),
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${daFirmare}.${b64url(firma)}` }) });
  const j = await r.json();
  if (!j.access_token) throw new Error(`Google ha rifiutato la chiave: ${j.error ?? r.status}`);
  return j.access_token;
}

async function sha256(bytes: Uint8Array<ArrayBuffer>): Promise<string> {
  const buffer = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(buffer), b => b.toString(16).padStart(2, "0")).join("");
}

function destinazione(d: Originale) {
  const formati = new Map<string, string>([
    ["pdf", "application/pdf"], ["xml", "application/xml"], ["p7m", "application/octet-stream"],
    ["jpg", "image/jpeg"], ["jpeg", "image/jpeg"], ["png", "image/png"], ["webp", "image/webp"],
    ["txt", "text/plain"], ["csv", "text/csv"], ["zip", "application/zip"],
    ["docx", "application/vnd.openxmlformats-officedocument.wordprocessingml.document"],
    ["xlsx", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"],
  ]);
  const suffisso = d.nome_file?.match(/\.([a-z0-9]+)$/i)?.[1]?.toLowerCase();
  const daMime = [...formati].find(([, tipo]) => tipo === d.mime && tipo !== "application/octet-stream")?.[0];
  const ext = suffisso && formati.has(suffisso) ? suffisso : daMime ??
    (suffisso === "xls" || suffisso === "eml" ? suffisso : "bin");
  const categoria = d.tipo === "fattura_xml" ? "fatture" :
    d.tipo === "corrispettivo_xml" ? "corrispettivi" : "altri";
  return { percorso: `${categoria}/${d.sha256}.${ext}`, tipo: formati.get(ext) ?? "application/octet-stream" };
}

async function daDrive(d: Originale, token: string) {
  let motivo = "Nessuna posizione Drive disponibile";
  let ripetere = false;
  for (const id of d.drive_ids) {
    try {
      const url = `https://www.googleapis.com/drive/v3/files/${encodeURIComponent(id)}?alt=media&supportsAllDrives=true`;
      const r = await fetch(url, { headers: { Authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(12000) });
      if (!r.ok) {
        await r.body?.cancel();
        motivo = `Drive: HTTP ${r.status}`;
        if (r.status === 401 || r.status === 429 || r.status >= 500) ripetere = true;
        continue;
      }
      const bytes = new Uint8Array(await r.arrayBuffer());
      if (bytes.length !== d.dimensione || await sha256(bytes) !== d.sha256) {
        motivo = "L’originale non coincide con dimensione o impronta registrata";
        continue;
      }
      return { bytes, id, motivo: null, ripetere: false };
    } catch {
      motivo = "Download Drive interrotto";
      ripetere = true;
    }
  }
  return { bytes: null, id: null, motivo, ripetere };
}

async function verificaStorage(percorso: string, d: Originale) {
  const r = await fetch(`${bucket}/${percorso}`, { headers: admin, signal: AbortSignal.timeout(18000) });
  if (!r.ok) { await r.body?.cancel(); return false; }
  const bytes = new Uint8Array(await r.arrayBuffer());
  return bytes.length === d.dimensione && await sha256(bytes) === d.sha256;
}

async function carica(percorso: string, tipo: string, nome: string, bytes: Uint8Array<ArrayBuffer>) {
  const form = new FormData();
  form.append("metadata", JSON.stringify({ nome }));
  form.append("cacheControl", "0");
  form.append("file", new Blob([bytes], { type: tipo }), "originale");
  const r = await fetch(`${bucket}/${percorso}`, {
    method: "POST", headers: { ...admin, "x-upsert": "false" }, body: form, signal: AbortSignal.timeout(20000),
  });
  if (r.ok) { await r.body?.cancel(); return; }
  const errore = await r.json().catch(() => ({}));
  if (r.status === 409 || String(errore.statusCode) === "409" || errore.code === "ResourceAlreadyExists") return;
  throw new Error(`Scrittura Storage: HTTP ${r.status}`);
}

async function copia(d: Originale, token: string, candidato?: string) {
  let esito: Record<string, unknown>;
  try {
    if (!/^[0-9a-f]{64}$/.test(d.sha256) || d.dimensione <= 0 || d.dimensione > massimo) {
      esito = { stato: "da_verificare", motivo: "Impronta o dimensione fuori dal perimetro di copia" };
    } else {
      const { percorso, tipo } = destinazione(d);
      if (candidato && new RegExp(`^(altri|fatture|corrispettivi)/${d.sha256}\\.[a-z0-9]{2,5}import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const base = Deno.env.get("SUPABASE_URL")!;
const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const admin = { apikey: service, Authorization: `Bearer ${service}` };
const bucket = `${base}/storage/v1/object/archivio-originali`;
const massimo = 25_000_000;

type Originale = {
  documento_id: string; nome_file: string; mime: string | null; tipo: string;
  dimensione: number; sha256: string; drive_ids: string[]; preso_il: string; tentativi: number;
};

async function db<T>(path: string, method = "GET", data?: unknown): Promise<T> {
  const r = await fetch(`${base}/rest/v1/${path}`, {
    method, signal: AbortSignal.timeout(12000),
    headers: { ...admin, "Content-Type": "application/json" },
    body: data === undefined ? undefined : JSON.stringify(data),
  });
  if (!r.ok) throw new Error(`Database: HTTP ${r.status}`);
  const body = await r.text();
  return body ? JSON.parse(body) : undefined as T;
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
    iss: sa.client_email, scope: "https://www.googleapis.com/auth/drive.readonly",
    aud: "https://oauth2.googleapis.com/token", iat: ora, exp: ora + 3600 }));
  const pem = (sa.private_key ?? "").replace(/\\n/g, "\n").replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const chiave = await crypto.subtle.importKey("pkcs8", Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const firma = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", chiave, new TextEncoder().encode(daFirmare)));
  const r = await fetch("https://oauth2.googleapis.com/token", { method: "POST", signal: AbortSignal.timeout(12000),
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${daFirmare}.${b64url(firma)}` }) });
  const j = await r.json();
  if (!j.access_token) throw new Error(`Google ha rifiutato la chiave: ${j.error ?? r.status}`);
  return j.access_token;
}

async function sha256(bytes: Uint8Array<ArrayBuffer>): Promise<string> {
  const buffer = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(buffer), b => b.toString(16).padStart(2, "0")).join("");
}

function destinazione(d: Originale) {
  const formati = new Map<string, string>([
    ["pdf", "application/pdf"], ["xml", "application/xml"], ["p7m", "application/octet-stream"],
    ["jpg", "image/jpeg"], ["jpeg", "image/jpeg"], ["png", "image/png"], ["webp", "image/webp"],
    ["txt", "text/plain"], ["csv", "text/csv"], ["zip", "application/zip"],
    ["docx", "application/vnd.openxmlformats-officedocument.wordprocessingml.document"],
    ["xlsx", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"],
  ]);
  const suffisso = d.nome_file?.match(/\.([a-z0-9]+)$/i)?.[1]?.toLowerCase();
  const daMime = [...formati].find(([, tipo]) => tipo === d.mime && tipo !== "application/octet-stream")?.[0];
  const ext = suffisso && formati.has(suffisso) ? suffisso : daMime ??
    (suffisso === "xls" || suffisso === "eml" ? suffisso : "bin");
  const categoria = d.tipo === "fattura_xml" ? "fatture" :
    d.tipo === "corrispettivo_xml" ? "corrispettivi" : "altri";
  return { percorso: `${categoria}/${d.sha256}.${ext}`, tipo: formati.get(ext) ?? "application/octet-stream" };
}

async function daDrive(d: Originale, token: string) {
  let motivo = "Nessuna posizione Drive disponibile";
  let ripetere = false;
  for (const id of d.drive_ids) {
    try {
      const url = `https://www.googleapis.com/drive/v3/files/${encodeURIComponent(id)}?alt=media&supportsAllDrives=true`;
      const r = await fetch(url, { headers: { Authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(12000) });
      if (!r.ok) {
        await r.body?.cancel();
        motivo = `Drive: HTTP ${r.status}`;
        if (r.status === 401 || r.status === 429 || r.status >= 500) ripetere = true;
        continue;
      }
      const bytes = new Uint8Array(await r.arrayBuffer());
      if (bytes.length !== d.dimensione || await sha256(bytes) !== d.sha256) {
        motivo = "L’originale non coincide con dimensione o impronta registrata";
        continue;
      }
      return { bytes, id, motivo: null, ripetere: false };
    } catch {
      motivo = "Download Drive interrotto";
      ripetere = true;
    }
  }
  return { bytes: null, id: null, motivo, ripetere };
}

async function verificaStorage(percorso: string, d: Originale) {
  const r = await fetch(`${bucket}/${percorso}`, { headers: admin, signal: AbortSignal.timeout(18000) });
  if (!r.ok) { await r.body?.cancel(); return false; }
  const bytes = new Uint8Array(await r.arrayBuffer());
  return bytes.length === d.dimensione && await sha256(bytes) === d.sha256;
}

async function carica(percorso: string, tipo: string, nome: string, bytes: Uint8Array<ArrayBuffer>) {
  const form = new FormData();
  form.append("metadata", JSON.stringify({ nome }));
  form.append("cacheControl", "0");
  form.append("file", new Blob([bytes], { type: tipo }), "originale");
  const r = await fetch(`${bucket}/${percorso}`, {
    method: "POST", headers: { ...admin, "x-upsert": "false" }, body: form, signal: AbortSignal.timeout(20000),
  });
  if (r.ok) { await r.body?.cancel(); return; }
  const errore = await r.json().catch(() => ({}));
  if (r.status === 409 || String(errore.statusCode) === "409" || errore.code === "ResourceAlreadyExists") return;
  throw new Error(`Scrittura Storage: HTTP ${r.status}`);
}

async function copia(d: Originale, token: string, candidato?: string) {
  let esito: Record<string, unknown>;
  try {
    if (!/^[0-9a-f]{64}$/.test(d.sha256) || d.dimensione <= 0 || d.dimensione > massimo) {
      esito = { stato: "da_verificare", motivo: "Impronta o dimensione fuori dal perimetro di copia" };
    } else {
).test(candidato)
          && await verificaStorage(candidato, d)) {
        esito = { stato: "verificato", percorso: candidato, motivo: null, verificato_il: new Date().toISOString() };
      } else {
        const origine = await daDrive(d, token);
        if (!origine.bytes) {
          esito = {
            stato: origine.ripetere && d.tentativi < 5 ? "attesa" : "da_verificare",
            motivo: origine.motivo,
          };
          if (await verificaStorage(percorso, d)) {
            esito = { stato: "verificato", percorso, motivo: null, verificato_il: new Date().toISOString() };
          }
        } else {
          await carica(percorso, tipo, d.nome_file, origine.bytes);
          if (!await verificaStorage(percorso, d)) throw new Error("Verifica Storage: dimensione o impronta diversa");
          esito = { stato: "verificato", percorso, motivo: null, drive_id_verificato: origine.id, verificato_il: new Date().toISOString() };
        }
      }
    }
  } catch (e) {
    esito = { stato: d.tentativi < 5 ? "attesa" : "da_verificare", motivo: (e as Error).message.slice(0, 160) };
  }
  const params = new URLSearchParams({ documento_id: `eq.${d.documento_id}`, preso_il: `eq.${d.preso_il}`, stato: "eq.prenotato" });
  await db(`documenti_originali_storage?${params}`, "PATCH", {
    ...esito, preso_il: null, riprova_il: new Date(Date.now() + 120000).toISOString(),
  });
  return esito.stato as string;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return Response.json({ errore: "usare POST" }, { status: 405 });
  if (!req.headers.has("x-chiave")) return Response.json({ errore: "accesso non consentito" }, { status: 403 });
  try {
    const righe = await db<Array<{ valore: string }>>("impostazioni?chiave=eq.chiave_giro&select=valore");
    const attesa = righe[0]?.valore;
    if (!attesa || req.headers.get("x-chiave") !== attesa) {
      return Response.json({ errore: "accesso non consentito" }, { status: 403 });
    }
    const body = await req.json().catch(() => ({}));
    const limite = Math.max(1, Math.min(48, Math.trunc(Number(body.limite) || 24)));
    const token = await tokenGoogle();
    const righeDaCopiare = await db<Originale[]>("rpc/originali_storage_prendi", "POST", { p_limite: limite });
    const pp = new Map<string, string>();
    if (righeDaCopiare.length) {
      const ids = righeDaCopiare.map(r => r.documento_id).join(",");
      const candidati = await db<Array<{documento_id: string; percorso: string}>>(
        `documenti_originali_storage?select=documento_id,percorso&documento_id=in.(${ids})&percorso=not.is.null`
      );
      for (const r of candidati) pp.set(r.documento_id, r.percorso);
    }
    const conteggi: Record<string, number> = {};
    for (let i = 0; i < righeDaCopiare.length; i += 6) {
      const gruppo = righeDaCopiare.slice(i, i + 6);
      const stati = await Promise.allSettled(gruppo.map(r => copia(r, token, pp.get(r.documento_id))));
      for (const r of stati) {
        const stato = r.status === "fulfilled" ? r.value : "esito_da_salvare";
        conteggi[stato] = (conteggi[stato] ?? 0) + 1;
      }
    }
    return Response.json({ ok: true, prenotati: righeDaCopiare.length, conteggi });
  } catch (e) {
    return Response.json({ errore: (e as Error).message.slice(0, 160) }, { status: 503 });
  }
});
