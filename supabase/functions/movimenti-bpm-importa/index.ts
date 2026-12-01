import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { leggiPdfBpm } from "./pdf-bpm.ts";

const url = Deno.env.get("SUPABASE_URL")!;
const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
const servizio = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const limite = 5_000_000;
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  Response.json(body, { status, headers: { ...cors, "Cache-Control": "no-store" } });
const sha256 = async (buf: ArrayBuffer) =>
  [...new Uint8Array(await crypto.subtle.digest("SHA-256", buf))].map((n) => n.toString(16).padStart(2, "0")).join("");

async function rpc(nome: string, key: string, auth: string, payload: unknown) {
  const r = await fetch(`${url}/rest/v1/rpc/${nome}`, {
    method: "POST",
    headers: { apikey: key, Authorization: auth, "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  return { ok: r.ok, dato: await r.json().catch(() => null) };
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
  if (req.method !== "POST") return json({ errore: "Metodo non disponibile." }, 405);
  const autorizzazione = req.headers.get("Authorization");
  if (!autorizzazione?.startsWith("Bearer ")) return json({ errore: "Accedi a ImpresaSemplice." }, 401);
  try {
    const accesso = await rpc("ammesso", anon, autorizzazione, {});
    if (!accesso.ok || accesso.dato !== true) return json({ errore: "Accesso non consentito." }, 403);
    if (Number(req.headers.get("content-length")) > limite + 16384) return json({ errore: "Il PDF supera 5 MB." }, 413);
    const form = await req.formData().catch(() => null);
    const file = form?.get("file");
    const azione = form?.get("azione");
    if (!(file instanceof File) || !["leggi", "importa"].includes(String(azione))) return json({ errore: "Scegli un PDF Banco BPM." }, 400);
    if (!file.size || file.size > limite) return json({ errore: "Scegli un PDF leggibile da non più di 5 MB." }, 400);
    const buf = await file.arrayBuffer();
    if (new TextDecoder().decode(buf.slice(0, 5)) !== "%PDF-") return json({ errore: "Il file non è un PDF." }, 400);
    const sha = await sha256(buf);
    let estratto;
    try {
      estratto = await leggiPdfBpm(new Uint8Array(buf));
    } catch (e) {
      const testo = e instanceof Error ? e.message : "";
      const comprensibile = /lista BPM|lista con il filtro|Banco BPM|data contabile|movimenti leggibili|150 pagine/.test(testo);
      return json({ errore: comprensibile ? testo : "PDF illeggibile. Scarica la lista movimenti direttamente da Banco BPM." }, 422);
    }
    const admin = `Bearer ${servizio}`;
    const dati = {
      p_iban: estratto.iban, p_dal: estratto.dal, p_al: estratto.al, p_saldo: estratto.saldo,
      p_righe: estratto.righe, p_sha: sha, p_nome: file.name.slice(0, 200), p_dimensione: file.size,
      p_attesi: null as number | null,
    };
    const richiesta = (p: typeof dati) => rpc("movimenti_bpm_portale", servizio, admin, p);
    const anteprima = await richiesta(dati);
    if (!anteprima.ok || !anteprima.dato) {
      console.error("Anteprima BPM non disponibile", anteprima.dato?.code ?? "");
      return json({ errore: "Controllo dei movimenti non disponibile. Riprova." }, 502);
    }
    if (azione === "leggi" || anteprima.dato.stato !== "pronto") return json(anteprima.dato);
    const attesi = form?.get("attesi");
    if (form?.get("sha") !== sha || String(anteprima.dato.nuovi) !== attesi) {
      return json({ errore: "Il file o il conto è cambiato. Leggi di nuovo il PDF." }, 409);
    }
    const archivio = await fetch(`${url}/storage/v1/object/archivio-originali/altri/${sha}.pdf`, {
      method: "POST",
      headers: { apikey: servizio, Authorization: admin, "Content-Type": "application/pdf", "x-upsert": "false",
        "x-metadata": btoa(String.fromCharCode(...new TextEncoder().encode(JSON.stringify({ nome: dati.p_nome })))) },
      body: buf,
    });
    if (!archivio.ok) {
      const errore = await archivio.json().catch(() => null);
      if (archivio.status !== 409 && errore?.error !== "Duplicate" && errore?.code !== "ResourceAlreadyExists") {
        console.error("Archivio BPM non disponibile", archivio.status);
        return json({ errore: "Il PDF non è stato archiviato. I movimenti non sono stati registrati." }, 502);
      }
    }
    const risultato = await richiesta({ ...dati, p_attesi: Number(attesi) });
    if (!risultato.ok || !risultato.dato) {
      console.error("Importazione BPM non riuscita", risultato.dato?.code ?? "");
      return json({ errore: "Importazione non riuscita. Leggi di nuovo il PDF per riprovare." }, 502);
    }
    return json(risultato.dato);
  } catch (e) {
    console.error("Importazione BPM non disponibile", e instanceof Error ? e.name : "");
    return json({ errore: "Il servizio di importazione non è disponibile. Riprova." }, 502);
  }
});
