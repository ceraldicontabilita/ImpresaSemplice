// Storico prezzi d'acquisto (titolare, 09/12/2026).
// Legge dagli originali in Storage (bucket archivio-originali) le fatture XML ricevute che non sono registrate in `fatture`
// (anni precedenti al 2026) e ne salva SOLO le righe di prezzo con la funzione del database storico_prezzi_leggi_xml.
// Non crea fatture, soggetti, lotti, giacenze, pagamenti o scritture. Idempotente: un originale già letto non torna in coda.
// Azione (POST, header x-chiave = impostazioni.chiave_giro): {"azione":"leggi","limite":40}
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUCKET = "archivio-originali";
const BUDGET_MS = 45_000;

const risposta = (obj: unknown, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

async function db(path: string, init: RequestInit = {}) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    ...init,
    headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" },
  });
  const testo = await r.text();
  if (!r.ok) throw new Error(`database ${r.status}: ${testo.slice(0, 300)}`);
  return testo ? JSON.parse(testo) : null;
}

async function leggiUno(documentoId: string, percorso: string): Promise<string> {
  try {
    const r = await fetch(`${SUPABASE_URL}/storage/v1/object/${BUCKET}/${percorso.split("/").map(encodeURIComponent).join("/")}`, {
      headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}` },
      signal: AbortSignal.timeout(15_000),
    });
    if (!r.ok) return `storage_${r.status}`;
    const bytes = new Uint8Array(await r.arrayBuffer());
    if (bytes.length > 10_000_000) return "dimensione";
    const esito = await db("rpc/storico_prezzi_leggi_xml", {
      method: "POST",
      body: JSON.stringify({ p_documento: documentoId, p_base64: encodeBase64(bytes) }),
    });
    return String(esito?.esito ?? "sconosciuto");
  } catch {
    return "errore_tecnico";
  }
}

async function leggi(inizio: number, limite: number) {
  const coda = await db("rpc/storico_prezzi_coda", { method: "POST", body: JSON.stringify({ p_limite: limite }) }) as
    Array<{ documento_id: string; percorso: string }>;
  const conteggi: Record<string, number> = {};
  let fatti = 0;
  for (let i = 0; i < coda.length; i += 6) {
    if (Date.now() - inizio > BUDGET_MS) break;
    const esiti = await Promise.all(coda.slice(i, i + 6).map((f) => leggiUno(f.documento_id, f.percorso)));
    for (const e of esiti) { conteggi[e] = (conteggi[e] ?? 0) + 1; fatti++; }
  }
  return { ok: true, in_coda: coda.length, fatti, conteggi };
}

Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const righe = await db("impostazioni?chiave=eq.chiave_giro&select=valore");
    const attesa = righe?.[0]?.valore;
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const corpo = await req.json().catch(() => ({}));
    const azione = String(corpo.azione ?? "leggi");
    const limite = Math.min(Math.max(Number(corpo.limite ?? 40), 1), 200);
    if (azione === "leggi") return risposta(await leggi(inizio, limite));
    return risposta({ ok: false, errore: "azione non valida" }, 400);
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500);
  }
});
