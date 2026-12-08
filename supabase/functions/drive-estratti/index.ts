// Lettore degli estratti conto PDF da Drive (sola lettura su Drive).
// azioni: prova {id, pagina?, cerca?} | inventario | inventario_tutti | leggi {limite}
// Ogni PDF letto resta nel database con il suo testo e i riferimenti (anche se non e' un estratto):
// nessun documento si scarta. Un estratto entra solo se saldo iniziale + movimenti = saldo finale.
// Un file per volta: leggere un PDF costa calcolo e la funzione ha un limite per chiamata.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";
import { getDocumentProxy } from "npm:unpdf@0.12.1";
import { e770, leggiTutti770 } from "./q770.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUDGET_MS = 40_000;
const MAX_TENTATIVI = 3;
const Q_PDF = "mimeType='application/pdf' and trashed=false and fullText contains 'estratto conto'";
// Tutti i PDF: ogni documento entra con il suo testo e i riferimenti, poi si riconosce per tipo.
const Q_TUTTI = "mimeType='application/pdf' and trashed=false";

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
const salvaImpostazione = (chiave: string, valore: string) =>
  db("impostazioni?on_conflict=chiave", { method: "POST", body: JSON.stringify([{ chiave, valore }]) }, "resolution=merge-duplicates,return=minimal");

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

// ── dal PDF alle righe ──
type Riga = { pagina: number; x: number; celle: string[]; xs: number[]; xe: number[]; testo: string };

async function righePdf(bytes: Uint8Array): Promise<Riga[]> {
  const pdf = await getDocumentProxy(bytes);
  const righe: Riga[] = [];
  for (let n = 1; n <= pdf.numPages; n++) {
    const tc = await (await pdf.getPage(n)).getTextContent();
    const perY = new Map<number, Array<{ x: number; w: number; s: string }>>();
    const elementi = tc.items as Array<{ str: string; transform: number[]; width: number }>;
    // Banco BPM stampa talvolta la valuta leggermente più in basso della data contabile.
    // Riuniamo solo le date della colonna VALUTA con l'unica riga contabile alla stessa altezza.
    const posizione = (titolo: string) => elementi.find((e) => e.str?.trim() === titolo)?.transform[4];
    const xContabile = posizione("CONTABILE"), xValuta = posizione("VALUTA"), xDisponibile = posizione("DISPONIBILE");
    const treColonne = xContabile !== undefined && xValuta !== undefined && xDisponibile !== undefined &&
      xContabile < xValuta && xValuta < xDisponibile;
    const dateContabili = treColonne ? elementi.filter((e) =>
      RE_DATA.test(e.str?.trim()) && Math.abs(e.transform[4] - xContabile!) <= 8) : [];
    for (const it of elementi) {
      // Alcuni PDF (ricevute Stripe) contengono il carattere nullo: Postgres non lo accetta nel testo.
      const str = (it.str ?? "").replace(/\u0000/g, "");
      if (!str.trim()) continue;
      let altezza = it.transform[5];
      if (treColonne && RE_DATA.test(str.trim()) && Math.abs(it.transform[4] - xValuta!) <= 8) {
        const stessaRiga = dateContabili.filter((e) => Math.abs(e.transform[5] - altezza) < 1.5);
        if (stessaRiga.length === 1) altezza = stessaRiga[0].transform[5];
      }
      const y = Math.round(altezza / 2) * 2;
      if (!perY.has(y)) perY.set(y, []);
      perY.get(y)!.push({ x: it.transform[4], w: it.width, s: str });
    }
    for (const y of [...perY.keys()].sort((a, b) => b - a)) {
      const el = perY.get(y)!.sort((a, b) => a.x - b.x);
      const celle: string[] = [], xs: number[] = [], xe: number[] = []; let cur = "", fine = -1;
      for (const e of el) {
        if (fine >= 0 && e.x - fine > 12) { celle.push(cur.trim()); xe.push(Math.round(fine)); cur = ""; }
        else if (fine >= 0 && e.x - fine > 1.5) cur += " ";
        if (cur === "") xs.push(Math.round(e.x));
        cur += e.s; fine = e.x + e.w;
      }
      celle.push(cur.trim()); xe.push(Math.round(fine));
      righe.push({ pagina: n, x: Math.round(el[0].x), celle, xs, xe, testo: celle.join(" ") });
    }
  }
  return righe;
}

