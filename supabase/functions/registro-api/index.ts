import { createClient } from "npm:@supabase/supabase-js@2";
const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const ORIGINS = ["https://ceraldicontabilita.github.io"];
const SETUP_TOKEN = "";
function cors(req: Request) {
  const o = req.headers.get("origin") || "";
  return {
    "Access-Control-Allow-Origin": ORIGINS.includes(o) ? o : ORIGINS[0],
    "Access-Control-Allow-Headers": "content-type, apikey, authorization, x-client-info",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
}
const J = (req: Request, b: unknown, s = 200) =>
  new Response(JSON.stringify(b), { status: s, headers: { ...cors(req), "Content-Type": "application/json" } });
async function sha(s: string) {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(d)].map((x) => x.toString(16).padStart(2, "0")).join("");
}
async function check(code: unknown) {
  const since = new Date(Date.now() - 10 * 60 * 1000).toISOString();
  const { count } = await sb.from("reg_tentativi").select("*", { count: "exact", head: true }).gte("quando", since);
  if ((count || 0) >= 15) return "locked";
  const { data } = await sb.from("reg_config").select("valore").eq("chiave", "codice_sha256").single();
  if (data && (await sha(String(code || "").trim().toLowerCase())) === data.valore) return "ok";
  await sb.from("reg_tentativi").insert({});
  return "bad";
}
function safe(n: string) { return String(n || "file").replace(/[^A-Za-z0-9._-]+/g, "_").slice(-80); }
async function saveReceipt(u: { name: string; type: string; base64: string }) {
  if (!u || !u.base64) return null;
  if (!/^(image\/|application\/pdf)/.test(u.type || "")) throw new Error("tipo di file non ammesso");
  const bytes = Uint8Array.from(atob(u.base64), (c) => c.charCodeAt(0));
  if (bytes.length > 8 * 1024 * 1024) throw new Error("file oltre 8 MB");
  const path = "ricevute/" + crypto.randomUUID() + "-" + safe(u.name);
  const { error } = await sb.storage.from("registro").upload(path, bytes, { contentType: u.type, upsert: false });
  if (error) throw new Error(error.message);
  return { path, name: safe(u.name) };
}
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors(req) });
  let b: any;
  try { b = await req.json(); } catch { return J(req, { error: "richiesta non valida" }, 400); }
  try {
    if (b.action === "setup") {
      if (SETUP_TOKEN === "" || b.token !== SETUP_TOKEN) return J(req, { error: "no" }, 403);
      const { error } = await sb.storage.from("registro").upload("dati/slim.json", new Blob([b.json], { type: "application/json" }), { upsert: true, contentType: "application/json" });
      return J(req, error ? { error: error.message } : { ok: true, bytes: b.json.length }, error ? 500 : 200);
    }
    const st = await check(b.code);
    if (st === "locked") return J(req, { error: "Troppi tentativi: riprova tra 10 minuti." }, 429);
    if (st !== "ok") return J(req, { error: "Codice errato." }, 401);
    switch (b.action) {
      case "ping": return J(req, { ok: true });
      case "dati": {
        const { data, error } = await sb.storage.from("registro").download("dati/slim.json");
        if (error || !data) return J(req, { error: "dati non trovati" }, 500);
        return new Response(await data.text(), { headers: { ...cors(req), "Content-Type": "application/json" } });
      }
      case "pagamenti": {
        const { data, error } = await sb.from("reg_pagamenti").select("*").order("creato_il", { ascending: false }).limit(1000);
        if (error) return J(req, { error: error.message }, 500);
        return J(req, { pagamenti: data });
      }
      case "add": {
        const imp = Number(b.importo);
        if (!(imp >= 0)) return J(req, { error: "importo non valido" }, 400);
        const rec = await saveReceipt(b.upload);
        const row = {
          item_id: String(b.item_id || "").slice(0, 40), pratica: String(b.pratica || "").slice(0, 300), categoria: String(b.categoria || "").slice(0, 40),
          data: b.data || null, importo: imp, metodo: String(b.metodo || "").slice(0, 40), nota: String(b.nota || "").slice(0, 500),
          link: String(b.link || "").slice(0, 500), attesa: !!b.attesa && !rec && !b.link,
          ricevuta_path: rec ? rec.path : null, ricevuta_nome: rec ? rec.name : null,
        };
        const { data, error } = await sb.from("reg_pagamenti").insert(row).select().single();
        if (error) return J(req, { error: error.message }, 500);
        return J(req, { pagamento: data });
      }
      case "ricevuta": {
        const rec = await saveReceipt(b.upload);
        if (!rec) return J(req, { error: "nessun file" }, 400);
        const { data, error } = await sb.from("reg_pagamenti").update({ ricevuta_path: rec.path, ricevuta_nome: rec.name, attesa: false }).eq("id", b.id).select().single();
        if (error) return J(req, { error: error.message }, 500);
        return J(req, { pagamento: data });
      }
      case "link": {
        const { data, error } = await sb.from("reg_pagamenti").update({ link: String(b.link || "").slice(0, 500), attesa: false }).eq("id", b.id).select().single();
        if (error) return J(req, { error: error.message }, 500);
        return J(req, { pagamento: data });
      }
      case "url": {
        if (!/^ricevute\//.test(String(b.path || ""))) return J(req, { error: "percorso non valido" }, 400);
        const { data, error } = await sb.storage.from("registro").createSignedUrl(b.path, 3600);
        if (error) return J(req, { error: error.message }, 500);
        return J(req, { url: data.signedUrl });
      }
      case "gestionale": {
        const ks: string[] = [...new Set((Array.isArray(b.chiavi) ? b.chiavi : []).map(String).filter((k: string) => /^[0-9A-Za-z]{5,25}$/.test(k)))].slice(0, 6) as string[];
        const CF = "04523831214";
        const out: any = { chiavi: ks, atti: [], f24: [], file: [] };
        const ids = new Set<string>();
        for (const k of ks) {
          const { data: l } = await sb.from("letture_riscossione")
            .select("documento_id,sottotipo,codice_rateizzazione,numero_atto,data_atto,importo_totale,importo_residuo,numero_rate,scadenza")
            .or(`codice_rateizzazione.eq.${k},numero_atto.eq.${k}`).ilike("intestatario", "%CERALDI GROUP%");
          for (const x of l || []) { out.atti.push({ ...x, chiave: k }); ids.add(x.documento_id); }
          const { data: c } = await sb.from("f24_codice_atto").select("f24_id,documento_id,data_versamento,imposta_9001,sanzioni_9002").eq("codice_atto", k);
          const fid = (c || []).map((x: any) => x.f24_id).filter(Boolean);
          if (fid.length) {
            const { data: ff } = await sb.from("f24").select("id").in("id", fid).eq("codice_fiscale", CF);
            const ok = new Set((ff || []).map((x: any) => x.id));
            for (const x of c || []) if (ok.has(x.f24_id)) { out.f24.push({ ...x, chiave: k }); if (x.documento_id) ids.add(x.documento_id); }
          }
          const { data: fl } = await sb.from("drive_inventario").select("drive_id,nome,percorso").ilike("nome", `%${k}%`).eq("e_cartella", false).like("percorso", "ImpresaSemplice/%").limit(20);
          const seen = new Set<string>();
          for (const x of fl || []) { if (seen.has(x.nome)) continue; seen.add(x.nome); out.file.push({ nome: x.nome, percorso: x.percorso, link: "https://drive.google.com/file/d/" + x.drive_id + "/view" }); }
        }
        if (ids.size) {
          const arr = [...ids];
          const { data: dp } = await sb.from("documenti_posizioni").select("documento_id,drive_id").in("documento_id", arr);
          const { data: dn } = await sb.from("documenti").select("id,nome_file").in("id", arr);
          const lk: Record<string, string> = {}, nm: Record<string, string> = {};
          for (const x of dp || []) if (!lk[x.documento_id]) lk[x.documento_id] = "https://drive.google.com/file/d/" + x.drive_id + "/view";
          for (const x of dn || []) nm[x.id] = x.nome_file;
          for (const a of out.atti.concat(out.f24)) { a.link = lk[a.documento_id] || ""; a.nome = nm[a.documento_id] || ""; }
        }
        return J(req, out);
      }
      default: return J(req, { error: "azione sconosciuta" }, 400);
    }
  } catch (e) {
    return J(req, { error: String((e as Error).message || e) }, 500);
  }
});
