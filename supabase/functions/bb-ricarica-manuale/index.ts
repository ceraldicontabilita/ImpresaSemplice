// B&B · ricarica del borsellino con bonifico o contanti (denaro vero). Token di un utente ammesso.
//   { azione: "bonifico", struttura_id, importo } → ricarica «in attesa» con codice da scrivere nella causale e IBAN del conto
//   { azione: "contanti", struttura_id, importo, registrata_da? } → incasso al banco: il credito entra subito (il titolare dichiara di averli ricevuti)
//   { azione: "riconcilia" }                      → abbina i bonifici ricevuti (codice + importo uguale al centesimo); gira anche ogni 15 minuti
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const risposta = (obj: unknown, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

async function rpc(nome: string, args: Record<string, unknown>) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${nome}`, { method: "POST", headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" }, body: JSON.stringify(args) });
  const t = await r.text();
  if (!r.ok) throw new Error(JSON.parse(t).message ?? t.slice(0, 300));
  return t ? JSON.parse(t) : null;
}
async function ammesso(auth: string): Promise<boolean> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/ammesso`, { method: "POST", headers: { apikey: ANON_KEY, Authorization: auth, "Content-Type": "application/json" }, body: "{}" });
  return r.ok && (await r.json()) === true;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  if (!(await ammesso(req.headers.get("Authorization") || ""))) return risposta({ errore: "accesso non consentito" }, 403);
  let c: Record<string, any>;
  try { c = await req.json(); } catch { return risposta({ errore: "corpo non valido" }, 400); }
  try {
    if (c.azione === "bonifico") return risposta(await rpc("bb_ricarica_prepara_bonifico", { p_struttura: c.struttura_id, p_importo: Number(c.importo) }));
    if (c.azione === "contanti") return risposta({ ricarica_id: await rpc("bb_ricarica_contanti", { p_struttura: c.struttura_id, p_importo: Number(c.importo), p_registrata_da: c.registrata_da ?? null }), esito: "catturata" });
    if (c.azione === "riconcilia") return risposta((await rpc("bb_ricarica_riconcilia_bonifici", {}))?.[0] ?? {});
    return risposta({ errore: "azione sconosciuta" }, 400);
  } catch (e) {
    return risposta({ esito: "errore", motivo: String((e as Error).message) }, 400);
  }
});
