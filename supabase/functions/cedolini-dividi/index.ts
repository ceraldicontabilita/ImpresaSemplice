// Divide i PDF di cedolini con più dipendenti (vista cedolini_da_dividere) in un PDF per dipendente e per periodo,
// così ogni dipendente vede nel portale solo i suoi cedolini. Tutto dal CONTENUTO, mai dal nome del file:
//  * il testo già letto (documenti_testo) si divide alle intestazioni di pagina («LIBRO UNICO DEL LAVORO» oppure
//    «Ditta … Autorizzazione numerazione unitaria»); i pezzi devono essere tanti quante le pagine del PDF;
//  * ogni pagina deve avere un solo codice fiscale; le pagine si raggruppano per codice fiscale e periodo letto;
//  * ogni gruppo diventa un PDF nuovo nella cartella «00 DA LEGGERE» (programma Apps Script del titolare) e si registra
//    in documenti, documenti_testo, documenti_posizioni, documenti_parti; poi carica_cedolino lo mette nel portale;
//  * una parte che è la copia di un cedolino già presente non si carica su Drive (resta solo nel PDF originale);
//  * il PDF originale non si tocca su Drive: nel gestionale si segna «diviso in N parti».
// Ripartibile: i PDF nuovi hanno date fisse, quindi la stessa parte ha sempre la stessa impronta e non si ricarica.
// Autenticazione: header x-chiave = impostazioni.chiave_giro. Corpo: { "limite": 2, "documento_id": "…" (facoltativo), "prova": true }
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";
import { PDFDocument } from "npm:pdf-lib@1.17.1";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUDGET_MS = 110_000;
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

