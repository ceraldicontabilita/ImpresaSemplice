// B&B · rimborso di una ricarica. Solo un utente ammesso (il titolare), caso per caso, col metodo della ricarica.
//   { ricarica_id, importo, motivo, riferimento? }
//   contanti / bonifico → il titolare dichiara di aver restituito il denaro (riferimento = CRO del bonifico, facoltativo)
//   paypal (sandbox)    → rimborso sulla cattura PayPal (solo ambiente sandbox)
//   carta (SumUp)       → rimborso sulla transazione SumUp (denaro vero)
// Il credito scende solo a rimborso eseguito; se il circuito rifiuta, il rimborso resta «fallito» con il motivo e il credito non cambia.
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

async function rimborsoPaypal(captureId: string, importo: number, rimborsoId: number, motivo: string) {
  const id = Deno.env.get("PAYPAL_SANDBOX_CLIENT_ID"), segreto = Deno.env.get("PAYPAL_SANDBOX_CLIENT_SECRET");
  if (!id || !segreto) throw new Error("sandbox PayPal non configurata");
  const t = await fetch("https://api-m.sandbox.paypal.com/v1/oauth2/token", { method: "POST", headers: { Authorization: "Basic " + btoa(`${id}:${segreto}`), "Content-Type": "application/x-www-form-urlencoded" }, body: "grant_type=client_credentials" });
  if (!t.ok) throw new Error(`token PayPal ${t.status}`);
  const tk = (await t.json()).access_token;
  const r = await fetch(`https://api-m.sandbox.paypal.com/v2/payments/captures/${captureId}/refund`, { method: "POST",
    headers: { Authorization: `Bearer ${tk}`, "Content-Type": "application/json", "PayPal-Request-Id": `rimborso-${rimborsoId}` },
    body: JSON.stringify({ amount: { value: importo.toFixed(2), currency_code: "EUR" }, note_to_payer: motivo.slice(0, 255) }) });
  const j = await r.json().catch(() => ({}));
  if (r.status >= 300 || !["COMPLETED", "PENDING"].includes(String(j.status))) throw new Error(`PayPal ha rifiutato il rimborso (${r.status}${j?.details?.[0]?.issue ? ", " + j.details[0].issue : ""})`);
  return String(j.id ?? "");
}
async function rimborsoSumup(transazione: string, importo: number) {
  const chiave = Deno.env.get("SUMUP_API_KEY");
  if (!chiave) throw new Error("manca il segreto SUMUP_API_KEY");
  const r = await fetch(`https://api.sumup.com/v0.1/me/refund/${encodeURIComponent(transazione)}`, { method: "POST",
    headers: { Authorization: `Bearer ${chiave}`, "Content-Type": "application/json" }, body: JSON.stringify({ amount: importo }) });
  if (r.status >= 300) { const j = await r.json().catch(() => ({})); throw new Error(`SumUp ha rifiutato il rimborso (${r.status}${j?.message ? ", " + j.message : ""})`); }
  return "SumUp";
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  if (!(await ammesso(req.headers.get("Authorization") || ""))) return risposta({ errore: "accesso non consentito" }, 403);
  let c: Record<string, any>;
  try { c = await req.json(); } catch { return risposta({ errore: "corpo non valido" }, 400); }
  let info: Record<string, any>;
  try { info = await rpc("bb_rimborso_prepara", { p_ricarica: c.ricarica_id, p_importo: Number(c.importo), p_motivo: String(c.motivo ?? ""), p_registrato_da: "titolare" }); }
  catch (e) { return risposta({ esito: "non_ammesso", motivo: String((e as Error).message) }, 400); }
  try {
    let rif: string | null = c.riferimento ? String(c.riferimento) : null;
    if (info.metodo === "paypal") {
      if (info.ambiente !== "sandbox" || !info.paypal_capture_id) throw new Error("il rimborso PayPal è disponibile solo in sandbox");
      rif = await rimborsoPaypal(info.paypal_capture_id, Number(info.importo), Number(info.id), String(c.motivo));
    } else if (info.metodo === "carta") {
      if (!info.sumup_transaction_id) throw new Error("transazione SumUp non trovata: rimborsare dall'app SumUp, verrà registrato da solo");
      rif = await rimborsoSumup(info.sumup_transaction_id, Number(info.importo));
    }
    const stato = await rpc("bb_rimborso_conferma", { p_id: info.id, p_riferimento: rif });
    return risposta({ esito: stato, rimborso_id: info.id, metodo: info.metodo, importo: info.importo });
  } catch (e) {
    const motivo = String((e as Error).message);
    await rpc("bb_rimborso_fallisci", { p_id: info.id, p_motivo: motivo });
    return risposta({ esito: "fallito", rimborso_id: info.id, motivo }, 200);
  }
});
