// B&B · area dell'albergatore (pagina pubblica albergatore.html). Accesso con PIN, sessione di 30 minuti dall'ultimo uso.
// Azioni: invito_stato {struttura_id, invito} · imposta_pin {struttura_id, invito, pin} (l'albergatore sceglie il PIN) · accedi {struttura_id, pin} · borsellino {token} · aggiorna {token} · ricarica_carta {token, importo} · ricarica_bonifico {token, importo}
//         emetti {token, camera, numero, importo, chiave, principale?, bevanda?, servizio?: "banco"|"tavolo"} (0570: al tavolo c'è il supplemento a persona, bb_tavolo_supplemento) · annulla {token, codice} · asporto_crea {token, giorno, ora, righe, chiave, nota?} · asporto_annulla {token, codice} · avvisi_letti {token} · esci {token}
// Il PIN non si conserva in chiaro e dopo 5 errori l'accesso si blocca 15 minuti (funzioni del database). Il token non dà accesso ad altre strutture.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ORIGINE = "https://impresasemplice.onrender.com";
const CORS = { "Access-Control-Allow-Origin": ORIGINE, "Access-Control-Allow-Headers": "content-type, authorization, apikey", "Access-Control-Allow-Methods": "POST, OPTIONS", "Vary": "Origin" };
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json", ...CORS } });

async function db(path: string, init: RequestInit = {}) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, { ...init, headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json", Prefer: "return=representation" } });
  const t = await r.text();
  if (!r.ok) { let m = t.slice(0, 300); try { m = JSON.parse(t).message ?? m; } catch { /* */ } throw new Error(m); }
  return t ? JSON.parse(t) : null;
}
const rpc = (nome: string, args: Record<string, unknown>) => db(`rpc/${nome}`, { method: "POST", body: JSON.stringify(args) });

async function strutturaDi(token: string): Promise<string> { return await rpc("bb_alb_sessione", { p_token: token }); }

async function ricaricaCarta(struttura: string, importo: number) {
  const id: string = await rpc("bb_ricarica_prepara_carta", { p_struttura: struttura, p_importo: importo });
  const chiave = Deno.env.get("SUMUP_API_KEY");
  if (!chiave) throw new Error("pagamento con carta non disponibile");
  let esercente = Deno.env.get("SUMUP_MERCHANT_CODE") ?? "";
  if (!esercente) {
    const me = await (await fetch("https://api.sumup.com/v0.1/me", { headers: { Authorization: `Bearer ${chiave}` } })).json().catch(() => ({}));
    esercente = me?.merchant_profile?.merchant_code ?? "";
  }
  if (!esercente) throw new Error("pagamento con carta non disponibile");
  const r = await fetch("https://api.sumup.com/v0.1/checkouts", { method: "POST", headers: { Authorization: `Bearer ${chiave}`, "Content-Type": "application/json" },
    body: JSON.stringify({ checkout_reference: id, amount: importo, currency: "EUR", merchant_code: esercente, description: "Ricarica credito colazioni",
      redirect_url: `${ORIGINE}/albergatore.html?s=${struttura}&ricarica=${id}`, hosted_checkout: { enabled: true } }) });
  const j = await r.json().catch(() => ({}));
  const url = String(j?.hosted_checkout_url ?? "");
  if (r.status >= 300 || !j?.id || !url.startsWith("https://checkout.sumup.com/")) {
    await db(`bb_ricariche?id=eq.${id}`, { method: "PATCH", body: JSON.stringify({ stato: "annullata", nota: `pagamento SumUp non creato (${r.status})`, aggiornato_il: new Date().toISOString() }) });
    throw new Error("pagamento con carta non disponibile");
  }
  await db(`bb_ricariche?id=eq.${id}`, { method: "PATCH", body: JSON.stringify({ sumup_checkout_id: j.id, stato: "in_attesa", aggiornato_il: new Date().toISOString() }) });
  return { link: url };
}

async function aggiorna() {
  const k = (await db("impostazioni?chiave=eq.chiave_giro&select=valore"))?.[0]?.valore;
  if (k) await fetch(`${SUPABASE_URL}/functions/v1/bb-ricarica-sumup`, { method: "POST", headers: { "x-chiave": k, "Content-Type": "application/json" }, body: JSON.stringify({ azione: "sincronizza" }) }).catch(() => null);
  await rpc("bb_ricarica_riconcilia_bonifici", {});
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  let c: Record<string, any>;
  try { c = await req.json(); } catch { return risposta({ errore: "richiesta non valida" }, 400); }
  try {
    if (c.azione === "accedi") return risposta(await rpc("bb_alb_accedi", { p_struttura: String(c.struttura_id ?? ""), p_pin: String(c.pin ?? "") }));
    if (c.azione === "invito_stato") return risposta(await rpc("bb_alb_invito_stato", { p_struttura: String(c.struttura_id ?? ""), p_invito: String(c.invito ?? "") }));
    if (c.azione === "imposta_pin") return risposta(await rpc("bb_alb_imposta_pin", { p_struttura: String(c.struttura_id ?? ""), p_invito: String(c.invito ?? ""), p_pin: String(c.pin ?? "") }));
    const token = String(c.token ?? "");
    if (c.azione === "esci") { await rpc("bb_alb_esci", { p_token: token }); return risposta({ esito: "ok" }); }
    if (c.azione === "borsellino") return risposta(await rpc("bb_alb_borsellino", { p_token: token }));
    if (c.azione === "aggiorna") { await strutturaDi(token); await aggiorna(); return risposta(await rpc("bb_alb_borsellino", { p_token: token })); }
    if (c.azione === "ricarica_carta") return risposta(await ricaricaCarta(await strutturaDi(token), Number(c.importo)));
    if (c.azione === "ricarica_bonifico") return risposta(await rpc("bb_ricarica_prepara_bonifico", { p_struttura: await strutturaDi(token), p_importo: Number(c.importo) }));
    if (c.azione === "emetti") return risposta(await rpc("bb_alb_emetti_servizio", { p_token: token, p_camera: String(c.camera ?? ""), p_numero: Number(c.numero), p_importo: Number(c.importo), p_chiave: String(c.chiave ?? ""),
      p_principale: c.principale ? Number(c.principale) : null, p_bevanda: c.bevanda ? Number(c.bevanda) : null, p_servizio: c.servizio === "tavolo" ? "tavolo" : "banco" }));
    if (c.azione === "annulla") return risposta({ esito: await rpc("bb_alb_voucher_annulla", { p_token: token, p_codice: String(c.codice ?? "") }) });
    if (c.azione === "asporto_crea") return risposta(await rpc("bb_alb_asporto_crea", { p_token: token, p_giorno: String(c.giorno ?? ""), p_ora: String(c.ora ?? ""), p_righe: c.righe ?? [], p_chiave: String(c.chiave ?? ""), p_nota: c.nota ? String(c.nota) : null }));
    if (c.azione === "asporto_annulla") return risposta({ esito: await rpc("bb_alb_asporto_annulla", { p_token: token, p_codice: String(c.codice ?? "") }) });
    if (c.azione === "avvisi_letti") { await rpc("bb_alb_avvisi_letti", { p_token: token }); return risposta({ esito: "ok" }); }
    return risposta({ errore: "azione sconosciuta" }, 400);
  } catch (e) {
    const m = String((e as Error).message);
    return risposta({ esito: "errore", motivo: m, sessione_scaduta: m.includes("sessione scaduta") }, m.includes("sessione scaduta") ? 401 : 400);
  }
});
