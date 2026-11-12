// Prova: token OAuth sulla sandbox PayPal. Risponde solo con lo stato HTTP, mai con segreti o token.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
const BASE = "https://api-m.sandbox.paypal.com";
Deno.serve(async () => {
  const id = Deno.env.get("PAYPAL_SANDBOX_CLIENT_ID");
  const segreto = Deno.env.get("PAYPAL_SANDBOX_CLIENT_SECRET");
  if (!id || !segreto) return new Response(JSON.stringify({ configurata: false }), { status: 200, headers: { "Content-Type": "application/json" } });
  const r = await fetch(`${BASE}/v1/oauth2/token`, {
    method: "POST",
    headers: { Authorization: "Basic " + btoa(`${id}:${segreto}`), "Content-Type": "application/x-www-form-urlencoded" },
    body: "grant_type=client_credentials",
  });
  const j = await r.json().catch(() => ({}));
  return new Response(JSON.stringify({ configurata: true, stato_http: r.status, ha_token: !!j.access_token, scadenza_secondi: j.expires_in ?? null, errore: j.error ?? null }), { status: 200, headers: { "Content-Type": "application/json" } });
});
