const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const {stripTypeScriptTypes} = require("node:module");
const {webcrypto} = require("node:crypto");

(async () => {
  const bytes = new TextEncoder().encode("<fattura>originale</fattura>");
  const sha = Buffer.from(await webcrypto.subtle.digest("SHA-256", bytes)).toString("hex");
  let serve, stato = "da_verificare", oggetto, patch = 0;
  const ctx = {
    crypto: webcrypto, Uint8Array, TextEncoder, TextDecoder, URLSearchParams, FormData, Blob,
    Request, Response, AbortSignal, URL, atob, btoa,
    Deno: {env: {get: () => "configurazione-test"}, serve: fn => serve = fn},
    fetch: async (url, opts = {}) => {
      if (url.startsWith("https://test.oaiusercontent.com/")) {
        assert.equal(opts.redirect, "error");
        assert.equal(opts.headers, undefined, "nessuna credenziale Supabase alla fonte");
        return new Response(bytes);
      }
      if (url.includes("/rest/v1/impostazioni")) return Response.json([{valore: "chiave-test"}]);
      if (url.includes("/rest/v1/documenti?")) return Response.json([{id: "documento-test", sha256: sha,
        dimensione: bytes.length, nome_file: "fattura.xml", tipo: "fattura_xml", mime: "application/xml"}]);
      if (url.includes("/rest/v1/documenti_originali_storage?")) {
        if (opts.method === "PATCH") { patch++; stato = JSON.parse(opts.body).stato; return new Response(null, {status: 204}); }
        return Response.json([{stato}]);
      }
      assert.ok(url.endsWith("/fatture/" + sha + ".xml"), "percorso canonico della fattura");
      if (opts.method === "POST") { oggetto = new Uint8Array(await opts.body.get("file").arrayBuffer()); return new Response(null); }
      return new Response(oggetto);
    },
  };
  let source = fs.readFileSync("supabase/functions/archivia-originali-drive/index.ts", "utf8").replace(/^import .*;\r?\n/gm, "");
  vm.runInNewContext(stripTypeScriptTypes(source), ctx);
  const invia = (contenuto, chiave = "chiave-test") => serve(new Request("https://test", {method: "POST",
    headers: {"x-chiave": chiave, "Content-Type": "application/json"},
    body: JSON.stringify({ripristino_originale_locale: {sha, contenuto}})}));
  assert.equal((await invia(Buffer.from(bytes).toString("base64"), "errata")).status, 403);
  const diverso = Buffer.from(bytes); diverso[0] = 90;
  assert.equal((await invia(diverso.toString("base64"))).status, 400);
  assert.equal(patch, 0, "nessuna conferma se l'impronta è diversa");
  const daFonte = url => serve(new Request("https://test", {method: "POST",
    headers: {"x-chiave": "chiave-test", "Content-Type": "application/json"},
    body: JSON.stringify({ripristino_originale_locale: {sha, url}})}));
  assert.equal((await daFonte("http://127.0.0.1/segreto")).status, 400);
  assert.equal((await daFonte("https://testXoaiusercontent.com/files/00000000-0000-0000-0000-000000000000/raw")).status, 400);
  assert.equal((await daFonte("https://test.oaiusercontent.com/files/00000000-0000-0000-0000-000000000000/raw")).status, 200);
  assert.equal(patch, 1);
  stato = "da_verificare"; patch = 0;
  assert.equal((await invia(Buffer.from(bytes).toString("base64"))).status, 200);
  assert.deepEqual(oggetto, bytes);
  assert.equal(stato, "verificato");
  assert.equal(patch, 1);
  assert.equal((await (await invia(Buffer.from(bytes).toString("base64"))).json()).stato, "gia_verificato");
  assert.equal(patch, 1, "recupero idempotente");
  console.log("PASS recupero originali: autorizzazione, impronta, contenuto riletto, percorso e idempotenza.");
})().catch(e => { console.error(e); process.exitCode = 1; });
