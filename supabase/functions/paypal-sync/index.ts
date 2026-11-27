// Le osservazioni del Reporting PayPal conservano anche gli stati sospesi, negati e stornati.
// Il registro riceve nuovi movimenti solo se completati e presenti nella ricerca che incide sul saldo.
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
type Dettaglio = {
  transaction_info: {
    transaction_id: string; transaction_status?: string; transaction_event_code?: string;
    transaction_updated_date?: string; transaction_initiation_date: string;
    transaction_amount?: { currency_code: string; value: string }; fee_amount?: { currency_code: string; value: string };
    transaction_subject?: string; transaction_note?: string;
  };
  payer_info?: { email_address?: string; payer_name?: {alternate_full_name?: string; given_name?: string; surname?: string} };
  cart_info?: { item_details?: Array<{item_name?: string}> };
};

// Il tipo in parole dal codice evento PayPal (solo i più comuni; gli altri restano col codice).
function tipo(codice: string, netto: number): string {
  if (/^T00(0[0-9]|1[0-9])$/.test(codice)) return netto < 0 ? "Pagamento" : "Pagamento ricevuto";
  if (/^T03/.test(codice)) return "Bonifico bancario sul conto PayPal";
  if (/^T02/.test(codice)) return "Conversione di valuta generica";
  if (/^T11/.test(codice)) return "Rimborso di pagamento";
  if (/^T07/.test(codice)) return "Versamento generico con carta";
  return "codice " + codice;
}

async function elenco(tk: string, dal: Date, al: Date, soloSaldo: boolean): Promise<Dettaglio[]> {
  const dettagli: Dettaglio[] = [];
  for (let pagina = 1; ; pagina++) {
    const q = new URLSearchParams({ start_date: iso(dal), end_date: iso(al), fields: soloSaldo ? "transaction_info" : "all",
      balance_affecting_records_only: soloSaldo ? "Y" : "N", page_size: "500", page: String(pagina) });
    const r = await fetch(`${BASE}/v1/reporting/transactions?${q}`, { headers: { Authorization: `Bearer ${tk}` } });
    if (!r.ok) throw new Error(`PayPal transazioni ${r.status}`);
    const j = await r.json();
    if (!Array.isArray(j.transaction_details) || !Number.isInteger(j.total_pages) ||
        j.total_pages < 0 || (j.page !== undefined && Number(j.page) !== pagina)) {
      throw new Error("Risposta PayPal incompleta: finestra da ripetere");
    }
    dettagli.push(...j.transaction_details);
    if (pagina >= j.total_pages) return dettagli;
  }
}

function chiaveEvento(t: Dettaglio) {
  const i = t.transaction_info;
  return JSON.stringify([i.transaction_id,i.transaction_event_code,i.transaction_initiation_date,
    i.transaction_amount?.currency_code,i.transaction_amount?.value,i.transaction_status]);
}

async function finestra(tk: string, dal: Date, al: Date) {
  const [tutti, saldo] = await Promise.all([elenco(tk,dal,al,false), elenco(tk,dal,al,true)]);
  const comprendeSaldo = new Set(saldo.map(chiaveEvento));
  const completi = new Set(tutti.map(chiaveEvento));
  if (saldo.some(t => !completi.has(chiaveEvento(t)))) throw new Error("Le due letture PayPal differiscono: ripetere la finestra");
  return tutti.map(t => {
    const i=t.transaction_info;
    if (!i.transaction_id || !i.transaction_initiation_date || !i.transaction_updated_date) {
      throw new Error("Movimento PayPal senza ID o data API: finestra da ripetere");
    }
    const lordo=i.transaction_amount?.value ?? null, valuta=i.transaction_amount?.currency_code ?? "";
    if (i.fee_amount?.currency_code && i.fee_amount.currency_code !== valuta) {
      throw new Error("Importo e tariffa di una transazione PayPal hanno valute diverse");
    }
    const p=t.payer_info ?? {};
    const nome=p.payer_name?.alternate_full_name ?? [p.payer_name?.given_name,p.payer_name?.surname].filter(Boolean).join(" ");
    const articoli=(t.cart_info?.item_details ?? []).map(x=>x.item_name).filter(Boolean).join(", ");
    const codice=i.transaction_event_code ?? "";
    return {transaction_id:i.transaction_id, codice_evento:codice, stato:i.transaction_status ?? null,
      aggiornato_api:i.transaction_updated_date, data:i.transaction_initiation_date.slice(0,10),
      tipo:lordo === null ? null : tipo(codice,Number(lordo)), valuta, lordo, tariffa:i.fee_amount?.value ?? null,
      controparte:lordo?.startsWith("-") ? ([i.transaction_subject,articoli,i.transaction_note].filter(Boolean).join(" · ") || null)
        : (nome || i.transaction_subject || articoli || null),
      email:p.email_address ?? null,dati_api:t,incide_saldo:comprendeSaldo.has(chiaveEvento(t))};
  });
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
    const verifica = new URL(req.url).searchParams.get("verifica") === "1";
    let scritte = 0, finestre = 0;
    const rileggi = async (da: Date, a: Date) => {
      const righe = await finestra(tk,da,a);
      if (righe.length) {
        if (verifica) return righe.length;
        return Number(await db("rpc/paypal_api_acquisisci", {method:"POST",body:JSON.stringify({p_righe:righe})}));
      }
      return 0;
    };
    // Anche un sospeso fuori dalla settimana riletto per data di creazione può diventare definitivo.
    // Si parte dal meno recentemente verificato, limitando a una giornata aggiuntiva per giro.
    const aperti = await db(`paypal_api_osservazioni?stato=eq.P&data=lt.${dal.toISOString().slice(0,10)}&data=gt.${tre_anni.toISOString().slice(0,10)}&select=data&order=visto_il.asc&limit=1`);
    if (aperti.length) {
      const giorno=new Date(aperti[0].data+"T00:00:00Z");
      scritte += await rileggi(giorno,new Date(giorno.getTime()+86400_000-1000));
      // Anche una ricerca senza risultati è avvenuta: gli altri sospesi devono avere il loro turno.
      if (!verifica) await db(`paypal_api_osservazioni?stato=eq.P&data=eq.${aperti[0].data}`,
        {method:"PATCH",body:JSON.stringify({visto_il:new Date().toISOString()})},"return=minimal");
    }
    while (dal < ora && Date.now() - inizio < BUDGET_MS) {
      const al = new Date(Math.min(dal.getTime() + 30 * 86400_000, ora.getTime()));
      scritte += await rileggi(dal,al);
      if (verifica) return risposta({ok:true,verifica:true,osservazioni_lette:scritte,dal:dal.toISOString(),al:al.toISOString()});
      await salvaImpostazione("paypal_api_fino_al", al.toISOString());
      dal = al; finestre++;
    }
    if (verifica) return risposta({ok:true,verifica:true,osservazioni_lette:scritte});
    await db("rpc/dopo_paypal_api", { method: "POST", body: "{}" });
    return risposta({ ok: true, finestre, movimenti: scritte, fino_al: dal.toISOString() });
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500);
  }
});
