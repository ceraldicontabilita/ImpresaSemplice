// Posta a parole chiave (titolare, 21/11/2026): cerca in tutta la posta (oggetto, testo, allegati) le parole di posta_regole, DA QUALUNQUE MITTENTE,
// salva oggetto e testo in posta_messaggi, scarica SEMPRE tutti gli allegati su Drive (anche quelli dentro una PEC o un .eml allegato) («00 DA LEGGERE», dove li legge il lettore dei documenti)
// e li registra in posta_allegati. Il giudizio «da elaborare / da cestinare» si dà solo dal contenuto letto (posta_valuta_allegati), mai dal nome.
// Sola lettura sulla casella (IMAP EXAMINE): non etichetta, non sposta, non cancella. Non tocca posta-leggi (mittenti attendibili): i PDF e XML dei
// mittenti attendibili li scarica già posta-leggi, qui si registrano soltanto. Gli allegati dei messaggi spediti da noi non si scaricano (file nostri).
// Ricerca: comando Gmail X-GM-RAW (stessa sintassi della ricerca di Gmail); cartella «Tutti i messaggi» (senza Cestino e Spam).
// Fasi (impostazioni.posta_parole_fase): storico = tutta la posta, giornaliera = ultimi 3 giorni. Esclusioni: impostazioni.posta_parole_esclusioni
// e lista dei mittenti da scartare (tabella posta_mittenti_scartati, 0567-0568: -from:<indirizzo> oppure -(<criterio Gmail>)).
// Corpo: { azione: "mittenti" } = statistica di chi manda più messaggi tra quelli che scattano (non salva nulla); { senza_scarti: true } = ricerca senza la lista scarti.
// Un messaggio si segna completo (uid) solo a fine lavoro; se la funzione si ferma a metà si riprova al giro dopo, al massimo 3 volte (posta_messaggi.tentativi).
// Accesso: utente ammesso (JWT + ammesso()) oppure la chiave del giro (header x-chiave = impostazioni.chiave_giro). verify_jwt = false.
// Segreti: EMAIL_SMTP_USER e EMAIL_SMTP_PASS (Vault o variabili). Drive: programma Apps Script del titolare (drive_script_url + drive_script_token).
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { conservaAllegatoStorage } from "../_shared/posta-storage.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const ORIGINE = "https://impresasemplice.onrender.com";
const CORS = { "Access-Control-Allow-Origin": ORIGINE, "Access-Control-Allow-Headers": "content-type, authorization, apikey, x-chiave", "Access-Control-Allow-Methods": "POST, OPTIONS", "Vary": "Origin" };
const MAX_MESSAGGI = 12;         // messaggi completi per giro (il cron riparte ogni 5 minuti; il tempo massimo del giro comunque lo ferma)
const MAX_BYTE_MESSAGGIO = 12_000_000; // oltre questa misura si salvano solo oggetto e mittente (allegati da scaricare a mano)
const MAX_BYTE_ALLEGATO = 15_000_000;
const BLOCCO_ID = 200;
const GIORNI_GIORNALIERA = 3;
const TEMPO_MAX = 100_000;

const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { ...CORS, "Content-Type": "application/json" } });

