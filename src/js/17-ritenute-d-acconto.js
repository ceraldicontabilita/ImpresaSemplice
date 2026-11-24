  // ── Ritenute d'acconto (20/11/2026): fatture dei professionisti e versamenti F24 1040 ──
  let rtAnno = "";
  async function caricaRitenute() {
    avviso("");
    const [m, f] = await Promise.all([db.from("ritenute_mese").select("*").order("anno", { ascending: false }).order("mese", { ascending: false }).limit(400), db.from("ritenute_fatture").select("*").order("data", { ascending: false }).limit(1000)]);
    const err = m.error || f.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    const mesi = m.data || [], fatt = f.data || [], c = $("rt-corpo"); c.replaceChildren();
    const anni = [...new Set(mesi.map((x) => x.anno))].sort((a, b) => b - a);
    if (!rtAnno || !anni.includes(Number(rtAnno))) rtAnno = String(anni[0] || "");
    const sel = el("select", { "aria-label": "Anno" }); anni.forEach((a) => sel.append(el("option", { value: String(a) }, String(a)))); sel.value = rtAnno; sel.addEventListener("change", () => { rtAnno = sel.value; caricaRitenute(); });
    const dellAnno = mesi.filter((x) => String(x.anno) === rtAnno), somma = (a, k) => a.reduce((t, x) => t + Number(x[k] || 0), 0);
    const daVers = dellAnno.filter((x) => String(x.esito).startsWith("Da versare")), diverse = dellAnno.filter((x) => x.esito === "Versato, importo diverso");
    const senzaPag = fatt.filter((x) => !x.pagata_il);
    c.append(el("div", { class: "row" }, el("label", {}, "Anno ", sel)));
    c.append(cifreGC([["Ritenute sulle fatture pagate " + rtAnno, euro(somma(dellAnno, "ritenute_fatture"))], ["Versato in F24 1040", euro(somma(dellAnno, "versato_f24"))],
      ["Mesi da versare", String(daVers.length)], ["Mesi con importo diverso", String(diverse.length)], ["Ritenute di fatture non ancora pagate", euro(somma(senzaPag, "ritenuta"))]]));
    const TAG = { "Versato, torna": "fatto", "Versato con ravvedimento": "info", "Versato, importo diverso": "giallo", "Da versare": "info", "Da versare, scaduto": "rosso" };
    c.append(el("h3", {}, "Mese per mese (mese del pagamento della fattura)"));
    if (!dellAnno.length) c.append(el("p", { class: "muted" }, "Nessuna ritenuta su fatture pagate in questo anno."));
    else c.append(tabellaGC([
      { t: "Mese", forte: true, v: (x) => String(x.mese).padStart(2, "0") + "/" + x.anno }, { t: "Fatture", v: (x) => x.fatture },
      { t: "Ritenute", n: true, v: (x) => euro(x.ritenute_fatture) }, { t: "Versato F24 1040", n: true, v: (x) => (x.versato_f24 === null ? "non trovato" : euro(x.versato_f24)) },
      { t: "Differenza", n: true, v: (x) => euro(x.differenza) }, { t: "Scadenza", v: (x) => (x.scadenza ? data(x.scadenza) : "") },
      { t: "Esito", v: (x) => etichettaGC(x.esito, TAG[x.esito] || "neutro") },
    ], dellAnno, { classe: (x) => (x.esito === "Da versare, scaduto" ? "rosso" : x.esito === "Versato, importo diverso" ? "giallo" : ""), dettaglio: (x, d) => { d.replaceChildren(el("p", {}, "Dovuto nel modello F24 o nel 770: " + (x.dovuto_f24 === null ? "non letto" : euro(x.dovuto_f24)) + (x.stato_f24 ? " · stato del tributo: " + x.stato_f24 : "") + (x.ultimo_versamento ? " · ultimo versamento " + data(x.ultimo_versamento) : "")), el("p", { class: "muted" }, "Se il mese del versamento è diverso dal mese del pagamento della fattura, le differenze si compensano nel mese vicino.")); } }));
    c.append(el("h3", {}, "Fatture con ritenuta"));
    const elenco = fatt.filter((x) => String(x.pagata_il || x.data).slice(0, 4) === rtAnno || (!x.pagata_il && String(x.data).slice(0, 4) === rtAnno));
    if (!elenco.length) c.append(el("p", { class: "muted" }, "Nessuna fattura."));
    else c.append(tabellaGC([
      { t: "Fattura", forte: true, v: (x) => x.fornitore + " · " + x.numero }, { t: "Data", v: (x) => data(x.data) },
      { t: "Imponibile", n: true, v: (x) => euro(x.imponibile) }, { t: "Ritenuta", n: true, v: (x) => euro(x.ritenuta) }, { t: "Netto pagato", n: true, v: (x) => euro(x.netto_da_pagare) },
      { t: "Pagata il", v: (x) => (x.pagata_il ? data(x.pagata_il) : etichettaGC("non ancora pagata", "giallo")) },
    ], elenco, { classe: (x) => (x.pagata_il ? "" : "giallo") }));
  }

