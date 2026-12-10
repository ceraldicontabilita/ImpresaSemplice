  // ── Partita doppia: bilancio di verifica, libro giornale e debiti verso fornitori ricostruiti dalle scritture.
  //    Ogni numero apre le scritture che lo compongono, ogni scrittura apre la fattura. Parte dal 2026 (prima nota).
  async function caricaPartitaDoppia() {
    const box = $("pd-box"); box.textContent = "Carico…";
    const [bv, sq, deb] = await Promise.all([
      db.from("bilancio_verifica").select("*").order("codice"),
      db.from("scritture_squadrate").select("id", { count: "exact", head: true }),
      tutteLePagine(() => db.from("partita_doppia_debiti").select("*").order("data", { ascending: false })),
    ]);
    if (bv.error) { box.textContent = "Lettura non riuscita: " + bv.error.message; return; }
    const conti = bv.data || [], debiti = deb.data || [];
    const dare = conti.reduce((t, c) => t + Number(c.dare), 0), avere = conti.reduce((t, c) => t + Number(c.avere), 0);
    const contoDebiti = conti.find((c) => c.codice === "200.01"); const debitoScritture = contoDebiti ? -Number(contoDebiti.saldo) : 0;
    const diffs = debiti.filter((x) => Math.abs(Number(x.differenza)) > 0.005);
    const dettaglio = el("div", { id: "pd-dettaglio" });
    const apriConto = async (c) => {
      dettaglio.replaceChildren(el("p", { class: "muted" }, "Carico le scritture di " + c.codice + "…"));
      const r = await tutteLePagine(() => db.from("scritture_righe_elenco").select("*").eq("conto", c.codice).order("data", { ascending: false }));
      if (r.error) { dettaglio.textContent = "Lettura non riuscita: " + r.error.message; return; }
      dettaglio.replaceChildren(el("h3", {}, c.codice + " · " + c.descrizione + " — " + (r.data || []).length + " scritture"), tabellaGC([
        { t: "Data", v: (x) => data(x.data) }, { t: "Causale", v: (x) => x.causale, forte: true }, { t: "Descrizione", v: (x) => x.descrizione || "" },
        { t: "Dare", n: true, v: (x) => (Number(x.dare) ? soldi(x.dare) : "") }, { t: "Avere", n: true, v: (x) => (Number(x.avere) ? soldi(x.avere) : "") },
      ], r.data || [], { clic: (x) => { if (x.fattura_id) apriFatturaDelLotto(x.fattura_id); } }));
      dettaglio.scrollIntoView({ behavior: "smooth", block: "start" });
    };
    const apriDifferenze = () => {
      dettaglio.replaceChildren(el("h3", {}, "Debiti verso fornitori: scritture contro «Da pagare» — " + diffs.length + " fatture con differenza"), tabellaGC([
        { t: "Data", v: (x) => data(x.data) }, { t: "Fornitore", v: (x) => x.fornitore || "", forte: true }, { t: "Fattura", v: (x) => x.numero || "" },
        { t: "Residuo scritture", n: true, v: (x) => soldi(x.residuo_scritture) }, { t: "Da pagare nel gestionale", n: true, v: (x) => (x.importo_da_pagare === null ? "—" : soldi(x.importo_da_pagare)) },
        { t: "Differenza", n: true, v: (x) => soldi(x.differenza) }, { t: "Come risulta nel gestionale", v: (x) => (x.stato_controllo || "nota di credito").replace(/_/g, " ") },
      ], diffs, { clic: (x) => apriFatturaDelLotto(x.fattura_id) }));
      dettaglio.scrollIntoView({ behavior: "smooth", block: "start" });
    };
    box.replaceChildren(cifreGC([
      ["Conti usati", String(conti.filter((c) => Number(c.scritture) > 0).length) + " su " + conti.length],
      ["Totale dare", soldi(dare)], ["Totale avere", soldi(avere)],
      ["Scritture che non quadrano", String(sq.count ?? 0)],
      ["Debiti verso fornitori (scritture)", soldi(debitoScritture), apriConto.bind(null, contoDebiti || { codice: "200.01", descrizione: "Debiti verso fornitori" })],
      ["Differenze con «Da pagare»", String(diffs.length), apriDifferenze],
    ]));
    box.append(el("p", { class: "muted" }, "Il bilancio di verifica nasce dalle scritture in partita doppia che il gestionale scrive da solo dalle fatture ricevute e dai pagamenti (prima nota e banca), dal 1/1/2026. Tocca un conto per vedere le scritture, una scrittura per aprire la fattura. I costi sono ancora tutti su «Costi da classificare»: serve la regola fornitore → conto."));
    box.append(tabellaGC([
      { t: "Conto", v: (c) => c.codice, forte: true }, { t: "Descrizione", v: (c) => c.descrizione }, { t: "Voce di bilancio", v: (c) => c.voce_bilancio },
      { t: "Dare", n: true, v: (c) => soldi(c.dare) }, { t: "Avere", n: true, v: (c) => soldi(c.avere) }, { t: "Saldo", n: true, v: (c) => soldi(c.saldo) }, { t: "Scritture", n: true, v: (c) => String(c.scritture) },
    ], conti, { clic: apriConto }));
    const bt = el("button", { class: "btn" }, "Rigenera le scritture");
    bt.addEventListener("click", async () => { bt.disabled = true; const r = await db.rpc("scritture_genera"); bt.disabled = false; if (r.error) avviso("Non riuscito: " + r.error.message); else { avviso("Scritture nuove: " + r.data); caricaPartitaDoppia(); } });
    box.append(el("div", { class: "row" }, bt)); box.append(dettaglio);
  }
