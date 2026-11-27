// Rilegge gli originali delle fatture ricevute e salva i dati del cedente verificati sull’impronta.
// Coda: vista fornitori_contatti_da_leggere. Autenticazione propria: header x-chiave uguale a impostazioni.chiave_giro.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUDGET_MS = 45_000;

function risposta(obj: unknown, status = 200) {
  return new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });
}

async function db(path: string, init: RequestInit = {}, prefer?: string) {
  const headers: Record<string, string> = {
    apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json",
  };
  if (prefer) headers["Prefer"] = prefer;
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, { ...init, headers });
  const testo = await r.text();
  if (!r.ok) throw new Error(`database ${r.status}: ${testo.slice(0, 300)}`);
  return testo ? JSON.parse(testo) : null;
}

function b64url(dati: Uint8Array | string): string {
  const bytes = typeof dati === "string" ? new TextEncoder().encode(dati) : dati;
  return encodeBase64(bytes).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

// La chiave puo' arrivare come JSON, JSON tra virgolette, o JSON in base64.
function leggiChiave(grezzo: string): { client_email?: string; private_key?: string } {
  const t = grezzo.trim();
  const prove: string[] = [t];
  if ((t.startsWith('"') && t.endsWith('"')) || (t.startsWith("'") && t.endsWith("'"))) {
    prove.push(t.slice(1, -1));
    try { const interno = JSON.parse(t); if (typeof interno === "string") prove.push(interno); } catch { /* non e' una stringa JSON */ }
  }
  if (/^[A-Za-z0-9+/=_\-\s]+$/.test(t)) {
    try {
      const pulito = t.replace(/\s+/g, "").replace(/-/g, "+").replace(/_/g, "/");
      prove.push(new TextDecoder().decode(Uint8Array.from(atob(pulito), (c) => c.charCodeAt(0))));
    } catch { /* non e' base64 */ }
  }
  for (const p of prove) {
    try { const j = JSON.parse(p); if (j && typeof j === "object") return j; } catch { /* prova la forma successiva */ }
  }
  throw new Error("chiave Google non leggibile");
}

async function tokenGoogle(): Promise<string> {
  const grezzo = Deno.env.get("GOOGLE_DRIVE_SERVICE_ACCOUNT_JSON");
  if (!grezzo) throw new Error("chiave Google assente: segreto GOOGLE_DRIVE_SERVICE_ACCOUNT_JSON non trovato");
  const sa = leggiChiave(grezzo);
  if (!sa.client_email || !sa.private_key) throw new Error("chiave Google incompleta");
  const ora = Math.floor(Date.now() / 1000);
  const daFirmare = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." + b64url(JSON.stringify({
    iss: sa.client_email, scope: "https://www.googleapis.com/auth/drive.readonly",
    aud: "https://oauth2.googleapis.com/token", iat: ora, exp: ora + 3600,
  }));
  const pem = sa.private_key.replace(/\\n/g, "\n").replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const chiave = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const firma = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", chiave, new TextEncoder().encode(daFirmare)));
  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${daFirmare}.${b64url(firma)}` }),
  });
  const j = await r.json();
  if (!r.ok || !j.access_token) throw new Error(`Google ha rifiutato la chiave: ${j.error ?? r.status}`);
  return j.access_token as string;
}


type Nodo = { tag: number; inizio: number; fine: number; prossimo: number };
function leggiNodo(bytes: Uint8Array, offset: number, profondita = 0): Nodo {
  if (profondita > 24 || offset + 2 > bytes.length) throw new Error("CMS troncato");
  const tag = bytes[offset++];
  if ((tag & 31) === 31) {
    while ((bytes[offset++] & 128) !== 0) {
      if (offset >= bytes.length) throw new Error("tag CMS incompleto");
    }
  }
  if (offset >= bytes.length) throw new Error("lunghezza CMS assente");
  let lunghezza = bytes[offset++];
  const inizioLunghezza = offset;
  if (lunghezza === 128) {
    if (!(tag & 32)) throw new Error("lunghezza CMS indefinita");
    const inizio = offset;
    while (offset + 1 < bytes.length && (bytes[offset] !== 0 || bytes[offset + 1] !== 0)) {
      offset = leggiNodo(bytes, offset, profondita + 1).prossimo;
    }
    if (offset + 1 >= bytes.length) throw new Error("CMS senza terminatore");
    return { tag, inizio, fine: offset, prossimo: offset + 2 };
  }
  if (lunghezza > 128) {
    const ottetti = lunghezza - 128;
    if (ottetti > 4 || inizioLunghezza + ottetti > bytes.length) throw new Error("lunghezza CMS non valida");
    lunghezza = 0;
    for (let i = 0; i < ottetti; i++) lunghezza = lunghezza * 256 + bytes[offset++];
  }
  const fine = offset + lunghezza;
  if (fine > bytes.length) throw new Error("CMS troncato");
  return { tag, inizio: offset, fine, prossimo: fine };
}
function nodiFigli(bytes: Uint8Array, nodo: Nodo): Nodo[] {
  const figli: Nodo[] = [];
  for (let posizione = nodo.inizio; posizione < nodo.fine;) {
    const figlio = leggiNodo(bytes, posizione);
    if (figlio.prossimo > nodo.fine || figli.length >= 32) throw new Error("struttura CMS non valida");
    figli.push(figlio);
    posizione = figlio.prossimo;
  }
  return figli;
}
function estraiP7m(bytes: Uint8Array): Uint8Array | null {
  if (bytes.length > 10_000_000) return null;
  try {
    if (bytes[0] !== 0x30) {
      const base64 = new TextDecoder().decode(bytes).replace(/-----[^-]+-----|\s+/g, "");
      if (!base64.startsWith("MI")) return null;
      bytes = Uint8Array.from(atob(base64), (c) => c.charCodeAt(0));
    }
    const [id, corpo] = nodiFigli(bytes, leggiNodo(bytes, 0));
    const oid = [...bytes.subarray(id.inizio, id.fine)].map((b) => b.toString(16).padStart(2, "0")).join("");
    if (oid !== "2a864886f70d010702") return null;
    const [firmato] = nodiFigli(bytes, corpo);
    const [, , contenuto] = nodiFigli(bytes, firmato);
    const [, esplicito] = nodiFigli(bytes, contenuto);
    const [octet] = nodiFigli(bytes, esplicito);
    const parti: Uint8Array[] = [];
    function leggiOttetti(nodo: Nodo, profondita = 0) {
      if (profondita > 20) throw new Error("contenuto CMS annidato");
      if (nodo.tag === 4) parti.push(bytes.subarray(nodo.inizio, nodo.fine));
      else if (nodo.tag === 36) {
        for (const figlio of nodiFigli(bytes, nodo)) leggiOttetti(figlio, profondita + 1);
      } else throw new Error("contenuto CMS non valido");
    }
    leggiOttetti(octet);
    const xml = new Uint8Array(parti.reduce((somma, parte) => somma + parte.length, 0));
    let offset = 0;
    for (const parte of parti) { xml.set(parte, offset); offset += parte.length; }
    return xml;
  } catch { return null; }
}
async function impronta(bytes: Uint8Array): Promise<string> {
  const hash = new Uint8Array(await crypto.subtle.digest("SHA-256", Uint8Array.from(bytes)));
  return [...hash].map((b) => b.toString(16).padStart(2, "0")).join("");
}

type Fattura = { documento_id: string; soggetto_id: string; drive_ids: string[]; sha256: string };

async function segna(f: Fattura, esito: string) {
  await db("fornitori_contatti_letti?on_conflict=documento_id", {
    method: "POST", body: JSON.stringify([{ documento_id: f.documento_id, soggetto_id: f.soggetto_id, esito }]),
  }, "resolution=ignore-duplicates,return=minimal");
  const senzaDati = esito === "letto_p7m" ? "" : "&dati_cedente=is.null";
  await db("fornitori_contatti_letti?documento_id=eq." + f.documento_id + senzaDati, {
    method: "PATCH", body: JSON.stringify({ esito_rilettura: esito, riletto_il: new Date().toISOString() }),
  });
}

async function leggiUno(token: string, f: Fattura): Promise<string> {
  let problema = "originale_non_disponibile";
  let riprovare = false;
  for (const id of f.drive_ids) {
    try {
      const r = await fetch("https://www.googleapis.com/drive/v3/files/" + encodeURIComponent(id) + "?alt=media&supportsAllDrives=true", {
        headers: { Authorization: "Bearer " + token }, signal: AbortSignal.timeout(11_000),
      });
      if (!r.ok) {
        problema = "drive_" + r.status;
        riprovare ||= r.status === 429 || r.status >= 500;
        continue;
      }
      const bytes = new Uint8Array(await r.arrayBuffer());
      const firmato = await impronta(bytes) !== f.sha256;
      const xml = firmato ? estraiP7m(bytes) : bytes;
      if (!xml || firmato && await impronta(xml) !== f.sha256) {
        problema = "originale_non_corrispondente";
        continue;
      }
      const esito = await db("rpc/fornitore_contatti_da_xml", { method: "POST", body: JSON.stringify({ p_base64: encodeBase64(xml) }) });
      if (esito?.soggetto_id === f.soggetto_id) {
        if (firmato) await segna(f, "letto_p7m");
        return firmato ? "letto_p7m" : "letto";
      }
      problema = String(esito?.esito ?? "cedente_non_letto");
    } catch { riprovare = true; }
  }
  if (riprovare) return "da_riprovare";
  await segna(f, problema);
  return problema;
}

Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await db("impostazioni?chiave=eq.chiave_giro&select=valore");
    if (!attesa.length || req.headers.get("x-chiave") !== attesa[0].valore) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const corpo = await req.json().catch(() => ({}));
    const limite = Math.min(Math.max(Math.trunc(Number(corpo.limite)) || 40, 1), 160);
    const prefisso = String(corpo.prefisso ?? "");
    const filtro = /^[0-9a-f]$/.test(prefisso) ? "&sha256=like." + prefisso + "*" : "";
    const coda: Fattura[] = await db(`fornitori_contatti_da_leggere?select=soggetto_id,documento_id,drive_ids,sha256&order=data.desc,documento_id.asc&limit=${limite}${filtro}`);
    if (!coda.length) return risposta({ ok: true, in_coda: 0, fatti: 0 });
    const token = await tokenGoogle();
    const conteggi: Record<string, number> = {};
    let fatti = 0;
    for (let i = 0; i < coda.length; i += 8) {
      if (Date.now() - inizio > BUDGET_MS) break;
      const esiti = await Promise.all(coda.slice(i, i + 8).map((f) => leggiUno(token, f)));
      for (const e of esiti) { conteggi[e] = (conteggi[e] ?? 0) + 1; fatti++; }
    }
    return risposta({ ok: true, in_coda: coda.length, fatti, conteggi });
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500);
  }
});
