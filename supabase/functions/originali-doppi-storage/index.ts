// Toglie dall'archivio degli originali le copie doppie certe (titolare, 10/12/2026).
// L'elenco non arriva dalla richiesta: lo calcola il database con originali_storage_doppi(), che restituisce solo
// oggetti con una gemella identica (SHA-256 nel nome, eTag MD5 e dimensione) verificata e non citati da nessuna tabella.
// Autenticazione: header x-chiave uguale a impostazioni.chiave_giro. Corpo: {"prova": true} per il solo conteggio.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const base = Deno.env.get("SUPABASE_URL")!;
const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const admin = { apikey: service, Authorization: `Bearer ${service}`, "Content-Type": "application/json" };
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

type Doppio = { percorso: string; dimensione: number; gemella: string };

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  try {
    const c = await fetch(`${base}/rest/v1/impostazioni?chiave=eq.chiave_giro&select=valore`, { headers: admin });
    const attesa = c.ok ? (await c.json())[0]?.valore : null;
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ errore: "accesso non consentito" }, 403);
    const corpo = await req.json().catch(() => ({}));
    const r = await fetch(`${base}/rest/v1/rpc/originali_storage_doppi`, { method: "POST", headers: admin, body: "{}" });
    if (!r.ok) return risposta({ errore: `elenco non disponibile: ${r.status}` }, 503);
    const doppi: Doppio[] = await r.json();
    const byte = doppi.reduce((s, d) => s + Number(d.dimensione ?? 0), 0);
    if (corpo?.prova === true || !doppi.length) return risposta({ ok: true, prova: corpo?.prova === true, trovati: doppi.length, byte, eliminati: 0 });
    let eliminati = 0;
    for (let i = 0; i < doppi.length; i += 100) {
      const blocco = doppi.slice(i, i + 100).map((d) => d.percorso);
      const e = await fetch(`${base}/storage/v1/object/archivio-originali`, {
        method: "DELETE", headers: admin, body: JSON.stringify({ prefixes: blocco }), signal: AbortSignal.timeout(30000),
      });
      if (!e.ok) return risposta({ ok: false, trovati: doppi.length, eliminati, errore: `Storage ${e.status}` }, 503);
      eliminati += (await e.json()).length;
    }
    return risposta({ ok: true, trovati: doppi.length, byte, eliminati });
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 300) }, 500);
  }
});
