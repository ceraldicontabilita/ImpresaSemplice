// Riconosce dall'XML fatture e corrispettivi RT e conserva l'originale prima della registrazione.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { decodeBase64, encodeBase64 } from "jsr:@std/encoding@1/base64";
import { estraiP7m, impronta } from "../_shared/contenitore-p7m.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const ORIGINE = "https://impresasemplice.onrender.com";
const CORS = { "Access-Control-Allow-Origin": ORIGINE, "Access-Control-Allow-Headers": "content-type, authorization, apikey, x-client-info", "Access-Control-Allow-Methods": "POST, OPTIONS", "Vary": "Origin" };
const rispondi = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json", ...CORS } });
const admin = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}` };
const json = { ...admin, "Content-Type": "application/json" };
const limite = 20_000_000;

async function ammesso(auth: string): Promise<boolean> {
  if (!auth) return false;
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/ammesso`, { method: "POST", headers: { apikey: ANON_KEY, Authorization: auth, "Content-Type": "application/json" }, body: "{}" });
  return r.ok && (await r.json()) === true;
}

type Categoria = "fatture" | "corrispettivi" | "altri";
type Analisi = { categoria: "fatture" | "corrispettivi"; ammessi: number; scartati: number } | { categoria: "altri" };

async function analizza(base64: string): Promise<Analisi> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/analizza_xml_importazione`, { method: "POST", headers: json,
    body: JSON.stringify({ p_base64: base64 }) });
  if (!r.ok) throw new Error("Impossibile riconoscere il tipo di XML. Riprova.");
  const esito = await r.json();
  if (esito?.categoria === "altri") return esito;
  if ((esito?.categoria === "fatture" || esito?.categoria === "corrispettivi")
      && Number.isInteger(esito.ammessi) && Number.isInteger(esito.scartati)) return esito;
  throw new Error("Risposta inattesa durante il riconoscimento dell’XML");
}

async function conserva(nome: string, originale: Uint8Array, firmato: boolean, categoria: Categoria): Promise<void> {
  const ext = firmato ? "p7m" : "xml";
  const tipo = firmato ? "application/octet-stream" : "application/xml";
  const percorso = `${categoria}/${await impronta(originale)}.${ext}`;
  const form = new FormData();
  form.append("metadata", JSON.stringify({ nome }));
  form.append("cacheControl", "0");
  form.append("file", new Blob([Uint8Array.from(originale)], { type: tipo }), `originale.${ext}`);
  const r = await fetch(`${SUPABASE_URL}/storage/v1/object/archivio-originali/${percorso}`,
    { method: "POST", headers: { ...admin, "x-upsert": "false" }, body: form });
  if (r.ok || r.status === 409) return;
  const j = await r.json().catch(() => ({}));
  if (String(j.statusCode) === "409" || j.error === "Duplicate" || j.code === "ResourceAlreadyExists") return;
  throw new Error("Impossibile conservare l’originale in archivio");
}

async function leggi(nome: string, base64: string, giaArchiviato = false) {
  const errore = (motivo: string) => ({ nome, esito: "errore", motivo, archiviato: false });
  if (!nome || !base64) return errore("file vuoto");
  if (!/\.(xml|p7m)$/i.test(nome)) return errore("scegli una fattura XML o P7M");
  if (base64.length > Math.ceil(limite / 3) * 4) return errore("file superiore a 20 MB");
  const originale = decodeBase64(base64);
  if (!originale.length || originale.length > limite) return errore("dimensione fuori dal limite di 20 MB");
  const firmato = /\.p7m$/i.test(nome);
  const xml = firmato ? estraiP7m(originale) : originale;
  const daLeggere = xml && firmato ? encodeBase64(xml) : base64;
  const analisi: Analisi = xml ? await analizza(daLeggere) : { categoria: "altri" };
  const { categoria } = analisi;
  if (analisi.categoria !== "altri" && analisi.ammessi === 0) {
    const data = categoria === "corrispettivi" ? "Data chiusura" : "Data documento";
    return { nome, categoria, esito: "fuori_periodo", archiviato: false,
      motivo: categoria === "fatture"
        ? "Data documento mancante, non valida o anteriore al 1° gennaio 2026"
        : data + " fuori dal 2026, assente o non valida", scartate_periodo: analisi.scartati };
  }
  if (!giaArchiviato) await conserva(nome, originale, firmato, categoria);
  const archiviato = { nome, archiviato: true, categoria };
  if (categoria === "altri" || !xml) return { ...archiviato, esito: "conservato",
    motivo: xml ? "Nessun tracciato fattura o corrispettivi RT riconosciuto" : "Contenuto P7M non leggibile" };
  const nomeXml = firmato ? nome.replace(/(?:\.xml)?\.p7m$/i, ".xml") : nome;
  let r: Response;
  try {
    r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/carica_fattura_xml`, { method: "POST", headers: json,
      body: JSON.stringify({ p_nome: nomeXml, p_base64: daLeggere, p_drive_id: null, p_percorso: null }) });
  } catch {
    return { ...archiviato, esito: "errore", motivo: "Registrazione temporaneamente non disponibile. Riprova." };
  }
  const j = await r.json().catch(() => ({}));
  if (!r.ok) return { ...archiviato, esito: "errore", motivo: String(j?.message ?? r.status).slice(0, 200) };
  let esito = j.esito;
  let motivo = j.motivo ?? null;
  if (esito === "gia_presente") {
    try {
      const stato = await fetch(`${SUPABASE_URL}/rest/v1/documenti?select=esito_lettura,motivo&id=eq.${encodeURIComponent(j.documento_id)}`, { headers: admin });
      const [doc] = stato.ok ? await stato.json() : [];
      if (!doc || doc.esito_lettura !== "letto") {
        esito = doc?.esito_lettura || "conservato";
        motivo = doc?.motivo || "Esito della registrazione da verificare";
      }
    } catch { esito = "conservato"; motivo = "Esito della registrazione da verificare"; }
  }
  if (categoria === "fatture" && (esito === "letto" || esito === "gia_presente")) {
    try {
      const contatti = await fetch(`${SUPABASE_URL}/rest/v1/rpc/fornitore_contatti_da_xml`, { method: "POST", headers: json,
        body: JSON.stringify({ p_base64: daLeggere }) });
      if (!contatti.ok) motivo = "Dati cedente da rileggere";
    } catch { motivo = "Dati cedente da rileggere"; }
  }
  const scartate = Number(j.scartate_periodo) || 0;
  const notaPeriodo = scartate === 1 ? "1 fattura esclusa per data" : `${scartate} fatture escluse per data`;
  if (scartate) motivo = [motivo, notaPeriodo].filter(Boolean).join(". ");
  return { ...archiviato, esito, motivo, documento_id: j.documento_id ?? null, scartate_periodo: scartate, impronta_xml: await impronta(xml) };
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return rispondi({ errore: "usare POST" }, 405);
  const auth = req.headers.get("Authorization") || "";
  const interna = Boolean(SERVICE_KEY) && auth === admin.Authorization;
  if (!interna && !(await ammesso(auth))) return rispondi({ errore: "accesso non consentito" }, 403);
  let c: {file?: {nome?: string; base64?: string}[]; percorso_storage?: string; nome?: string};
  try { c = await req.json(); } catch { return rispondi({ errore: "corpo non valido" }, 400); }
  if (c.percorso_storage) {
    if (!interna) return rispondi({ errore: "accesso non consentito" }, 403);
    const indirizzo = /^altri\/([0-9a-f]{64})\.(xml|p7m)$/.exec(c.percorso_storage);
    if (!indirizzo) return rispondi({ errore: "originale Storage non valido" }, 400);
    const r = await fetch(`${SUPABASE_URL}/storage/v1/object/archivio-originali/${c.percorso_storage}`, {
      headers: admin, signal: AbortSignal.timeout(18000),
    });
    if (!r.ok) return rispondi({ errore: "originale Storage non disponibile" }, 503);
    const originale = new Uint8Array(await r.arrayBuffer());
    if (originale.length > limite || await impronta(originale) !== indirizzo[1]) {
      return rispondi({ errore: "impronta o dimensione diversa" }, 422);
    }
    const nome = String(c.nome ?? "").slice(0, 200);
    const esito = await leggi(nome, encodeBase64(originale), true);
    return rispondi(esito, esito.esito === "errore" ? 503 : 200);
  }
  const file = Array.isArray(c?.file) ? c.file.slice(0, 8) : [];
  if (!file.length) return rispondi({ errore: "nessun file" }, 400);
  const esiti = [];
  for (const f of file) {
    const nome = String(f?.nome ?? "").trim().slice(0, 200);
    try { esiti.push(await leggi(nome, String(f?.base64 ?? ""))); }
    catch (e) { esiti.push({ nome, esito: "errore", motivo: String((e as Error).message).slice(0, 200) }); }
  }
  return rispondi({ ok: true, esiti });
});
