// Carica i «Movimenti C/C - On line» della banca (CSV con virgola o con punto e virgola) come estratto provvisorio.
// Chiamata: POST { nome_file, testo, conto_id?, saldo_contabile? } con il token di un utente ammesso.
// Il CSV non dichiara il saldo: se il titolare lo conosce lo manda in saldo_contabile e la funzione verifica che quadri al centesimo.
// Il conto, se non indicato, si riconosce dai movimenti già presenti. Si aggiunge solo ciò che manca (ricaricare non duplica).
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { leggiCsv } from "./lettore.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const risposta = (obj: unknown, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });
const esadecimale = (b: ArrayBuffer) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, "0")).join("");

async function utenteAmmesso(auth: string): Promise<boolean> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/ammesso`, { method: "POST", headers: { apikey: ANON_KEY, Authorization: auth, "Content-Type": "application/json" }, body: "{}" });
  if (!r.ok) return false;
  return (await r.json()) === true;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  const auth = req.headers.get("Authorization") || "";
  if (!(await utenteAmmesso(auth))) return risposta({ errore: "accesso non consentito" }, 403);
  let corpo: Record<string, any>;
  try { corpo = await req.json(); } catch { return risposta({ errore: "corpo non valido" }, 400); }
  const testo = String(corpo.testo || "");
  if (!testo) return risposta({ errore: "manca il testo del CSV" }, 400);
  let righe;
  try { righe = leggiCsv(testo); } catch (e) { return risposta({ esito: "scartato", motivo: String((e as Error).message) }, 422); }
  const sha = esadecimale(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(testo)));
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/movimenti_online_carica`, {
    method: "POST",
    headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      p_nome_file: String(corpo.nome_file || "movimenti_online.csv"), p_sha256: sha, p_righe: righe,
      p_conto_id: corpo.conto_id || null, p_saldo_contabile: corpo.saldo_contabile ?? null,
    }),
  });
  const esito = await r.json();
  return risposta(r.ok ? esito : { esito: "errore", dettaglio: esito }, r.ok ? 200 : 500);
});
