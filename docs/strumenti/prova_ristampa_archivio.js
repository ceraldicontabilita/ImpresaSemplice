// Un lotto al banco va cercato per ID anche quando non compare in Etichette.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const { chromium } = require("playwright");
const stub = fs.readFileSync(__dirname + "/stub_righe.txt", "utf8").replace('${JSON.stringify(modo)}', '"vuoto"');
function simula() {
  const vecchioClient = window.supabase.createClient;
  window.supabase.createClient = () => {
    const client = vecchioClient();
    const lotto = {id:91, ricetta_id:"r1", ricetta:{nome:"Arancini di prova"}, lotto_codice:"P-PROVA-091", data_produzione:"2026-11-25", destinazione:"banco", modalita:"frigo", scadenza:null, stato:"registrata", quantita:24, unita:"pz"};
    lotto.ingredienti = lotto.ingredienti_registrati = [{testo:"Riso", esito:"senza_nome"}];
    const annullato = {...lotto, id:92, lotto_codice:"P-PROVA-092", stato:"annullata"};
    const stampa = [], lettura = client.from, rpc = client.rpc;
    window.stampeProva = [];
    window.print = () => {
      window.stampeProva.push(document.getElementById("et-stampa").textContent);
    };
    client.from = nome => {
      let righe;
      if (nome === "produzioni") righe = [lotto, annullato];
      if (nome === "produzioni_origini") righe = [{produzione_id:91, descrizione:"Cipolle", fornitore:"Orto prova", lotto_fornitore:"L22", fattura:"F61", data_fattura:"2026-11-20", quantita:0.2, unita:"kg"}];
      if (nome === "etichette_stampe") righe = stampa;
      const q = lettura(nome);
      if (righe) {
        q.eq = (k,v) => { righe = righe.filter(x => x[k] === v); return q; };
        q.in = (k,vs) => { righe = righe.filter(x => vs.includes(x[k])); return q; };
        q.then = (ok,ko) => Promise.resolve({data:righe, error:null}).then(ok,ko);
      }
      return q;
    };
    client.rpc = async (nome,arg) => {
      if (nome !== "etichetta_registra") return rpc(nome,arg);
      if (arg.p_produzione !== lotto.id || arg.p_copie !== 1) return {error:{message:"Lotto o copie errati"}};
      const tipo = stampa.length ? "ristampa" : "stampa";
      stampa.push({produzione_id:lotto.id, tipo, copie:1, stampata_il:"2026-11-26T06:00:00Z"});
      return {data:{tipo,lotto:lotto.lotto_codice},error:null};
    };
    return client;
  };
}
(async () => {
  const browser = await chromium.launch();
  try {
    for (const width of [390, 1280]) {
      const p = await browser.newPage({viewport:{width,height:850}});
      await p.route(/supabase-js|supabase\.min|@supabase/, r=>r.fulfill({contentType:"application/javascript",body:stub+";("+simula.toString()+")();"}));
      await p.goto("http://localhost:8790/index.html#/s15/archivio");
      await p.getByText(/P-PROVA-092 · Arancini/).click();
      assert.equal(await p.getByRole("button",{name:"Stampa / ristampa etichetta"}).count(),0);
      await p.getByText(/P-PROVA-091 · Arancini/).click();
      const dettaglio = p.getByLabel("Tracciabilità del lotto P-PROVA-091");
      await dettaglio.locator(".ar-origini").getByText("Orto prova").waitFor();
      await dettaglio.locator(".ar-mancanti").getByText("Riso").waitFor();
      assert.ok(await dettaglio.evaluate(e=>e.scrollWidth<=e.clientWidth+1));
      await p.getByRole("button",{name:"Stampa / ristampa etichetta"}).click();
      const scheda = p.locator("#et-lista details[open]");
      await scheda.getByText(/Mai stampata/).waitFor();
      assert.equal(await p.evaluate(()=>window.stampeProva.length),0);
      await scheda.getByRole("button",{name:"Stampa",exact:true}).click();
      await p.waitForFunction(() => window.stampeProva.length === 1);
      const pdf = (await p.pdf({ preferCSSPageSize: true })).toString("latin1");
      assert.equal((pdf.match(/\/Type\s*\/Page\b/g) || []).length, 1);
      const formato = pdf.match(/\/MediaBox\s*\[0 0 ([\d.]+) ([\d.]+)\]/);
      assert.ok(formato && Math.abs(Number(formato[1]) * 25.4 / 72 - 80) < 0.5 &&
        Math.abs(Number(formato[2]) * 25.4 / 72 - 210) < 0.5);
      await p.evaluate(() => window.dispatchEvent(new Event("afterprint")));
      await scheda.getByRole("button",{name:"Ristampa",exact:true}).click();
      await scheda.getByText(/Stampata 2 copie/).waitFor();
      const stampate = await p.evaluate(()=>window.stampeProva);
      assert.equal(stampate.length,2);
      assert.ok(stampate.every(t=>t.includes("P-PROVA-091") && t.includes("24 pz") && t.includes("scadenza da definire")));
      await p.close();
    }
    console.log("Archivio: dettaglio, stampa e ristampa dello stesso lotto al banco verificati.");
  } finally { await browser.close(); }
})().catch(e=>{console.error(e);process.exitCode=1;});
