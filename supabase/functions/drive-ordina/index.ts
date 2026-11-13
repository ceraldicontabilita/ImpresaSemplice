// Ordina il Drive del nuovo gestionale nella cartella ImpresaSemplice.
// azioni:
//   nuovi            legge «00 DA LEGGERE» (e le sue sottocartelle) e mette in coda i file trovati
//   sposta {limite}  sposta nelle cartelle di ImpresaSemplice i file GIA' entrati nel database
//                    e mette davanti al nome il motivo se il documento non e' stato letto
//   prova {id}       dice dove andrebbe un file, senza spostarlo
//   togli_cartelle   mette nel cestino le cartelle create dal gestionale e sostituite (solo se vuote)
//   immagini         trova le immagini (JPEG, PNG, TIFF…) su tutto il Drive e le porta in «Copie da eliminare/Immagini»
//                    (decisione del titolare 12/11/2026); un giro completo all'ora
// Non cancella mai niente: le copie vanno in «Copie da eliminare» e le cancella il titolare.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUDGET_MS = 40_000;
const CARTELLA = "application/vnd.google-apps.folder";

const risposta = (obj: unknown, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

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
// Qui serve il permesso di modifica: spostare un file e' una modifica.
async function tokenGoogle(): Promise<string> {
  const sa = leggiChiave(Deno.env.get("GOOGLE_DRIVE_SERVICE_ACCOUNT_JSON") ?? "");
  const ora = Math.floor(Date.now() / 1000);
  const daFirmare = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." + b64url(JSON.stringify({
    iss: sa.client_email, scope: "https://www.googleapis.com/auth/drive",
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

// ── cartelle: trovate o create, una volta sola ──
const cache = new Map<string, string>();
async function cartella(token: string, percorso: string): Promise<string> {
  if (cache.has(percorso)) return cache.get(percorso)!;
  const gia = await db(`cartelle_drive?percorso=eq.${encodeURIComponent(percorso)}&select=drive_id`);
  if (gia.length) { cache.set(percorso, gia[0].drive_id); return gia[0].drive_id; }
  const parti = percorso.split("/");
  const nome = parti.pop()!;
  const padre = await cartella(token, parti.join("/"));
  const q = `'${padre}' in parents and name='${nome.replace(/'/g, "\\'")}' and mimeType='${CARTELLA}' and trashed=false`;
  const trovate = await drive(token, `files?${new URLSearchParams({ q, fields: "files(id)", supportsAllDrives: "true", includeItemsFromAllDrives: "true" })}`);
  let id = trovate.files?.[0]?.id;
  if (!id) {
    // Le cartelle le crea il titolare; qui solo una che manca (per esempio una banca nuova):
    // si crea e si condivide in modifica al titolare, che cosi' la puo' rinominare e spostare.
    id = (await drive(token, "files?supportsAllDrives=true&fields=id", {
      method: "POST", body: JSON.stringify({ name: nome, mimeType: CARTELLA, parents: [padre] }) })).id;
    const email = await impostazione("email_titolare_drive");
    if (email) await drive(token, `files/${id}/permissions?sendNotificationEmail=false&supportsAllDrives=true`, {
      method: "POST", body: JSON.stringify({ role: "writer", type: "user", emailAddress: email }) });
  }
  await db("cartelle_drive?on_conflict=percorso", { method: "POST", body: JSON.stringify([{ percorso, drive_id: id }]) }, "resolution=ignore-duplicates,return=minimal");
  const ora = await db(`cartelle_drive?percorso=eq.${encodeURIComponent(percorso)}&select=drive_id`);
  cache.set(percorso, ora[0].drive_id);
  return ora[0].drive_id;
}

// ── nuovi file messi dal titolare in «00 DA LEGGERE» ──
async function nuovi(inizio: number) {
  const token = await tokenGoogle();
  const radice = await impostazione("cartella_da_leggere");
  if (!radice) throw new Error("cartella 00 DA LEGGERE non configurata");
  const daVedere = [radice]; const conteggi = { xml: 0, pdf: 0, altri: 0, cartelle: 0 };
  while (daVedere.length && Date.now() - inizio < BUDGET_MS) {
    const padre = daVedere.shift()!; let pageToken: string | undefined;
    do {
      const p = new URLSearchParams({ q: `'${padre}' in parents and trashed=false`, pageSize: "1000",
        fields: "nextPageToken,files(id,name,mimeType,md5Checksum,size,parents)", supportsAllDrives: "true", includeItemsFromAllDrives: "true" });
      if (pageToken) p.set("pageToken", pageToken);
      const j = await drive(token, `files?${p}`);
      const xml: unknown[] = [], pdf: unknown[] = [], altri: unknown[] = [];
      for (const f of j.files ?? []) {
        if (f.mimeType === CARTELLA) { daVedere.push(f.id); conteggi.cartelle++; continue; }
        const riga = { drive_id: f.id, nome: f.name, md5: f.md5Checksum ?? null, dimensione: f.size ? Number(f.size) : null, parent_id: padre };
        const n = String(f.name).toLowerCase();
        if (f.mimeType === "application/pdf" || n.endsWith(".pdf")) pdf.push(riga);
        else if (/xml/.test(f.mimeType ?? "") || n.endsWith(".xml")) xml.push({ ...riga, mime: f.mimeType });
        else altri.push({ drive_id: f.id, nome: f.name, mime: f.mimeType, dimensione: riga.dimensione });
      }
      // un file gia' visto non si rimette in coda: ON CONFLICT non tocca niente
      if (xml.length) await db("drive_file?on_conflict=drive_id", { method: "POST", body: JSON.stringify(xml) }, "resolution=ignore-duplicates,return=minimal");
      if (pdf.length) await db("drive_pdf?on_conflict=drive_id", { method: "POST", body: JSON.stringify(pdf) }, "resolution=ignore-duplicates,return=minimal");
      if (altri.length) await db("drive_altri?on_conflict=drive_id", { method: "POST", body: JSON.stringify(altri) }, "resolution=ignore-duplicates,return=minimal");
      conteggi.xml += xml.length; conteggi.pdf += pdf.length; conteggi.altri += altri.length;
      pageToken = j.nextPageToken;
    } while (pageToken && Date.now() - inizio < BUDGET_MS);
  }
  return { ok: true, ...conteggi };
}

// ── spostamento dei file gia' entrati, e titolo con il motivo per quelli non letti ──
// La vista drive_da_spostare dice dove va il file (destinazione) e, se serve, che nome deve avere (titolo):
// un documento non letto prende davanti il motivo («RIGHE MANCANTI - …»), cosi' il titolare sa perche' e' li'.
async function spostaUno(token: string, v: Record<string, any>): Promise<string> {
  const tabella = v.coda === "xml" ? "drive_file" : "drive_pdf";
  const segna = (campi: Record<string, unknown>) =>
    db(`${tabella}?drive_id=eq.${encodeURIComponent(v.drive_id)}`, { method: "PATCH", body: JSON.stringify(campi) }, "return=minimal");
  try {
    if (!v.destinazione && !v.titolo) { await segna({ errore_spostamento: "destinazione non decisa", tentativi_spostamento: 3 }); return "senza_destinazione"; }
    const f = await drive(token, `files/${encodeURIComponent(v.drive_id)}?fields=parents,name&supportsAllDrives=true`);
    const padri: string[] = f.parents ?? [];
    const p = new URLSearchParams({ supportsAllDrives: "true", fields: "id,parents,name" });
    const corpo: Record<string, string> = {};
    let cambia = false;
    if (v.destinazione) {
      const dest = await cartella(token, v.destinazione);
      if (!(padri.length === 1 && padri[0] === dest)) {
        p.set("addParents", dest);
        const togli = padri.filter((x) => x !== dest);
        if (togli.length) p.set("removeParents", togli.join(","));
        cambia = true;
      }
    }
    if (v.titolo && f.name !== v.titolo) { corpo.name = v.titolo; cambia = true; }
    if (cambia) await drive(token, `files/${encodeURIComponent(v.drive_id)}?${p}`, { method: "PATCH", body: JSON.stringify(corpo) });
    const campi: Record<string, unknown> = { errore_spostamento: null };
    if (v.destinazione) { campi.spostato_in = v.destinazione; campi.spostato_il = new Date().toISOString(); }
    if (v.titolo) campi.titolo = v.titolo;
    await segna(campi);
    return v.titolo && !v.destinazione ? "rinominato" : "spostato";
  } catch (e) {
    await segna({ errore_spostamento: String((e as Error).message ?? e).slice(0, 300), tentativi_spostamento: (v.tentativi_spostamento ?? 0) + 1 });
    return "errore";
  }
}

// Toglie (nel cestino) solo cartelle create dal gestionale, elencate in cartelle_da_togliere e vuote.
async function togliCartelle() {
  const token = await tokenGoogle();
  const lista = await db("cartelle_da_togliere?tolta_il=is.null&select=drive_id");
  const esiti: Record<string, string> = {};
  for (const c of lista) {
    try {
      const dentro = await drive(token, `files?${new URLSearchParams({ q: `'${c.drive_id}' in parents and trashed=false`, fields: "files(id)", pageSize: "1", supportsAllDrives: "true", includeItemsFromAllDrives: "true" })}`);
      if (dentro.files?.length) { esiti[c.drive_id] = "non vuota: resta"; continue; }
      await drive(token, `files/${c.drive_id}?supportsAllDrives=true`, { method: "PATCH", body: JSON.stringify({ trashed: true }) });
      await db(`cartelle_da_togliere?drive_id=eq.${c.drive_id}`, { method: "PATCH", body: JSON.stringify({ tolta_il: new Date().toISOString() }) }, "return=minimal");
      esiti[c.drive_id] = "nel cestino";
    } catch (e) { esiti[c.drive_id] = String((e as Error).message ?? e).slice(0, 150); }
  }
  return { ok: true, esiti };
}

// ── immagini: su tutto il Drive visto dal gestionale, in «Copie da eliminare/Immagini» ──
async function immagini(inizio: number) {
  const token = await tokenGoogle();
  const dest = await cartella(token, "Copie da eliminare/Immagini");
  // la ricerca su tutto il Drive è lenta: gli spostamenti hanno un tempo loro, fino a 100 secondi dall'inizio
  const LIMITE_SPOSTAMENTI = 100_000;
  const conteggi = { viste: 0, spostate: 0, gia_li: 0, errori: 0, rimaste: 0 };
  const esclusi = new Set(((await impostazione("drive_immagini_escludi")) ?? "").split(",").map((x) => x.trim()).filter(Boolean));
  const spostaImmagine = async (id: string, padri: string[]): Promise<Record<string, unknown>> => {
    try {
      const q = new URLSearchParams({ addParents: dest, supportsAllDrives: "true", fields: "id" });
      const togli = padri.filter((x) => x !== dest);
      if (togli.length) q.set("removeParents", togli.join(","));
      await drive(token, `files/${encodeURIComponent(id)}?${q}`, { method: "PATCH", body: "{}" });
      conteggi.spostate++;
      return { spostato_in: "Copie da eliminare/Immagini", spostato_il: new Date().toISOString(), errore: null };
    } catch (e) { conteggi.errori++; return { errore: String((e as Error).message ?? e).slice(0, 300) }; }
  };
  // prima le immagini già trovate e non ancora spostate
  for (const v of await db("drive_immagini?spostato_in=is.null&errore=is.null&select=drive_id&limit=200")) {
    if (Date.now() - inizio > LIMITE_SPOSTAMENTI) break;
    const f = await drive(token, `files/${encodeURIComponent(v.drive_id)}?fields=parents,trashed&supportsAllDrives=true`).catch(() => null);
    const esito = f ? await spostaImmagine(v.drive_id, f.parents ?? []) : { errore: "file non trovato" };
    await db(`drive_immagini?drive_id=eq.${encodeURIComponent(v.drive_id)}`, { method: "PATCH", body: JSON.stringify(esito) }, "return=minimal");
  }
  const rimaste = await db("drive_immagini?spostato_in=is.null&errore=is.null&select=drive_id&limit=1");
  if (rimaste.length) { conteggi.rimaste = 1; return { ok: true, finito: false, ...conteggi }; }
  // poi la ricerca di immagini nuove, un giro completo all'ora
  const ultimo = await impostazione("drive_immagini_ultimo_giro");
  let pageToken = (await impostazione("drive_immagini_token")) ?? undefined;
  if (!pageToken && ultimo && Date.now() - Date.parse(ultimo) < 3_600_000) return { ok: true, finito: true, ...conteggi };
  let finito = false;
  while (Date.now() - inizio < BUDGET_MS) {
    const p = new URLSearchParams({ q: "mimeType contains 'image/' and trashed=false", pageSize: "200",
      fields: "nextPageToken,files(id,name,mimeType,size,parents)", supportsAllDrives: "true", includeItemsFromAllDrives: "true" });
    if (pageToken) p.set("pageToken", pageToken);
    const j = await drive(token, `files?${p}`);
    const righe: Record<string, unknown>[] = [];
    for (const f of j.files ?? []) {
      conteggi.viste++;
      const padri: string[] = f.parents ?? [];
      const riga: Record<string, unknown> = { drive_id: f.id, nome: f.name, mime: f.mimeType, dimensione: f.size ? Number(f.size) : null,
        parent_id: padri[0] ?? null, visto_il: new Date().toISOString() };
      // tutte le righe con le stesse colonne (l'inserimento in blocco le prende dalla prima)
      riga.spostato_in = null; riga.spostato_il = null; riga.errore = null;
      if (padri.length === 1 && padri[0] === dest) { conteggi.gia_li++; continue; }   // già spostata: la riga resta com'è
      if (padri.some((x) => esclusi.has(x))) continue;   // cartelle che il titolare vuole lasciare dove sono (es. immagini del ricettario)
      if (Date.now() - inizio < LIMITE_SPOSTAMENTI) Object.assign(riga, await spostaImmagine(f.id, padri));
      righe.push(riga);
    }
    if (righe.length) await db("drive_immagini?on_conflict=drive_id", { method: "POST", body: JSON.stringify(righe) }, "resolution=merge-duplicates,return=minimal");
    pageToken = j.nextPageToken;
    if (!pageToken) { finito = true; break; }
  }
  if (finito) {
    await db("impostazioni?chiave=eq.drive_immagini_token", { method: "DELETE" }, "return=minimal");
    await db("impostazioni?on_conflict=chiave", { method: "POST", body: JSON.stringify([{ chiave: "drive_immagini_ultimo_giro", valore: new Date().toISOString() }]) }, "resolution=merge-duplicates,return=minimal");
  } else if (pageToken) {
    await db("impostazioni?on_conflict=chiave", { method: "POST", body: JSON.stringify([{ chiave: "drive_immagini_token", valore: pageToken }]) }, "resolution=merge-duplicates,return=minimal");
  }
  return { ok: true, finito, ...conteggi };
}

async function sposta(inizio: number, limite: number) {
  const token = await tokenGoogle();
  const lista = await db(`drive_da_spostare?select=*&limit=${limite}`);
  const conteggi: Record<string, number> = {};
  for (let i = 0; i < lista.length; i += 8) {
    if (Date.now() - inizio > BUDGET_MS) break;
    for (const e of await Promise.all(lista.slice(i, i + 8).map((v: Record<string, any>) => spostaUno(token, v)))) conteggi[e] = (conteggi[e] ?? 0) + 1;
  }
  return { ok: true, in_lista: lista.length, conteggi };
}

Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const corpo = await req.json().catch(() => ({}));
    const azione = String(corpo.azione ?? "");
    if (azione === "nuovi") return risposta(await nuovi(inizio));
    if (azione === "sposta") return risposta(await sposta(inizio, Math.min(Math.max(Number(corpo.limite ?? 60), 1), 150)));
    if (azione === "togli_cartelle") return risposta(await togliCartelle());
    if (azione === "immagini") return risposta(await immagini(inizio));
    if (azione === "prova") return risposta({ ok: true, voce: await db(`drive_da_spostare?drive_id=eq.${encodeURIComponent(String(corpo.id))}&select=*`) });
    return risposta({ ok: false, errore: "azione non valida" }, 400);
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500);
  }
});
