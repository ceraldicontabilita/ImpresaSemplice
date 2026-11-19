// Autorizzazione di Google Drive con l'account del titolare (19/11/2026).
// Perché: l'account di servizio non ha spazio su Drive (errore 403 «Service Accounts do not have storage quota») e non può creare file.
// Con questa autorizzazione le funzioni (posta-leggi) caricano su Drive a nome dell'account del titolare.
// Uso: il titolare apre UNA volta il link  .../functions/v1/google-autorizza?k=<chiave una tantum>  e accetta la richiesta di Google.
// Sicurezza: il link vale una volta sola (impostazioni.google_auth_inizio, poi svuotata); il ritorno è protetto da un codice casuale (state);
// si salva il token solo se l'account che accetta è quello atteso (impostazioni.google_account_atteso). Segreti nelle funzioni di Supabase:
// GOOGLE_OAUTH_CLIENT_ID e GOOGLE_OAUTH_CLIENT_SECRET. Il token di aggiornamento va in impostazioni.google_refresh_token (tabella chiusa dall'esterno).
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const CLIENT_ID = Deno.env.get("GOOGLE_OAUTH_CLIENT_ID") ?? "";
const CLIENT_SECRET = Deno.env.get("GOOGLE_OAUTH_CLIENT_SECRET") ?? "";
const RITORNO = `${SUPABASE_URL}/functions/v1/google-autorizza`;

const intest = { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json" };
async function leggi(chiave: string): Promise<string> {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/impostazioni?chiave=eq.${chiave}&select=valore`, { headers: intest });
  const j = await r.json(); return Array.isArray(j) && j.length ? String(j[0].valore ?? "") : "";
}
async function salva(chiave: string, valore: string) {
  const r = await fetch(`${SUPABASE_URL}/rest/v1/impostazioni?on_conflict=chiave`, { method: "POST", headers: { ...intest, Prefer: "resolution=merge-duplicates,return=minimal" }, body: JSON.stringify({ chiave, valore }) });
  if (!r.ok) throw new Error("salvataggio non riuscito");
}
const pagina = (titolo: string, testo: string, stato = 200) => new Response(
  `<!doctype html><html lang="it"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${titolo}</title>` +
  `<body style="font-family:system-ui,sans-serif;max-width:32rem;margin:2rem auto;padding:0 1rem;line-height:1.5"><h1 style="font-size:1.4rem">${titolo}</h1><p>${testo}</p></body></html>`,
  { status: stato, headers: { "Content-Type": "text/html; charset=utf-8" } });

Deno.serve(async (req: Request) => {
  try {
    if (!CLIENT_ID || !CLIENT_SECRET) return pagina("Manca un passaggio", "Nei segreti delle funzioni di Supabase mancano GOOGLE_OAUTH_CLIENT_ID e GOOGLE_OAUTH_CLIENT_SECRET.", 500);
    const u = new URL(req.url); const codice = u.searchParams.get("code"), stato = u.searchParams.get("state"), errore = u.searchParams.get("error");
    if (errore) return pagina("Autorizzazione non concessa", "Google ha risposto: " + errore.replace(/[<>&]/g, "") + ". Si può riprovare con lo stesso link se non è già stato usato.", 400);

    if (!codice) { // inizio: serve la chiave una tantum
      const k = u.searchParams.get("k") ?? "", atteso = await leggi("google_auth_inizio");
      if (!atteso || k !== atteso) return pagina("Link non valido", "Questo link non è più valido. Chiedi un link nuovo.", 403);
      const nonce = crypto.randomUUID(); await salva("google_auth_nonce", nonce);
      const emailAttesa = await leggi("google_account_atteso");
      const p = new URLSearchParams({ client_id: CLIENT_ID, redirect_uri: RITORNO, response_type: "code", scope: "https://www.googleapis.com/auth/drive",
        access_type: "offline", prompt: "consent", state: nonce, ...(emailAttesa ? { login_hint: emailAttesa } : {}) });
      return new Response(null, { status: 302, headers: { Location: "https://accounts.google.com/o/oauth2/v2/auth?" + p } });
    }

    // ritorno da Google
    const nonce = await leggi("google_auth_nonce");
    if (!nonce || stato !== nonce) return pagina("Richiesta non valida", "Il codice di sicurezza non corrisponde. Ricomincia dal link.", 400);
    const t = await (await fetch("https://oauth2.googleapis.com/token", { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({ code: codice, client_id: CLIENT_ID, client_secret: CLIENT_SECRET, redirect_uri: RITORNO, grant_type: "authorization_code" }) })).json();
    if (!t.access_token || !t.refresh_token) return pagina("Google non ha dato il permesso permanente", "Riprova dal link e accetta tutte le richieste. Se sei già passato, togli l'accesso dell'app dal tuo account Google (Sicurezza › App di terze parti) e ricomincia.", 400);
    const a = await (await fetch("https://www.googleapis.com/drive/v3/about?fields=user(emailAddress)", { headers: { Authorization: `Bearer ${t.access_token}` } })).json();
    const email = String(a?.user?.emailAddress ?? "").toLowerCase(), voluta = (await leggi("google_account_atteso")).toLowerCase();
    if (voluta && email !== voluta) return pagina("Account sbagliato", `Hai scelto ${email.replace(/[<>&]/g, "")}, ma serve ${voluta.replace(/[<>&]/g, "")} (è l'account che possiede le cartelle su Drive). Non è stato salvato nulla: ricomincia dal link scegliendo l'account giusto.`, 400);
    await salva("google_refresh_token", t.refresh_token); await salva("google_account_collegato", email);
    await salva("google_auth_nonce", ""); await salva("google_auth_inizio", "");
    return pagina("Fatto", `Google Drive è collegato all'account ${email.replace(/[<>&]/g, "")}. Da ora la posta può caricare i documenti su Drive. Puoi chiudere questa pagina.`);
  } catch (e) { return pagina("Errore", String((e as Error).message ?? e).replace(/[<>&]/g, "").slice(0, 200), 500); }
});
