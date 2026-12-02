// Posta in arrivo: legge la casella in SOLA LETTURA (IMAP, EXAMINE) e prende solo i messaggi
// dei mittenti attivi in mittenti_attendibili. Scarica gli allegati PDF e XML e li mette in «00 DA LEGGERE».
// Non etichetta, non sposta e non cancella nulla. I messaggi già letti si ricordano in posta_letti.
// Accesso: utente ammesso (JWT + ammesso()) oppure la chiave del giro (header x-chiave = impostazioni.chiave_giro), per il cron.
// Segreti: EMAIL_SMTP_USER e EMAIL_SMTP_PASS (Vault o variabili).
// Versione 7 (19/11/2026, indicazione del titolare): fase «storico» = TUTTA la posta dei mittenti attendibili,
//   tutte le cartelle (cartella Gmail «Tutti i messaggi», che non contiene Cestino e Spam) e tutti gli anni;
//   fase «giornaliera» (impostazioni.posta_fase = giornaliera) = solo gli ultimi 2 giorni. La fase la cambia il titolare
//   quando lo storico è acquisito e catalogato: la funzione scrive solo posta_storico_completato_il.
//   A ogni giro scrive in impostazioni: posta_trovati, posta_rimasti, posta_bloccati, posta_ultimo_giro, posta_casella.
//   Gli identificativi dei messaggi si leggono a blocchi (prima uno per volta) e posta_letti si legge a pagine (oltre 1000 righe).
//   Un messaggio rimasto «in lavorazione» (-1) da più di 20 minuti si riprova una volta sola (-3); se resta -3 è bloccato.
// Versione 6 (19/11/2026): un messaggio con errore di caricamento su Drive resta «da riprovare» (allegati = -2).
// Versione 5 (19/11/2026): buffer IMAP a raddoppio, tre messaggi per volta, messaggio segnato «in lavorazione» prima di leggerlo.
// Versione 4 (19/11/2026): carica su Drive a nome del titolare con un programma Apps Script (impostazioni.drive_script_url) o con l'autorizzazione OAuth (google-autorizza);
// l'account di servizio non ha spazio su Drive (403 «Service Accounts do not have storage quota»). Senza collegamento non fa nulla (risposta «non_configurato»).
// Pubblicata con verify_jwt = false: l'accesso è controllato qui dentro.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { conservaAllegatoStorage } from "../_shared/posta-storage.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const ORIGINE = "https://impresasemplice.onrender.com";
const CORS = { "Access-Control-Allow-Origin": ORIGINE, "Access-Control-Allow-Headers": "content-type, authorization, apikey, x-chiave", "Access-Control-Allow-Methods": "POST, OPTIONS", "Vary": "Origin" };
const MAX_MESSAGGI = 3; // pochi messaggi per volta: il cron riparte ogni 10 minuti
const BLOCCO_ID = 250; // identificativi letti per comando
const GIORNI_RIPASSO = 2; // fase giornaliera
const MESI = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
const dataImap = (d: Date) => `${d.getUTCDate()}-${MESI[d.getUTCMonth()]}-${d.getUTCFullYear()}`;

const risposta = (obj: unknown, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { ...CORS, "Content-Type": "application/json" } });

async function db(path: string, init: RequestInit = {}, prefer?: string) {
  const headers: Record<string, string> = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" };
  if (prefer) headers["Prefer"] = prefer;
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, { ...init, headers });
  const testo = await r.text();
  if (!r.ok) throw new Error(`database ${r.status}: ${testo.slice(0, 200)}`);
  return testo ? JSON.parse(testo) : null;
}

async function impostazione(c: string): Promise<string> {
  return (await db(`impostazioni?chiave=eq.${c}&select=valore`))?.[0]?.valore ?? "";
}
async function salvaImpostazioni(valori: Record<string, string>) {
  const righe = Object.entries(valori).map(([chiave, valore]) => ({ chiave, valore }));
  await db("impostazioni", { method: "POST", body: JSON.stringify(righe) }, "resolution=merge-duplicates,return=minimal");
}

async function segreto(nome: string): Promise<string | undefined> {
  const e = Deno.env.get(nome); if (e) return e;
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/segreto`, { method: "POST", headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" }, body: JSON.stringify({ p_nome: nome }) });
  if (!r.ok) return undefined; const j = await r.json().catch(() => null); return typeof j === "string" && j ? j : undefined;
}

async function ammesso(auth: string): Promise<boolean> {
  if (!auth) return false;
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/ammesso`, { method: "POST", headers: { apikey: ANON_KEY, Authorization: auth, "Content-Type": "application/json" }, body: "{}" });
  return r.ok && (await r.json()) === true;
}

