// B&B · banco: lettura del QR ospite. Solo un utente ammesso. {codice} → il credito della struttura si scala qui, una sola volta per QR.
// Il QR contiene «BBQ:<codice>»; si accetta anche il solo codice.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const risposta = (obj: unknown, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

async function ammesso(auth: string): Promise<boolean> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/ammesso`, { method: "POST", headers: { apikey: ANON_KEY, Authorization: auth, "Content-Type": "application/json" }, body: "{}" });
  return r.ok && (await r.json()) === true;
}
async function rest(path: string, init: RequestInit = {}) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, { ...init, headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" } });
  const t = await r.text();
  if (!r.ok) throw new Error(t.slice(0, 300));
  return t ? JSON.parse(t) : null;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  if (!(await ammesso(req.headers.get("Authorization") || ""))) return risposta({ errore: "accesso non consentito" }, 403);
  let c: Record<string, any>;
  try { c = await req.json(); } catch { return risposta({ errore: "corpo non valido" }, 400); }
  if (c.azione === "asporto_apri" || c.azione === "asporto_consegna" || /^BBA:/i.test(String(c.codice ?? "").trim())) {
    try {
      const nome = c.azione === "asporto_consegna" ? "bb_asporto_consegna" : "bb_asporto_apri";
      const args = c.azione === "asporto_consegna" ? { p_codice: String(c.codice ?? ""), p_consegnate: c.consegnate ?? null } : { p_codice: String(c.codice ?? "") };
      return risposta({ tipo: "asporto", ...(await rest(`rpc/${nome}`, { method: "POST", body: JSON.stringify(args) })) });
    } catch (e) { return risposta({ esito: "errore", motivo: String((e as Error).message) }, 400); }
  }
  const codice = String(c.codice ?? "").trim().replace(/^BBQ:/i, "").toUpperCase();
  if (!/^[A-Z0-9]{8,20}$/.test(codice)) return risposta({ esito: "codice_non_valido" });
  try {
    const r = await rest("rpc/bb_voucher_consuma", { method: "POST", body: JSON.stringify({ p_codice: codice }) });
    let struttura: string | null = null;
    if (r?.esito) {
      const v = await rest(`bb_voucher?codice=eq.${codice}&select=struttura:bb_strutture(nome)`);
      struttura = v?.[0]?.struttura?.nome ?? null;
    }
    return risposta({ ...r, struttura, codice });
  } catch (e) {
    return risposta({ esito: "errore", motivo: String((e as Error).message) }, 400);
  }
});