async function db(path: string, init: RequestInit = {}, prefer?: string) {
  const headers: Record<string, string> = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" };
  if (prefer) headers["Prefer"] = prefer;
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, { ...init, headers });
  const t = await r.text();
  if (!r.ok) throw new Error(`database ${r.status}: ${t.slice(0, 300)}`);
  return t ? JSON.parse(t) : null;
}
async function impostazione(chiave: string): Promise<string> {
  const r = await db(`impostazioni?chiave=eq.${encodeURIComponent(chiave)}&select=valore`);
  return r.length ? String(r[0].valore ?? "") : "";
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

async function caricaSuDrive(url: string, token: string, cartella: string, nome: string, bytes: Uint8Array): Promise<string> {
  let b = ""; for (let i = 0; i < bytes.length; i += 0x8000) b += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  const r = await fetch(url, { method: "POST", headers: { "Content-Type": "text/plain" }, body: JSON.stringify({ token, cartella, nome, tipo: "application/pdf", base64: btoa(b) }) });
  const j = await r.json().catch(() => ({}));
  if (!j.ok || !j.id) throw new Error(`Drive (script): ${String(j.errore ?? r.status).slice(0, 160)}`);
  return String(j.id);
}

// ── lettura delle pagine dal testo ──
const CF = /[A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z]/g;
const MESI = ["GENNAIO", "FEBBRAIO", "MARZO", "APRILE", "MAGGIO", "GIUGNO", "LUGLIO", "AGOSTO", "SETTEMBRE", "OTTOBRE", "NOVEMBRE", "DICEMBRE"];
export function pagine(testo: string): string[] {
  const inizi: number[] = [];
  for (const m of testo.matchAll(/LIBRO UNICO DEL LAVORO|Autorizzazione numerazione unitaria/g)) {
    let i = m.index!;
    const prima = testo.slice(Math.max(0, i - 80), i);
    const d = prima.lastIndexOf("Ditta\n");
    if (d >= 0) i = i - prima.length + d;
    else { const a = testo.lastIndexOf("\n", i - 1); i = a >= 0 ? a + 1 : 0; }
    if (!inizi.length || i > inizi[inizi.length - 1]) inizi.push(i);
  }
  if (!inizi.length) return [];
  inizi[0] = 0;
  return inizi.map((s, k) => testo.slice(s, k + 1 < inizi.length ? inizi[k + 1] : testo.length));
}
export function periodo(p: string): string {
  const q = p.match(/(1[34])a MENS\. (\d{4})/);
  if (q) return `${q[2]}-${q[1] === "13" ? "tredicesima" : "quattordicesima"}`;
  const m = p.match(/(GENNAIO|FEBBRAIO|MARZO|APRILE|MAGGIO|GIUGNO|LUGLIO|AGOSTO|SETTEMBRE|OTTOBRE|NOVEMBRE|DICEMBRE|TREDICESIMA|QUATTORDICESIMA) (\d{4})/i);
  if (!m) return "periodo non letto";
  const u = m[1].toUpperCase(); const n = MESI.indexOf(u);
  return n >= 0 ? `${m[2]}-${String(n + 1).padStart(2, "0")}` : `${m[2]}-${u.toLowerCase()}`;
}
// nei vecchi Libro Unico la tredicesima (solo voce 850) e la quattordicesima (solo voce 852) portano in testa il mese:
// si tengono separate dalla busta del mese (la voce 999 è il TFR e non conta)
export function voceSola(p: string): string {
  const a = p.indexOf("CODICE D E S C R I Z I O N E"); if (a < 0) return "";
  const b = p.indexOf("TOTALE COMPETENZE", a); const blocco = p.slice(a, b < 0 ? undefined : b);
  const cod = [...new Set([...blocco.matchAll(/\n(\d{1,4}) \S/g)].map((m) => m[1]).filter((c) => c !== "999"))];
  return cod.length === 1 && cod[0] === "850" ? "-tredicesima" : cod.length === 1 && cod[0] === "852" ? "-quattordicesima" : "";
}
type Gruppo = { cf: string; periodo: string; pagine: number[]; testo: string[] };
export function gruppi(pz: string[]): Gruppo[] | string {
  const g = new Map<string, Gruppo>();
  for (let i = 0; i < pz.length; i++) {
    const cfs = [...new Set(pz[i].match(CF) ?? [])];
    if (cfs.length !== 1) return `pagina ${i + 1}: ${cfs.length} codici fiscali`;
    const per = periodo(pz[i]) + voceSola(pz[i]); const k = `${cfs[0]}|${per}`;
    if (!g.has(k)) g.set(k, { cf: cfs[0], periodo: per, pagine: [], testo: [] });
    g.get(k)!.pagine.push(i + 1); g.get(k)!.testo.push(pz[i]);
  }
  return [...g.values()];
}

async function uno(token: string, url: string, tk: string, cartella: string, doc: { documento_id: string; drive_id: string }, prova: boolean, fine: number) {
  const segna = (motivo: string) => db(`documenti?id=eq.${doc.documento_id}`, { method: "PATCH", body: JSON.stringify({ motivo }) }, "return=minimal");
  const t = await db(`documenti_testo?documento_id=eq.${doc.documento_id}&select=testo`);
  const pz = pagine(String(t?.[0]?.testo ?? ""));
  const r = await fetch(`https://www.googleapis.com/drive/v3/files/${encodeURIComponent(doc.drive_id)}?alt=media&supportsAllDrives=true`, { headers: { Authorization: `Bearer ${token}` } });
  if (!r.ok) return { documento: doc.documento_id, esito: `Drive download ${r.status}` };
  const sorgente = await PDFDocument.load(new Uint8Array(await r.arrayBuffer()), { ignoreEncryption: true });
  const n = sorgente.getPageCount();
  if (pz.length !== n) { if (!prova) await segna(`non diviso: ${pz.length} intestazioni lette nel testo, ${n} pagine nel PDF`); return { documento: doc.documento_id, esito: "pagine diverse", testo: pz.length, pdf: n }; }
  const gr = gruppi(pz);
  if (typeof gr === "string") { if (!prova) await segna(`non diviso: ${gr}`); return { documento: doc.documento_id, esito: gr }; }
  if (prova) return { documento: doc.documento_id, esito: "prova", pagine: n, parti: gr.map((g) => `${g.cf} ${g.periodo} p.${g.pagine.join(",")}`) };
  const conteggi = { nuove: 0, copie: 0, gia: 0, cedolini: [] as string[] };
  for (const g of gr) {
    if (Date.now() > fine) return { documento: doc.documento_id, esito: "tempo finito, riparte al prossimo giro", ...conteggi };
    const nuovo = await PDFDocument.create();
    for (const p of await nuovo.copyPages(sorgente, g.pagine.map((x) => x - 1))) nuovo.addPage(p);
    const zero = new Date(0);
    nuovo.setCreationDate(zero); nuovo.setModificationDate(zero); nuovo.setProducer("ImpresaSemplice cedolini-dividi"); nuovo.setCreator("ImpresaSemplice");
    const bytes = await nuovo.save({ useObjectStreams: false });
    const sha = hex(await crypto.subtle.digest("SHA-256", bytes));
    const nome = `Cedolino ${g.periodo} ${g.cf}.pdf`;
    let id: string; let esito: string;
    const esiste = await db(`documenti?sha256=eq.${sha}&select=id`);
    if (esiste.length) {
      id = esiste[0].id; conteggi.gia++; esito = "già fatto";
      // letto ma il caricamento su Drive non era riuscito: si carica ora
      const st = (await db(`documenti?id=eq.${id}&select=esito_lettura,documenti_posizioni(drive_id)`))[0];
      if (st?.esito_lettura === "letto" && !(st.documenti_posizioni ?? []).length) {
        const drive = await caricaSuDrive(url, tk, cartella, nome, bytes);
        await db("documenti_posizioni?on_conflict=drive_id", { method: "POST", body: JSON.stringify([{ documento_id: id, drive_id: drive, percorso: cartella }]) }, "resolution=ignore-duplicates,return=minimal");
        conteggi.nuove++;
      }
    }
    else {
      // prima si legge (documento e testo), poi si carica su Drive solo se è un cedolino che nel gestionale mancava:
      // una copia di un cedolino già presente non diventa un file in più
      const ins = await db("documenti", { method: "POST", body: JSON.stringify([{ sha256: sha, tipo: "da_classificare", nome_file: nome, mime: "application/pdf", dimensione: bytes.length,
        letto_il: new Date().toISOString(), esito_lettura: "conservato", motivo: `parte di un PDF con più dipendenti (pagine ${g.pagine.join(", ")})` }]) }, "return=representation");
      id = ins[0].id;
      await db("documenti_testo?on_conflict=documento_id", { method: "POST", body: JSON.stringify([{ documento_id: id, testo: g.testo.join("") }]) }, "resolution=ignore-duplicates,return=minimal");
      esito = await db("rpc/carica_cedolino", { method: "POST", body: JSON.stringify({ p_documento: id }) });
      const stato = (await db(`documenti?id=eq.${id}&select=esito_lettura,motivo`))[0];
      if (stato?.esito_lettura === "letto") {
        const drive = await caricaSuDrive(url, tk, cartella, nome, bytes);
        await db("documenti_posizioni?on_conflict=drive_id", { method: "POST", body: JSON.stringify([{ documento_id: id, drive_id: drive, percorso: cartella }]) }, "resolution=ignore-duplicates,return=minimal");
        conteggi.nuove++;
      } else {
        await db(`documenti?id=eq.${id}`, { method: "PATCH", body: JSON.stringify({ motivo: `${stato?.motivo ?? esito}: PDF non creato su Drive (la pagina resta nel PDF originale)` }) }, "return=minimal");
        conteggi.copie++;
      }
    }
    await db("documenti_parti?on_conflict=documento_id,parte_id", { method: "POST", body: JSON.stringify([{ documento_id: doc.documento_id, parte_id: id, pagine: g.pagine }]) }, "resolution=ignore-duplicates,return=minimal");
    conteggi.cedolini.push(`${g.cf} ${g.periodo}: ${esito}`);
  }
  await db(`documenti?id=eq.${doc.documento_id}`, { method: "PATCH", body: JSON.stringify({ esito_lettura: "letto", motivo: `diviso in ${gr.length} parti, una per dipendente e periodo (documenti_parti); su Drive solo le parti che mancavano nel gestionale` }) }, "return=minimal");
  return { documento: doc.documento_id, esito: "diviso", parti: gr.length, ...conteggi };
}

Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const c = await req.json().catch(() => ({}));
    const prova = c.prova === true;
    const limite = Math.min(Math.max(Number(c.limite ?? 2), 1), 10);
    const url = await impostazione("drive_script_url"), tk = await impostazione("drive_script_token"), cartella = await impostazione("cartella_da_leggere");
    if (!prova && (!url || !tk || !cartella)) return risposta({ ok: false, errore: "manca il programma Apps Script del titolare o la cartella 00 DA LEGGERE" });
    const filtro = c.documento_id ? `&documento_id=eq.${encodeURIComponent(String(c.documento_id))}` : "";
    const lista = await db(`cedolini_da_dividere?select=documento_id,drive_id&order=lunghezza.asc&limit=${limite}${filtro}`);
    const token = await tokenGoogle();
    const esiti = [];
    for (const d of lista) {
      if (Date.now() - inizio > BUDGET_MS - 20_000) break;
      try { esiti.push(await uno(token, url, tk, cartella, d, prova, inizio + BUDGET_MS)); }
      catch (e) { esiti.push({ documento: d.documento_id, esito: String((e as Error).message ?? e).slice(0, 300) }); }
    }
    return risposta({ ok: true, in_lista: lista.length, esiti });
  } catch (e) { return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500); }
});