// ── importi e date, senza numeri con la virgola mobile ──
const RE_IMPORTO = /^(\d{1,3}(?:\.\d{3})*|\d+),(\d{2})$/;
function centesimi(t: string): bigint | null {
  const m = t.trim().match(RE_IMPORTO);
  return m ? BigInt(m[1].replace(/\./g, "") + m[2]) : null;
}
const euro = (c: bigint) => { const neg = c < 0n; const a = (neg ? -c : c).toString().padStart(3, "0"); return (neg ? "-" : "") + a.slice(0, -2) + "." + a.slice(-2); };
const RE_DATA = /^(\d{2})\/(\d{2})\/(\d{2})$/;
function dataIso(t: string): string | null { const m = t.trim().match(RE_DATA); return m ? `20${m[3]}-${m[2]}-${m[1]}` : null; }

type Mov = { d: string; v: string; i: string; t: string };
type Estratto = {
  formato: string | null; banca?: string; iban?: string; intestazione?: string | null;
  data_inizio?: string; data_fine?: string; saldo_iniziale?: string; saldo_finale?: string;
  movimenti: Mov[]; non_lette: string[]; motivo_scarto: string | null; quadra?: boolean; somma?: string;
};

function formatoDi(righe: Riga[]): string | null {
  const testa = righe.slice(0, 400).map((r) => r.testo).join("\n");
  if (/BAPPIT|INDEX:;05034;/.test(testa) && /ESTRATTO CONTO/.test(testa)) return "bpm";
  if (/BNLIITRR/.test(testa)) return "bnl";
  return null;
}

