// B&B · ricarica del borsellino con carta tramite SumUp Hosted Checkout (denaro vero).
// Azioni (utente ammesso, oppure il giro pianificato con x-chiave):
//   { azione: "crea", struttura_id, importo }          → pagamento SumUp con riferimento = id ricarica; restituisce il link per pagare
//   { azione: "sincronizza" }                          → verifica sul server di SumUp le ricariche «in attesa» e accredita le pagate
//   { azione: "assegna", struttura_id, codice }        → assegna a una struttura il pagamento ricevuto da un link fisso (transazione ECOM)
//   { azione: "prova" } (solo giro)                    → crea e subito disattiva un pagamento da 20 € per provare la chiave, senza scrivere nulla
// Il ritorno dal browser e il webhook non sono prove: il credito entra solo dopo la lettura del pagamento su SumUp.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const BASE = "https://api.sumup.com";
const RITORNO = "https://impresasemplice.onrender.com/";
const risposta = (obj: unknown, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

async function db(path: string, init: RequestInit = {}) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, { ...init, headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json", Prefer: "return=representation" } });
  const t = await r.text();
  if (!r.ok) throw new Error(`database ${r.status}: ${t.slice(0, 300)}`);
  return t ? JSON.parse(t) : null;
}
const rpc = (nome: string, args: Record<string, unknown>) => db(`rpc/${nome}`, { method: "POST", body: JSON.stringify(args) });
async function autorizzato(req: Request): Promise<"giro" | "utente" | null> {
  const k = req.headers.get("x-chiave");
  if (k) {
    const r = await db("impostazioni?chiave=eq.chiave_giro&select=valore");
    if (r.length && r[0].valore === k) return "giro";
    return null;
  }
  const a = await fetch(`${SUPABASE_URL}/rest/v1/rpc/ammesso`, { method: "POST", headers: { apikey: ANON_KEY, Authorization: req.headers.get("Authorization") || "", "Content-Type": "application/json" }, body: "{}" });
  return a.ok && (await a.json()) === true ? "utente" : null;
}
async function sumup(chiave: string, metodo: string, percorso: string, corpo?: unknown) {
  const r = await fetch(BASE + percorso, { method: metodo, headers: { Authorization: `Bearer ${chiave}`, "Content-Type": "application/json" }, body: corpo ? JSON.stringify(corpo) : undefined });
  const j = await r.json().catch(() => ({}));
  return { stato: r.status, corpo: j };
}
async function contesto() {
  const chiave = Deno.env.get("SUMUP_API_KEY");
  if (!chiave) throw new Error("manca il segreto SUMUP_API_KEY");
  let esercente = Deno.env.get("SUMUP_MERCHANT_CODE") ?? "";
  if (!esercente) esercente = (await sumup(chiave, "GET", "/v0.1/me")).corpo?.merchant_profile?.merchant_code ?? "";
  if (!esercente) throw new Error("codice esercente SumUp non trovato");
  return { chiave, esercente };
}

async function crea(c: Record<string, any>) {
  const importo = Number(c.importo);
  const id: string = await rpc("bb_ricarica_prepara_carta", { p_struttura: c.struttura_id, p_importo: importo });
  const { chiave, esercente } = await contesto();
  const o = await sumup(chiave, "POST", "/v0.1/checkouts", {
    checkout_reference: id, amount: importo, currency: "EUR", merchant_code: esercente,
    description: "Ricarica credito colazioni", redirect_url: `${RITORNO}?ricarica=${id}`, hosted_checkout: { enabled: true } });
  const url = String(o.corpo?.hosted_checkout_url ?? "");
  if (o.stato >= 300 || !o.corpo?.id || !url.startsWith("https://checkout.sumup.com/")) {
    await db(`bb_ricariche?id=eq.${id}`, { method: "PATCH", body: JSON.stringify({ stato: "annullata", nota: `pagamento SumUp non creato (${o.stato})`, aggiornato_il: new Date().toISOString() }) });
    return { ricarica_id: id, esito: "pagamento_non_creato", http: o.stato };
  }
  await db(`bb_ricariche?id=eq.${id}`, { method: "PATCH", body: JSON.stringify({ sumup_checkout_id: o.corpo.id, stato: "in_attesa", aggiornato_il: new Date().toISOString() }) });
  return { ricarica_id: id, esito: "in_attesa", link_per_pagare: url };
}

async function verifica(chiave: string, r: Record<string, any>) {
  const o = await sumup(chiave, "GET", `/v0.1/checkouts/${r.sumup_checkout_id}`);
  if (o.stato >= 300) return { ricarica_id: r.id, esito: "pagamento_non_letto", http: o.stato };
  const st = String(o.corpo.status ?? "PENDING").toUpperCase();
  if (st === "PENDING") return { ricarica_id: r.id, esito: "in_attesa" };
  const tx = (o.corpo.transactions ?? []).find((t: any) => String(t.status).toUpperCase() === "SUCCESSFUL") ?? (o.corpo.transactions ?? [])[0];
  if (o.corpo.checkout_reference !== r.id) return { ricarica_id: r.id, esito: await rpc("bb_ricarica_applica_carta", { p_ricarica: r.id, p_checkout: o.corpo.id, p_codice: null, p_importo: 0, p_valuta: "", p_stato: "RIFERIMENTO_DIVERSO" }) };
  const esito = await rpc("bb_ricarica_applica_carta", { p_ricarica: r.id, p_checkout: o.corpo.id, p_codice: tx?.transaction_code ?? null,
    p_importo: Number(tx?.amount ?? o.corpo.amount), p_valuta: String(o.corpo.currency ?? ""), p_stato: st });
  return { ricarica_id: r.id, esito };
}

Deno.serve(async (req: Request) => {
  const chi = await autorizzato(req);
  if (!chi) return risposta({ errore: "accesso non consentito" }, 403);
  let c: Record<string, any> = {};
  try { c = await req.json(); } catch { /* corpo vuoto */ }
  try {
    if (c.azione === "crea" && chi === "utente") return risposta(await crea(c));
    if (c.azione === "assegna" && chi === "utente") return risposta({ ricarica_id: await rpc("bb_ricarica_da_transazione", { p_struttura: c.struttura_id, p_codice: String(c.codice), p_registrata_da: c.registrata_da ?? null }), esito: "catturata" });
    if (c.azione === "sincronizza") {
      const { chiave } = await contesto();
      const attese = await db("bb_ricariche?stato=eq.in_attesa&metodo=eq.carta&sumup_checkout_id=not.is.null&select=id,sumup_checkout_id&limit=50");
      const esiti = []; for (const r of attese) esiti.push(await verifica(chiave, r));
      return risposta({ controllate: esiti.length, esiti });
    }
    if (c.azione === "prova" && chi === "giro") {
      const { chiave, esercente } = await contesto();
      const o = await sumup(chiave, "POST", "/v0.1/checkouts", { checkout_reference: `prova-${crypto.randomUUID()}`, amount: 20, currency: "EUR", merchant_code: esercente,
        description: "Prova collegamento (non pagare)", redirect_url: RITORNO, hosted_checkout: { enabled: true } });
      const url = String(o.corpo?.hosted_checkout_url ?? "");
      const d = o.corpo?.id ? await sumup(chiave, "DELETE", `/v0.1/checkouts/${o.corpo.id}`) : null;
      return risposta({ creato_http: o.stato, stato: o.corpo?.status ?? null, link_su_checkout_sumup: url.startsWith("https://checkout.sumup.com/"), disattivato_http: d?.stato ?? null, errore: o.stato >= 300 ? o.corpo : undefined });
    }
    return risposta({ errore: "azione non consentita o sconosciuta" }, 400);
  } catch (e) {
    return risposta({ esito: "errore", motivo: String((e as Error).message) }, 400);
  }
});
