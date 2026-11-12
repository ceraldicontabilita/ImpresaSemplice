// B&B · ricarica del borsellino con PayPal — SOLO SANDBOX (api-m.sandbox.paypal.com, segreti PAYPAL_SANDBOX_*).
// Azioni (POST, token di un utente ammesso):
//   { azione: "crea", struttura_id, importo }   → prepara la ricarica, crea l'ordine PayPal, restituisce il link per pagare
//   { azione: "cattura", ricarica_id }          → se l'ordine è approvato lo cattura; il credito entra solo dopo la verifica sul server di PayPal
//   { azione: "sincronizza" }                   → riprende tutte le ricariche «in attesa» (al posto del webhook, che è solo un promemoria)
// Il ritorno dal browser non è una prova; le credenziali Live (PAYPAL_CLIENT_*) non si usano qui.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const BASE = "https://api-m.sandbox.paypal.com";
const RITORNO = "https://impresasemplice.onrender.com/";

const risposta = (obj: unknown, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

async function db(path: string, init: RequestInit = {}) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, { ...init, headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json", Prefer: "return=representation" } });
  const t = await r.text();
  if (!r.ok) throw new Error(`database ${r.status}: ${t.slice(0, 300)}`);
  return t ? JSON.parse(t) : null;
}
async function rpc(nome: string, args: Record<string, unknown>) { return db(`rpc/${nome}`, { method: "POST", body: JSON.stringify(args) }); }
async function ammesso(auth: string): Promise<boolean> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/ammesso`, { method: "POST", headers: { apikey: ANON_KEY, Authorization: auth, "Content-Type": "application/json" }, body: "{}" });
  return r.ok && (await r.json()) === true;
}

async function token(): Promise<string> {
  const id = Deno.env.get("PAYPAL_SANDBOX_CLIENT_ID"), segreto = Deno.env.get("PAYPAL_SANDBOX_CLIENT_SECRET");
  if (!id || !segreto) throw new Error("sandbox PayPal non configurata");
  const r = await fetch(`${BASE}/v1/oauth2/token`, { method: "POST", headers: { Authorization: "Basic " + btoa(`${id}:${segreto}`), "Content-Type": "application/x-www-form-urlencoded" }, body: "grant_type=client_credentials" });
  if (!r.ok) throw new Error(`token PayPal ${r.status}`);
  return (await r.json()).access_token;
}
async function paypal(tk: string, metodo: string, percorso: string, corpo?: unknown, idempotenza?: string) {
  const h: Record<string, string> = { Authorization: `Bearer ${tk}`, "Content-Type": "application/json" };
  if (idempotenza) h["PayPal-Request-Id"] = idempotenza;
  const r = await fetch(`${BASE}${percorso}`, { method: metodo, headers: h, body: corpo ? JSON.stringify(corpo) : undefined });
  const j = await r.json().catch(() => ({}));
  return { stato: r.status, corpo: j };
}

async function crea(corpo: Record<string, any>) {
  const importo = Number(corpo.importo);
  const id: string = await rpc("bb_ricarica_prepara", { p_struttura: corpo.struttura_id, p_importo: importo });
  const tk = await token();
  const o = await paypal(tk, "POST", "/v2/checkout/orders", {
    intent: "CAPTURE",
    purchase_units: [{ reference_id: id, custom_id: id, description: "Ricarica borsellino colazioni (prova sandbox)", amount: { currency_code: "EUR", value: importo.toFixed(2) } }],
    payment_source: { paypal: { experience_context: { return_url: `${RITORNO}?ricarica=${id}`, cancel_url: `${RITORNO}?ricarica=${id}&annullata=1`, user_action: "PAY_NOW", shipping_preference: "NO_SHIPPING" } } },
  }, `ordine-${id}`);
  if (o.stato >= 300) {
    await db(`bb_ricariche?id=eq.${id}`, { method: "PATCH", body: JSON.stringify({ stato: "annullata", nota: `ordine PayPal non creato (${o.stato})`, aggiornato_il: new Date().toISOString() }) });
    return { ricarica_id: id, esito: "ordine_non_creato", http: o.stato };
  }
  await db(`bb_ricariche?id=eq.${id}`, { method: "PATCH", body: JSON.stringify({ paypal_order_id: o.corpo.id, stato: "in_attesa", aggiornato_il: new Date().toISOString() }) });
  const link = (o.corpo.links || []).find((l: any) => l.rel === "payer-action" || l.rel === "approve")?.href;
  return { ricarica_id: id, esito: "in_attesa", order_id: o.corpo.id, link_per_pagare: link };
}

// Verifica sul server di PayPal e, se l'ordine è approvato, cattura; poi applica l'esito (idempotente).
async function cattura(ricaricaId: string) {
  const [r] = await db(`bb_ricariche?id=eq.${ricaricaId}&select=*`);
  if (!r) return { ricarica_id: ricaricaId, esito: "inesistente" };
  if (r.ambiente !== "sandbox") return { ricarica_id: ricaricaId, esito: "non_sandbox" };
  if (r.stato === "catturata" || r.stato === "rimborsata") return { ricarica_id: ricaricaId, esito: r.stato };
  if (!r.paypal_order_id) return { ricarica_id: ricaricaId, esito: r.stato, nota: "ordine non ancora creato" };
  const tk = await token();
  let o = await paypal(tk, "GET", `/v2/checkout/orders/${r.paypal_order_id}`);
  if (o.stato >= 300) return { ricarica_id: ricaricaId, esito: "ordine_non_letto", http: o.stato };
  if (o.corpo.status === "APPROVED") {
    const c = await paypal(tk, "POST", `/v2/checkout/orders/${r.paypal_order_id}/capture`, undefined, `cattura-${ricaricaId}`);
    if (c.stato >= 300 && c.corpo?.details?.[0]?.issue !== "ORDER_ALREADY_CAPTURED") return { ricarica_id: ricaricaId, esito: "cattura_non_riuscita", http: c.stato, motivo: c.corpo?.details?.[0]?.issue ?? null };
    o = await paypal(tk, "GET", `/v2/checkout/orders/${r.paypal_order_id}`);
  }
  if (o.corpo.status !== "COMPLETED") return { ricarica_id: ricaricaId, esito: "in_attesa", ordine: o.corpo.status };
  const pu = o.corpo.purchase_units?.[0];
  const cap = pu?.payments?.captures?.[0];
  if (pu?.custom_id !== ricaricaId || !cap) return { ricarica_id: ricaricaId, esito: await rpc("bb_ricarica_applica", { p_ricarica: ricaricaId, p_order: o.corpo.id, p_capture: cap?.id ?? null, p_importo: 0, p_valuta: "", p_stato: "NON_CONFORME" }) };
  const esito = await rpc("bb_ricarica_applica", { p_ricarica: ricaricaId, p_order: o.corpo.id, p_capture: cap.id, p_importo: Number(cap.amount.value), p_valuta: cap.amount.currency_code, p_stato: cap.status });
  return { ricarica_id: ricaricaId, esito, capture_id: cap.id };
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  if (!(await ammesso(req.headers.get("Authorization") || ""))) return risposta({ errore: "accesso non consentito" }, 403);
  let corpo: Record<string, any>;
  try { corpo = await req.json(); } catch { return risposta({ errore: "corpo non valido" }, 400); }
  try {
    if (corpo.azione === "crea") return risposta(await crea(corpo));
    if (corpo.azione === "cattura") return risposta(await cattura(String(corpo.ricarica_id)));
    if (corpo.azione === "sincronizza") {
      const attese = await db("bb_ricariche?stato=eq.in_attesa&ambiente=eq.sandbox&select=id&limit=50");
      const esiti = [];
      for (const a of attese) esiti.push(await cattura(a.id));
      return risposta({ controllate: esiti.length, esiti });
    }
    return risposta({ errore: "azione sconosciuta" }, 400);
  } catch (e) {
    return risposta({ esito: "errore", motivo: String((e as Error).message) }, 400);
  }
});
