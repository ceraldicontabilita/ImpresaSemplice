// Lettore di Drive del nuovo gestionale (sola lettura su Drive).
// azioni: verifica | inventario | nuovi | leggi
// Autenticazione propria: header x-chiave uguale a impostazioni.chiave_giro.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { encodeBase64 } from "jsr:@std/encoding@1/base64";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUDGET_MS = 45_000;
const Q_XML = "(mimeType='text/xml' or mimeType='application/xml') and trashed=false";

function risposta(obj: unknown, status = 200) {
  return new Response(JSON.stringify(obj), { status, headers: { "Content-Type": "application/json" } });
}

async function db(path: string, init: RequestInit = {}, prefer?: string) {
  const headers: Record<string, string> = {
    apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json",
  };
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
  await db("impostazioni?on_conflict=chiave", { method: "POST", body: JSON.stringify([{ chiave, valore }]) },
    "resolution=merge-duplicates,return=minimal");
}

function b64url(dati: Uint8Array | string): string {
  const bytes = typeof dati === "string" ? new TextEncoder().encode(dati) : dati;
  return encodeBase64(bytes).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

// La chiave puo' arrivare come JSON, JSON tra virgolette, o JSON in base64.
function leggiChiave(grezzo: string): { client_email?: string; private_key?: string } {
  const prove: string[] = [];
  const t = grezzo.trim();
  prove.push(t);
  if ((t.startsWith('"') && t.endsWith('"')) || (t.startsWith("'") && t.endsWith("'"))) {
    prove.push(t.slice(1, -1));
    try { const interno = JSON.parse(t); if (typeof interno === "string") prove.push(interno); } catch { /* non e' una stringa JSON */ }
  }
  if (/^[A-Za-z0-9+/=_\-\s]+$/.test(t)) {
    try {
      const pulito = t.replace(/\s+/g, "").replace(/-/g, "+").replace(/_/g, "/");
      prove.push(new TextDecoder().decode(Uint8Array.from(atob(pulito), (c) => c.charCodeAt(0))));
    } catch { /* non e' base64 */ }
  }
  for (const p of prove) {
    try {
      const j = JSON.parse(p);
      if (j && typeof j === "object") return j;
    } catch { /* prova la forma successiva */ }
  }
  const primo = t.slice(0, 1);
  const forma = primo === "{" ? "inizia con { ma non e' un JSON completo (forse incollata a meta')"
    : /[A-Za-z0-9]/.test(primo) ? "inizia con una lettera o un numero (non con {)"
    : `inizia con il carattere «${primo}»`;
  throw new Error(`chiave Google non leggibile: ${t.length} caratteri, ${forma}, finisce con «${t.slice(-1)}», contiene la parola private_key: ${t.includes("private_key")}`);
}

async function tokenGoogle(): Promise<string> {
  const grezzo = Deno.env.get("GOOGLE_DRIVE_SERVICE_ACCOUNT_JSON");
  if (!grezzo) throw new Error("chiave Google assente: segreto GOOGLE_DRIVE_SERVICE_ACCOUNT_JSON non trovato");
  const sa = leggiChiave(grezzo);
  if (!sa.client_email || !sa.private_key) throw new Error("chiave Google incompleta: mancano client_email o private_key");
  const ora = Math.floor(Date.now() / 1000);
  const daFirmare = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." + b64url(JSON.stringify({
    iss: sa.client_email, scope: "https://www.googleapis.com/auth/drive.readonly",
    aud: "https://oauth2.googleapis.com/token", iat: ora, exp: ora + 3600,
  }));
  const pem = sa.private_key.replace(/\\n/g, "\n").replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const chiave = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const firma = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", chiave, new TextEncoder().encode(daFirmare)));
  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: `${daFirmare}.${b64url(firma)}` }),
  });
  const j = await r.json();
  if (!r.ok || !j.access_token) throw new Error(`Google ha rifiutato la chiave: ${j.error ?? r.status} ${j.error_description ?? ""}`);
  return j.access_token as string;
}

async function elenca(token: string, pageToken: string | null, pageSize: number) {
  const p = new URLSearchParams({
    q: Q_XML, pageSize: String(pageSize), fields: "nextPageToken,files(id,name,mimeType,md5Checksum,size,parents)",
    supportsAllDrives: "true", includeItemsFromAllDrives: "true", orderBy: "createdTime",
  });
  if (pageToken) p.set("pageToken", pageToken);
  const r = await fetch(`https://www.googleapis.com/drive/v3/files?${p}`, { headers: { Authorization: `Bearer ${token}` } });
  const j = await r.json();
  if (!r.ok) throw new Error(`Drive elenco ${r.status}: ${JSON.stringify(j.error?.message ?? j).slice(0, 200)}`);
  return j as { nextPageToken?: string; files: Array<Record<string, any>> };
}

