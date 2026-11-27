// Conserva l'originale e usa il tracciato FatturaPA per registrare il contenuto XML.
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

async function conserva(nome: string, originale: Uint8Array, firmato: boolean): Promise<void> {
  const ext = firmato ? "p7m" : "xml";
  const tipo = firmato ? "application/octet-stream" : "application/xml";
  const percorso = `fatture/${await impronta(originale)}.${ext}`;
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

async function leggi(nome: string, base64: string) {
  const errore = (motivo: string, archiviato = false) => ({ nome, esito: "errore", motivo, archiviato });
  if (!nome || !base64) return errore("file vuoto");
  if (!/\.(xml|p7m)$/i.test(nome)) return errore("scegli una fattura XML o P7M");
  if (base64.length > Math.ceil(limite / 3) * 4) return errore("file superiore a 20 MB");
  const originale = decodeBase64(base64);
  if (!originale.length || originale.length > limite) return errore("dimensione fuori dal limite di 20 MB");
  const firmato = /\.p7m$/i.test(nome);
  await conserva(nome, originale, firmato);
  const xml = firmato ? estraiP7m(originale) : originale;
  if (!xml) return errore("contenuto P7M non leggibile", true);
  const daLeggere = firmato ? encodeBase64(xml) : base64;
  const nomeXml = firmato ? nome.replace(/(?:\.xml)?\.p7m$/i, ".xml") : nome;
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/carica_fattura_xml`, { method: "POST", headers: json,
    body: JSON.stringify({ p_nome: nomeXml, p_base64: daLeggere, p_drive_id: null, p_percorso: null }) });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) return errore(String(j?.message ?? r.status).slice(0, 200), true);
  let motivo = j.motivo ?? null;
  if (j.esito === "letto" || j.esito === "gia_presente") {
    try {
      const contatti = await fetch(`${SUPABASE_URL}/rest/v1/rpc/fornitore_contatti_da_xml`, { method: "POST", headers: json,
        body: JSON.stringify({ p_base64: daLeggere }) });
      if (!contatti.ok) motivo = "Dati cedente da rileggere";
    } catch { motivo = "Dati cedente da rileggere"; }
  }
  return { nome, esito: j.esito, motivo, archiviato: true, impronta_xml: await impronta(xml) };
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return rispondi({ errore: "usare POST" }, 405);
  if (!(await ammesso(req.headers.get("Authorization") || ""))) return rispondi({ errore: "accesso non consentito" }, 403);
  let c: {file?: {nome?: string; base64?: string}[]};
  try { c = await req.json(); } catch { return rispondi({ errore: "corpo non valido" }, 400); }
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
