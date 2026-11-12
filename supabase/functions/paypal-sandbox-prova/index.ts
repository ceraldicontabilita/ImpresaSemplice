// Prova della sandbox PayPal. Risponde solo con stati e identificativi di prova, mai con segreti o token.
//   POST {}                       → token OAuth (200?)
//   POST { "ordine": true }       → crea un ordine di prova da 1,00 EUR e prova a catturarlo senza approvazione (deve rifiutare)
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
const BASE = "https://api-m.sandbox.paypal.com";
const ok = (o: unknown) => new Response(JSON.stringify(o), { status: 200, headers: { "Content-Type": "application/json" } });
Deno.serve(async (req: Request) => {
  const id = Deno.env.get("PAYPAL_SANDBOX_CLIENT_ID"), segreto = Deno.env.get("PAYPAL_SANDBOX_CLIENT_SECRET");
  if (!id || !segreto) return ok({ configurata: false });
  const r = await fetch(`${BASE}/v1/oauth2/token`, { method: "POST", headers: { Authorization: "Basic " + btoa(`${id}:${segreto}`), "Content-Type": "application/x-www-form-urlencoded" }, body: "grant_type=client_credentials" });
  const j = await r.json().catch(() => ({}));
  const esito: Record<string, unknown> = { configurata: true, stato_http: r.status, ha_token: !!j.access_token, scadenza_secondi: j.expires_in ?? null, errore: j.error ?? null };
  const corpo = await req.json().catch(() => ({}));
  if (corpo.ordine && j.access_token) {
    const h = { Authorization: `Bearer ${j.access_token}`, "Content-Type": "application/json" };
    const o = await fetch(`${BASE}/v2/checkout/orders`, { method: "POST", headers: { ...h, "PayPal-Request-Id": crypto.randomUUID() }, body: JSON.stringify({
      intent: "CAPTURE", purchase_units: [{ custom_id: "prova", amount: { currency_code: "EUR", value: "1.00" } }],
      payment_source: { paypal: { experience_context: { return_url: "https://impresasemplice.onrender.com/", cancel_url: "https://impresasemplice.onrender.com/", user_action: "PAY_NOW", shipping_preference: "NO_SHIPPING" } } } }) });
    const oj = await o.json().catch(() => ({}));
    esito.ordine_creato = { http: o.status, stato: oj.status ?? null, ha_link_per_pagare: !!(oj.links || []).find((l: any) => l.rel === "payer-action" || l.rel === "approve") };
    if (oj.id) {
      const c = await fetch(`${BASE}/v2/checkout/orders/${oj.id}/capture`, { method: "POST", headers: { ...h, "PayPal-Request-Id": crypto.randomUUID() } });
      const cj = await c.json().catch(() => ({}));
      esito.cattura_senza_approvazione = { http: c.status, motivo: cj?.details?.[0]?.issue ?? cj?.name ?? null };
    }
  }
  return ok(esito);
});
