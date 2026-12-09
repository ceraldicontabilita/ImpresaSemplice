// Link temporanei (10 minuti) per scaricare gli originali verificati dal deposito Storage (titolare, 09/12/2026).
// Solo lettura: non sposta, non modifica e non cancella nulla.
// Azione (POST, header x-chiave = impostazioni.chiave_giro): {"azione":"link","documenti":["<uuid>", ...]} (al massimo 100)
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUCKET = "archivio-originali";
const DURATA_SECONDI = 600;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const risposta = (obj: unknown, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

const autorizzazione = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}` };

async function db(path: string, init: RequestInit = {}) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    ...init,
    headers: { ...autorizzazione, "Content-Type": "application/json" },
  });
  const testo = await r.text();
  if (!r.ok) throw new Error(`database ${r.status}: ${testo.slice(0, 300)}`);
  return testo ? JSON.parse(testo) : null;
}

Deno.serve(async (req: Request) => {
  try {
    const chiavi = await db("impostazioni?chiave=eq.chiave_giro&select=valore");
    const attesa = chiavi?.[0]?.valore;
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const corpo = await req.json().catch(() => ({}));
    if (corpo.azione !== "link") return risposta({ ok: false, errore: "azione non valida" }, 400);
    const ids = Array.isArray(corpo.documenti) ? corpo.documenti.map(String).filter((x: string) => UUID.test(x)) : [];
    if (ids.length === 0 || ids.length > 100) return risposta({ ok: false, errore: "servono da 1 a 100 documenti" }, 400);

    const copie = await db(`documenti_originali_storage?select=documento_id,percorso&stato=eq.verificato&documento_id=in.(${ids.join(",")})`);
    const link: Record<string, string> = {};
    for (const c of copie ?? []) {
      if (link[c.documento_id]) continue;
      const percorso = String(c.percorso).split("/").map(encodeURIComponent).join("/");
      const r = await fetch(`${SUPABASE_URL}/storage/v1/object/sign/${BUCKET}/${percorso}`, {
        method: "POST",
        headers: { ...autorizzazione, "Content-Type": "application/json" },
        body: JSON.stringify({ expiresIn: DURATA_SECONDI }),
      });
      const dati = await r.json().catch(() => ({}));
      if (r.ok && dati?.signedURL) link[c.documento_id] = `${SUPABASE_URL}/storage/v1${dati.signedURL}`;
    }
    return risposta({ ok: true, richiesti: ids.length, trovati: Object.keys(link).length, link });
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error)?.message ?? e) }, 500);
  }
});