async function verifica() {
  const token = await tokenGoogle();
  const j = await elenca(token, null, 5);
  return { ok: true, xml_visti_nel_campione: j.files.length, altre_pagine: Boolean(j.nextPageToken) };
}

async function inventario(inizio: number) {
  if (await impostazione("drive_inventario_completato")) return { ok: true, gia_completo: true };
  const token = await tokenGoogle();
  let pageToken = await impostazione("drive_page_token");
  let pagine = 0, visti = 0, finito = false;
  while (Date.now() - inizio < BUDGET_MS) {
    const j = await elenca(token, pageToken || null, 1000);
    const righe = j.files.map((f) => ({
      drive_id: f.id, nome: f.name, mime: f.mimeType ?? null, md5: f.md5Checksum ?? null,
      dimensione: f.size ? Number(f.size) : null, parent_id: f.parents?.[0] ?? null,
    }));
    if (righe.length) {
      await db("drive_file?on_conflict=drive_id", { method: "POST", body: JSON.stringify(righe) },
        "resolution=ignore-duplicates,return=minimal");
    }
    pagine++; visti += righe.length;
    if (!j.nextPageToken) { finito = true; break; }
    pageToken = j.nextPageToken;
    await salvaImpostazione("drive_page_token", pageToken);
  }
  if (finito) await salvaImpostazione("drive_inventario_completato", new Date().toISOString());
  return { ok: true, pagine, visti, finito };
}

// Nuovi XML: la lista completa si fa una volta sola (inventario); poi ogni giro guarda i file creati dopo l'ultimo controllo
// (con due ore di sovrapposizione per i ritardi di indicizzazione) e li mette in coda «da_leggere». I già noti non si toccano.
async function nuovi(inizio: number) {
  const token = await tokenGoogle();
  const avvio = new Date();
  const dal = (await impostazione("drive_nuovi_dal")) ?? "2026-11-10T00:00:00Z";
  let pageToken: string | null = null, visti = 0, inseriti = 0;
  do {
    const p = new URLSearchParams({
      q: `${Q_XML} and createdTime > '${dal}'`, pageSize: "1000", fields: "nextPageToken,files(id,name,mimeType,md5Checksum,size,parents)",
      supportsAllDrives: "true", includeItemsFromAllDrives: "true", orderBy: "createdTime",
    });
    if (pageToken) p.set("pageToken", pageToken);
    const r = await fetch(`https://www.googleapis.com/drive/v3/files?${p}`, { headers: { Authorization: `Bearer ${token}` } });
    const j = await r.json();
    if (!r.ok) throw new Error(`Drive elenco ${r.status}: ${JSON.stringify(j.error?.message ?? j).slice(0, 200)}`);
    const righe = (j.files ?? []).map((f: Record<string, any>) => ({
      drive_id: f.id, nome: f.name, mime: f.mimeType ?? null, md5: f.md5Checksum ?? null,
      dimensione: f.size ? Number(f.size) : null, parent_id: f.parents?.[0] ?? null,
    }));
    if (righe.length) {
      const nuovi = await db("drive_file?on_conflict=drive_id&select=drive_id", { method: "POST", body: JSON.stringify(righe) },
        "resolution=ignore-duplicates,return=representation");
      inseriti += (nuovi ?? []).length;
    }
    visti += righe.length; pageToken = j.nextPageToken ?? null;
  } while (pageToken && Date.now() - inizio < BUDGET_MS);
  if (!pageToken) await salvaImpostazione("drive_nuovi_dal", new Date(avvio.getTime() - 2 * 3600_000).toISOString());
  return { ok: true, dal, visti, messi_in_coda: inseriti, completo: !pageToken };
}

async function segna(driveId: string, campi: Record<string, unknown>) {
  await db(`drive_file?drive_id=eq.${encodeURIComponent(driveId)}`, {
    method: "PATCH", body: JSON.stringify({ ...campi, aggiornato_il: new Date().toISOString() }),
  }, "return=minimal");
}