async function db(path: string, init: RequestInit = {}, prefer?: string) {
  const headers: Record<string, string> = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" };
  if (prefer) headers["Prefer"] = prefer;
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, { ...init, headers });
  const testo = await r.text();
  if (!r.ok) throw new Error(`database ${r.status}: ${testo.slice(0, 200)}`);
  return testo ? JSON.parse(testo) : null;
}
async function impostazione(c: string): Promise<string> { return (await db(`impostazioni?chiave=eq.${c}&select=valore`))?.[0]?.valore ?? ""; }
async function salvaImpostazioni(valori: Record<string, string>) {
  await db("impostazioni", { method: "POST", body: JSON.stringify(Object.entries(valori).map(([chiave, valore]) => ({ chiave, valore }))) }, "resolution=merge-duplicates,return=minimal");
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
async function chiaveGiroValida(req: Request): Promise<boolean> {
  const c = req.headers.get("x-chiave"); if (!c) return false;
  const r = await db("impostazioni?chiave=eq.chiave_giro&select=valore");
  return Array.isArray(r) && r.length > 0 && r[0].valore === c;
}

// ── IMAP minimale su TLS, solo comandi di lettura (stesso schema di posta-leggi) ──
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
      const i = this.buf.subarray(0, this.len).indexOf(13);
      if (i >= 0 && i + 1 < this.len && this.buf[i + 1] === 10) { const riga = new TextDecoder().decode(this.buf.subarray(0, i)); this.consuma(i + 2); return riga; }
      await this.riempi();
    }
  }
  private async leggiByte(n: number): Promise<Uint8Array> { while (this.len < n) await this.riempi(); return this.consuma(n); }
  async comando(cmd: string): Promise<{ righe: { testo: string; letterale?: Uint8Array }[]; stato: string }> {
    const tag = "P" + (++this.tag).toString().padStart(4, "0");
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
      if (m) { const lett = await this.leggiByte(Number(m[1])); righe.push({ testo: riga, letterale: lett }); } else righe.push({ testo: riga });
    }
  }
  async chiudi() { try { await this.comando("LOGOUT"); } catch { /* */ } try { this.conn.close(); } catch { /* */ } }
}
const quota = (s: string) => `"${s.replace(/\\/g, "\\\\").replace(/"/g, '\\"')}"`;
async function apriCasella(imap: Imap): Promise<string> {
  let casella = "INBOX";
  try {
    const elenco = await imap.comando('LIST "" "*"');
    for (const r of elenco.righe) {
      const m = r.testo.match(/^\* LIST \(([^)]*)\) (?:"[^"]*"|NIL) (.+)$/);
      if (m && /\\All\b/i.test(m[1])) { casella = r.letterale ? quota(new TextDecoder().decode(r.letterale)) : m[2]; break; }
    }
  } catch { /* resta INBOX */ }
  try { await imap.comando(`EXAMINE ${casella}`); } catch (e) { if (casella === "INBOX") throw e; casella = "INBOX"; await imap.comando("EXAMINE INBOX"); }
  return casella;
}

