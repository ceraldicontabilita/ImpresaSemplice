// Scarica i movimenti PayPal dall'API (Transaction Search) e li scrive in paypal_movimenti con fonte «api».
// Stessa chiave degli estratti PDF (ID transazione): un movimento già entrato dall'estratto non si duplica.
// Credenziali: segreti PAYPAL_CLIENT_ID e PAYPAL_CLIENT_SECRET (li mette il titolare; mai nel codice o in chat).
// Senza credenziali la funzione risponde «non configurata» e non fa nulla.
// PayPal dà al massimo 31 giorni per richiesta e 3 anni di storico: si parte da 3 anni fa e si avanza a finestre;
// la data fino a cui si è arrivati sta in impostazioni («paypal_api_fino_al»).
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BASE = "https://api-m.paypal.com";
const BUDGET_MS = 50_000;

const risposta = (obj: unknown, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

async function db(path: string, init: RequestInit = {}, prefer?: string) {
  const headers: Record<string, string> = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" };
  if (prefer) headers["Prefer"] = prefer;
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, { ...init, headers });
  const testo = await r.text();
  if (!r.ok) throw new Error(`database ${r.status}: ${testo.slice(0, 300)}`);
  return testo ? JSON.parse(testo) : null;
}
async function impostazione(chiave: string): Promise<string | null> {
  const righe = await db(`impostazioni?chiave=eq.${encodeURIComponent(chiave)}&select=valore`);
  return righe.length ? righe[0].valore : null;
}
async function salvaImpostazione(chiave: string, valore: string) {
  await db("impostazioni?on_conflict=chiave", { method: "POST", body: JSON.stringify([{ chiave, valore }]) }, "resolution=merge-duplicates");
}

async function token(id: string, segreto: string): Promise<string> {
  const r = await fetch(`${BASE}/v1/oauth2/token`, {
    method: "POST",
    headers: { Authorization: "Basic " + btoa(`${id}:${segreto}`), "Content-Type": "application/x-www-form-urlencoded" },
    body: "grant_type=client_credentials",
  });
  if (!r.ok) throw new Error(`PayPal token ${r.status}: ${(await r.text()).slice(0, 200)}`);
  return (await r.json()).access_token;
}

const iso = (d: Date) => d.toISOString().slice(0, 19) + "Z";
const num = (v: unknown) => (v === undefined || v === null || v === "" ? null : Number(v));

// Il tipo in parole dal codice evento PayPal (solo i più comuni; gli altri restano col codice).
function tipo(codice: string, netto: number): string {
  if (/^T00(0[0-9]|1[0-9])$/.test(codice)) return netto < 0 ? "Pagamento" : "Pagamento ricevuto";
  if (/^T03/.test(codice)) return "Bonifico bancario sul conto PayPal";
  if (/^T02/.test(codice)) return "Conversione di valuta generica";
  if (/^T11/.test(codice)) return "Rimborso di pagamento";
  if (/^T07/.test(codice)) return "Versamento generico con carta";
  return "codice " + codice;
}

async function finestra(tk: string, dal: Date, al: Date) {
  const righe: Record<string, unknown>[] = [];
  for (let pagina = 1; pagina < 50; pagina++) {
    const q = new URLSearchParams({ start_date: iso(dal), end_date: iso(al), fields: "all", page_size: "500", page: String(pagina) });
    const r = await fetch(`${BASE}/v1/reporting/transactions?${q}`, { headers: { Authorization: `Bearer ${tk}` } });
    if (!r.ok) throw new Error(`PayPal transazioni ${r.status}: ${(await r.text()).slice(0, 200)}`);
    const j = await r.json();
    for (const t of j.transaction_details ?? []) {
      const i = t.transaction_info ?? {};
      if (i.transaction_status && i.transaction_status !== "S") continue;
      const netto = num(i.transaction_amount?.value);
      if (netto === null || !i.transaction_id) continue;
      const fee = num(i.fee_amount?.value);
      const p = t.payer_info ?? {};
      const nome = p.payer_name?.alternate_full_name ?? [p.payer_name?.given_name, p.payer_name?.surname].filter(Boolean).join(" ");
      const articoli = (t.cart_info?.item_details ?? []).map((x: { item_name?: string }) => x.item_name).filter(Boolean).join(", ");
      righe.push({
        transaction_id: i.transaction_id,
        data: String(i.transaction_initiation_date).slice(0, 10),
        tipo: tipo(String(i.transaction_event_code ?? ""), netto),
        // nei pagamenti fatti da noi il «payer» siamo noi: il fornitore si legge da oggetto, articoli e nota
        controparte: netto < 0 ? ([i.transaction_subject, articoli, i.transaction_note].filter(Boolean).join(" · ") || null)
                               : (nome || i.transaction_subject || articoli || null),
        email: p.email_address ?? null,
        valuta: i.transaction_amount?.currency_code ?? "EUR",
        lordo: netto, tariffa: fee, netto: fee === null ? netto : Math.round((netto + fee) * 100) / 100,
        fonte: "api",
        dati_api: t,
      });
    }
    if (pagina >= (j.total_pages ?? 1)) break;
  }
  return righe;
}

Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const id = Deno.env.get("PAYPAL_CLIENT_ID"), segreto = Deno.env.get("PAYPAL_CLIENT_SECRET");
    if (!id || !segreto) return risposta({ ok: true, stato: "non configurata: mancano i segreti PAYPAL_CLIENT_ID e PAYPAL_CLIENT_SECRET" });
    const tk = await token(id, segreto);
    const tre_anni = new Date(Date.now() - (3 * 365 - 2) * 86400_000);
    const salvato = await impostazione("paypal_api_fino_al");
    let dal = salvato ? new Date(salvato) : tre_anni;
    if (dal < tre_anni) dal = tre_anni;
    // si rilegge sempre l'ultima settimana: PayPal completa alcune transazioni dopo qualche giorno
    dal = new Date(Math.max(tre_anni.getTime(), dal.getTime() - 7 * 86400_000));
    const ora = new Date(Date.now() - 3 * 3600_000);    // l'API ha qualche ora di ritardo
    let scritte = 0, finestre = 0;
    while (dal < ora && Date.now() - inizio < BUDGET_MS) {
      const al = new Date(Math.min(dal.getTime() + 30 * 86400_000, ora.getTime()));
      const righe = await finestra(tk, dal, al);
      // una stessa transazione può tornare in due pagine: nello stesso lotto l'upsert accetta una riga per id
      const unici = [...new Map(righe.map((r) => [r.transaction_id, r])).values()];
      if (unici.length) {
        // un movimento già entrato dall'estratto resta com'è: si aggiunge solo il dato dell'API
        await db("paypal_movimenti?on_conflict=transaction_id", { method: "POST", body: JSON.stringify(unici) }, "resolution=ignore-duplicates");
        scritte += unici.length;
      }
      await salvaImpostazione("paypal_api_fino_al", al.toISOString());
      dal = al; finestre++;
    }
    await db("rpc/dopo_paypal_api", { method: "POST", body: "{}" });
    return risposta({ ok: true, finestre, movimenti: scritte, fino_al: dal.toISOString() });
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500);
  }
});
