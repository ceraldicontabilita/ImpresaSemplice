// Invio automatico dell'ordine al fornitore. Solo utente ammesso (JWT + ammesso()).
// {soggetto_id, testo} → l'indirizzo si legge dal database (email_ordini → agente_email → email), mai dal browser.
// Servono i segreti Supabase: RESEND_API_KEY e EMAIL_MITTENTE (es. «Ceraldi Caffè <ordini@tuodominio.it>»); facoltativi EMAIL_RISPOSTE, EMAIL_COPIA.
// Senza segreti risponde «non_configurato» e il sito ripiega sul programma di posta.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const ORIGINE = "https://impresasemplice.onrender.com";
const CORS = { "Access-Control-Allow-Origin": ORIGINE, "Access-Control-Allow-Headers": "content-type, authorization, apikey", "Access-Control-Allow-Methods": "POST, OPTIONS", "Vary": "Origin" };
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json", ...CORS } });
const esc = (s: string) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

async function ammesso(auth: string): Promise<boolean> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/ammesso`, { method: "POST", headers: { apikey: ANON_KEY, Authorization: auth, "Content-Type": "application/json" }, body: "{}" });
  return r.ok && (await r.json()) === true;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  if (!(await ammesso(req.headers.get("Authorization") || ""))) return risposta({ errore: "accesso non consentito" }, 403);
  const chiave = Deno.env.get("RESEND_API_KEY"), mittente = Deno.env.get("EMAIL_MITTENTE");
  if (!chiave || !mittente) return risposta({ ok: false, esito: "non_configurato", errore: "Invio automatico non configurato: mancano i segreti dell'email nel database." });
  let c: Record<string, any>;
  try { c = await req.json(); } catch { return risposta({ errore: "corpo non valido" }, 400); }
  const sid = String(c.soggetto_id ?? ""), testo = String(c.testo ?? "").slice(0, 8000).trim();
  if (!/^[0-9a-f-]{36}$/i.test(sid) || !testo) return risposta({ errore: "dati mancanti" }, 400);
  const f = await fetch(`${SUPABASE_URL}/rest/v1/fornitori_scheda?soggetto_id=eq.${sid}&select=denominazione,email,email_ordini,agente_email`, { headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}` } });
  const righe = await f.json().catch(() => []);
  const s = Array.isArray(righe) ? righe[0] : null;
  if (!s) return risposta({ ok: false, esito: "errore", errore: "fornitore non trovato" }, 404);
  const a = [s.email_ordini, s.agente_email, s.email].find((x: unknown) => typeof x === "string" && EMAIL.test(x.trim()));
  if (!a) return risposta({ ok: false, esito: "senza_email", errore: "Manca l'email per gli ordini di " + s.denominazione });
  const corpo: Record<string, unknown> = { from: mittente, to: [a.trim()], subject: "Ordine Ceraldi Caffè", text: testo, html: "<div style=\"font-family:sans-serif;white-space:pre-wrap\">" + esc(testo) + "</div>" };
  const ris = Deno.env.get("EMAIL_RISPOSTE"), copia = Deno.env.get("EMAIL_COPIA");
  if (ris && EMAIL.test(ris)) corpo.reply_to = ris;
  if (copia && EMAIL.test(copia)) corpo.bcc = [copia];
  const r = await fetch("https://api.resend.com/emails", { method: "POST", headers: { Authorization: `Bearer ${chiave}`, "Content-Type": "application/json" }, body: JSON.stringify(corpo) });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) return risposta({ ok: false, esito: "errore", errore: String(j?.message ?? r.status).slice(0, 200) });
  return risposta({ ok: true, esito: "inviata", a: a.trim() });
});