async function leggiUno(token: string, f: Record<string, any>) {
  try {
    if (f.md5) {
      const gia = await db(`documenti_posizioni?md5=eq.${f.md5}&select=documento_id&limit=1`);
      if (gia.length) {
        await db("documenti_posizioni?on_conflict=drive_id", {
          method: "POST", body: JSON.stringify([{ documento_id: gia[0].documento_id, drive_id: f.drive_id, percorso: f.parent_id, md5: f.md5 }]),
        }, "resolution=ignore-duplicates,return=minimal");
        await segna(f.drive_id, { stato: "fatto", esito: "copia", motivo: null });
        return "copia";
      }
    }
    const r = await fetch(`https://www.googleapis.com/drive/v3/files/${f.drive_id}?alt=media&supportsAllDrives=true`,
      { headers: { Authorization: `Bearer ${token}` } });
    if (!r.ok) throw new Error(`Drive download ${r.status}`);
    const bytes = new Uint8Array(await r.arrayBuffer());
    const esito = await db("rpc/carica_fattura_xml", {
      method: "POST",
      body: JSON.stringify({ p_nome: f.nome, p_base64: encodeBase64(bytes), p_drive_id: f.drive_id, p_percorso: f.parent_id }),
    });
    await segna(f.drive_id, { stato: "fatto", esito: esito.esito, motivo: esito.motivo ?? null });
    return esito.esito as string;
  } catch (e) {
    const tentativi = (f.tentativi ?? 0) + 1;
    await segna(f.drive_id, {
      stato: tentativi >= 3 ? "errore" : "da_leggere", tentativi, esito: "errore_tecnico",
      motivo: String((e as Error).message ?? e).slice(0, 300),
    });
    return "errore_tecnico";
  }
}

async function leggi(inizio: number, limite: number) {
  const token = await tokenGoogle();
  const coda = await db(`drive_file?stato=eq.da_leggere&select=drive_id,nome,md5,parent_id,tentativi&order=tentativi.asc,drive_id.asc&limit=${limite}`);
  const conteggi: Record<string, number> = {};
  let fatti = 0;
  for (let i = 0; i < coda.length; i += 4) {
    if (Date.now() - inizio > BUDGET_MS) break;
    const esiti = await Promise.all(coda.slice(i, i + 4).map((f: Record<string, any>) => leggiUno(token, f)));
    for (const e of esiti) { conteggi[e] = (conteggi[e] ?? 0) + 1; fatti++; }
  }
  return { ok: true, in_coda: coda.length, fatti, conteggi };
}

// Legge solo gli originali del registro DDT e non cambia lo stato della coda fatture.
async function leggiDdt(inizio: number, limite: number, dopo: string | null) {
  const token = await tokenGoogle();
  const coda = await db("rpc/ddt_originali_drive_coda", {
    method: "POST", body: JSON.stringify({ p_dopo: dopo, p_limite: limite }),
  }) as Array<{ documento_id: string; drive_id: string }>;
  const conteggi: Record<string, number> = {};
  let cursore = dopo;
  let fatti = 0;
  for (let i=0; i<coda.length; i+=6) {
    if (Date.now() - inizio > BUDGET_MS) break;
    const gruppo = coda.slice(i,i+6);
    const esiti = await Promise.all(gruppo.map(async f => {
      try {
        const url = "https://www.googleapis.com/drive/v3/files/" + encodeURIComponent(f.drive_id) + "?alt=media&supportsAllDrives=true";
        const r = await fetch(url, { headers: { Authorization: "Bearer " + token }, signal: AbortSignal.timeout(10_000) });
        if (!r.ok) return "drive_" + r.status;
        const bytes = new Uint8Array(await r.arrayBuffer());
        if (bytes.length > 10_000_000) return "dimensione";
        const result = await db("rpc/ddt_originale_drive_leggi", {
          method: "POST", body: JSON.stringify({ p_documento: f.documento_id, p_base64: encodeBase64(bytes) }),
        });
        return String(result.esito);
      } catch {
        return "errore_tecnico";
      }
    }));
    for (const esito of esiti) conteggi[esito] = (conteggi[esito] ?? 0) + 1;
    cursore = gruppo[gruppo.length-1].documento_id;
    fatti += gruppo.length;
  }
  return { ok: true, fatti, conteggi, dopo: cursore, finito: coda.length < limite && fatti === coda.length };
}

Deno.serve(async (req: Request) => {
  const inizio = Date.now();
  try {
    const attesa = await impostazione("chiave_giro");
    if (!attesa || req.headers.get("x-chiave") !== attesa) return risposta({ ok: false, errore: "non autorizzato" }, 401);
    const corpo = await req.json().catch(() => ({}));
    const azione = String(corpo.azione ?? "verifica");
    const limite = Math.min(Math.max(Number(corpo.limite ?? 20), 1), 60);
    if (azione === "verifica") return risposta(await verifica());
    if (azione === "inventario") return risposta(await inventario(inizio));
    if (azione === "nuovi") return risposta(await nuovi(inizio));
    if (azione === "leggi") return risposta(await leggi(inizio, limite));
    if (azione === "ddt") {
      const dopo = typeof corpo.dopo === "string" ? corpo.dopo : null;
      if (dopo && !/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i.test(dopo)) {
        return risposta({ ok: false, errore: "cursore non valido" }, 400);
      }
      return risposta(await leggiDdt(inizio, Number.isFinite(limite) ? Math.trunc(limite) : 20, dopo));
    }
    return risposta({ ok: false, errore: "azione non valida" }, 400);
  } catch (e) {
    return risposta({ ok: false, errore: String((e as Error).message ?? e).slice(0, 400) }, 500);
  }
});
