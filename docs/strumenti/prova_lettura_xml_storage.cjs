const assert = require("node:assert/strict"), fs = require("node:fs"), vm = require("node:vm");
const {stripTypeScriptTypes} = require("node:module"), {webcrypto} = require("node:crypto");
(async () => {
  const xml = "<originale>verificato</originale>", bytes = new TextEncoder().encode(xml);
  const sha = Buffer.from(await webcrypto.subtle.digest("SHA-256", bytes)).toString("hex");
  const source = stripTypeScriptTypes(fs.readFileSync("supabase/functions/fattura-xml/index.ts", "utf8").replace(/^import .*;\r?\n/gm, ""));
  for (const modo of ["ok", "documento", "negato", "mancante", "ambiguo", "discordante", "storage_errore"]) {
    let serve, scaricati = 0;
    vm.runInNewContext(source, {
      Request, Response, URL, AbortSignal, Uint8Array, crypto: webcrypto,
      Deno: {env: {get: k => k === "SUPABASE_URL" ? "https://database.test" : k === "SUPABASE_ANON_KEY" ? "pubblica" : "privata"}, serve: fn => serve = fn},
      fetch: async (url, opts) => {
        assert.ok(!url.includes("google"), "nessuna lettura da Drive");
        if (url.includes("/rpc/ammesso")) return Response.json(modo !== "negato");
        if (url.includes("/documenti_posizioni?")) return Response.json(modo === "ambiguo" ? [{documento_id: "uno"}, {documento_id: "due"}] : [{documento_id: "uno"}]);
        if (url.includes("/documenti_originali_storage?")) return Response.json(modo === "mancante" ? [] : [{percorso: "fatture/" + sha + ".xml"}]);
        if (url.includes("/documenti?")) return Response.json([{sha256: sha, dimensione: bytes.length}]);
        assert.ok(url.includes("/storage/v1/object/archivio-originali/"));
        assert.equal(opts.headers.Authorization, "Bearer utente");
        assert.equal(opts.headers.apikey, "pubblica");
        scaricati++;
        return modo === "storage_errore" ? new Response("", {status: 404}) : new Response(modo === "discordante" ? "contenuto diverso" : bytes);
      },
    });
    const url = "https://funzione.test/?" + (modo === "documento" ? "documento_id=00000000-0000-4000-8000-000000000001" : "drive_id=riferimento-storico");
    const noAuth = await serve(new Request(url));
    assert.equal(noAuth.status, 401);
    const r = await serve(new Request(url, {headers: {Authorization: "Bearer utente"}}));
    const atteso = {ok: 200, documento: 200, negato: 401, mancante: 404, ambiguo: 409, discordante: 409, storage_errore: 404}[modo];
    assert.equal(r.status, atteso, modo);
    if (r.ok) assert.equal(await r.text(), xml);
    assert.equal(scaricati, ["ok", "documento", "discordante", "storage_errore"].includes(modo) ? 1 : 0);
  }
  console.log("PASS lettore XML: Storage, ID documento e storico, autorizzazioni, mancanti, ambigui e impronta.");
})().catch(e => {console.error(e); process.exitCode = 1;});
