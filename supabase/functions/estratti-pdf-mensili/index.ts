// PDF mensili Nexi e SumUp, registrati in Estratti e conservati in Storage.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { conservaEstrattoStorage } from "../_shared/estratto-generato-storage.ts";
import { pdfNexi, pdfSumup } from "./pdf.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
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
async function giaSalvato(tipo: string, anno: number, mese: number): Promise<{documento_id: string; drive_id: string | null} | null> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/estratti_mensili_generati?tipo=eq.${tipo}&anno=eq.${anno}&mese=eq.${mese}&select=documento_id,drive_id`, { headers: intest });
  if (!r.ok) throw new Error(`Consultazione del PDF mensile: HTTP ${r.status}`);
  const righe = await r.json();
  return righe[0] ?? null;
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
    const tipo = String(c.tipo ?? "");
    if (tipo !== "nexi" && tipo !== "sumup") return risposta({ ok: false, errore: "tipo deve essere nexi o sumup" }, 400);
    const { anno, mese } = c.auto ? meseScorso() : { anno: Number(c.anno), mese: Number(c.mese) };
    if (!Number.isInteger(anno) || !Number.isInteger(mese) || anno < 2023 || anno > 2100 || mese < 1 || mese > 12) return risposta({ ok: false, errore: "servono anno e mese (oppure auto)" }, 400);
    const prima = await giaSalvato(tipo, anno, mese);
    if (prima && !c.rifai) return risposta({ ok: true, tipo, anno, mese, esito: "già salvato (usa rifai per una nuova versione)", ...prima });
    const docu = await rpc(tipo === "nexi" ? "nexi_estratto_documento" : "sumup_estratto_documento", { p_anno: anno, p_mese: mese });
    const righe = tipo === "nexi"
      ? (docu?.estratti ?? []).reduce((s: number, e: any) => s + (e.righe?.length ?? 0), 0)
      : (docu?.giorni?.length ?? 0);
    if (tipo === "nexi" && !(docu?.estratti?.length)) return risposta({ ok: true, tipo, anno, mese, esito: "nessun estratto Nexi con chiusura nel mese: niente da salvare" });
    if (tipo === "sumup" && !righe) return risposta({ ok: true, tipo, anno, mese, esito: "nessun resoconto SumUp nel mese: niente da salvare" });
    const mm = String(mese).padStart(2, "0"), oggi = new Date().toISOString().slice(0, 10);
    const base = tipo === "nexi" ? `ESTRATTO CARTE NEXI con documenti - ${anno}-${mm}` : `RESOCONTO SUMUP con accrediti in banca - ${anno}-${mm}`;
    const nome = `${base}${prima ? " - aggiornato " + oggi : ""}.pdf`;
    const generato = new Date().toISOString();
    const bytes = tipo === "nexi" ? await pdfNexi(docu, anno, mese, generato) : await pdfSumup(docu, anno, mese, generato);
    const sha = await conservaEstrattoStorage(nome, bytes);
    const documentoId = await rpc("registra_estratto_generato_storage", {
      p_tipo: tipo, p_anno: anno, p_mese: mese, p_sha: sha, p_nome: nome,
      p_dim: bytes.length, p_righe: righe, p_sostituisci: Boolean(c.rifai),
    });
    return risposta({ ok: true, tipo, anno, mese, esito: prima ? "nuova versione conservata in Storage" : "conservato in Storage", documento_id: documentoId, nome, byte: bytes.length, righe });
  } catch (e) { return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 300) }, 500); }
});