// Banco BPM: data contabile | valuta | disponibile | [- uscita |] [entrata] descrizione; righe di seguito senza date.
function leggiBpm(righe: Riga[]): Estratto {
  const e: Estratto = { formato: "bpm", banca: "Banco BPM", movimenti: [], non_lette: [], motivo_scarto: null, intestazione: null };
  let iniC: bigint | null = null, finC: bigint | null = null, somma = 0n, ultimo: Mov | null = null, paginaUltimo = 0;
  let xCredito: number | null = null;
  for (let k = 0; k < righe.length; k++) {
    let r = righe[k];
    // Formato BPM vecchio (fino al 2020): le tre date stanno in una cella sola («03/10/20 03/10/20 03/10/20»)
    // e l'importo sta nella colonna «A VOSTRO DEBITO» o «A VOSTRO CREDITO».
    const iVostro = r.celle.map((c, i) => (c === "A VOSTRO" ? i : -1)).filter((i) => i >= 0);
    if (iVostro.length === 2) xCredito = r.xs[iVostro[1]];
    let vecchio = false;
    if (/^\d{2}\/\d{2}\/\d{2}(\s+\d{2}\/\d{2}\/\d{2}){1,2}$/.test(r.celle[0] ?? "")) {
      const dd = r.celle[0].split(/\s+/);
      r = { ...r, celle: [...dd, ...r.celle.slice(1)], xs: [...dd.map(() => r.xs[0]), ...r.xs.slice(1)] };
      vecchio = true;
    }
    if (!e.iban) { const u = r.celle.join("").replace(/\s+/g, ""); if (/^IT\d{2}[A-Z]\d{22}$/.test(u)) e.iban = u; }
    if (!e.data_fine) { const m = r.testo.match(/^AL (\d{2})\.(\d{2})\.(\d{4})$/); if (m) e.data_fine = `${m[3]}-${m[2]}-${m[1]}`; }
    if (e.intestazione === null && /^Intestato a$/i.test(r.testo)) {
      const s = righe.slice(k + 1, k + 6).find((q) => Math.abs(q.x - r.x) <= 3); if (s) e.intestazione = s.testo;
    }
    if (finC !== null) continue;
    const date: string[] = [];
    while (date.length < 3 && r.celle[date.length] && dataIso(r.celle[date.length])) date.push(dataIso(r.celle[date.length])!);
    const resto = r.celle.slice(date.length).join(" ").trim();
    // «0,00 SALDO INIZIALE» senza «A VOSTRO ...»: conto appena aperto, saldo zero.
    const saldo = resto.match(/^(-\s?)?([\d.]+,\d{2})\s+SALDO (INIZIALE|FINALE)(?: A VOSTRO (CREDITO|DEBITO))?/);
    if (date.length >= 1 && saldo && (saldo[4] || /^0,00$/.test(saldo[2]))) {
      let c = centesimi(saldo[2]); if (c === null) { e.non_lette.push(r.testo); continue; }
      if (saldo[4] === "DEBITO" || saldo[1]) c = -c;
      if (saldo[3] === "INIZIALE") { if (iniC === null) { iniC = c; e.data_inizio = date[0]; } }
      else { finC = c; if (!e.data_fine) e.data_fine = date[0]; }
      ultimo = null; continue;
    }
    if (date.length >= 2) {
      const usc = resto.match(/^-\s?([\d.]+,\d{2})\s+(.+)$/) ?? resto.match(/^([\d.]+,\d{2})-\s+(.+)$/);
      const ent = usc ? null : resto.match(/^([\d.]+,\d{2})\s+(.+)$/);
      const c = usc ? centesimi(usc[1]) : ent ? centesimi(ent[1]) : null;
      if (c === null || c === 0n) { e.non_lette.push(r.testo); ultimo = null; continue; }
      // formato vecchio senza segno: decide la colonna (a sinistra di «A VOSTRO CREDITO» = addebito)
      const addebito = !!usc || (vecchio && xCredito !== null && r.xs[date.length] < xCredito - 4);
      const imp = addebito ? -c : c; somma += imp;
      ultimo = { d: date[0], v: date[1], i: euro(imp), t: (usc ? usc[2] : ent![2]).trim() };
      paginaUltimo = r.pagina; e.movimenti.push(ultimo); continue;
    }
    if (date.length === 0 && ultimo && r.pagina === paginaUltimo && r.x >= 300 && !/pagina \d+ di \d+/.test(r.testo)) { ultimo.t += " " + r.testo; continue; }
    if (date.length > 0 || /SALDO|TOTALE/.test(r.testo)) e.non_lette.push(r.testo);
    if (date.length === 0) ultimo = null;
  }
  if (iniC !== null) e.saldo_iniziale = euro(iniC);
  if (finC !== null) e.saldo_finale = euro(finC);
  e.somma = euro(somma);
  if (!e.iban) e.motivo_scarto = "IBAN non letto";
  else if (iniC === null) e.motivo_scarto = "saldo iniziale non letto";
  else if (finC === null) e.motivo_scarto = "saldo finale non letto";
  else if (!e.data_inizio || !e.data_fine) e.motivo_scarto = "periodo non letto";
  else { e.quadra = iniC + somma === finC; if (!e.quadra) e.motivo_scarto = `non quadra: saldo iniziale ${euro(iniC)} + movimenti ${euro(somma)} = ${euro(iniC + somma)}, saldo finale scritto ${euro(finC)} (differenza ${euro(finC - iniC - somma)})`; }
  return e;
}


