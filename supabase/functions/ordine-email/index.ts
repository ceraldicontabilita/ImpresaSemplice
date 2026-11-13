// Invio automatico dell'ordine al fornitore. Solo utente ammesso (JWT + ammesso()).
// {soggetto_id, testo} → l'indirizzo si legge dal database (email_ordini → agente_email → email), mai dal browser.
// Invio da Gmail (SMTP, porta 465): segreti (variabili della funzione o Vault) EMAIL_SMTP_USER (indirizzo Gmail) e EMAIL_SMTP_PASS (password per le app Google); facoltativo EMAIL_COPIA.
// Senza segreti risponde «non_configurato» e il sito ripiega sul programma di posta.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { SMTPClient } from "https://deno.land/x/denomailer@1.6.0/mod.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const ORIGINE = "https://impresasemplice.onrender.com";
const CORS = { "Access-Control-Allow-Origin": ORIGINE, "Access-Control-Allow-Headers": "content-type, authorization, apikey", "Access-Control-Allow-Methods": "POST, OPTIONS", "Vary": "Origin" };
const risposta = (obj: unknown, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json", ...CORS } });
const esc = (s: string) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
// i segreti si leggono dalle variabili della funzione oppure dal Vault di Supabase (cifrato; funzione segreto(), solo ruolo di servizio)
async function segreto(nome: string): Promise<string | undefined> {
  const e = Deno.env.get(nome); if (e) return e;
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/segreto`, { method: "POST", headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" }, body: JSON.stringify({ p_nome: nome }) });
  if (!r.ok) return undefined; const j = await r.json().catch(() => null); return typeof j === "string" && j ? j : undefined;
}

async function ammesso(auth: string): Promise<boolean> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/rpc/ammesso`, { method: "POST", headers: { apikey: ANON_KEY, Authorization: auth, "Content-Type": "application/json" }, body: "{}" });
  return r.ok && (await r.json()) === true;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return risposta({ errore: "usare POST" }, 405);
  if (!(await ammesso(req.headers.get("Authorization") || ""))) return risposta({ errore: "accesso non consentito" }, 403);
  const utente = await segreto("EMAIL_SMTP_USER"), chiave = await segreto("EMAIL_SMTP_PASS");
  if (!utente || !chiave) return risposta({ ok: false, esito: "non_configurato", errore: "Invio automatico non configurato: mancano i segreti dell'email nel database." });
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
  const copia = await segreto("EMAIL_COPIA");
  const client = new SMTPClient({ connection: { hostname: "smtp.gmail.com", port: 465, tls: true, auth: { username: utente, password: chiave } } });
  try {
    await client.send({ from: "Ceraldi Caffè <" + utente + ">", to: a.trim(), replyTo: utente, ...(copia && EMAIL.test(copia) ? { bcc: copia } : {}), subject: "Ordine Ceraldi Caffè", content: testo, html: "<div style=\"font-family:sans-serif;white-space:pre-wrap\">" + esc(testo) + "</div>" });
  } catch (e) { return risposta({ ok: false, esito: "errore", errore: String((e as Error).message).slice(0, 200) }); }
  finally { try { await client.close(); } catch { /* */ } }
  return risposta({ ok: true, esito: "inviata", a: a.trim() });
});
