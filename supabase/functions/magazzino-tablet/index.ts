// Magazzino · tablet condiviso (pagina pubblica magazzino.html). La lavagna dei prodotti da prendere si vede senza accesso; per prendere un prodotto l'operatore mette il PIN personale
// (anagrafica dipendente): il PIN apre una sessione di 3 minuti. Azioni: lavagna · pin · prendi · catalogo · saldo · richiedi · preleva. Dopo 10 PIN sbagliati in 15 minuti l'accesso si blocca.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ORIGINE = "https://impresasemplice.onrender.com";
const CORS = { "Access-Control-Allow-Origin": ORIGINE, "Access-Control-Allow-Headers": "content-type, authorization, apikey", "Access-Control-Allow-Methods": "POST, OPTIONS", "Access-Control-Max-Age": "600", "Vary": "Origin" };
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json", ...CORS } });

async function rpc(nome: string, args: Record<string, unknown>) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${nome}`, { method: "POST", headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" }, body: JSON.stringify(args) });
  const t = await r.text();
  if (!r.ok) { let m = t.slice(0, 300); try { m = JSON.parse(t).message ?? m; } catch { /* */ } throw new Error(m); }
  return t ? JSON.parse(t) : null;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  let c: Record<string, any>;
  try { c = await req.json(); } catch { return risposta({ errore: "richiesta non valida" }, 400); }
  try {
    if (c.azione === "lavagna") return risposta({ voci: await rpc("lavagna_elenco_tablet", {}) });
    if (c.azione === "pin") {
      const sessione = await rpc("magazzino_pin_sessione", { p_pin: String(c.pin ?? "") });
      if (c.tablet === true && sessione.esito === "ok") {
        sessione.prodotti = await rpc("magazzino_tablet_prodotti", { p_token: sessione.token });
      }
      return risposta(sessione);
    }
    if (c.azione === "prendi") return risposta(await rpc("lavagna_prendi", { p_token: String(c.token ?? ""), p_voce: Number(c.voce) }));
    if (c.azione === "catalogo") {
      const prodotti = await rpc("magazzino_tablet_catalogo", { p_token: String(c.token ?? "") });
      return risposta({ esito: "ok", prodotti });
    }
    if (c.azione === "barcode" || c.azione === "associa_barcode") {
      const associa = c.azione === "associa_barcode";
      if (associa && (typeof c.prodotto !== "string" || !Number.isInteger(c.pezzi))) return risposta({esito:"formato_non_valido"},400);
      return risposta(await rpc("magazzino_tablet_barcode", { p_token:String(c.token ?? ""), p_codice:String(c.codice ?? ""),
        p_nome:associa ? c.prodotto : null, p_pezzi:associa ? c.pezzi : null }));
    }
    if (c.azione === "saldo") {
      const saldi = await rpc("magazzino_tablet_saldo", { p_token: String(c.token ?? ""), p_nome: String(c.prodotto ?? "") });
      return risposta({ esito: "ok", saldi });
    }
    if (c.azione === "preleva" || c.azione === "richiedi") {
      if (typeof c.quantita !== "number" || !Number.isFinite(c.quantita) || c.quantita <= 0) {
        return risposta({ esito: "quantita_non_valida" }, 400);
      }
      return risposta(await rpc(c.azione === "richiedi" ? "magazzino_tablet_richiedi" : "magazzino_tablet_preleva", {
        p_token: String(c.token ?? ""), p_nome: String(c.prodotto ?? ""), p_unita: String(c.unita ?? ""),
        p_quantita: c.quantita, p_chiave: String(c.chiave ?? ""),
      }));
    }
    return risposta({ errore: "azione sconosciuta" }, 400);
  } catch (e) {
    const m = String((e as Error).message);
    return risposta({ esito: "errore", motivo: m, sessione_scaduta: m.includes("sessione scaduta") }, m.includes("sessione scaduta") ? 401 : 400);
  }
});
