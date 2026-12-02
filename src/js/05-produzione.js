  // ── Produzione: anteprima (dosi, scarichi FIFO, scadenza), registrazione con lotto P…, storico e annullamento con storno ──
  const ESITO_PR = { scaricato: ["Pronto allo scarico", ""], insufficiente: ["Giacenza utilizzabile insufficiente", "giallo"], senza_nome: ["Da associare al magazzino", "giallo"],
    senza_quantita: ["Quantità da compilare", "giallo"], nessuna_unita: ["Unità da compilare", "giallo"], non_convertibile: ["Unità da verificare", "giallo"], saltato: ["Senza scarico", ""] };
  let prRicette = [], prRichiesta = null, prAnte = null, prDaScheda = null, prVersione = 0, prScelte = {}, prSalvataggio = false;
  const prNum = (n) => n == null || !Number.isFinite(Number(n)) ? "–" : num(n);
  const prUnita = (u) => ({ l: "l", kg: "kg", pz: "pz" })[u] || u || "pz";
  const prNomeLotto = (x) => x.prodotto_registrato || x.ricetta?.nome || "Ricetta";
  function prConservazione(x) {
    const modo = { frigo: "Frigo", congelatore: "Congelatore", abbattitore: "Abbattitore", ambiente: "Fuori frigo" }[x.modalita] || x.modalita;
    return [modo, x.conservazione_numero].filter(Boolean).join(" ");
  }
  function suggerisciUnitaProduzione(r) {
    const liquida = r?.catalogo?.unita === "l" || /^(bagna|sciroppo|succo|spremuta|brodo|bibita|limonata)\b/i.test(r?.nome || "");
    const preparazioneSenzaPezzi = r && (r.semilavorato || r.catalogo?.ruolo === "laboratorio") && !(Number(r.porzioni) > 0);
    $("pr-u").value = liquida ? "l" : preparazioneSenzaPezzi ? "kg" : "pz";
    $("pr-q").value = $("pr-u").value === "pz" && Number(r?.porzioni) > 0 ? r.porzioni : "";
    $("pr-misurate").value = "";
    $("pr-resa-litri").value = "";
  }
  function mostraProduzione() {
    const dialogo = $("pr-dialogo");
    if (!dialogo.open) dialogo.showModal();
  }
  function avvisoProduzione(messaggio) {
    const errore = $("pr-errore");
    errore.textContent = messaggio;
    errore.hidden = !messaggio;
  }
  async function caricaProduzione() {
    avviso("");
    const stato = $("pr-stato-ricette");
    const mostraStato = (testo) => { stato.textContent = testo; stato.hidden = !testo; };
    $("pr-nuova").disabled = true;
    mostraStato("Caricamento delle ricette…");
    const [ri, st] = await Promise.all([
      tutteLePagine(() => db.from("ricette").select("id,nome,semilavorato,nascosta,porzioni,peso_pezzo_g,dosi_base,catalogo:web_dati->ricettario_unico").eq("nascosta", false).order("nome").order("id")),
      db.from("produzioni").select("id,lotto_codice,quantita,unita,destinazione,modalita,prodotto_registrato:web_dati->>product,conservazione_numero:web_dati->>storageEquipment,data_produzione,scadenza,scadenza_stato,stato,annullata_motivo,ricetta:ricette(nome),ingredienti:produzioni_ingredienti(testo,esito,scaricato_quantita,scaricato_unita)").order("id", { ascending: false }).limit(50),
    ]);
    if (ri.error) { mostraStato("Ricette non disponibili. Riprova riaprendo Produzione."); avviso("Lettura ricette non riuscita: " + ri.error.message); return; }
    prRicette = (ri.data || []).filter((x) => !x.catalogo?.consultazione).map((x) => ({ ...x, nome: x.catalogo?.nome || x.nome }));
    prRicette.sort((a, b) => a.nome.localeCompare(b.nome, "it", { sensitivity: "base" }));
    const sel = $("pr-ricetta"); const corrente = sel.value; sel.replaceChildren();
    sel.append(el("option", { value: "" }, "Scegli una ricetta"));
    prRicette.forEach((x) => sel.append(el("option", { value: x.id }, x.nome + (x.semilavorato ? " (preparazione interna)" : ""))));
    const scelta = prDaScheda;
    sel.value = prRicette.some((x) => String(x.id) === (scelta || corrente)) ? scelta || corrente : "";
    $("pr-nuova").disabled = !prRicette.length;
    mostraStato(prRicette.length ? "" : "Nessuna ricetta disponibile. Apri il Ricettario per preparare la prima.");
    if (scelta) {
      prDaScheda = null;
      azzeraAnteprima();
      $("pr-ricevuta").replaceChildren();
      const r = prRicette.find((x) => String(x.id) === sel.value);
      suggerisciUnitaProduzione(r);
      if (r && !$("p-produzione").hidden) mostraProduzione();
      if (!r) mostraStato("La ricetta selezionata non è disponibile per la produzione.");
    }
    if (!scelta && !corrente) suggerisciUnitaProduzione();
    mostraResaProduzione();
    if (!$("pr-data").value) $("pr-data").value = new Date().toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
    if (st.error) $("pr-storico").replaceChildren(el("p", { class: "msg" }, "Storico non disponibile. " + st.error.message));
    else disegnaStoricoProduzione(st.data || []);
  }
  function azioniLottoProduzione(lotto, destinazione) {
    const azioni = el("div", { class: "row" });
    for (const [pagina, filtro, titolo] of [["archivio", "ar-cerca", "Apri lotto in archivio"], ["etichette", "et-cerca", "Apri etichetta"]]) {
      if (pagina === "etichette" && destinazione === "banco") continue;
      azioni.append(pulsanteGC(titolo, () => {
        $(filtro).value = lotto;
        if (pagina === "archivio") $("ar-filtro").selectedIndex = 0;
        vaiAPannello(pagina);
      }, "small sec"));
    }
    return azioni;
  }
  function disegnaStoricoProduzione(righe) {
    const l = $("pr-storico"); l.replaceChildren();
    if (righe.length) l.append(tabellaGC([
      { t: "Lotto", forte: true, v: (x) => { const t = el("span", {}, x.lotto_codice + " · " + prNomeLotto(x)); if (x.stato === "annullata") t.append(etichettaGC("Annullata", "rosso")); return t; } },
      { t: "Produzione", v: (x) => el("div", {}, data(x.data_produzione), el("small", { class: "lavoro-secondario" }, [x.destinazione, prConservazione(x)].filter(Boolean).join(" · "))) },
      { t: "Quantità e scadenza", v: (x) => el("div", {}, el("b", {}, prNum(x.quantita) + " " + prUnita(x.unita)), el("small", { class: "lavoro-secondario" }, x.scadenza ? "Scade " + data(x.scadenza) : "Scadenza da definire")) },
      { t: "Ingredienti", v: (x) => {
        if (x.stato === "annullata") return x.annullata_motivo || "Produzione annullata";
        const ingredienti = lista(x.ingredienti);
        const daVerificare = ingredienti.filter((i) => !["scaricato", "saltato"].includes(i.esito));
        if (!ingredienti.length) return "Nessun ingrediente registrato";
        const riepilogo = el("div", {}, (ingredienti.length - daVerificare.length) + " a posto");
        if (daVerificare.length) riepilogo.append(el("details", {},
          el("summary", {}, daVerificare.length + " da verificare"),
          el("ul", { class: "lavoro-ingredienti" }, daVerificare.map((i) => el("li", {}, i.testo)))));
        return riepilogo;
      } },
      { t: "Azione", az: true, v: (x) => x.stato === "annullata" ? "" : el("div", {}, azioniLottoProduzione(x.lotto_codice, x.destinazione), pulsanteGC("Annulla produzione", async (b) => {
        const motivo = window.prompt("Perché annulli la produzione " + x.lotto_codice + "?");
        if (!motivo || !motivo.trim()) return;
        b.disabled = true;
        const { error } = await db.rpc("produzione_annulla", { p_id: x.id, p_motivo: motivo.trim() });
        if (error) { b.disabled = false; avviso("Non annullata: " + error.message); return; }
        await caricaProduzione();
      }, "small sec")) },
    ], righe, { classe: (x) => x.stato === "annullata" ? "rosso" : "" }));
    if (!righe.length) l.append(el("p", { class: "muted" }, "Nessuna produzione registrata."));
  }
  function mostraResaProduzione() {
    const r = prRicette.find((x) => String(x.id) === $("pr-ricetta").value);
    const unita = $("pr-u").value;
    const modalita = $("pr-mod").value;
    $("pr-quantita-label").textContent = { pz: "Quanti pezzi vuoi produrre?", kg: "Quanti chili vuoi produrre?", l: "Quanti litri vuoi produrre?" }[unita];
    $("pr-conservazione-label").hidden = !["frigo", "congelatore"].includes(modalita);
    $("pr-conservazione-titolo").textContent = modalita === "frigo" ? "Quale frigo?" : "Quale congelatore?";
    $("pr-resa-litri-label").hidden = !r || unita !== "l";
    const senzaPezzi = !(Number(r?.porzioni) > 0);
    const senzaPeso = $("pr-u").value === "kg" && !(Number(r?.peso_pezzo_g) > 0);
    $("pr-misurate-label").hidden = !r || unita === "l" || !(senzaPezzi || senzaPeso);
    const resa = [];
    if (Number(r?.porzioni) > 0) resa.push(prNum(r.porzioni) + " pezzi per dose");
    if (Number(r?.peso_pezzo_g) > 0) resa.push(prNum(r.peso_pezzo_g) + " g per pezzo");
    if (unita === "l") { $("pr-resa").textContent = ""; return; }
    if (r && (senzaPezzi || senzaPeso)) resa.push("Manca la resa per questa unità. Indica le dosi lavorate e la quantità ottenuta.");
    $("pr-resa").textContent = resa.join(" · ");
  }
  function azzeraAnteprima() {
    prVersione++;
    prAnte = null; prRichiesta = null; prScelte = {};
    $("pr-anteprima").replaceChildren();
    avvisoProduzione("");
  }
  async function anteprimaProduzione() {
    if (prSalvataggio) return;
    const modifiche = [...$("pr-anteprima").querySelectorAll("[data-ingrediente]")];
    for (const campo of modifiche) {
      const quantita = campo.querySelector("input");
      const lotto = campo.querySelector("select");
      if (!quantita.reportValidity() || !(Number(quantita.value) > 0)) { avvisoProduzione("Controlla la quantità effettiva."); return; }
      if (Number(quantita.value) !== Number(campo.dataset.previsto) || lotto.value) {
        prScelte[campo.dataset.ingrediente] = { quantita: Number(quantita.value), lotto: lotto.value || null };
      } else delete prScelte[campo.dataset.ingrediente];
    }
    const versione = ++prVersione;
    avvisoProduzione("");
    prAnte = null;
    $("pr-anteprima").replaceChildren();
    const q = Number($("pr-q").value);
    const unita = $("pr-u").value, modalita = $("pr-mod").value;
    const litriPerDose = Number($("pr-resa-litri").value);
    const numero = $("pr-conservazione-label").hidden ? "" : $("pr-conservazione-numero").value;
    const misurate = unita === "l" ? q / litriPerDose : $("pr-misurate-label").hidden ? null : Number($("pr-misurate").value);
    if (!$("pr-ricetta").value || !(q > 0) || !$("pr-data").value) { avvisoProduzione("Scegli la ricetta e compila quantità e data."); return; }
    if ($("pr-u").value === "pz" && !Number.isInteger(q)) { avvisoProduzione("I pezzi sono numeri interi."); return; }
    if (!$("pr-conservazione-label").hidden && !numero) { avvisoProduzione("Scegli un " + modalita + " da 1 a 10."); return; }
    if (unita === "l" && !(litriPerDose > 0)) { avvisoProduzione("Indica quanti litri ottieni con una dose."); return; }
    if (misurate !== null && !(misurate > 0)) { avvisoProduzione("Scrivi quante dosi hai effettivamente lavorato."); return; }
    const arg = { p_ricetta: $("pr-ricetta").value, p_quantita: q, p_unita: unita, p_modalita: modalita,
      p_data: $("pr-data").value, p_dosi_misurate: misurate, p_scelte: { ...prScelte, ...(numero ? { __conservazione: numero } : {}) } };
    $("pr-anteprima").textContent = "Calcolo delle dosi e dei lotti…";
    const { data: ris, error } = await db.rpc("produzione_piano", arg);
    if (versione !== prVersione) return;
    $("pr-anteprima").replaceChildren();
    if (error || !ris) {
      avvisoProduzione(error?.message || "Anteprima non disponibile.");
      if (Object.keys(prScelte).length) $("pr-anteprima").append(pulsanteGC("Riparti dai lotti FIFO", () => {
        prScelte = {};
        anteprimaProduzione();
      }, "small sec"));
      return;
    }
    prRichiesta ||= window.crypto?.randomUUID();
    prAnte = { arg, ris };
    disegnaAnteprimaProduzione();
  }
  function disegnaAnteprimaProduzione() {
    const box = $("pr-anteprima"); box.replaceChildren();
    if (!prAnte) return;
    const { arg, ris } = prAnte;
    const c = el("div", { class: "card" });
    let modifichePendenti = false;
    const righe = ris.ingredienti || [];
    const manuali = righe.filter((i) => !["scaricato", "saltato"].includes(i.esito));
    const scaricabili = righe.filter((i) => i.esito === "scaricato").length;
    const ricetta = prRicette.find((x) => String(x.id) === String(arg.p_ricetta));
    const dosi = Number(ris.dosi) * (Number(ricetta?.dosi_base) || 1);
    c.append(el("h3", {}, "Anteprima · " + prNum(arg.p_quantita) + " " + arg.p_unita + " · " + prNum(dosi) + (dosi === 1 ? " dose" : " dosi")),
      el("p", {}, scaricabili + (scaricabili === 1 ? " ingrediente da scaricare" : " ingredienti da scaricare") + " · " + manuali.length + " da verificare"));
    const pronti = el("details", { class: "pr-dettagli" }, el("summary", {}, "Dosi e lotti selezionati"));
    const daVerificare = el("div", { class: "pr-eccezioni" });
    c.append(daVerificare, pronti);
    righe.forEach((i) => {
      const formati = i.formati_da_verificare || [];
      const [testo, colore] = formati.length && i.esito === "insufficiente"
        ? ["Conversione mancante", "giallo"]
        : ESITO_PR[i.esito] || [i.esito, ""];
      const r = el("div", { class: "inv" + (colore === "giallo" ? " giallo" : "") });
      const t = el("span", { class: "f" }, i.testo);
      t.append(el("span", { class: "tag " + (colore || "info") }, testo));
      const um = i.famiglia === "massa" ? "g" : i.famiglia === "volume" ? "ml" : "pz";
      r.append(t, el("span", { class: "a" }, i.richiesto_base == null ? "–" : prNum(i.richiesto_base) + " " + um));
      if (i.esito === "insufficiente") {
        const riscontro = ["Utilizzabili " + prNum(i.disponibile_base) + " " + um];
        if (i.lotti_precedenti) riscontro.push("Ci sono lotti a magazzino con fattura prima del " + data(i.dal));
        r.append(el("span", { class: "m", style: "grid-column:1/-1" }, riscontro.join(" · ")));
        if (formati.length) {
          const acquisti = el("details", { class: "pr-dettagli", style: "grid-column:1/-1;min-width:0" });
          acquisti.append(el("summary", {}, "Confezioni da verificare"));
          formati.forEach((f) => acquisti.append(el("div", { class: "m" },
            [f.descrizione, f.unita, f.fornitore, "Fattura " + f.fattura + " del " + data(f.data)].filter(Boolean).join(" · "))));
          r.append(acquisti);
        }
      }
      if (i.modificabile) {
        const dettaglio = el("details", { "data-ingrediente": i.chiave, "data-previsto": i.previsto_base, style: "grid-column:1/-1;min-width:0" });
        dettaglio.append(el("summary", {}, "Quantità effettiva e lotto"));
        const scelta = prScelte[i.chiave] || {};
        const quantita = el("input", { type: "number", min: "0.001", step: "0.001", value: i.richiesto_base, inputmode: "decimal" });
        const lotto = el("select", {}, el("option", { value: "" }, "FIFO · dalla fattura più vecchia"));
        (i.lotti || []).forEach((o) => lotto.append(el("option", { value: o.riga }, o.descrizione + " · " + o.fornitore + " · " + (o.lotto || "lotto non rilevato nell’XML") + " · fatt. " + o.fattura + " del " + data(o.data) + " · " + prNum(o.disponibile) + " " + um)));
        lotto.value = scelta.lotto || "";
        const applica = el("button", { type: "button", class: "sec small" }, "Ricalcola con questi dati");
        const cambiato = () => { modifichePendenti = true; reg.disabled = true; avvisoProduzione("Ricalcola prima di registrare le modifiche."); };
        quantita.addEventListener("input", cambiato); lotto.addEventListener("change", cambiato);
        applica.addEventListener("click", anteprimaProduzione);
        dettaglio.append(el("label", {}, "Quantità usata (" + um + ")", quantita), el("label", {}, "Primo lotto usato", lotto), applica);
        r.append(dettaglio);
      }
      (i.prelievi || []).forEach((m) => {
        const o = i.lotti.find((v) => v.riga === m.riga);
        if (o) r.append(el("div", { class: "m", style: "grid-column:1/-1" }, prNum(m.base) + " " + um + " · " + o.descrizione + " · " + o.fornitore + " · " + (o.lotto || "lotto non rilevato nell’XML") + " · fattura " + o.fattura + " del " + data(o.data)));
      });
      if (i.nome_nostro_id && i.esito !== "saltato" && !i.giorni) {
        const riga = el("details", { style: "grid-column:1/-1" }, el("summary", {}, "Imposta durata di conservazione"));
        const inp = el("input", { type: "number", inputmode: "numeric", min: "1", max: "90", placeholder: "Giorni di conservazione (" + arg.p_modalita + ")", "aria-label": "Giorni di conservazione" });
        const b = el("button", { class: "btn small sec", type: "button" }, "Salva durata");
        b.addEventListener("click", async () => {
          const g = Number(inp.value);
          if (!Number.isInteger(g) || g < 1 || g > 90) { avvisoProduzione("La durata va da 1 a 90 giorni."); return; }
          const { error } = await db.rpc("conservazione_salva", { p_nome: i.nome_nostro_id, p_modalita: arg.p_modalita, p_giorni: g });
          if (error) { avvisoProduzione("Non salvata: " + error.message); return; }
          await anteprimaProduzione();
        });
        riga.append(el("div", { class: "row" }, inp, b)); r.append(riga);
      }
      (manuali.includes(i) ? daVerificare : pronti).append(r);
    });
    const sc = ris.scadenza || {};
    c.append(el("p", { class: sc.stato === "calcolata" ? "msg ok" : "msg" }, sc.stato === "calcolata" ? "Scadenza: " + data(sc.scadenza) : "Scadenza da definire. Verifica le durate di conservazione nei dettagli."));
    const reg = el("button", { type: "button", style: "display:flex;margin:10px auto" }, "Registra produzione");
    reg.addEventListener("click", async () => {
      if (!$("pr-dest").value) { avvisoProduzione("Scegli la destinazione della produzione."); $("pr-dest").focus(); return; }
      if (!prRichiesta || prSalvataggio || prAnte?.ris !== ris) return;
      prSalvataggio = true;
      const comandi = [...$("p-produzione").querySelectorAll("input,select,button")].filter((x) => !x.disabled);
      comandi.forEach((x) => { x.disabled = true; });
      const destinazione = $("pr-dest").value;
      try {
        const { data: out, error } = await db.rpc("produzione_conferma_piano", { ...arg, p_request: prRichiesta, p_destinazione: destinazione, p_impronta: ris.impronta });
        if (error || !out?.lotto) { avvisoProduzione("Registrazione da verificare. " + (error?.message || "Riprova con gli stessi dati.")); return; }
        $("pr-dialogo").close();
        azzeraAnteprima(); $("pr-q").value = ""; $("pr-misurate").value = "";
        const ricevuta = $("pr-ricevuta");
        ricevuta.replaceChildren(el("h3", {}, "Produzione registrata · " + out.lotto));
        ricevuta.append(el("p", {}, "Scarico registrato per " + scaricabili + (scaricabili === 1 ? " ingrediente." : " ingredienti.")));
        if (manuali.length) ricevuta.append(el("p", { class: "msg" }, "Senza scarico: " + manuali.map((i) => i.testo).join(", ") + "."));
        ricevuta.append(azioniLottoProduzione(out.lotto, destinazione));
        await caricaProduzione();
        ricevuta.scrollIntoView({ block: "center" });
      } finally {
        prSalvataggio = false;
        comandi.forEach((x) => { x.disabled = false; });
      }
    });
    if (manuali.length) {
      const accetto = el("input", { type: "checkbox" });
      reg.disabled = true;
      accetto.addEventListener("change", () => { reg.disabled = !accetto.checked || modifichePendenti; });
      c.append(el("label", {}, accetto, " Confermo la registrazione con " + manuali.length + (manuali.length === 1 ? " ingrediente senza scarico." : " ingredienti senza scarico.")));
    }
    c.append(reg);
    box.append(c);
  }
  $("pr-nuova").addEventListener("click", () => {
    $("pr-ricetta").value = "";
    $("pr-dest").value = "";
    $("pr-conservazione-numero").value = "";
    suggerisciUnitaProduzione();
    azzeraAnteprima();
    mostraResaProduzione();
    mostraProduzione();
    $("pr-ricetta").focus();
  });
  $("pr-apri-lotti").addEventListener("click", () => {
    $("ar-cerca").value = "";
    $("ar-filtro").value = "tutti";
    vaiAPannello("archivio");
  });
  $("pr-chiudi").addEventListener("click", () => $("pr-dialogo").close());
  $("pr-dialogo").addEventListener("cancel", (e) => { if (prSalvataggio) e.preventDefault(); });
  $("pr-calcola").addEventListener("click", anteprimaProduzione);
  ["pr-ricetta", "pr-q", "pr-u", "pr-mod", "pr-data", "pr-misurate", "pr-resa-litri", "pr-conservazione-numero"].forEach((id) => {
    const campo = $(id);
    campo.addEventListener(campo.tagName === "SELECT" ? "change" : "input", () => {
      if (id === "pr-ricetta") suggerisciUnitaProduzione(prRicette.find((x) => x.id === campo.value));
      if (id === "pr-mod") $("pr-conservazione-numero").value = "";
      azzeraAnteprima(); mostraResaProduzione();
      $("pr-ricevuta").replaceChildren();
    });
  });
