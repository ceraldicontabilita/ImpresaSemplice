// Scarica dall'API SumUp le transazioni (per i totali POS del giorno) e i versamenti (per la riconciliazione con la
// banca). Credenziale: segreto SUMUP_API_KEY (lo mette il titolare; mai nel codice o in chat); il codice esercente
// si legge da /v0.1/me, oppure dal segreto SUMUP_MERCHANT_CODE se c'è. Senza chiave risponde «non configurata».
// Avanza a finestre di 30 giorni dal 1° gennaio 2026 (inizio della contabilità); la data raggiunta sta in impostazioni.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BASE = "https://api.sumup.com";
const BUDGET_MS = 50_000;
// storico: si scarica anche prima del 2026 per la statistica; la contabilità resta dal 2026 (regola 10)
const INIZIO = "2023-01-01";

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
const num = (v: unknown) => (v === undefined || v === null || v === "" ? null : Number(v));

async function sumup(chiave: string, url: string) {
  const r = await fetch(url.startsWith("http") ? url : BASE + url, { headers: { Authorization: `Bearer ${chiave}` } });
  if (!r.ok) throw new Error(`SumUp ${r.status}: ${(await r.text()).slice(0, 200)}`);
  return r.json();
}

Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const chiave = Deno.env.get("SUMUP_API_KEY");
    if (!chiave) return risposta({ ok: true, stato: "non configurata: manca il segreto SUMUP_API_KEY" });
    let esercente = Deno.env.get("SUMUP_MERCHANT_CODE") ?? "";
    if (!esercente) esercente = (await sumup(chiave, "/v0.1/me"))?.merchant_profile?.merchant_code ?? "";
    if (!esercente) throw new Error("codice esercente SumUp non trovato");

    let dal = (await impostazione("sumup_api_fino_al")) ?? INIZIO;
    // si rileggono sempre gli ultimi 3 giorni: stati e versamenti si completano dopo
    const d = new Date(dal); d.setUTCDate(d.getUTCDate() - 3);
    dal = d.toISOString().slice(0, 10) < INIZIO ? INIZIO : d.toISOString().slice(0, 10);
    const oggi = new Date().toISOString().slice(0, 10);
    let transazioni = 0, versamenti = 0;
    while (dal <= oggi && Date.now() - inizio < BUDGET_MS) {
      const fine = new Date(dal); fine.setUTCDate(fine.getUTCDate() + 30);
      const al = fine.toISOString().slice(0, 10) > oggi ? oggi : fine.toISOString().slice(0, 10);
      // transazioni, con la paginazione a cursore di SumUp
      let url: string | null = `/v2.1/merchants/${esercente}/transactions/history?` + new URLSearchParams({
        oldest_time: `${dal}T00:00:00Z`, newest_time: `${al}T23:59:59Z`, order: "ascending", limit: "100" });
      for (let p = 0; url && p < 100; p++) {
        const j = await sumup(chiave, url);
        const righe = (j.items ?? []).map((t: Record<string, unknown>) => ({
          codice: String(t.transaction_code ?? t.id), data: t.timestamp, importo: num(t.amount), valuta: t.currency,
          stato: t.status, tipo: t.type, metodo: t.payment_type ?? t.card_type ?? null, dati: t }));
        // una stessa transazione può tornare in due pagine: nello stesso lotto l'upsert accetta una riga per codice
        const unici = [...new Map(righe.map((r) => [r.codice, r])).values()];
        if (unici.length) {
          await db("sumup_transazioni?on_conflict=codice", { method: "POST", body: JSON.stringify(unici) }, "resolution=merge-duplicates");
          transazioni += unici.length;
        }
        const next = (j.links ?? []).find((l: { rel?: string }) => l.rel === "next")?.href;
        url = next ? (next.startsWith("http") || next.startsWith("/") ? next : `/v2.1/merchants/${esercente}/transactions/history?${next.replace(/^\?/, "")}`) : null;
      }
      // versamenti: ogni riga è una vendita o una trattenuta, raggruppate dal riferimento
      const v = await sumup(chiave, `/v1.0/merchants/${esercente}/payouts?` + new URLSearchParams({
        start_date: dal, end_date: al, format: "json", limit: "9999", order: "asc" }));
      const righeV = (Array.isArray(v) ? v : []).map((x: Record<string, unknown>) => ({
        id: String(x.id), riferimento: x.reference ?? null, data: String(x.date ?? "").slice(0, 10), tipo: x.type,
        importo: num(x.amount), commissione: num(x.fee), stato: x.status, codice_transazione: x.transaction_code ?? null, dati: x }));
      const versamentiUnici = [...new Map(righeV.map((r) => [r.id, r])).values()];
      if (versamentiUnici.length) {
        await db("sumup_versamenti?on_conflict=id", { method: "POST", body: JSON.stringify(versamentiUnici) }, "resolution=merge-duplicates");
        versamenti += versamentiUnici.length;
      }
      await salvaImpostazione("sumup_api_fino_al", al);
      if (al === oggi) break;
      dal = al;
    }
    return risposta({ ok: true, transazioni, versamenti, fino_al: dal });
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500);
  }
});
