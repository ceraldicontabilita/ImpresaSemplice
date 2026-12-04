  // ── Da collegare: fatture ↔ movimenti bancari (viste banca_proposte_collegamento e fatture_pagamento_controllo) ──
  // Regola del vecchio gestionale: l'importo da solo genera una proposta, la conferma è del titolare. Il collegamento
  // si fa con banca_collega e si ritira con banca_scollega: niente si cancella.
  const MOTIVO_TITOLARE = "Confermato dal titolare: importo uguale al centesimo, nessun altro candidato";
  async function collegaMovimento(movimento, fattura, motivo) {
    const { error } = await db.rpc("banca_collega", { p_movimento: movimento, p_fattura: fattura, p_motivo: motivo });
    return error;
  }
  let propCollegare = [], fattureCollegare = [], perCollegare = [], clClasse = "";
  async function caricaCollegare() {
    avviso("");
    // Prima collega da solo ciò che PayPal prova (fattura = pagamento PayPal = addebito in banca): il titolare non deve controllare.
    await db.rpc("banca_collega_paypal").then((r) => r, () => null);
    const [pr, fa, pe] = await Promise.all([
      tutteLePagine(() => db.from("banca_proposte_collegamento").select("*").order("data_fattura", { ascending: false }).order("fattura_id").order("movimento_id")),
      tutteLePagine(() => db.from("fatture_pagamento_controllo").select("id,soggetto_id,denominazione,partita_iva,dovuto,stato").in("stato", ["banca_da_collegare", "misto_da_decidere", "senza_metodo", "cassa_da_verificare"]).order("id")),
      tutteLePagine(() => db.from("fatture_da_collegare_dettaglio").select("*").order("data", { ascending: false }).order("fattura_id")),
    ]);
    const errore = pr.error || fa.error || pe.error;
    if (errore) {
      propCollegare = []; fattureCollegare = []; perCollegare = [];
      $("cl-conferma-tutte").hidden = true;
      for (const id of ["lista-cl-uniche", "lista-cl-ambigue", "lista-cl-metodi", "lista-cl-perche",
        "cl-fatture", "cl-uniche", "cl-ambigue", "cl-senza", "cl-nota"]) $(id).replaceChildren();
      avviso("Lettura non riuscita: " + errore.message); return;
    }
    perCollegare = pe.data || [];
    const documentate = new Set(perCollegare.filter((x) => x.classe === "quote_da_ripartire").map((x) => x.fattura_id));
    propCollegare = (pr.data || []).filter((x) => !documentate.has(x.fattura_id));
    fattureCollegare = (fa.data || []).filter((x) => !documentate.has(x.id));
    disegnaCollegare();
  }
  function tabellaProposte(lista, testo) {
    return tabellaGC([
      { t: "Fornitore e fattura", forte: true, v: (p) => p.denominazione + " · fatt. " + p.numero_fattura + " del " + data(p.data_fattura) },
      { t: "Movimento", v: (p) => data(p.data_movimento) + " · " + p.descrizione + (p.fatture_movimento > 1 ? " · compatibile anche con altre " + (p.fatture_movimento - 1) + " fatture" : "") },
      { t: "Importo", n: true, v: (p) => el("b", {}, euro(p.dovuto)) },
      { t: "Azione", az: true, v: (p) => { const b = pulsanteGC(testo, async () => {
        b.disabled = true;
        const err = await collegaMovimento(p.movimento_id, p.fattura_id, MOTIVO_TITOLARE);
        if (err) { b.disabled = false; avviso("Non collegato: " + err.message); return; }
        await caricaCollegare();
      }, "btn small"); return b; } },
    ], lista);
  }
  function disegnaCollegare() {
    const uniche = propCollegare.filter((p) => p.forza === "unico");
    const ambigue = propCollegare.filter((p) => p.forza !== "unico");
    const fattureAmbigue = [...new Set(ambigue.map((p) => p.fattura_id))];
    const conProposta = new Set(propCollegare.map((p) => p.fattura_id));
    const senza = fattureCollegare.filter((x) => x.stato === "senza_metodo");
    $("cl-fatture").textContent = fattureCollegare.length;
    $("cl-uniche").textContent = uniche.length;
    $("cl-ambigue").textContent = fattureAmbigue.length;
    $("cl-senza").textContent = new Set(senza.map((x) => x.soggetto_id)).size + " fornitori";
    $("cl-nota").textContent = (fattureCollegare.length - conProposta.size) + " fatture non hanno nessun movimento bancario con lo stesso importo: pagate a rate, con carta o PayPal, da un altro conto, oppure non ancora pagate.";
    const lu = $("lista-cl-uniche"); lu.replaceChildren();
    if (uniche.length) lu.append(tabellaProposte(uniche, "Conferma collegamento"));
    else lu.append(el("p", { class: "muted" }, "Nessuna proposta con un solo candidato."));
    $("cl-conferma-tutte").hidden = !uniche.length;
    $("cl-conferma-tutte").onclick = async () => {
      const lista = propCollegare.filter((p) => p.forza === "unico");
      if (!lista.length || !confirm("Collegare " + lista.length + " fatture ai loro movimenti? Ogni collegamento si può ritirare.")) return;
      let ok = 0, ko = 0, primo = "";
      for (const p of lista) {
        const err = await collegaMovimento(p.movimento_id, p.fattura_id, MOTIVO_TITOLARE);
        if (err) { ko++; primo = primo || err.message; } else ok++;
      }
      avviso(ok + " collegamenti fatti" + (ko ? "; " + ko + " non riusciti: " + primo : "."));
      await caricaCollegare();
    };
    const la = $("lista-cl-ambigue"); la.replaceChildren();
    fattureAmbigue.forEach((id) => {
      const cand = ambigue.filter((p) => p.fattura_id === id);
      const gruppo = el("div", { class: "card", style: "margin:.4rem 0" });
      gruppo.append(el("p", { class: "muted" }, cand[0].denominazione + " · fatt. " + cand[0].numero_fattura + " del " + data(cand[0].data_fattura) + " · " + euro(cand[0].dovuto) + " · " + cand.length + " candidati"));
      gruppo.append(tabellaProposte(cand, "Collega questo movimento"));
      la.append(gruppo);
    });
    if (!fattureAmbigue.length) la.append(el("p", { class: "muted" }, "Nessuna fattura con più candidati."));
    const lm = $("lista-cl-metodi"); lm.replaceChildren();
    const fornitori = new Map();
    senza.forEach((x) => {
      const v = fornitori.get(x.soggetto_id) || { soggetto_id: x.soggetto_id, nome: x.denominazione, piva: x.partita_iva, n: 0, somma: 0 };
      v.n++; v.somma += Number(x.dovuto || 0); fornitori.set(x.soggetto_id, v);
    });
    if (fornitori.size) lm.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (v) => v.nome },
      { t: "Partita IVA", v: (v) => v.piva || "" },
      { t: "Fatture", n: true, v: (v) => v.n },
      { t: "Importo", n: true, v: (v) => el("b", {}, euro(v.somma)) },
      { t: "Come si paga", az: true, v: (v) => { const w = el("span", {});
        ["cassa", "banca", "misto"].forEach((metodo) => { const b = pulsanteGC(metodo[0].toUpperCase() + metodo.slice(1), async () => {
          b.disabled = true;
          // una sola fonte: l'anagrafica del fornitore (la stessa che salva e mostra la scheda fornitore, 0610)
          const { error } = await db.rpc("fornitore_salva", { p_soggetto: v.soggetto_id, p_campi: { metodo } });
          if (error) { b.disabled = false; avviso("Non salvato: " + error.message); return; }
          await caricaCollegare();
        }, "btn small"); w.append(b, " "); });
        return w; } },
    ], [...fornitori.values()]));
    if (!fornitori.size) lm.append(el("p", { class: "muted" }, "Tutti i fornitori hanno un metodo."));
    const lp = $("lista-cl-perche"); lp.replaceChildren();
    const NOME_CL = { storico_pagata_da_verificare: "Storico indica pagata · prova da verificare", quote_da_ripartire: "Saldo documentato, quote da ripartire", recente: "Fattura recente", contanti_da_verificare: "Cassa da confermare (non nell'app di Valerio)", banca_non_trovato: "Pagamento non trovato (metodo del fornitore: banca)", metodo_misto: "Fornitore misto: da decidere", senza_metodo: "Metodo del fornitore non scritto", parziale: "Pagata in parte" };
    if (!perCollegare.length) { lp.append(el("p", { class: "muted" }, "Nessuna fattura aperta.")); return; }
    const classi = [...new Set(perCollegare.map((x) => x.classe))], sc = el("select", { "aria-label": "Motivo" }, el("option", { value: "" }, "Tutti i motivi"), ...classi.map((c) => el("option", { value: c }, (NOME_CL[c] || c) + " (" + perCollegare.filter((x) => x.classe === c).length + ")")));
    sc.value = clClasse; const fuori = el("div", {});
    const mostra = () => { clClasse = sc.value; fuori.replaceChildren(); const r = perCollegare.filter((x) => !clClasse || x.classe === clClasse);
      fuori.append(cifreGC([["Fatture", String(r.length)], ["Residuo da verificare", euro(r.reduce((t, x) => ["quote_da_ripartire", "storico_pagata_da_verificare"].includes(x.classe) ? t : t + Number(x.resta || 0), 0))],
        ["Storico indica pagata · prova da verificare", euro(r.reduce((t, x) => x.classe === "storico_pagata_da_verificare" ? t + Number(x.resta || 0) : t, 0))],
        ["Quote documentate da ripartire", euro(r.reduce((t, x) => x.classe === "quote_da_ripartire" ? t + Number(x.resta || 0) : t, 0))]]));
      fuori.append(tabellaGC([
        { t: "Fornitore e fattura", forte: true, v: (x) => x.denominazione + " · " + x.numero },
        { t: "Data", v: (x) => data(x.data) },
        { t: "Metodo del fornitore", v: (x) => x.metodo || "non scritto" },
        { t: "Residuo", n: true, v: (x) => el("b", {}, euro(x.resta)) },
        { t: "Motivo", v: (x) => etichettaGC(NOME_CL[x.classe] || x.classe, x.classe === "recente" ? "neutro" : x.classe === "parziale" ? "rosso" : "giallo") },
      ], r, { dettaglio: (x, td) => { const d = el("div", { class: "fp-dett" }, el("p", {}, x.perche));
        if (x.distinta_drive_id) d.append(el("a", { href: originaleArchivioUrl(x.distinta_drive_id), target: "_blank", rel: "noopener noreferrer" }, "Apri distinta"));
        td.replaceChildren(d); } })); };
    sc.addEventListener("change", mostra); lp.append(skFiltro(["Motivo", sc]), fuori); mostra();
  }
