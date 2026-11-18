// Strumento di studio: legge UN PDF da Drive e mostra le righe con la posizione di ogni cella.
// Sola lettura. Autenticazione: header x-chiave uguale a impostazioni.chiave_giro.
// (Salvata nel deposito il 18/11/2026 dal codice pubblicato su Supabase, versione 18, verify_jwt = false: era solo sul database.)
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";
import { getDocumentProxy } from "npm:unpdf@0.12.1";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });
async function impostazione(chiave: string): Promise<string | null> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/impostazioni?chiave=eq.${chiave}&select=valore`, { headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}` } });
  const j = await r.json(); return Array.isArray(j) && j.length ? j[0].valore : null;
}
function b64url(d: Uint8Array | string): string { const b = typeof d === "string" ? new TextEncoder().encode(d) : d; return encodeBase64(b).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); }
function leggiChiave(g: string): { client_email?: string; private_key?: string } {
  const t = g.trim(); const prove: string[] = [t];
  if ((t.startsWith('"') && t.endsWith('"')) || (t.startsWith("'") && t.endsWith("'"))) { prove.push(t.slice(1, -1)); try { const i = JSON.parse(t); if (typeof i === "string") prove.push(i); } catch { /* */ } }
  if (/^[A-Za-z0-9+/=_\-\s]+$/.test(t)) { try { prove.push(new TextDecoder().decode(Uint8Array.from(atob(t.replace(/\s+/g, "").replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0)))); } catch { /* */ } }
  for (const p of prove) { try { const j = JSON.parse(p); if (j && typeof j === "object") return j; } catch { /* */ } }
  throw new Error("chiave Google non leggibile");
}
async function tokenGoogle(): Promise<string> {
  const sa = leggiChiave(Deno.env.get("GOOGLE_DRIVE_SERVICE_ACCOUNT_JSON") ?? "");
  const ora = Math.floor(Date.now() / 1000);
  const f = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." + b64url(JSON.stringify({ iss: sa.client_email, scope: "https://www.googleapis.com/auth/drive.readonly", aud: "https://oauth2.googleapis.com/token", iat: ora, exp: ora + 3600 }));
  const pem = (sa.private_key ?? "").replace(/\\n/g, "\n").replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const k = await crypto.subtle.importKey("pkcs8", Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)), { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const s = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", k, new TextEncoder().encode(f)));
  const r = await fetch("https://oauth2.googleapis.com/token", { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" }, body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${f}.${b64url(s)}` }) });
  const j = await r.json(); if (!j.access_token) throw new Error(`Google ha rifiutato la chiave: ${j.error ?? r.status}`); return j.access_token;
}
Deno.serve(async (req: Request) => {
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const c = await req.json().catch(() => ({}));
    const token = await tokenGoogle();
    const r = await fetch(`https://www.googleapis.com/drive/v3/files/${encodeURIComponent(String(c.id))}?alt=media&supportsAllDrives=true`, { headers: { Authorization: `Bearer ${token}` } });
    if (!r.ok) return risposta({ ok: false, errore: `Drive download ${r.status}` }, 502);
    const pdf = await getDocumentProxy(new Uint8Array(await r.arrayBuffer()));
    const pagine: number[] = Array.isArray(c.pagine) ? c.pagine : [1];
    const out: Record<string, unknown> = { ok: true, pagine: pdf.numPages };
    const cerca = c.cerca ? String(c.cerca) : null; const trovate: string[] = [];
    for (let n = 1; n <= pdf.numPages; n++) {
      if (!cerca && !pagine.includes(n)) continue;
      const tc = await (await pdf.getPage(n)).getTextContent();
      const perY = new Map<number, Array<{ x: number; w: number; s: string }>>();
      for (const it of tc.items as Array<{ str: string; transform: number[]; width: number }>) {
        if (!it.str || !it.str.trim()) continue;
        const y = Math.round(it.transform[5] / 2) * 2; if (!perY.has(y)) perY.set(y, []);
        perY.get(y)!.push({ x: it.transform[4], w: it.width, s: it.str });
      }
      const righe: string[] = [];
      for (const y of [...perY.keys()].sort((a, b) => b - a)) {
        const el = perY.get(y)!.sort((a, b) => a.x - b.x);
        const celle: string[] = []; let cur = "", x0 = 0, fine = -1;
        for (const e of el) {
          if (fine >= 0 && e.x - fine > 12) { celle.push(`${x0}:${cur.trim()}`); cur = ""; }
          else if (fine >= 0 && e.x - fine > 1.5) cur += " ";
          if (cur === "") x0 = Math.round(e.x);
          cur += e.s; fine = e.x + e.w;
        }
        celle.push(`${x0}:${cur.trim()}`);
        const riga = celle.join(" | ");
        righe.push(riga);
        if (cerca && riga.includes(cerca) && trovate.length < 25) trovate.push(`p${n} ${riga}`);
      }
      if (pagine.includes(n)) out[`pagina_${n}`] = righe.slice(Number(c.da ?? 0), Number(c.da ?? 0) + Number(c.righe ?? 70));
    }
    if (cerca) out.trovate = trovate;
    return risposta(out);
  } catch (e) { return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500); }
});
