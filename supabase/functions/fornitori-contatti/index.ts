// Rilegge da Drive (sola lettura) le fatture XML dei fornitori con telefono, email o IBAN vuoti
// e chiama fornitore_contatti_da_xml, che riempie solo i campi vuoti dell'anagrafica.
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

async function segna(documentoId: string, soggettoId: string, esito: string) {
  await db("fornitori_contatti_letti?on_conflict=documento_id", {
    method: "POST", body: JSON.stringify([{ documento_id: documentoId, soggetto_id: soggettoId, esito }]),
  }, "resolution=ignore-duplicates,return=minimal");
}

async function leggiUno(token: string, f: Record<string, string>): Promise<string> {
  try {
    const r = await fetch(`https://www.googleapis.com/drive/v3/files/${f.drive_id}?alt=media&supportsAllDrives=true`,
      { headers: { Authorization: `Bearer ${token}` } });
    if (!r.ok) { await segna(f.documento_id, f.soggetto_id, `drive_${r.status}`); return `drive_${r.status}`; }
    const bytes = new Uint8Array(await r.arrayBuffer());
    const esito = await db("rpc/fornitore_contatti_da_xml", { method: "POST", body: JSON.stringify({ p_base64: encodeBase64(bytes) }) });
    // se il file su Drive non e' quello registrato (sha diverso) il lettore non segna nulla: lo segno qui per non riprovarlo
    await segna(f.documento_id, f.soggetto_id, String(esito?.esito ?? "letto"));
    return String(esito?.esito ?? "letto");
  } catch (e) {
    const motivo = "errore: " + String((e as Error).message ?? e).slice(0, 120);
    try { await segna(f.documento_id, f.soggetto_id, motivo); } catch { /* si riprova al giro dopo */ }
    return "errore";
  }
}

Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await db("impostazioni?chiave=eq.chiave_giro&select=valore");
    if (!attesa.length || req.headers.get("x-chiave") !== attesa[0].valore) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const corpo = await req.json().catch(() => ({}));
    const limite = Math.min(Math.max(Number(corpo.limite ?? 40), 1), 80);
    const coda = await db(`fornitori_contatti_da_leggere?select=soggetto_id,documento_id,drive_id&order=data.desc&limit=${limite}`);
    const token = await tokenGoogle();
    const conteggi: Record<string, number> = {};
    let fatti = 0;
    for (let i = 0; i < coda.length; i += 4) {
      if (Date.now() - inizio > BUDGET_MS) break;
      const esiti = await Promise.all(coda.slice(i, i + 4).map((f: Record<string, string>) => leggiUno(token, f)));
      for (const e of esiti) { conteggi[e] = (conteggi[e] ?? 0) + 1; fatti++; }
    }
    return risposta({ ok: true, in_coda: coda.length, fatti, conteggi });
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500);
  }
});