// Chiamata dal database (cron): la chiave del giro è nella tabella impostazioni.
async function chiaveGiroValida(req: Request): Promise<boolean> {
  const c = req.headers.get("x-chiave"); if (!c) return false;
  const r = await db("impostazioni?chiave=eq.chiave_giro&select=valore");
  return Array.isArray(r) && r.length > 0 && r[0].valore === c;
}

// ── IMAP minimale su TLS, solo comandi di lettura ──
// Il buffer cresce a raddoppio (prima si copiava tutto a ogni pacchetto: con messaggi da diversi MB la funzione superava il limite di risorse, errore 546).
class Imap {
  private conn!: Deno.TlsConn; private buf = new Uint8Array(262144); private len = 0; private tag = 0;
  async apri(host: string, porta: number) { this.conn = await Deno.connectTls({ hostname: host, port: porta }); await this.leggiLinea(); }
  private async riempi(): Promise<void> {
    const b = new Uint8Array(65536); const n = await this.conn.read(b);
    if (n === null) throw new Error("connessione chiusa dal server");
    if (this.len + n > this.buf.length) { const nuovo = new Uint8Array(Math.max(this.buf.length * 2, this.len + n)); nuovo.set(this.buf.subarray(0, this.len)); this.buf = nuovo; }
    this.buf.set(b.subarray(0, n), this.len); this.len += n;
  }
  private consuma(n: number): Uint8Array { const out = this.buf.slice(0, n); this.buf.copyWithin(0, n, this.len); this.len -= n; return out; }
  private async leggiLinea(): Promise<string> {
    while (true) {
      const i = this.buf.subarray(0, this.len).indexOf(13); // \r
      if (i >= 0 && i + 1 < this.len && this.buf[i + 1] === 10) {
        const riga = new TextDecoder().decode(this.buf.subarray(0, i)); this.consuma(i + 2); return riga;
      }
      await this.riempi();
    }
  }
  private async leggiByte(n: number): Promise<Uint8Array> {
    while (this.len < n) await this.riempi();
    return this.consuma(n);
  }
  // Ritorna le righe non taggate (con eventuali letterali) e lo stato finale.
  async comando(cmd: string): Promise<{ righe: { testo: string; letterale?: Uint8Array }[]; stato: string }> {
    const tag = "A" + (++this.tag).toString().padStart(4, "0");
    await this.conn.write(new TextEncoder().encode(`${tag} ${cmd}\r\n`));
    const righe: { testo: string; letterale?: Uint8Array }[] = [];
    while (true) {
      const riga = await this.leggiLinea();
      if (riga.startsWith(tag + " ")) {
        const stato = riga.slice(tag.length + 1);
        if (!/^OK/i.test(stato)) throw new Error("IMAP: " + stato.slice(0, 120));
        return { righe, stato };
      }
      const m = riga.match(/\{(\d+)\}$/);
      if (m) { const lett = await this.leggiByte(Number(m[1])); righe.push({ testo: riga, letterale: lett }); }
      else righe.push({ testo: riga });
    }
  }
  async chiudi() { try { await this.comando("LOGOUT"); } catch { /* */ } try { this.conn.close(); } catch { /* */ } }
}

const quota = (s: string) => `"${s.replace(/\\/g, "\\\\").replace(/"/g, '\\"')}"`;

// Cartella Gmail con tutti i messaggi (attributo \All): tutte le etichette, senza Cestino e Spam. Se non c'è, resta INBOX.
async function apriCasella(imap: Imap): Promise<string> {
  let casella = "INBOX";
  try {
    const elenco = await imap.comando('LIST "" "*"');
    for (const r of elenco.righe) {
      const m = r.testo.match(/^\* LIST \(([^)]*)\) (?:"[^"]*"|NIL) (.+)$/);
      if (m && /\\All\b/i.test(m[1])) { casella = r.letterale ? quota(new TextDecoder().decode(r.letterale)) : m[2]; break; }
    }
  } catch { /* resta INBOX */ }
  try { await imap.comando(`EXAMINE ${casella}`); } // sola lettura
  catch (e) { if (casella === "INBOX") throw e; casella = "INBOX"; await imap.comando("EXAMINE INBOX"); }
  return casella;
}

