// Porta le immagini del ricettario dal Drive (solo lettura, non si sposta né si cancella nulla) in un contenitore pubblico di Supabase,
// ridotte a 640 px, e le collega alle ricette per nome esatto (ricette_immagini_collega).
// {azione:"importa", cartella, limite} → ripetere finché «rimaste» = 0. Chiamata protetta dalla stessa chiave interna di drive-ordina.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";
import { Image } from "https://deno.land/x/imagescript@1.3.0/mod.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUDGET_MS = 45_000;
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });
async function db(path: string, init: RequestInit = {}, prefer?: string) {
  const headers: Record<string, string> = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" };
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
  const r = await fetch("https://oauth2.googleapis.com/token", { method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${daFirmare}.${b64url(firma)}` }) });
  const j = await r.json();
  if (!j.access_token) throw new Error(`Google ha rifiutato la chiave: ${j.error ?? r.status}`);
  return j.access_token;
}

async function drive(token: string, path: string, init: RequestInit = {}) {
  const r = await fetch(`https://www.googleapis.com/drive/v3/${path}`, { ...init, headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" } });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(`Drive ${r.status}: ${String(j?.error?.message ?? "").slice(0, 200)}`);
  return j;
}


async function importa(inizio: number, cartella: string, limite: number) {
  const token = await tokenGoogle();
  const gia = new Set((await db("ricette_immagini?select=drive_id&url=not.is.null&limit=2000")).map((x: { drive_id: string }) => x.drive_id));
  const da: { id: string; name: string }[] = []; let pageToken: string | undefined;
  do {
    const p = new URLSearchParams({ q: `'${cartella}' in parents and trashed=false and mimeType contains 'image/'`, pageSize: "200", fields: "nextPageToken,files(id,name)", supportsAllDrives: "true", includeItemsFromAllDrives: "true" });
    if (pageToken) p.set("pageToken", pageToken);
    const j = await drive(token, `files?${p}`);
    for (const f of j.files ?? []) if (!gia.has(f.id)) da.push(f);
    pageToken = j.nextPageToken;
  } while (pageToken);
  let fatte = 0, errori = 0; const messaggi: string[] = [];
  for (const f of da.slice(0, limite)) {
    if (Date.now() - inizio > BUDGET_MS) break;
    try {
      const r = await fetch(`https://www.googleapis.com/drive/v3/files/${f.id}?alt=media&supportsAllDrives=true`, { headers: { Authorization: `Bearer ${token}` } });
      if (!r.ok) throw new Error("download " + r.status);
      const img = await Image.decode(new Uint8Array(await r.arrayBuffer()));
      const k = 640 / Math.max(img.width, img.height);
      const png = await (k < 1 ? img.resize(Math.round(img.width * k), Math.round(img.height * k)) : img).encode(3);
      const up = await fetch(`${SUPABASE_URL}/storage/v1/object/ricette/${f.id}.png`, { method: "POST", headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "image/png", "x-upsert": "true" }, body: png });
      if (!up.ok) throw new Error("storage " + up.status + " " + (await up.text()).slice(0, 120));
      await db("ricette_immagini?on_conflict=drive_id", { method: "POST", body: JSON.stringify([{ drive_id: f.id, nome_file: f.name, url: `${SUPABASE_URL}/storage/v1/object/public/ricette/${f.id}.png`, importata_il: new Date().toISOString(), errore: null }]) }, "resolution=merge-duplicates,return=minimal");
      fatte++;
    } catch (e) {
      errori++; const m = String((e as Error).message ?? e).slice(0, 200); if (messaggi.length < 3) messaggi.push(f.name + ": " + m);
      await db("ricette_immagini?on_conflict=drive_id", { method: "POST", body: JSON.stringify([{ drive_id: f.id, nome_file: f.name, errore: m }]) }, "resolution=merge-duplicates,return=minimal").catch(() => {});
    }
  }
  return { ok: true, in_cartella: da.length + gia.size, importate_ora: fatte, errori, rimaste: Math.max(da.length - fatte - errori, 0), messaggi };
}

// Foto del menu: già a 640 px sul vecchio sito, si copiano così come sono (nessun ridimensionamento).
async function menuFoto(inizio: number, limite: number) {
  const righe = await db(`menu_foto_origine?importata_il=is.null&select=prodotto_id,url&order=prodotto_id&limit=${limite}`);
  let fatte = 0, errori = 0; const messaggi: string[] = [];
  for (const f of righe) {
    if (Date.now() - inizio > BUDGET_MS) break;
    try {
      const r = await fetch(f.url);
      if (!r.ok) throw new Error("download " + r.status);
      const tipo = (r.headers.get("content-type") ?? "image/webp").split(";")[0];
      if (!/^image\/(webp|png|jpeg)$/.test(tipo)) throw new Error("tipo " + tipo);
      const estensione = tipo === "image/png" ? "png" : tipo === "image/jpeg" ? "jpg" : "webp";
      const dati = new Uint8Array(await r.arrayBuffer());
      const percorso = `menu/${f.prodotto_id}.${estensione}`;
      const up = await fetch(`${SUPABASE_URL}/storage/v1/object/ricette/${percorso}`, { method: "POST", headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": tipo, "x-upsert": "true" }, body: dati });
      if (!up.ok) throw new Error("storage " + up.status + " " + (await up.text()).slice(0, 120));
      const pubblico = `${SUPABASE_URL}/storage/v1/object/public/ricette/${percorso}`;
      await db(`prodotti?id=eq.${f.prodotto_id}&or=(foto_url.is.null,foto_url.eq.)`, { method: "PATCH", body: JSON.stringify({ foto_url: pubblico }) }, "return=minimal");
      await db(`menu_foto_origine?prodotto_id=eq.${f.prodotto_id}`, { method: "PATCH", body: JSON.stringify({ importata_il: new Date().toISOString(), errore: null }) }, "return=minimal");
      fatte++;
    } catch (e) {
      errori++; const m = String((e as Error).message ?? e).slice(0, 200); if (messaggi.length < 3) messaggi.push(f.prodotto_id + ": " + m);
      await db(`menu_foto_origine?prodotto_id=eq.${f.prodotto_id}`, { method: "PATCH", body: JSON.stringify({ importata_il: new Date().toISOString(), errore: m }) }, "return=minimal").catch(() => {});
    }
  }
  const rimaste = await db("menu_foto_origine?importata_il=is.null&select=prodotto_id&limit=1");
  return { ok: true, importate_ora: fatte, errori, ci_sono_ancora: rimaste.length > 0, messaggi };
}

Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const c = await req.json().catch(() => ({}));
    if (c.azione === "importa" && /^[A-Za-z0-9_-]{10,60}$/.test(String(c.cartella ?? ""))) return risposta(await importa(inizio, c.cartella, Math.min(Math.max(Number(c.limite ?? 10), 1), 40)));
    if (c.azione === "menu_foto") return risposta(await menuFoto(inizio, Math.min(Math.max(Number(c.limite ?? 25), 1), 60)));
    return risposta({ ok: false, errore: "azione non valida" }, 400);
  } catch (e) { return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500); }
});
