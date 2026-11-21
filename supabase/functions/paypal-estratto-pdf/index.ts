// «Estratto conto PayPal con le fatture pagate»: ogni mese il gestionale fa il PDF dai dati contabili, lo mette su Drive (03 Banca e pagamenti / Estratti PayPal)
// e lo registra nel gestionale (sezione Estratti). Richiesta del titolare, 21/11/2026: «salva ogni mese il PDF PayPal su Drive».
// Corpo: { "auto": true } = mese scorso (lo lancia pg_cron il giorno 5 di ogni mese) oppure { "anno": 2026, "mese": 10 }.
//   Se il mese è già salvato non fa nulla; con "rifai": true crea una nuova versione «- aggiornato AAAA-MM-GG» (la vecchia resta, niente si cancella).
// Autenticazione: header x-chiave uguale a impostazioni.chiave_giro.
// Drive: l'account di servizio non ha spazio (403 «Service Accounts do not have storage quota»), quindi si carica con il programma Apps Script del titolare
// (impostazioni.drive_script_url + drive_script_token), lo stesso che usa posta-leggi: crea il file a nome del titolare.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { costruisciPdf } from "./pdf.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const CARTELLA = "1iF8vRE8YdixrEdsPgwnT54YfUSXZ-srR"; // Drive: 03 Banca e pagamenti / Estratti PayPal
const intest = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}` };
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });
async function impostazione(chiave: string): Promise<string | null> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/impostazioni?chiave=eq.${chiave}&select=valore`, { headers: intest });
  const j = await r.json(); return Array.isArray(j) && j.length ? j[0].valore : null;
}
async function rpc(nome: string, corpo: unknown): Promise<any> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${nome}`, { method: "POST", headers: { ...intest, "Content-Type": "application/json" }, body: JSON.stringify(corpo) });
  const j = await r.json().catch(() => null); if (!r.ok) throw new Error(`${nome}: ${String((j as any)?.message ?? r.status).slice(0, 200)}`); return j;
}
async function giaSalvato(anno: number, mese: number): Promise<string | null> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/paypal_estratti_generati?anno=eq.${anno}&mese=eq.${mese}&select=drive_id`, { headers: intest });
  const j = await r.json().catch(() => []); return Array.isArray(j) && j.length ? String(j[0].drive_id) : null;
}
async function caricaConScript(url: string, token: string, nome: string, bytes: Uint8Array): Promise<string> {
  let b = ""; for (let i = 0; i < bytes.length; i += 0x8000) b += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  const r = await fetch(url, { method: "POST", headers: { "Content-Type": "text/plain" }, body: JSON.stringify({ token, cartella: CARTELLA, nome, tipo: "application/pdf", base64: btoa(b) }) });
  const j = await r.json().catch(() => ({}));
  if (!j.ok || !j.id) throw new Error(`Drive (script): ${String(j.errore ?? r.status).slice(0, 160)}`);
  return String(j.id);
}
async function sha256(bytes: Uint8Array): Promise<string> {
  const h = new Uint8Array(await crypto.subtle.digest("SHA-256", bytes)); return [...h].map((x) => x.toString(16).padStart(2, "0")).join("");
}
function meseScorso(): { anno: number; mese: number } {
  const ora = new Date(new Date().toLocaleString("en-US", { timeZone: "Europe/Rome" }));
  let anno = ora.getFullYear(), mese = ora.getMonth(); // getMonth() è 0-11: come numero 1-12 è il mese scorso
  if (mese === 0) { anno -= 1; mese = 12; }
  return { anno, mese };
}
Deno.serve(async (req: Request) => {
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const c = await req.json().catch(() => ({}));
    const { anno, mese } = c.auto ? meseScorso() : { anno: Number(c.anno), mese: Number(c.mese) };
    if (!(anno >= 2023 && anno <= 2100) || !(mese >= 1 && mese <= 12)) return risposta({ ok: false, errore: "servono anno e mese (oppure auto)" }, 400);
    const prima = await giaSalvato(anno, mese);
    if (prima && !c.rifai) return risposta({ ok: true, anno, mese, esito: "già salvato su Drive (usa rifai per una nuova versione)", drive_id: prima });
    const docu = await rpc("paypal_estratto_documento", { p_anno: anno, p_mese: mese });
    const righe = Array.isArray(docu?.righe) ? docu.righe : [];
    if (!righe.length) return risposta({ ok: true, anno, mese, esito: "nessun movimento PayPal nel mese: niente da salvare" });
    const url = await impostazione("drive_script_url"), tk = await impostazione("drive_script_token");
    if (!url || !tk) return risposta({ ok: false, errore: "manca il programma Apps Script del titolare (drive_script_url)" }, 500);
    const mm = String(mese).padStart(2, "0"), ultimo = new Date(Date.UTC(anno, mese, 0)).getUTCDate(), oggi = new Date().toISOString().slice(0, 10);
    const nome = `ESTRATTO CONTO PAYPAL con fatture - conto ${docu?.conto?.codice_conto_commerciante ?? "PayPal"} - ${anno}-${mm} - dal 01-${mm}-${anno} al ${ultimo}-${mm}-${anno}${prima ? " - aggiornato " + oggi : ""}.pdf`;
    const bytes = await costruisciPdf(docu, anno, mese, new Date().toISOString());
    const id = await caricaConScript(url, tk, nome, bytes);
    await rpc("registra_paypal_estratto_generato", { p_anno: anno, p_mese: mese, p_sha: await sha256(bytes), p_nome: nome, p_dim: bytes.length, p_drive_id: id, p_movimenti: righe.length });
    return risposta({ ok: true, anno, mese, esito: prima ? "nuova versione caricata su Drive" : "caricato su Drive", drive_id: id, nome, byte: bytes.length, movimenti: righe.length });
  } catch (e) { return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 300) }, 500); }
});