// ── Testo e MIME ──
const senzaAccenti = (s: string) => s.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
function bytesDaLatin1(s: string): Uint8Array { const b = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) b[i] = s.charCodeAt(i) & 255; return b; }
function decodificaCharset(b: Uint8Array, charset?: string): string {
  const cs = (charset ?? "utf-8").toLowerCase().replace(/^"|"$/g, "");
  try { return new TextDecoder(cs === "us-ascii" ? "utf-8" : cs).decode(b); } catch { return new TextDecoder("utf-8").decode(b); }
}
function qpBytes(s: string): Uint8Array {
  const t = s.replace(/=\r?\n/g, ""); const out: number[] = [];
  for (let i = 0; i < t.length; i++) {
    if (t[i] === "=" && /^[0-9A-Fa-f]{2}$/.test(t.slice(i + 1, i + 3))) { out.push(parseInt(t.slice(i + 1, i + 3), 16)); i += 2; } else out.push(t.charCodeAt(i) & 255);
  }
  return new Uint8Array(out);
}
function parolaMime(testo: string): string { // =?charset?B|Q?...?=
  return testo.replace(/=\?([^?]+)\?([BbQq])\?([^?]*)\?=/g, (_m, cs, enc, v) => {
    try {
      const b = /b/i.test(enc) ? Uint8Array.from(atob(v), (c) => c.charCodeAt(0)) : qpBytes(v.replace(/_/g, " "));
      return decodificaCharset(b, cs);
    } catch { return v; }
  }).replace(/\?=\s+=\?/g, "");
}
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
  // nome*=utf-8''... (RFC 2231) oppure nome="..." oppure nome=...
  const r2231 = valore.match(new RegExp(nome + "\\*\\s*=\\s*([^']*)'[^']*'([^;\\s]+)", "i"));
  if (r2231) { try { return decodeURIComponent(r2231[2]); } catch { return r2231[2]; } }
  const m = valore.match(new RegExp(nome + '\\s*=\\s*(?:"([^"]*)"|([^;\\s]+))', "i"));
  return m ? parolaMime(m[1] ?? m[2]) : undefined;
}
type Allegato = { nome: string; tipo: string; bytes: Uint8Array; interno?: boolean };
type Contenuto = { testo: string[]; html: string[]; allegati: Allegato[] };
function corpoBytes(corpo: string, codifica: string): Uint8Array {
  if (codifica === "base64") { try { return Uint8Array.from(atob(corpo.replace(/\s+/g, "")), (c) => c.charCodeAt(0)); } catch { return new Uint8Array(0); } }
  if (codifica === "quoted-printable") return qpBytes(corpo);
  return bytesDaLatin1(corpo);
}
function percorri(raw: string, out: Contenuto, livello = 0) {
  if (livello > 8) return;
  const f1 = raw.indexOf("\r\n\r\n"), f2 = raw.indexOf("\n\n");
  const cut = f1 >= 0 ? f1 : f2; const lunghezzaSep = f1 >= 0 ? 4 : 2;
  const intest = intestazioni(cut >= 0 ? raw.slice(0, cut) : raw);
  const corpo = cut >= 0 ? raw.slice(cut + lunghezzaSep) : "";
  const tipo = (intest["content-type"] ?? "text/plain").toLowerCase();
  if (tipo.startsWith("multipart/")) {
    const confine = parametro(intest["content-type"], "boundary"); if (!confine) return;
    for (const parte of corpo.split("--" + confine)) { if (parte.trim() && !parte.startsWith("--")) percorri(parte.replace(/^\r?\n/, ""), out, livello + 1); }
    return;
  }
  const nome = parametro(intest["content-disposition"], "filename") ?? parametro(intest["content-type"], "name");
  const disp = (intest["content-disposition"] ?? "").toLowerCase();
  const cod = (intest["content-transfer-encoding"] ?? "7bit").toLowerCase().trim();
  if (tipo.startsWith("message/rfc822") && !nome) { percorri(corpo, out, livello + 1); return; } // messaggio inoltrato: si legge anche lui
  if (nome) {
    // le immagini incorporate nel corpo (logo, firma) hanno Content-ID e non sono allegati veri
    if (intest["content-id"] && !disp.startsWith("attachment") && tipo.startsWith("image/")) return;
    const bytes = corpoBytes(corpo, cod);
    out.allegati.push({ nome: nome.replace(/[\\/]/g, "_"), tipo: tipo.split(";")[0], bytes });
    // Email dentro l'email (PEC: postacert.eml; inoltri come allegato .eml): si apre e si prendono anche i suoi allegati e il suo testo (23/11/2026)
    if (tipo.startsWith("message/rfc822") || /\.eml$/i.test(nome)) {
      const prima = out.allegati.length;
      percorri(new TextDecoder("latin1").decode(bytes), out, livello + 1);
      for (let i = prima; i < out.allegati.length; i++) out.allegati[i].interno = true;
    }
    return;
  }
  if (tipo.startsWith("text/plain")) out.testo.push(decodificaCharset(corpoBytes(corpo, cod), parametro(intest["content-type"], "charset")));
  else if (tipo.startsWith("text/html")) out.html.push(decodificaCharset(corpoBytes(corpo, cod), parametro(intest["content-type"], "charset")));
}
function htmlInTesto(h: string): string {
  return h.replace(/<(style|script)[\s\S]*?<\/\1>/gi, " ").replace(/<br\s*\/?>|<\/(p|div|tr|li|h\d)>/gi, "\n").replace(/<[^>]+>/g, " ")
    .replace(/&nbsp;/g, " ").replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;/g, "'")
    .replace(/[ \t]+/g, " ").replace(/\n\s*\n+/g, "\n").trim();
}
async function sha256(b: Uint8Array): Promise<string> { return [...new Uint8Array(await crypto.subtle.digest("SHA-256", b))].map((x) => x.toString(16).padStart(2, "0")).join(""); }
const pulisci = (s: string) => s.replace(/[^A-Za-z0-9@._-]+/g, "_").slice(0, 80);

// ── Drive (programma Apps Script del titolare) ──
async function caricaSuDrive(url: string, token: string, cartella: string, nome: string, tipo: string, bytes: Uint8Array): Promise<string> {
  let b = ""; for (let i = 0; i < bytes.length; i += 0x8000) b += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  const r = await fetch(url, { method: "POST", headers: { "Content-Type": "text/plain" }, body: JSON.stringify({ token, cartella, nome, tipo, base64: btoa(b) }) });
  const j = await r.json().catch(() => ({}));
  if (!j.ok || !j.id) throw new Error(`Drive (script): ${String(j.errore ?? r.status).slice(0, 160)}`);
  return String(j.id);
}

