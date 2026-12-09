// Import dell'elenco "Fatture ricevute" della Consultazione AdE in cassetto_fatture_ricevute (titolare, 09/12/2026).
// Le righe passano sempre dalla funzione del database cassetto_ricevute_importa, unico scrittore della tabella.
// Non crea fatture, soggetti, lotti o pagamenti.
// Azioni (POST, header x-chiave = impostazioni.chiave_giro):
//   {"azione":"importa","righe":[{sdi_id,data_emissione,...}]}      righe già lette (al massimo 2000)
//   {"azione":"url_caricamento","nome":"cassetto_ricevute.csv"}      link firmato per caricare il CSV esportato in Storage
//   {"azione":"importa_csv","nome":"cassetto_ricevute.csv"}          legge il CSV da Storage e lo importa a blocchi
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUCKET = "archivio-originali";
const CARTELLA = "import-ade";
const MASSIMO_RIGHE = 2000;
const COLONNE = ["sdi_id", "data_emissione", "data_ricezione", "fornitore", "piva_fornitore", "numero", "tipo_documento", "imponibile", "imposta", "noleggio"];

const risposta = (obj: unknown, status = 200) =>
  new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });

const autorizzazione = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}` };

async function db(path: string, init: RequestInit = {}) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    ...init,
    headers: { ...autorizzazione, "Content-Type": "application/json" },
  });
  const testo = await r.text();
  if (!r.ok) throw new Error(`database ${r.status}: ${testo.slice(0, 300)}`);
  return testo ? JSON.parse(testo) : null;
}

function percorso(nome: unknown): string {
  const n = String(nome ?? "");
  if (!/^[A-Za-z0-9_.-]{1,80}\.csv$/.test(n)) throw new Error("nome file non valido");
  return `${CARTELLA}/${n}`;
}

// Lettore CSV minimo: virgole, campi tra virgolette con "" come virgoletta.
function leggiCsv(testo: string): string[][] {
  const righe: string[][] = [];
  let campo = "", riga: string[] = [], tra = false;
  for (let i = 0; i < testo.length; i++) {
    const c = testo[i];
    if (tra) {
      if (c === '"') { if (testo[i + 1] === '"') { campo += '"'; i++; } else tra = false; }
      else campo += c;
    } else if (c === '"') tra = true;
    else if (c === ",") { riga.push(campo); campo = ""; }
    else if (c === "\n" || c === "\r") {
      if (c === "\r" && testo[i + 1] === "\n") i++;
      riga.push(campo); campo = "";
      if (riga.some((x) => x !== "")) righe.push(riga);
      riga = [];
    } else campo += c;
  }
  riga.push(campo);
  if (riga.some((x) => x !== "")) righe.push(riga);
  return righe;
}

async function importa(righe: unknown[]) {
  return await db("rpc/cassetto_ricevute_importa", { method: "POST", body: JSON.stringify({ p_righe: righe }) });
}

Deno.serve(async (req: Request) => {
  try {
    const chiavi = await db("impostazioni?chiave=eq.chiave_giro&select=valore");
    const attesa = chiavi?.[0]?.valore;
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const corpo = await req.json().catch(() => ({}));

    if (corpo.azione === "importa") {
      const righe = Array.isArray(corpo.righe) ? corpo.righe : null;
      if (!righe || righe.length === 0 || righe.length > MASSIMO_RIGHE) {
        return risposta({ ok: false, errore: `servono da 1 a ${MASSIMO_RIGHE} righe` }, 400);
      }
      return risposta({ ok: true, ...(await importa(righe)) });
    }

    if (corpo.azione === "url_caricamento") {
      const p = percorso(corpo.nome);
      const r = await fetch(`${SUPABASE_URL}/storage/v1/object/upload/sign/${BUCKET}/${p}`, {
        method: "POST",
        headers: { ...autorizzazione, "Content-Type": "application/json", "x-upsert": "true" },
        body: "{}",
      });
      const dati = await r.json().catch(() => ({}));
      if (!r.ok || !dati?.url) return risposta({ ok: false, errore: `storage ${r.status}` }, 500);
      return risposta({ ok: true, percorso: p, url: `${SUPABASE_URL}/storage/v1${dati.url}` });
    }

    if (corpo.azione === "importa_csv") {
      const p = percorso(corpo.nome);
      const r = await fetch(`${SUPABASE_URL}/storage/v1/object/${BUCKET}/${p}`, { headers: autorizzazione });
      if (!r.ok) return risposta({ ok: false, errore: `storage ${r.status}` }, 404);
      const tabella = leggiCsv((await r.text()).replace(/^﻿/, ""));
      const intestazione = tabella.shift()?.map((x) => x.trim()) ?? [];
      if (COLONNE.some((c, i) => intestazione[i] !== c)) return risposta({ ok: false, errore: "intestazione diversa da quella attesa" }, 400);
      const righe = tabella.map((v) => Object.fromEntries(COLONNE.map((c, i) => {
        const x = (v[i] ?? "").trim();
        if (c === "noleggio") return [c, ["true", "1", "si", "sì"].includes(x.toLowerCase())];
        return [c, x === "" ? null : x];
      })));
      let inserite = 0;
      for (let i = 0; i < righe.length; i += 1000) {
        const esito = await importa(righe.slice(i, i + 1000));
        inserite += Number(esito?.inserite ?? 0);
      }
      return risposta({ ok: true, percorso: p, righe: righe.length, inserite });
    }

    return risposta({ ok: false, errore: "azione non valida" }, 400);
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error)?.message ?? e) }, 500);
  }
});
