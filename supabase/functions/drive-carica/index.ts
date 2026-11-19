// Carica file su Drive con l'account di servizio (19/11/2026, richiesta del titolare: i dati vanno anche su Drive, oltre che nel gestionale).
// Corpo: { "cartella": "<id cartella Drive>", "files": [ { "nome": "...", "tipo": "text/xml", "base64": "..." } ] }
// Autenticazione: header x-chiave uguale a impostazioni.chiave_caricamento (chiave temporanea, vuota quando non serve) oppure a impostazioni.chiave_giro.
// Scrive solo nuovi file nella cartella indicata: non sposta e non cancella nulla. Se un file con lo stesso nome esiste già nella cartella lo salta.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });
async function impostazione(chiave: string): Promise<string | null> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/impostazioni?chiave=eq.${chiave}&select=valore`, { headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}` } });
  const j = await r.json(); return Array.isArray(j) && j.length ? j[0].valore : null;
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
  const f = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." + b64url(JSON.stringify({ iss: sa.client_email, scope: "https://www.googleapis.com/auth/drive", aud: "https://oauth2.googleapis.com/token", iat: ora, exp: ora + 3600 }));
  const pem = (sa.private_key ?? "").replace(/\\n/g, "\n").replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const k = await crypto.subtle.importKey("pkcs8", Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)), { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const s = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", k, new TextEncoder().encode(f)));
  const r = await fetch("https://oauth2.googleapis.com/token", { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" }, body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${f}.${b64url(s)}` }) });
  const j = await r.json(); if (!j.access_token) throw new Error(`Google ha rifiutato la chiave: ${j.error ?? r.status}`); return j.access_token;
}
async function esisteGia(token: string, cartella: string, nome: string): Promise<boolean> {
  const q = `'${cartella}' in parents and name='${nome.replace(/'/g, "\\'")}' and trashed=false`;
  const r = await fetch(`https://www.googleapis.com/drive/v3/files?q=${encodeURIComponent(q)}&fields=files(id)&supportsAllDrives=true&includeItemsFromAllDrives=true`, { headers: { Authorization: `Bearer ${token}` } });
  const j = await r.json().catch(() => ({})); return Array.isArray(j.files) && j.files.length > 0;
}
async function carica(token: string, cartella: string, nome: string, tipo: string, bytes: Uint8Array): Promise<string> {
  const confine = "conf" + crypto.randomUUID().replace(/-/g, "");
  const testa = new TextEncoder().encode(`--${confine}\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${JSON.stringify({ name: nome, parents: [cartella] })}\r\n--${confine}\r\nContent-Type: ${tipo}\r\n\r\n`);
  const coda = new TextEncoder().encode(`\r\n--${confine}--`);
  const corpo = new Uint8Array(testa.length + bytes.length + coda.length); corpo.set(testa, 0); corpo.set(bytes, testa.length); corpo.set(coda, testa.length + bytes.length);
  const r = await fetch("https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&supportsAllDrives=true", { method: "POST", headers: { Authorization: `Bearer ${token}`, "Content-Type": `multipart/related; boundary=${confine}` }, body: corpo });
  const j = await r.json().catch(() => ({})); if (!r.ok) throw new Error(`Drive ${r.status}: ${String(j?.error?.message ?? "").slice(0, 160)}`); return j.id as string;
}
Deno.serve(async (req: Request) => {
  try {
    const c = req.headers.get("x-chiave") ?? "";
    const temp = (await impostazione("chiave_caricamento")) ?? "", giro = (await impostazione("chiave_giro")) ?? "";
    if (!c || !((temp && c === temp) || (giro && c === giro))) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const corpo = await req.json().catch(() => ({}));
    const cartella = String(corpo.cartella ?? ""), files = Array.isArray(corpo.files) ? corpo.files : [];
    if (!/^[A-Za-z0-9_-]{10,}$/.test(cartella) || !files.length) return risposta({ ok: false, errore: "servono cartella e files" }, 400);
    const token = await tokenGoogle(); const esito: Array<{ nome: string; esito: string; id?: string }> = [];
    for (const f of files) {
      const nome = String(f.nome ?? "").replace(/[\\/]/g, "_"); if (!nome) continue;
      try {
        if (await esisteGia(token, cartella, nome)) { esito.push({ nome, esito: "già presente" }); continue; }
        const bin = atob(String(f.base64 ?? "")); const bytes = new Uint8Array(bin.length); for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
        esito.push({ nome, esito: "caricato", id: await carica(token, cartella, nome, String(f.tipo ?? "application/octet-stream"), bytes) });
      } catch (e) { esito.push({ nome, esito: "errore: " + String((e as Error).message ?? e).slice(0, 150) }); }
    }
    return risposta({ ok: true, caricati: esito.filter((x) => x.esito === "caricato").length, esito });
  } catch (e) { return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 300) }, 500); }
});