// ── MIME: estrae gli allegati PDF/XML ──
function intestazioni(testo: string): Record<string, string> {
  const out: Record<string, string> = {}; let ultima = "";
  for (const r of testo.split(/\r?\n/)) {
    if (/^\s/.test(r) && ultima) out[ultima] += " " + r.trim();
    else { const i = r.indexOf(":"); if (i > 0) { ultima = r.slice(0, i).toLowerCase(); out[ultima] = r.slice(i + 1).trim(); } }
  }
  return out;
}
function parametro(valore: string | undefined, nome: string): string | undefined {
  if (!valore) return undefined;
  const m = valore.match(new RegExp(nome + '\\s*=\\s*(?:"([^"]*)"|([^;\\s]+))', "i"));
  return m ? (m[1] ?? m[2]) : undefined;
}
type Allegato = { nome: string; tipo: string; bytes: Uint8Array };
function allegati(raw: string, out: Allegato[] = []): Allegato[] {
  const fineIntest = raw.indexOf("\r\n\r\n");
  const cut = fineIntest >= 0 ? fineIntest : raw.indexOf("\n\n");
  const intest = intestazioni(cut >= 0 ? raw.slice(0, cut) : raw);
  const corpo = cut >= 0 ? raw.slice(cut + (fineIntest >= 0 ? 4 : 2)) : "";
  const tipo = (intest["content-type"] ?? "text/plain").toLowerCase();
  if (tipo.startsWith("multipart/")) {
    const confine = parametro(intest["content-type"], "boundary"); if (!confine) return out;
    for (const parte of corpo.split("--" + confine)) { if (parte.trim() && !parte.startsWith("--")) allegati(parte.replace(/^\r?\n/, ""), out); }
    return out;
  }
  const nome = parametro(intest["content-disposition"], "filename") ?? parametro(intest["content-type"], "name");
  const pdfOxml = /application\/pdf|application\/xml|text\/xml|application\/octet-stream/.test(tipo) && /\.(pdf|xml)$/i.test(nome ?? "");
  if (nome && pdfOxml && (intest["content-transfer-encoding"] ?? "").toLowerCase() === "base64") {
    const bin = atob(corpo.replace(/\s+/g, "")); const bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    out.push({ nome, tipo, bytes });
  }
  return out;
}

// ── Drive: caricamento nella cartella 00 DA LEGGERE con l'autorizzazione del titolare ──
// Come si crea un file su Drive (l'account di servizio non ha spazio e non può crearne: 403 «Service Accounts do not have storage quota»):
//  1) piccolo programma Google Apps Script del titolare (impostazioni.drive_script_url + drive_script_token): crea il file a nome del titolare;
//  2) in alternativa l'autorizzazione OAuth del titolare (funzione google-autorizza, impostazioni.google_refresh_token).
// Se non c'è né l'una né l'altra, la posta non parte.
type Destinazione = { tipo: "script"; url: string; token: string } | { tipo: "oauth"; token: string };
async function destinazioneDrive(): Promise<Destinazione | null> {
  const url = await impostazione("drive_script_url"), tk = await impostazione("drive_script_token");
  if (url && tk) return { tipo: "script", url, token: tk };
  const rt = await impostazione("google_refresh_token");
  const id = Deno.env.get("GOOGLE_OAUTH_CLIENT_ID"), segr = Deno.env.get("GOOGLE_OAUTH_CLIENT_SECRET");
  if (!rt || !id || !segr) return null;
  const r = await fetch("https://oauth2.googleapis.com/token", { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "refresh_token", refresh_token: rt, client_id: id, client_secret: segr }) });
  const j = await r.json();
  if (!j.access_token) throw new Error(`Google ha rifiutato l'autorizzazione del titolare: ${j.error ?? r.status}. Rifare il collegamento (google-autorizza).`);
  return { tipo: "oauth", token: j.access_token };
}
async function caricaSuDrive(dest: Destinazione, cartella: string, nome: string, tipo: string, bytes: Uint8Array) {
  if (dest.tipo === "script") {
    let b = ""; for (let i = 0; i < bytes.length; i += 0x8000) b += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
    const r = await fetch(dest.url, { method: "POST", headers: { "Content-Type": "text/plain" }, body: JSON.stringify({ token: dest.token, cartella, nome, tipo, base64: btoa(b) }) });
    const j = await r.json().catch(() => ({}));
    if (!j.ok) throw new Error(`Drive (script): ${String(j.errore ?? r.status).slice(0, 160)}`);
    return String(j.id ?? "");
  }
  const confine = "conf" + crypto.randomUUID().replace(/-/g, "");
  const meta = JSON.stringify({ name: nome, parents: [cartella] });
  const testa = new TextEncoder().encode(`--${confine}\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${meta}\r\n--${confine}\r\nContent-Type: ${tipo}\r\n\r\n`);
  const coda = new TextEncoder().encode(`\r\n--${confine}--`);
  const corpo = new Uint8Array(testa.length + bytes.length + coda.length);
  corpo.set(testa, 0); corpo.set(bytes, testa.length); corpo.set(coda, testa.length + bytes.length);
  const r = await fetch("https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&supportsAllDrives=true", { method: "POST",
    headers: { Authorization: `Bearer ${dest.token}`, "Content-Type": `multipart/related; boundary=${confine}` }, body: corpo });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(`Drive ${r.status}: ${String(j?.error?.message ?? "").slice(0, 160)}`);
  return j.id as string;
}

