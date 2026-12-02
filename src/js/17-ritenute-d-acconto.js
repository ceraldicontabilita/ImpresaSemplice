  // ── Ritenute d'acconto (20/11/2026): fatture dei professionisti e versamenti F24 1040 ──
  let rtAnno = "";
  async function caricaRitenute() {
    avviso("");
    const [m, f] = await Promise.all([
      tutteLePagine(() => db.from("ritenute_mese").select("*").order("anno", { ascending: false }).order("mese", { ascending: false })),
      tutteLePagine(() => db.from("ritenute_fatture").select("*").order("data", { ascending: false }).order("fattura_id")),
    ]);
    const err = m.error || f.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    const mesi = m.data || [], fatt = f.data || [], c = $("rt-corpo"); c.replaceChildren();
    const annoData = (giorno) => String(giorno || "").slice(0, 4);
    const nelPeriodo = (x, anno) => x.pagata_il
      ? annoData(x.pagata_il) === anno
      : annoData(x.data) === anno || (x.mesi_riscontro || []).some((d) => annoData(d) === anno);
    const anni = [...new Set([...mesi.map((x) => x.anno), ...fatt.filter((x) => !x.pagata_il && x.data).map((x) => Number(annoData(x.data)))])].sort((a, b) => b - a);
    if (!rtAnno || !anni.includes(Number(rtAnno))) rtAnno = String(anni[0] || "");
    const sel = el("select", { "aria-label": "Anno" }); anni.forEach((a) => sel.append(el("option", { value: String(a) }, String(a)))); sel.value = rtAnno; sel.addEventListener("change", () => { rtAnno = sel.value; caricaRitenute(); });
    const dellAnno = mesi.filter((x) => String(x.anno) === rtAnno), somma = (a, k) => a.reduce((t, x) => t + Number(x[k] || 0), 0);
    const conQuietanza = dellAnno.filter((x) => x.versato_f24 != null);
    const daVerificare = dellAnno.length - conQuietanza.length;
    const diverse = dellAnno.filter((x) => x.esito === "Versato, importo diverso");
    const sospese = fatt.filter((x) => !x.pagata_il && nelPeriodo(x, rtAnno));
    c.append(el("div", { class: "row" }, el("label", {}, "Anno ", sel)));
    c.append(cifreGC([
      ["Ritenute attribuite " + rtAnno, dellAnno.some((x) => x.ritenute_fatture != null) ? euro(somma(dellAnno, "ritenute_fatture")) : "Nessuna attribuita"],
      ["Versamenti con quietanza F24 1040", conQuietanza.length ? euro(somma(conQuietanza, "versato_f24")) : "Nessuna quietanza abbinata"],
      ["Mesi con versamento da verificare", String(daVerificare)],
      ["Mesi con importo diverso", String(diverse.length)],
      ["Fatture con ritenuta da attribuire", String(sospese.length)],
    ]));
    const TAG = { "Versato, torna": "fatto", "Versato con ravvedimento": "info", "Versato, importo diverso": "giallo", "Versamento da verificare": "giallo", "Attribuzione ritenute da verificare": "giallo" };
    c.append(el("h3", {}, "Mesi dei pagamenti"));
    if (!dellAnno.length) c.append(el("p", { class: "muted" }, "Nessun riscontro di pagamento per questo anno."));
    else c.append(tabellaGC([
      { t: "Mese", forte: true, v: (x) => String(x.mese).padStart(2, "0") + "/" + x.anno },
      { t: "Fatture", v: (x) => [x.fatture, x.n_fatture_da_verificare ? x.n_fatture_da_verificare + " da verificare" : ""].filter(Boolean).join(" · ") },
      { t: "Ritenute attribuite", n: true, v: (x) => x.ritenute_fatture == null ? "Da verificare" : euro(x.ritenute_fatture) },
      { t: "Versato F24 1040", n: true, v: (x) => x.versato_f24 == null ? "Da verificare" : euro(x.versato_f24) },
      { t: "Differenza", n: true, v: (x) => x.differenza == null ? "Da verificare" : euro(x.differenza) },
      { t: "Scadenza", v: (x) => x.scadenza ? data(x.scadenza) + " · " + x.fonte_scadenza : "Da verificare" },
      { t: "Esito", v: (x) => etichettaGC(x.esito, TAG[x.esito] || "neutro") },
    ], dellAnno, { classe: (x) => TAG[x.esito] === "giallo" ? "giallo" : "", dettaglio: (x, d) => {
      const prove = (x.protocolli || []).filter(Boolean);
      d.replaceChildren(
        el("p", {}, "Dovuto nel modello F24 o nel 770: " + euro(x.dovuto_f24)),
        el("p", {}, prove.length ? "Protocolli delle quietanze F24: " + prove.join(", ") : "Nessuna quietanza F24 abbinata al periodo."),
        el("p", { class: "muted" }, x.versato_f24 != null && x.ultimo_versamento ? "Ultimo versamento documentato: " + data(x.ultimo_versamento) : "Verificare l’originale della quietanza e il periodo indicato prima di attribuire il versamento."),
      );
    } }));
    c.append(el("h3", {}, "Fatture con ritenuta"));
    const elenco = fatt.filter((x) => nelPeriodo(x, rtAnno));
    const RISCONTRO = {
      pagamento_parziale: "pagamento parziale",
      riparto_da_documentare: "riparto fra mesi da documentare",
      netto_da_verificare: "netto da verificare",
      importo_da_verificare: "importo da verificare",
      prova_da_verificare: "prova di pagamento da verificare",
      senza_riscontro: "pagamento da riscontrare",
    };
    if (!elenco.length) c.append(el("p", { class: "muted" }, "Nessuna fattura."));
    else c.append(tabellaGC([
      { t: "Fattura", forte: true, v: (x) => x.fornitore + " · " + x.numero }, { t: "Data", v: (x) => data(x.data) },
      { t: "Imponibile", n: true, v: (x) => euro(x.imponibile) }, { t: "Ritenuta", n: true, v: (x) => euro(x.ritenuta) }, { t: "Netto da pagare", n: true, v: (x) => euro(x.netto_da_pagare) },
      { t: "Riscontro pagamento", v: (x) => x.pagata_il ? data(x.pagata_il) : etichettaGC(RISCONTRO[x.stato_riscontro] || "pagamento da verificare", "giallo") },
    ], elenco, { classe: (x) => (x.pagata_il ? "" : "giallo"), dettaglio: (x, d) => {
      d.replaceChildren(
        el("p", {}, "Pagamenti documentati: " + (x.importo_documentato == null ? "nessun importo attribuito" : euro(x.importo_documentato))),
        el("p", {}, x.ultima_data_documentata ? "Ultimo riscontro documentato: " + data(x.ultima_data_documentata) : "Data del pagamento da riscontrare."),
      );
    } }));
  }

