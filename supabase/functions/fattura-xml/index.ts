// Lettore di Drive del nuovo gestionale (sola lettura su Drive).
// azioni: verifica | inventario | leggi
// Autenticazione propria: header x-chiave uguale a impostazioni.chiave_giro.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const Q_XML = "(mimeType='text/xml' or mimeType='application/xml') and trashed=false";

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

async function impostazione(chiave: string): Promise<string | null> {
  const righe = await db(`impostazioni?chiave=eq.${encodeURIComponent(chiave)}&select=valore`);
  return righe.length ? righe[0].valore : null;
}

async function salvaImpostazione(chiave: string, valore: string) {
  await db("impostazioni?on_conflict=chiave", { method: "POST", body: JSON.stringify([{ chiave, valore }]) },
    "resolution=merge-duplicates,return=minimal");
}

function b64url(dati: Uint8Array | string): string {
  const bytes = typeof dati === "string" ? new TextEncoder().encode(dati) : dati;
  return encodeBase64(bytes).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

// La chiave puo' arrivare come JSON, JSON tra virgolette, o JSON in base64.
function leggiChiave(grezzo: string): { client_email?: string; private_key?: string } {
  const prove: string[] = [];
  const t = grezzo.trim();
  prove.push(t);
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
    try {
      const j = JSON.parse(p);
      if (j && typeof j === "object") return j;
    } catch { /* prova la forma successiva */ }
  }
  const primo = t.slice(0, 1);
  const forma = primo === "{" ? "inizia con { ma non e' un JSON completo (forse incollata a meta')"
    : /[A-Za-z0-9]/.test(primo) ? "inizia con una lettera o un numero (non con {)"
    : `inizia con il carattere «${primo}»`;
  throw new Error(`chiave Google non leggibile: ${t.length} caratteri, ${forma}, finisce con «${t.slice(-1)}», contiene la parola private_key: ${t.includes("private_key")}`);
}

async function tokenGoogle(): Promise<string> {
  const grezzo = Deno.env.get("GOOGLE_DRIVE_SERVICE_ACCOUNT_JSON");
  if (!grezzo) throw new Error("chiave Google assente: segreto GOOGLE_DRIVE_SERVICE_ACCOUNT_JSON non trovato");
  const sa = leggiChiave(grezzo);
  if (!sa.client_email || !sa.private_key) throw new Error("chiave Google incompleta: mancano client_email o private_key");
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
  if (!r.ok || !j.access_token) throw new Error(`Google ha rifiutato la chiave: ${j.error ?? r.status} ${j.error_description ?? ""}`);
  return j.access_token as string;
}


// Vista ASSO Software di una fattura XML su Drive. Sola lettura.
// Chiamata dal sito con il token dell'utente; l'utente deve essere ammesso.
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
};
const ANON = Deno.env.get("SUPABASE_ANON_KEY") ?? "";

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
  const auth = req.headers.get("authorization") ?? "";
  if (!auth) return new Response("accesso negato", { status: 401, headers: CORS });
  const ammesso = await fetch(`${SUPABASE_URL}/rest/v1/rpc/ammesso`, {
    method: "POST", headers: { apikey: ANON, Authorization: auth, "Content-Type": "application/json" }, body: "{}",
  }).then((r) => r.json()).catch(() => false);
  if (ammesso !== true) return new Response("accesso negato", { status: 401, headers: CORS });

  const driveId = new URL(req.url).searchParams.get("drive_id") ?? "";
  if (!/^[A-Za-z0-9_-]{10,}$/.test(driveId)) return new Response("drive_id non valido", { status: 400, headers: CORS });
  const pos = await db(`documenti_posizioni?drive_id=eq.${driveId}&select=drive_id&limit=1`);
  if (!pos.length) return new Response("file non registrato", { status: 404, headers: CORS });

  try {
    const token = await tokenGoogle();
    const r = await fetch(`https://www.googleapis.com/drive/v3/files/${driveId}?alt=media&supportsAllDrives=true`,
      { headers: { Authorization: `Bearer ${token}` } });
    if (!r.ok) return new Response(`Drive ${r.status}`, { status: 502, headers: CORS });
    return new Response(await r.text(), {
      headers: { ...CORS, "Content-Type": "application/xml; charset=utf-8" },
    });
  } catch (e) {
    return new Response(String((e as Error).message ?? e), { status: 500, headers: CORS });
  }
});