const pulisci = (s: string) => s.replace(/[^A-Za-z0-9@._-]+/g, "_").slice(0, 80);

// posta_letti a pagine: senza, oltre le 1000 righe i messaggi già letti verrebbero riletti.
type Letto = { message_id: string; allegati: number; letto_il: string };
async function tuttiILetti(): Promise<Map<string, Letto>> {
  const out = new Map<string, Letto>();
  for (let da = 0; ; da += 1000) {
    const righe: Letto[] = await db(`posta_letti?select=message_id,allegati,letto_il&order=message_id&limit=1000&offset=${da}`);
    for (const r of righe) out.set(r.message_id, r);
    if (righe.length < 1000) break;
  }
  return out;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  if (!(await chiaveGiroValida(req)) && !(await ammesso(req.headers.get("Authorization") || ""))) return risposta({ errore: "accesso non consentito" }, 403);
  const inizio = Date.now();
  const esito = { messaggi_nuovi: 0, allegati_caricati: 0, gia_letti: 0, errori: [] as string[] };
  let imap: Imap | null = null;
  try {
    const usaStorage = (await impostazione("posta_destinazione_storage")) === "si";
    const dest = usaStorage ? null : await destinazioneDrive();
    if (!usaStorage && !dest) return risposta({ esito: "non_configurato", messaggio: "manca il collegamento a Google Drive con l'account del titolare (programma Apps Script o google-autorizza)" });
    const utente = await segreto("EMAIL_SMTP_USER"), chiave = await segreto("EMAIL_SMTP_PASS");
    if (!utente || !chiave) return risposta({ esito: "non_configurato", messaggio: "manca l'accesso alla posta nel Vault" });
    const cartella = usaStorage ? "" : await impostazione("cartella_da_leggere");
    if (!usaStorage && !cartella) return risposta({ esito: "non_configurato", messaggio: "cartella 00 DA LEGGERE non impostata" });
    const fase = (await impostazione("posta_fase")) === "giornaliera" ? "giornaliera" : "storico";
    const mittenti: { email: string }[] = await db("mittenti_attendibili?select=email&attivo=eq.true");
    // allegati: numero = letto; -1 = in lavorazione; -3 = in lavorazione al secondo tentativo (se resta così è bloccato: non si riprova più);
    // -2 = errore di caricamento, da riprovare.
    const letti = await tuttiILetti();

    imap = new Imap(); await imap.apri("imap.gmail.com", 993);
    await imap.comando(`LOGIN ${quota(utente)} ${quota(chiave)}`);
    const casella = await apriCasella(imap);

    // 1) Elenco: per ogni mittente tutti i messaggi (fase storico) o quelli degli ultimi giorni (fase giornaliera).
    const criterio = fase === "giornaliera" ? ` SINCE ${dataImap(new Date(Date.now() - GIORNI_RIPASSO * 86_400_000))}` : "";
    type Voce = { uid: string; mittente: string; id: string; secondo: boolean };
    const daLeggere: Voce[] = [];
    const uidVisti = new Set<string>();
    let trovati = 0, bloccati = 0, inLavorazione = 0, conteggioCompleto = true;
    for (const m of mittenti) {
      if (Date.now() - inizio > 60_000) { conteggioCompleto = false; break; }
      const cerca = await imap.comando(`UID SEARCH FROM ${quota(m.email)}${criterio}`);
      const uids = cerca.righe.filter((r) => r.testo.startsWith("* SEARCH"))
        .flatMap((r) => r.testo.replace("* SEARCH", "").trim().split(/\s+/)).filter((u) => u && !uidVisti.has(u));
      for (const u of uids) uidVisti.add(u);
      trovati += uids.length;
      for (let i = 0; i < uids.length; i += BLOCCO_ID) {
        const blocco = uids.slice(i, i + BLOCCO_ID);
        const ids = new Map<string, string>();
        const teste = await imap.comando(`UID FETCH ${blocco.join(",")} BODY.PEEK[HEADER.FIELDS (MESSAGE-ID)]`);
        for (let k = 0; k < teste.righe.length; k++) {
          const r = teste.righe[k]; if (!r.letterale) continue;
          const u = r.testo.match(/UID (\d+)/)?.[1] ?? teste.righe[k + 1]?.testo.match(/UID (\d+)/)?.[1];
          if (!u) continue;
          const id = new TextDecoder().decode(r.letterale).match(/Message-ID:\s*(<[^>]+>)/i)?.[1];
          if (id) ids.set(u, id);
        }
        for (const u of blocco) {
          const id = ids.get(u) ?? `uid-${u}`;
          const s = letti.get(id);
          if (!s || s.allegati === -2) daLeggere.push({ uid: u, mittente: m.email, id, secondo: false });
          else if (s.allegati === -1 && Date.now() - Date.parse(s.letto_il) > 20 * 60_000) daLeggere.push({ uid: u, mittente: m.email, id, secondo: true });
          else if (s.allegati === -1) inLavorazione++;
          else if (s.allegati === -3) bloccati++;
          else esito.gia_letti++;
        }
      }
    }

    // 2) Lettura: pochi messaggi per giro.
    let lavorati = 0;
    for (const v of daLeggere) {
      if (lavorati >= MAX_MESSAGGI || Date.now() - inizio > 110_000) break;
      lavorati++;
      try {
        // Segno subito il messaggio come «in lavorazione»: se la funzione si ferma per un limite di risorse, non lo riprova all'infinito.
        await db("posta_letti", { method: "POST", body: JSON.stringify({ message_id: v.id, mittente: v.mittente, allegati: v.secondo ? -3 : -1 }) }, "resolution=merge-duplicates,return=minimal");
        const corpo = await imap.comando(`UID FETCH ${v.uid} BODY.PEEK[]`);
        const parte = corpo.righe.find((r) => r.letterale);
        const raw = parte ? new TextDecoder("latin1").decode(parte.letterale!) : "";
        const fine = raw.indexOf("\r\n\r\n");
        const intest = intestazioni(fine >= 0 ? raw.slice(0, fine) : raw);
        const data = new Date(intest["date"] ?? "");
        const dataIso = isNaN(data.getTime()) ? "senza-data" : data.toISOString().slice(0, 10);
        const trovatiAll = allegati(raw);
        for (const a of trovatiAll) {
          if (usaStorage) await conservaAllegatoStorage(a.nome, a.bytes, v.id);
          else if (dest) await caricaSuDrive(dest, cartella, `${dataIso}_${pulisci(v.mittente)}_${pulisci(a.nome)}`, a.tipo.split(";")[0], a.bytes);
          esito.allegati_caricati++;
        }
        await db("posta_letti?message_id=eq." + encodeURIComponent(v.id), { method: "PATCH", body: JSON.stringify({ allegati: trovatiAll.length }) }, "return=minimal");
        esito.messaggi_nuovi++;
      } catch (e) {
        esito.errori.push(`uid ${v.uid}: ${(e as Error).message.slice(0, 140)}`);
        try { await db("posta_letti?message_id=eq." + encodeURIComponent(v.id), { method: "PATCH", body: JSON.stringify({ allegati: -2 }) }, "return=minimal"); } catch { /* */ }
      }
    }

    // 3) Stato della lettura, per la pagina e per sapere quando lo storico è finito.
    const rimasti = daLeggere.length - esito.messaggi_nuovi + inLavorazione;
    const stato: Record<string, string> = {
      posta_fase: fase, posta_casella: casella, posta_trovati: String(trovati), posta_rimasti: String(rimasti),
      posta_bloccati: String(bloccati), posta_conteggio_completo: conteggioCompleto ? "si" : "no", posta_ultimo_giro: new Date().toISOString(),
    };
    if (fase === "storico" && conteggioCompleto && rimasti === 0 && !(await impostazione("posta_storico_completato_il"))) stato.posta_storico_completato_il = new Date().toISOString();
    await salvaImpostazioni(stato);
    return risposta({ esito: "ok", fase, casella, trovati, rimasti, bloccati, conteggio_completo: conteggioCompleto, ...esito, nota: "sola lettura: nessun messaggio modificato" });
  } catch (e) {
    return risposta({ esito: "errore", messaggio: (e as Error).message.slice(0, 200), ...esito }, 500);
  } finally {
    if (imap) await imap.chiudi();
  }
});