// ── Regole ──
type Regola = { parola: string; area: string; solo_oggetto: boolean };
type Scarto = { mittente: string; criterio: string | null };
function ricerca(regole: Regola[], esclusioni: string, giorni: number | null, scartati: Scarto[] = []): string {
  const termini = regole.map((r) => {
    const p = senzaAccenti(r.parola);
    const t = /[^a-z0-9]/.test(p) ? `"${p}"` : p;
    return r.solo_oggetto ? `subject:${t}` : t;
  });
  // mittenti da scartare (posta_mittenti_scartati): -from:<indirizzo>, oppure -(<criterio Gmail>) se la riga ha un criterio (es. «from:x subject:y»)
  const fuori = scartati.map((m) => m.criterio ? `-(${m.criterio.replace(/[^A-Za-z0-9@._:\-\s"]/g, "")})` : `-from:${m.mittente.replace(/[^A-Za-z0-9@._-]/g, "")}`).join(" ");
  return `{${termini.join(" ")}} ${esclusioni}${giorni ? ` newer_than:${giorni}d` : ""} ${fuori}`.trim();
}
function regoleScattate(regole: Regola[], oggetto: string, testo: string): Regola[] {
  const o = senzaAccenti(oggetto), t = senzaAccenti(oggetto + "\n" + testo);
  return regole.filter((r) => {
    const p = senzaAccenti(r.parola).replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    const re = new RegExp(`(^|[^a-z0-9])${p}([^a-z0-9]|$)`);
    return re.test(r.solo_oggetto ? o : t);
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  if (!(await chiaveGiroValida(req)) && !(await ammesso(req.headers.get("Authorization") || ""))) return risposta({ errore: "accesso non consentito" }, 403);
  const inizio = Date.now();
  const esito = { messaggi_nuovi: 0, allegati_scaricati: 0, allegati_gia_noti: 0, giudicati: 0, errori: [] as string[] };
  let imap: Imap | null = null;
  try {
    const corpoReq = await req.json().catch(() => ({}));
    const usaStorage = (await impostazione("posta_destinazione_storage")) === "si";
    const url = usaStorage ? "" : await impostazione("drive_script_url");
    const tk = usaStorage ? "" : await impostazione("drive_script_token");
    if (!usaStorage && (!url || !tk)) return risposta({ esito: "non_configurato", messaggio: "manca il programma Apps Script del titolare (drive_script_url)" });
    const utente = await segreto("EMAIL_SMTP_USER"), chiave = await segreto("EMAIL_SMTP_PASS");
    if (!utente || !chiave) return risposta({ esito: "non_configurato", messaggio: "manca l'accesso alla posta nel Vault" });
    const cartella = usaStorage ? "" : await impostazione("cartella_da_leggere");
    if (!usaStorage && !cartella) return risposta({ esito: "non_configurato", messaggio: "cartella 00 DA LEGGERE non impostata" });
    const fase = (corpoReq?.fase ?? await impostazione("posta_parole_fase")) === "giornaliera" ? "giornaliera" : "storico";
    const esclusioni = (await impostazione("posta_parole_esclusioni")) || "";
    const regole: Regola[] = await db("posta_regole?select=parola,area,solo_oggetto&attiva=eq.true&order=id");
    if (!regole.length) return risposta({ esito: "ok", messaggio: "nessuna parola attiva" });
    const attendibili = new Set<string>(((await db("mittenti_attendibili?select=email&attivo=eq.true")) as { email: string }[]).map((m) => m.email.toLowerCase()));
    const scartati: Scarto[] = ((await db("posta_mittenti_scartati?select=mittente,criterio&attivo=eq.true&order=id")) as Scarto[]).map((m) => ({ mittente: m.mittente.toLowerCase(), criterio: m.criterio ? m.criterio.toLowerCase() : null }));

    // UID già presi (posta_messaggi), a pagine
    const noti = new Set<string>();
    for (let da = 0; ; da += 1000) {
      const righe: { uid: string }[] = await db(`posta_messaggi?select=uid&order=message_id&limit=1000&offset=${da}`);
      for (const r of righe) if (r.uid) noti.add(r.uid);
      if (righe.length < 1000) break;
    }

    imap = new Imap(); await imap.apri("imap.gmail.com", 993);
    await imap.comando(`LOGIN ${quota(utente)} ${quota(chiave)}`);
    const casella = await apriCasella(imap);
    // corpoReq.senza_scarti = true: ricerca SENZA la lista dei mittenti scartati (serve a contare chi manderebbe più messaggi)
    const q = ricerca(regole, esclusioni, fase === "giornaliera" ? GIORNI_GIORNALIERA : null, corpoReq?.senza_scarti ? [] : scartati);
    const cerca = await imap.comando(`UID SEARCH X-GM-RAW ${quota(q)}`);
    const uids = cerca.righe.filter((r) => r.testo.startsWith("* SEARCH")).flatMap((r) => r.testo.replace("* SEARCH", "").trim().split(/\s+/)).filter(Boolean);
    // Statistica dei mittenti (solo lettura, non salva nulla): { azione: "mittenti" } = chi manda più messaggi tra quelli che scattano
    if (corpoReq?.azione === "mittenti") {
      const conta = new Map<string, { n: number; esempio: string }>();
      for (let i = 0; i < uids.length && Date.now() - inizio < TEMPO_MAX; i += BLOCCO_ID) {
        const r = await imap.comando(`UID FETCH ${uids.slice(i, i + BLOCCO_ID).join(",")} (BODY.PEEK[HEADER.FIELDS (FROM SUBJECT)])`);
        for (const riga of r.righe) {
          if (!riga.letterale) continue;
          const h = intestazioni(new TextDecoder("latin1").decode(riga.letterale));
          const da = parolaMime(h["from"] ?? ""); const m = (da.match(/<([^>]+)>/)?.[1] ?? da).trim().toLowerCase();
          const v = conta.get(m) ?? { n: 0, esempio: parolaMime(h["subject"] ?? "").slice(0, 70) }; v.n++; conta.set(m, v);
        }
      }
      const elenco = [...conta.entries()].sort((a, b) => b[1].n - a[1].n).slice(0, 120).map(([mittente, v]) => ({ mittente, n: v.n, esempio: v.esempio }));
      return risposta({ esito: "ok", azione: "mittenti", trovati: uids.length, letti: [...conta.values()].reduce((x, v) => x + v.n, 0), mittenti_diversi: conta.size, elenco });
    }
    const nuovi = uids.filter((u) => !noti.has(u)).sort((a, b) => Number(b) - Number(a)); // dal più recente

    // Misura di ogni messaggio nuovo (solo i primi blocchi: si lavora poche unità per giro)
    const candidati = nuovi.slice(0, MAX_MESSAGGI * 6);
    const misure = new Map<string, number>();
    for (let i = 0; i < candidati.length; i += BLOCCO_ID) {
      const blocco = candidati.slice(i, i + BLOCCO_ID);
      const r = await imap.comando(`UID FETCH ${blocco.join(",")} (RFC822.SIZE)`);
      for (const riga of r.righe) { const m = riga.testo.match(/UID (\d+)/), s = riga.testo.match(/RFC822\.SIZE (\d+)/); if (m && s) misure.set(m[1], Number(s[1])); }
    }

    let lavorati = 0;
    for (const uid of candidati) {
      if (lavorati >= MAX_MESSAGGI || Date.now() - inizio > TEMPO_MAX) break;
      lavorati++;
      let idCorrente = "";
      try {
        const dimensione = misure.get(uid) ?? 0;
        const grande = dimensione > MAX_BYTE_MESSAGGIO;
        const f = await imap.comando(grande ? `UID FETCH ${uid} (BODY.PEEK[HEADER])` : `UID FETCH ${uid} (BODY.PEEK[])`);
        const parte = f.righe.find((r) => r.letterale);
        const raw = parte ? new TextDecoder("latin1").decode(parte.letterale!) : "";
        const fine = raw.indexOf("\r\n\r\n");
        const intest = intestazioni(fine >= 0 ? raw.slice(0, fine) : raw);
        const messageId = intest["message-id"]?.match(/<[^>]+>/)?.[0] ?? `uid-${uid}`;
        const oggetto = parolaMime(intest["subject"] ?? "").slice(0, 500);
        const daChi = parolaMime(intest["from"] ?? "");
        const mittente = (daChi.match(/<([^>]+)>/)?.[1] ?? daChi).trim().toLowerCase();
        const d = new Date(intest["date"] ?? ""); const dataIso = isNaN(d.getTime()) ? null : d.toISOString();
        const contenuto: Contenuto = { testo: [], html: [], allegati: [] };
        if (!grande) percorri(raw, contenuto);
        let testo = contenuto.testo.join("\n").trim();
        if (!testo && contenuto.html.length) testo = htmlInTesto(contenuto.html.join("\n"));
        testo = testo.slice(0, 20000);
        const scattate = regoleScattate(regole, oggetto, testo);
        const nota = grande ? `messaggio molto grande (${Math.round(dimensione / 1e6)} MB): solo intestazione, allegati da scaricare a mano`
          : scattate.length ? null : "trovato da Gmail (parola nell'allegato o forma simile)";
        // Il messaggio si segna «completo» (uid) solo a fine lavoro: se la funzione si ferma a metà, al giro dopo si riprova (al massimo 3 volte).
        const prec = (await db(`posta_messaggi?select=tentativi&message_id=eq.${encodeURIComponent(messageId)}`))?.[0];
        const tentativi = (prec?.tentativi ?? 0) + 1;
        const bloccato = tentativi > 3;
        await db("posta_messaggi", { method: "POST", body: JSON.stringify({
          message_id: messageId, uid: bloccato ? uid : null, mittente, oggetto, data: dataIso, testo: testo || null, tentativi,
          regole: [...new Set(scattate.map((r) => r.parola))], aree: [...new Set(scattate.map((r) => r.area))], n_allegati: contenuto.allegati.length,
          nota: bloccato ? "fermato dopo 3 tentativi: allegati da guardare a mano" : nota }) },
          "resolution=merge-duplicates,return=minimal");
        idCorrente = messageId;
        if (bloccato) { esito.errori.push(`uid ${uid}: fermato dopo 3 tentativi`); continue; }
        const nostro = mittente === utente.toLowerCase(); // messaggio spedito da noi: gli allegati sono file nostri, già in archivio
        // Allegati: sempre scaricati (tranne i PDF/XML dei mittenti attendibili, che scarica già posta-leggi)
        for (const a of contenuto.allegati) {
          if (a.bytes.length === 0 || a.bytes.length > MAX_BYTE_ALLEGATO) {
            await db("posta_allegati?on_conflict=message_id,nome,sha256", { method: "POST", body: JSON.stringify({ message_id: messageId, nome: a.nome, tipo: a.tipo, dimensione: a.bytes.length, sha256: "vuoto-" + a.bytes.length,
              giudizio: "da_valutare", motivo: a.bytes.length === 0 ? "allegato vuoto" : "troppo grande: scaricare a mano" }) }, "resolution=ignore-duplicates,return=minimal");
            continue;
          }
          const hash = await sha256(a.bytes);
          if (nostro) {
            await db("posta_allegati?on_conflict=message_id,nome,sha256", { method: "POST", body: JSON.stringify({ message_id: messageId, nome: a.nome, tipo: a.tipo, dimensione: a.bytes.length, sha256: hash,
              giudizio: "da_valutare", motivo: "inviato da noi: non scaricato (file nostro)" }) }, "resolution=ignore-duplicates,return=minimal");
            continue;
          }
          if (attendibili.has(mittente) && !a.interno && /\.(pdf|xml)$/i.test(a.nome)) { // posta-leggi non apre le PEC: gli allegati interni li scarica questa funzione
            await db("posta_allegati?on_conflict=message_id,nome,sha256", { method: "POST", body: JSON.stringify({ message_id: messageId, nome: a.nome, tipo: a.tipo, dimensione: a.bytes.length, sha256: hash,
              giudizio: "da_elaborare", motivo: "lo scarica posta-leggi (mittente attendibile)" }) }, "resolution=ignore-duplicates,return=minimal");
            esito.allegati_gia_noti++; continue;
          }
          if (usaStorage) {
            const percorso = await conservaAllegatoStorage(a.nome, a.bytes, messageId);
            const allegato = { message_id: messageId, nome: a.nome, tipo: a.tipo, dimensione: a.bytes.length, sha256: hash, percorso_storage: percorso };
            await db("posta_allegati?on_conflict=message_id,nome,sha256", { method:"POST", body:JSON.stringify(allegato) }, "resolution=merge-duplicates,return=minimal");
            esito.allegati_scaricati++;
            continue;
          }
          const uguale = await db(`posta_allegati?select=drive_id,giudizio,motivo&sha256=eq.${hash}&drive_id=not.is.null&limit=1`);
          let driveId: string | null = uguale?.[0]?.drive_id ?? null;
          // Stesso contenuto già nel gestionale (documenti.sha256 con posizione su Drive): non si riscarica, si usa quel file (23/11/2026).
          let giaDoc = false;
          if (!driveId) {
            const doc = await db(`documenti?select=documenti_posizioni(drive_id)&sha256=eq.${hash}&limit=1`);
            driveId = (doc?.[0]?.documenti_posizioni ?? []).find((x: { drive_id: string | null }) => x.drive_id)?.drive_id ?? null;
            giaDoc = !!driveId;
          }
          if (driveId) esito.allegati_gia_noti++;
          else { driveId = await caricaSuDrive(url, tk, cartella, `${(dataIso ?? "senza-data").slice(0, 10)}_${pulisci(mittente)}_${pulisci(a.nome)}`, a.tipo, a.bytes); esito.allegati_scaricati++; }
          await db("posta_allegati?on_conflict=message_id,nome,sha256", { method: "POST", body: JSON.stringify({ message_id: messageId, nome: a.nome, tipo: a.tipo, dimensione: a.bytes.length, sha256: hash,
            drive_id: driveId, giudizio: uguale?.[0]?.giudizio ?? "da_valutare", motivo: uguale?.[0] ? "stesso file già scaricato" : giaDoc ? "stesso file già nel gestionale" : null }) }, "resolution=ignore-duplicates,return=minimal");
        }
        await db(`posta_messaggi?message_id=eq.${encodeURIComponent(messageId)}`, { method: "PATCH", body: JSON.stringify({ uid }) }, "return=minimal");
        esito.messaggi_nuovi++;
      } catch (e) {
        esito.errori.push(`uid ${uid}: ${(e as Error).message.slice(0, 140)}`);
        // Errore dopo aver salvato il messaggio (per esempio Drive): l'uid resta vuoto, così al giro dopo si riprova (gli allegati già presi non si ripetono).
        // Errore prima di salvarlo (messaggio illeggibile): si ricorda l'uid, così non blocca i successivi.
        try {
          if (idCorrente) await db(`posta_messaggi?message_id=eq.${encodeURIComponent(idCorrente)}`, { method: "PATCH", body: JSON.stringify({ nota: "allegati da riprovare: " + (e as Error).message.slice(0, 120) }) }, "return=minimal");
          else await db("posta_messaggi", { method: "POST", body: JSON.stringify({ message_id: `errore-uid-${uid}`, uid, nota: "errore di lettura: " + (e as Error).message.slice(0, 120), n_allegati: 0 }) }, "resolution=ignore-duplicates,return=minimal");
        } catch { /* */ }
      }
    }

    // Giudizio dagli allegati letti dal lettore dei documenti
    try {
      const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/posta_valuta_allegati`, { method: "POST", headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" }, body: "{}" });
      const j = await r.json().catch(() => 0); if (r.ok) esito.giudicati = Number(j) || 0;
    } catch { /* */ }

    const rimasti = nuovi.length - esito.messaggi_nuovi;
    await salvaImpostazioni({ posta_parole_trovati: String(uids.length), posta_parole_rimasti: String(Math.max(rimasti, 0)), posta_parole_ultimo_giro: new Date().toISOString(), posta_parole_fase_attuale: fase });
    return risposta({ esito: "ok", fase, casella, trovati: uids.length, rimasti: Math.max(rimasti, 0), ...esito, nota: "sola lettura: nessun messaggio modificato" });
  } catch (e) {
    return risposta({ esito: "errore", messaggio: (e as Error).message.slice(0, 200), ...esito }, 500);
  } finally {
    if (imap) await imap.chiudi();
  }
});
