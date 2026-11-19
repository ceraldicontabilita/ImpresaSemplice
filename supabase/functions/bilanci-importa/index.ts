// Carica le righe di una stampa «BILANCIO 4 SEZIONI» letta dal PDF con le colonne (19/11/2026, richiesta del titolare: stampe 2017, 2019 e 2021).
// Corpo: { "documento": "<uuid>", "righe": [ { riga, lato, sezione, codice, livello, descrizione, nr, rt, fi } ] }
// Autenticazione: header x-chiave uguale a impostazioni.chiave_caricamento (chiave temporanea: vuota quando non serve, e allora la funzione rifiuta tutto).
// Tutti i controlli stanno nella funzione del database bilancio4_importa: le righe si salvano solo se la somma dei conti principali coincide con i totali stampati nel documento.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  const k = await fetch(`${SUPABASE_URL}/rest/v1/impostazioni?chiave=eq.chiave_caricamento&select=valore`, { headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}` } });
  const j = await k.json(); const chiave = Array.isArray(j) && j.length ? String(j[0].valore ?? "") : "";
  if (!chiave || req.headers.get("x-chiave") !== chiave) return risposta({ errore: "chiave non valida" }, 401);
  let c: { documento?: string; righe?: unknown[] };
  try { c = await req.json(); } catch { return risposta({ errore: "richiesta non valida" }, 400); }
  if (!c.documento || !Array.isArray(c.righe) || !c.righe.length) return risposta({ errore: "mancano documento e righe" }, 400);
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/bilancio4_importa`, { method: "POST", headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" }, body: JSON.stringify({ p_documento: c.documento, p_righe: c.righe }) });
  const t = await r.text();
  return new Response(t, { status: r.ok ? 200 : 400, headers: { "Content-Type": "application/json" } });
});