// BNL: in testa «saldo iniziale al gg/mm/aaaa? | + 204,99 €» e «SALDO FINALE AL gg/mm/aaaa? | - 191,23 €»;
// movimenti: data contabile | data valuta | causale e descrizione | importo €, con l'importo nella colonna
// «USCITA DI» o «ENTRATA DI» (si decide dalla posizione rispetto all'intestazione della colonna entrate).
const RE_DATA4 = /^(\d{2})\/(\d{2})\/(\d{4})$/;
const data4 = (t: string) => { const m = t.trim().match(RE_DATA4); return m ? `${m[3]}-${m[2]}-${m[1]}` : null; };
function importoConSegno(t: string): bigint | null {
  const m = t.trim().match(/^([+-])\s?([\d.]+,\d{2})\s?€$/); if (!m) return null;
  const c = centesimi(m[2]); return c === null ? null : (m[1] === "-" ? -c : c);
}
function leggiBnl(righe: Riga[]): Estratto {
  const e: Estratto = { formato: "bnl", banca: "BNL", movimenti: [], non_lette: [], motivo_scarto: null, intestazione: null };
  let iniC: bigint | null = null, finC: bigint | null = null, somma = 0n, ultimo: Mov | null = null, xEntrata = 506;
  for (const r0 of righe) {
    // Sul bordo sinistro (x < 45) BNL stampa una scritta verticale («9.5», «ver.», «-», «AQTMPL01»):
    // se cade all'altezza di un movimento diventa la prima cella e la riga andrebbe persa. Si toglie.
    let r = r0;
    if (r0.xs[0] < 45) {
      // ...a volte la scritta si attacca alla data nella stessa cella: «10.3 07/08/2023».
      const m = r0.celle[0].match(/^\S+\s+(\d{2}\/\d{2}\/\d{4})$/);
      const k = r0.xs.findIndex((x) => x >= 45);
      if (m) { const celle = [m[1], ...r0.celle.slice(1)]; r = { ...r0, celle, testo: celle.join(" ") }; }
      else if (k > 0) r = { ...r0, celle: r0.celle.slice(k), xs: r0.xs.slice(k), x: r0.xs[k], testo: r0.celle.slice(k).join(" ") };
    }
    if (!e.iban && /^IBAN/.test(r.celle[0] ?? "") && r.celle[1]) { const u = r.celle[1].replace(/\s+/g, ""); if (/^IT\d{2}[A-Z][0-9A-Z]{22}$/.test(u)) e.iban = u; }
    if (e.intestazione === null && r.x >= 340 && /S\.?R\.?L\.?|S\.?P\.?A\.?|S\.?N\.?C\.?|S\.?A\.?S\.?/.test(r.testo) && !/BNL|Banca/.test(r.testo)) e.intestazione = r.testo;
    const ini = r.celle[0]?.match(/^Quale era il saldo iniziale al (\d{2}\/\d{2}\/\d{4})\?$/i);
    if (ini && iniC === null) { iniC = importoConSegno(r.celle[1] ?? ""); e.data_inizio = data4(ini[1]) ?? undefined; if (iniC === null) e.non_lette.push(r.testo); continue; }
    const fin = r.celle[0]?.match(/^QUALE E' IL SALDO FINALE AL (\d{2}\/\d{2}\/\d{4})\?$/i);
    if (fin && finC === null) { finC = importoConSegno(r.celle[1] ?? ""); e.data_fine = data4(fin[1]) ?? undefined; if (finC === null) e.non_lette.push(r.testo); continue; }
    const iEnt = r.celle.findIndex((c) => c === "ENTRATA DI"); if (iEnt >= 0) { xEntrata = r.xs[iEnt]; continue; }
    const d = data4(r.celle[0] ?? ""), v = data4(r.celle[1] ?? "");
    if (d && v) {
      const ultima = r.celle.length - 1;
      const c = ultima >= 2 ? centesimi((r.celle[ultima] ?? "").replace(/\s?€$/, "")) : null;
      if (c === null || c === 0n || ultima < 3) { e.non_lette.push(r.testo); ultimo = null; continue; }
      const imp = r.xs[ultima] >= xEntrata - 4 ? c : -c; somma += imp;
      ultimo = { d, v, i: euro(imp), t: r.celle.slice(2, ultima).join(" ").trim() };
      e.movimenti.push(ultimo); continue;
    }
    if (ultimo && r.celle.length === 1 && r.x >= 200 && r.x < 300) { ultimo.t += " " + r.testo; continue; }
    ultimo = null;
  }
  if (iniC !== null) e.saldo_iniziale = euro(iniC);
  if (finC !== null) e.saldo_finale = euro(finC);
  e.somma = euro(somma);
  if (!e.iban) e.motivo_scarto = "IBAN non letto";
  else if (iniC === null) e.motivo_scarto = "saldo iniziale non letto";
  else if (finC === null) e.motivo_scarto = "saldo finale non letto";
  else if (!e.data_inizio || !e.data_fine) e.motivo_scarto = "periodo non letto";
  else { e.quadra = iniC + somma === finC; if (!e.quadra) e.motivo_scarto = `non quadra: saldo iniziale ${euro(iniC)} + movimenti ${euro(somma)} = ${euro(iniC + somma)}, saldo finale scritto ${euro(finC)} (differenza ${euro(finC - iniC - somma)})`; }
  return e;
}

// Un PDF BNL puo' unire piu' estratti: ogni pagina porta in testa «ESTRATTO CONTO N. x/aaaa».
function sezioniBnl(righe: Riga[]): Riga[][] {
  const gruppi = new Map<string, Riga[]>(); let corrente = "";
  for (const r of righe) {
    const m = r.testo.match(/^ESTRATTO CONTO N\. (\d+\/\d{4})$/); if (m) corrente = m[1];
    if (!gruppi.has(corrente)) gruppi.set(corrente, []);
    gruppi.get(corrente)!.push(r);
  }
  const testa = gruppi.get("") ?? []; gruppi.delete("");
  return gruppi.size ? [...gruppi.values()].map((g, i) => (i === 0 ? [...testa, ...g] : g)) : [righe];
}

function leggi(righe: Riga[]): Estratto[] {
  const f = formatoDi(righe);
  if (f === "bpm") return [leggiBpm(righe)];
  if (f === "bnl") {
    const sezioni = sezioniBnl(righe);
    const iban = leggiBnl(righe).iban;
    return sezioni.map((g) => { const e = leggiBnl(g); if (!e.iban && iban) { e.iban = iban; if (e.motivo_scarto === "IBAN non letto") e.motivo_scarto = null; } return e; });
  }
  return [];
}


async function scarica(token: string, id: string): Promise<Uint8Array> {
  const r = await fetch(`https://www.googleapis.com/drive/v3/files/${encodeURIComponent(id)}?alt=media&supportsAllDrives=true`, { headers: { Authorization: `Bearer ${token}` } });
  if (!r.ok) throw new Error(`Drive download ${r.status}`);
  return new Uint8Array(await r.arrayBuffer());
}
const esadecimale = (b: ArrayBuffer) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");

async function prova(corpo: Record<string, any>) {
  const token = await tokenGoogle();
  const bytes = await scarica(token, String(corpo.id));
  const t = Date.now();
  const righe = await righePdf(bytes);
  const estratti = leggi(righe);
  const out: Record<string, unknown> = { ok: true, pagine: righe.length ? righe[righe.length - 1].pagina : 0, ms_lettura: Date.now() - t, formato: formatoDi(righe),
    estratti: estratti.map((e) => ({ ...e, movimenti: e.movimenti.length, primi: e.movimenti.slice(0, 3), ultimi: e.movimenti.slice(-3),
      non_lette: e.non_lette.slice(0, Number(corpo.max_non_lette ?? 25)), tot_non_lette: e.non_lette.length })) };
  if (e770(righe)) { const t = leggiTutti770(righe); out.q770 = { unico: t.unico, quadri: t.quadri.map((q) => ({ ...q, righi: q.righi.length, primi: q.righi.slice(0, 2) })) }; }
  if (corpo.pagina) out.righe_pagina = righe.filter((r) => r.pagina === Number(corpo.pagina)).slice(Number(corpo.da ?? 0), Number(corpo.da ?? 0) + Number(corpo.righe ?? 60)).map((r) => r.celle.map((c, i) => `${r.xs[i]}:${c}`).join(" | "));
  if (corpo.cerca) out.trovate = righe.filter((r) => r.testo.includes(String(corpo.cerca))).slice(0, 15).map((r) => `p${r.pagina} ` + r.celle.map((c, i) => `${r.xs[i]}:${c}`).join(" | "));
  return out;
}

async function inventario(inizio: number, q = Q_PDF, chiave = "drive_pdf") {
  if (await impostazione(`${chiave}_inventario_completato`)) return { ok: true, gia_completo: true };
  const token = await tokenGoogle();
  let pageToken = await impostazione(`${chiave}_page_token`);
  let pagine = 0, visti = 0, finito = false;
  while (Date.now() - inizio < BUDGET_MS) {
    const p = new URLSearchParams({ q, pageSize: "1000", fields: "nextPageToken,files(id,name,md5Checksum,size,parents)", supportsAllDrives: "true", includeItemsFromAllDrives: "true" });
    if (pageToken) p.set("pageToken", pageToken);
    const r = await fetch(`https://www.googleapis.com/drive/v3/files?${p}`, { headers: { Authorization: `Bearer ${token}` } });
    const j = await r.json();
    if (!r.ok) throw new Error(`Drive elenco ${r.status}: ${JSON.stringify(j.error?.message ?? j).slice(0, 200)}`);
    const righe = (j.files ?? []).map((f: Record<string, any>) => ({ drive_id: f.id, nome: f.name, md5: f.md5Checksum ?? null, dimensione: f.size ? Number(f.size) : null, parent_id: f.parents?.[0] ?? null }));
    if (righe.length) await db("drive_pdf?on_conflict=drive_id", { method: "POST", body: JSON.stringify(righe) }, "resolution=ignore-duplicates,return=minimal");
    pagine++; visti += righe.length;
    if (!j.nextPageToken) { finito = true; break; }
    pageToken = j.nextPageToken; await salvaImpostazione(`${chiave}_page_token`, pageToken!);
  }
  if (finito) await salvaImpostazione(`${chiave}_inventario_completato`, new Date().toISOString());
  return { ok: true, pagine, visti, finito };
}

const segna = (id: string, campi: Record<string, unknown>) =>
  db(`drive_pdf?drive_id=eq.${encodeURIComponent(id)}`, { method: "PATCH", body: JSON.stringify({ ...campi, aggiornato_il: new Date().toISOString() }) }, "return=minimal");

async function leggiPdfOriginale(bytes: Uint8Array, f: {nome: string; drive_id?: string; md5?: string; parent_id?: string}, sha: string) {
  const righe = await righePdf(bytes);
  const formato = formatoDi(righe);
  const estratti = leggi(righe);
  const testo = righe.map((r) => r.testo).join("\n");
  const motivo = !testo.trim() ? "PDF senza testo leggibile (forse una scansione): conservato, da leggere con il riconoscimento del testo"
    : formato ? null : "conservato con testo e riferimenti: tipo da riconoscere";
  const esito = await db("rpc/carica_documento_banca", { method: "POST", body: JSON.stringify({ p: {
    nome: f.nome, sha256: sha, md5: f.md5, drive_id: f.drive_id, parent_id: f.parent_id,
    dimensione: bytes.length, testo, pagine: righe.length ? righe[righe.length - 1].pagina : 0, motivo,
    estratti: estratti.map((e) => ({ banca: e.banca, iban: e.iban, intestazione: e.intestazione, data_inizio: e.data_inizio, data_fine: e.data_fine,
      saldo_iniziale: e.saldo_iniziale, saldo_finale: e.saldo_finale, movimenti: e.movimenti, motivo_scarto: e.motivo_scarto })) } }) });
  // modello 770: quadri ST e SV
  let nota770: string | null = null;
  if (esito.documento_id && e770(righe)) {
    const { quadri, unico } = leggiTutti770(righe);
    const esiti: string[] = [];
    for (const q of quadri) {
      const e = await db("rpc/carica_770", { method: "POST", body: JSON.stringify({ p: { ...q, documento_id: esito.documento_id, unico } }) });
      esiti.push(`${q.quadro}${q.modulo ?? ""} ${e.esito}${e.righi ? ` ${e.righi} righi` : ""}`);
      if (e.esito === "letto") esito.esito = "letto";
    }
    if (esiti.length) nota770 = `770: ${esiti.join(", ")}`;
  }
  const nota = [nota770, esito.estratti_entrati ? `${esito.estratti_entrati} estratti entrati` : null, esito.gia_presenti ? `${esito.gia_presenti} già presenti` : null,
    esito.non_entrati ? `${esito.non_entrati} non entrati: ${(esito.note ?? []).join("; ")}` : null].filter(Boolean).join("; ");
  return { esito, nota: nota || motivo };
}

async function leggiUno(token: string, f: Record<string, any>): Promise<string> {
  // Il tentativo si conta PRIMA di leggere: se la lettura fa cadere la funzione, il file non blocca la coda.
  const tentativi = (f.tentativi ?? 0) + 1;
  if (tentativi > MAX_TENTATIVI) {
    await segna(f.drive_id, { stato: "errore", esito: "errore_tecnico", motivo: f.motivo ?? "il lettore si è fermato più volte su questo file (troppo pesante)" });
    return "errore_tecnico";
  }
  await segna(f.drive_id, { tentativi, motivo: "lettura interrotta (file troppo pesante per una chiamata)" });
  try {
    if (f.md5) {
      const gia = await db(`documenti_posizioni?md5=eq.${f.md5}&select=documento_id&limit=1`);
      if (gia.length) {
        await db("documenti_posizioni?on_conflict=drive_id", { method: "POST", body: JSON.stringify([{ documento_id: gia[0].documento_id, drive_id: f.drive_id, percorso: f.parent_id, md5: f.md5 }]) }, "resolution=ignore-duplicates,return=minimal");
        await segna(f.drive_id, { stato: "fatto", esito: "copia", motivo: null }); return "copia";
      }
    }
    const bytes = await scarica(token, f.drive_id);
    const { esito, nota } = await leggiPdfOriginale(bytes, f, esadecimale(await crypto.subtle.digest("SHA-256", bytes)));
    await segna(f.drive_id, { stato: "fatto", esito: esito.esito, motivo: nota });
    return esito.esito;
  } catch (err) {
    await segna(f.drive_id, { stato: tentativi >= MAX_TENTATIVI ? "errore" : "da_leggere", esito: "errore_tecnico", motivo: String((err as Error).message ?? err).slice(0, 300) });
    return "errore_tecnico";
  }
}

async function giro(limite: number) {
  const token = await tokenGoogle();
  // Ogni lettore prenota i suoi file: piu' lettori insieme non prendono mai lo stesso.
  const coda = await db("rpc/prendi_pdf", { method: "POST", body: JSON.stringify({ p_limite: limite }) });
  const conteggi: Record<string, number> = {}; let fatti = 0;
  for (const f of coda) { const e = await leggiUno(token, f); conteggi[e] = (conteggi[e] ?? 0) + 1; fatti++; }
  return { ok: true, in_coda: coda.length, fatti, conteggi };
}

Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const corpo = await req.json().catch(() => ({}));
    const azione = String(corpo.azione ?? "");
    if (azione === "prova") return risposta(await prova(corpo));
    if (azione === "inventario") return risposta(await inventario(inizio));
    if (azione === "inventario_tutti") return risposta(await inventario(inizio, Q_TUTTI, "drive_pdf_tutti"));
    if (azione === "leggi_storage") {
      const percorso = typeof corpo.percorso === "string" ? corpo.percorso : "";
      const hash = /^altri\/([0-9a-f]{64})\.pdf$/.exec(percorso)?.[1];
      if (!hash || typeof corpo.nome !== "string") return risposta({ ok:false, errore:"originale PDF non valido" }, 400);
      const r = await fetch(`${SUPABASE_URL}/storage/v1/object/archivio-originali/${percorso}`, {
        headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}` },
        signal: AbortSignal.timeout(18000),
      });
      if (!r.ok) return risposta({ ok:false, errore:"originale Storage non disponibile" }, 503);
      const bytes = new Uint8Array(await r.arrayBuffer());
      const sha = esadecimale(await crypto.subtle.digest("SHA-256", bytes));
      if (sha !== hash || bytes.length > 20000000) return risposta({ok:false, errore:"impronta o dimensione diversa"}, 422);
      const { esito, nota } = await leggiPdfOriginale(bytes, {nome: corpo.nome}, sha);
      return risposta({ ...esito, nota });
    }
    if (azione === "leggi") return risposta(await giro(Math.min(Math.max(Number(corpo.limite ?? 1), 1), 3)));
    return risposta({ ok: false, errore: "azione non valida" }, 400);
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500);
  }
});
