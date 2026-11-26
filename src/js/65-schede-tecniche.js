  // ── Schede tecniche: prodotti senza scheda (vista schede_tecniche_mancanti) e inserimento ──
  let schedeMancanti = [], schedeAll = [], schedeEsistenti = new Map();
  async function caricaSchede() {
    const [m, a, e] = await Promise.all([tutteLePagine(() => db.from("schede_tecniche_mancanti").select("*").order("ricette", { ascending: false }).order("nome_nostro_id")), db.from("allergeni").select("codice,nome,ordine").order("ordine"), tutteLePagine(() => db.from("schede_tecniche").select("*").order("id"))]);
    const er = m.error || a.error || e.error; if (er) { avviso("Lettura non riuscita: " + er.message); return; }
    schedeMancanti = m.data || []; schedeAll = a.data || []; schedeEsistenti = new Map((e.data || []).map((x) => [x.nome_nostro_id, x])); disegnaSchede();
  }
  function disegnaSchede() {
    const q = norm2(ricercaPulita($("as-cerca-sc")) || ""); const l = $("as-lista-sc"); l.replaceChildren();
    const vis = schedeMancanti.filter((x) => !q || norm2(x.nome).includes(q));
    l.append(el("p", { class: "msg" + (vis.length ? "" : " ok") }, vis.length ? vis.length + " prodotti senza scheda tecnica confermata (" + vis.filter((x) => x.stato === "manca").length + " senza nessuna scheda)." : "Tutte le schede dei prodotti usati sono confermate."));
    const segnalazioni = el("details",{class:"card"});
    segnalazioni.append(el("summary",{},el("b",{},"Segnalazioni allergeni da verificare e prodotti fuori ricettario")));
    l.append(segnalazioni);
    segnalazioni.addEventListener("toggle",async () => {
      if (!segnalazioni.open || segnalazioni.dataset.letto) return;
      segnalazioni.dataset.letto = "1";
      const {data:elenco,error} = await db.from("lotti_dichiarazioni_allergeni")
        .select("nome_file,nome_nostro_id,metodo,righe_contiene,righe_non_contiene,presenti").order("nome_file");
      if (error) { delete segnalazioni.dataset.letto; segnalazioni.append(el("p",{class:"msg"},"Lettura non riuscita.")); return; }
      const dubbi = lista(elenco).filter(x => !x.nome_nostro_id || (x.righe_non_contiene>0 && (x.righe_contiene>0 || lista(x.presenti).length)));
      if (!dubbi.length) segnalazioni.append(el("p",{class:"muted"},"Tutte le segnalazioni sono abbinate e concordi."));
      else segnalazioni.append(tabellaGC([
        {t:"Nome nel file",forte:true,v:x=>x.nome_file},
        {t:"Associazione",v:x=>x.nome_nostro_id ? "Collegata" : x.metodo === "referenza esclusa dai lotti" ? "Esclusa dai lotti" : x.metodo === "assente dall’ultimo elenco ammessi" ? "Fuori dall’ultimo elenco ammessi" : "Nome da abbinare"},
        {t:"Contiene",n:true,v:x=>x.righe_contiene},
        {t:"Non contiene",n:true,v:x=>x.righe_non_contiene},
        {t:"Documentati nelle referenze",v:x=>etichetteAllergeniRicetta(x.presenti) || "—"}
      ],dubbi));
    });
    vis.slice(0, 80).forEach((x) => {
      const ex = schedeEsistenti.get(x.nome_nostro_id) || {}; const box = el("details", { class: "card", style: "margin:.4rem 0" });
      box.append(el("summary", {}, el("b", {}, x.nome), el("span", { class: "tag " + (x.stato === "manca" ? "rosso" : "giallo") }, x.stato === "manca" ? "scheda mancante" : "da confermare"), " · in " + x.ricette + (x.ricette === 1 ? " ricetta" : " ricette") + (x.ultima_fattura ? " · " + x.ultimo_fornitore + ", fattura " + x.ultima_fattura + " del " + data(x.data_fattura) : "")));
      const ing = el("textarea", { rows: 4, style: "width:100%", placeholder: "Ingredienti come scritti sulla scheda (es. acqua, zucchero, aroma di limone, colorante E102)", "aria-label": "Ingredienti della scheda" }); ing.value = ex.ingredienti || "";
      const addit = el("input", { type: "text", placeholder: "Additivi e coloranti, separati da virgola (es. E102 tartrazina)", "aria-label": "Additivi", autocomplete: "off", value: lista(ex.additivi).join(", ") });
      const doc = el("input", { type: "text", placeholder: "Nome del documento (es. scheda aroma limone.pdf)", "aria-label": "Documento", autocomplete: "off", value: ex.documento || "" });
      const chips = el("div", { class: "chips" }); const scelti = new Set(lista(ex.allergeni)), tracce = new Set(lista(ex.tracce));
      schedeAll.forEach((al) => { const b = el("button", { type: "button", class: "chip" }, al.nome); b.classList.toggle("on", scelti.has(al.codice)); b.addEventListener("click", () => { scelti.has(al.codice) ? scelti.delete(al.codice) : scelti.add(al.codice); b.classList.toggle("on", scelti.has(al.codice)); }); chips.append(b); });
      const ct = el("div", { class: "chips" }); schedeAll.forEach((al) => { const b = el("button", { type: "button", class: "chip" }, al.nome); b.classList.toggle("on", tracce.has(al.codice)); b.addEventListener("click", () => { tracce.has(al.codice) ? tracce.delete(al.codice) : tracce.add(al.codice); b.classList.toggle("on", tracce.has(al.codice)); }); ct.append(b); });
      const salva = async (conf) => { const { error } = await db.rpc("scheda_tecnica_salva", { p_nome_nostro: x.nome_nostro_id, p_prodotto: x.nome, p_fornitore: x.ultimo_fornitore || null, p_ingredienti: ing.value, p_allergeni: [...scelti], p_additivi: addit.value.split(",").map((t) => t.trim()).filter(Boolean), p_tracce: [...tracce], p_documento: doc.value, p_confermata: conf }); if (error) { avviso(error.message); return; } avviso(conf ? "Scheda confermata." : "Scheda salvata, da confermare.", true); await caricaSchede(); };
      const b1 = el("button", { type: "button", class: "small sec" }, "Salva (da confermare)"), b2 = el("button", { type: "button", class: "small" }, "Conferma la scheda");
      b1.addEventListener("click", () => salva(false)); b2.addEventListener("click", () => salva(true));
      box.append(ing, addit, el("p", { class: "muted", style: "margin:.4rem 0 .1rem" }, "Contiene (allergeni della scheda):"), chips, el("p", { class: "muted", style: "margin:.4rem 0 .1rem" }, "Può contenere tracce di:"), ct, doc, el("div", { class: "row", style: "margin-top:6px" }, b1, b2)); l.append(box);
    });
    if (vis.length > 80) l.append(el("p", { class: "muted" }, "Mostrati 80 su " + vis.length + ": restringi la ricerca."));
  }
  $("as-cerca-sc").addEventListener("input", () => { clearTimeout(scTimer); scTimer = setTimeout(disegnaSchede, 300); });
  let scTimer = null;
  async function contaProdottiDaDecidere() {
    const {count, error} = await db.from("lotti_coda").select("id", {count:"exact",head:true});
    const n = error || !Number.isInteger(count) ? null : count;
    $("as-modo").querySelector('[data-modo="prodotti"]').textContent = n === null ? "Da decidere" : "Da decidere (" + n + ")";
    return n;
  }
  async function caricaAssocia() {
    const n = await contaProdottiDaDecidere();
    modoAssocia(ricorda("associa_modo") || (n > 0 ? "prodotti" : "fornitori"));
  }
  async function caricaFornitoriLotti() {
    const { data: d, error } = await db.from("lotti_fornitori_elenco").select("*").eq("stato", $("as-stato").value).order("righe", { ascending: false }).limit(1000);
    if (error) { avviso("Questa pagina si attiva quando le tabelle dei Lotti sono nel database. (" + error.message + ")"); return; }
    asFornitori = d || []; disegnaFornitoriLotti();
  }
  function disegnaFornitoriLotti() {
    const q = $("as-cerca-f").value.trim().toLowerCase();
    const l = $("as-lista-f"); l.replaceChildren();
    const vis = asFornitori.filter((x) => !q || (x.denominazione || "").toLowerCase().includes(q));
    if (!vis.length) { l.append(el("p", { class: "muted" }, "Nessun fornitore in questo elenco.")); return; }
    l.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (x) => x.denominazione },
      { t: "Ultima fattura", v: (x) => x.ultima_fattura ? data(x.ultima_fattura) : "" },
      // I fornitori «Non è merce» non si mostrano con i loro prodotti: niente conteggi, niente esempi, niente «da associare».
      { t: "Prodotti", v: (x) => x.stato === "non_merce" ? "Non è merce: i suoi prodotti non entrano nella coda da associare."
        : num(x.prodotti) + " prodotti" + (x.stato === "merce" ? ", di cui " + num(x.da_associare) + " da associare" : "") + " · " + lista(x.esempi).join(" · ") },
      { t: "Azioni", az: true, v: (x) => { const w = el("span", {});
        [["merce", "Merce"], ["non_merce", "Non è merce"], ["da_decidere", "Da decidere"]].filter(([st]) => st !== x.stato).forEach(([st, n]) => {
          const b = pulsanteGC(n, async () => {
            b.disabled = true;
            const { error } = await db.rpc("lotti_segna_fornitore", { p_soggetto: x.soggetto_id, p_stato: st });
            if (error) { avviso("Non salvato: " + error.message); b.disabled = false; return; }
            asFornitori = asFornitori.filter((y) => y !== x); disegnaFornitoriLotti(); await contaProdottiDaDecidere();
          }, "small" + (st === "merce" ? "" : " sec"));
          w.append(b, " ");
        });
        w.append(pulsanteGC("Scheda fornitore", () => { fornApri = x.soggetto_id; ricorda("forn_filtro", "tutti"); location.hash = "#/s2/fornitori"; }, "small sec"));
        return w; } },
    ], vis));
  }
  async function caricaNomi() {
    const { data: d } = await tutteLePagine(() => db.from("nomi_nostri").select("id,nome").order("nome").order("id"));
    nomiNostri = d || [];
    const dl = $("as-nomi"); dl.replaceChildren(); nomiNostri.forEach((n) => dl.append(el("option", { value: n.nome })));
  }
  async function caricaCoda() {
    await caricaNomi();
    const { data: d, error } = await tutteLePagine(() => db.from("lotti_coda").select("id,descrizione,fornitore,unita_misura,righe,prima_data,ultima_data").order("ultima_data", { ascending: false }).order("id"));
    if (error) { avviso("Questa pagina si attiva quando le tabelle dei Lotti sono nel database. (" + error.message + ")"); return; }
    asCoda = d || []; disegnaCoda();
  }
  function disegnaCoda() {
    const q = $("as-cerca-p").value.trim().toLowerCase();
    const l = $("as-lista-p"); l.replaceChildren();
    const candidati = asImportati ? asCoda.filter(x => asImportati.has(x.id)) : asCoda;
    if (asImportati) {
      l.append(el("p",{class:"muted"},"Prodotti da decidere nelle fatture appena importate: " + candidati.length + ". ",
        pulsanteGC("Mostra tutti",() => { asImportati=null; disegnaCoda(); },"small sec")));
    }
    const vis = candidati.filter((x) => !q || x.descrizione.toLowerCase().includes(q) || x.fornitore.toLowerCase().includes(q));
    if (!vis.length) { l.append(el("p", { class: "muted" }, candidati.length ? "Nessun prodotto con questa ricerca." : asImportati ? "Tutti i prodotti di queste fatture hanno una decisione." : "Nessun prodotto da associare. I prodotti entrano qui quando un fornitore è segnato «Merce».")); return; }
    l.append(el("p", { class: "card" }, "Vuoi includere questo prodotto o lo vuoi escludere dalla sezione Ricette e Lotti?"));
    vis.slice(0,100).forEach((x) => {
      const r = el("div", { class: "inv" });
      r.append(el("span", { class: "f" }, x.descrizione), el("span", { class: "m", style: "text-align:right" }, x.righe + (x.righe === 1 ? " volta" : " volte")));
      r.append(el("span", { class: "m", style: "grid-column:1/-1" }, x.fornitore + " · " + (x.prima_data === x.ultima_data ? data(x.ultima_data) : "dal " + data(x.prima_data) + " al " + data(x.ultima_data)) + (x.unita_misura ? " · " + x.unita_misura : "")));
      const campo = el("input", { type: "text", list: "as-nomi", placeholder: "Nome canonico per includere il prodotto", "aria-label": "Nome nostro", style: "grid-column:1/-1;margin-top:6px" });
      r.append(campo);
      const bb = el("div", { class: "row", style: "grid-column:1/-1;margin-top:6px" });
      // Calcolare le proposte per tutte le righe prima di mostrarle rallenta l'intera coda.
      campo.addEventListener("focus", async () => {
        const {data:riga,error} = await db.from("lotti_coda").select("proposte").eq("id",x.id).maybeSingle();
        if (error || !riga || !bb.isConnected) return;
        lista(riga.proposte).slice(0,3).forEach(nome => {
          const b = pulsanteGC(nome,() => { campo.value = nome; },"small sec");
          bb.append(b);
        });
      },{once:true});
      const ok = el("button", { type: "button", class: "small" }, "Includi in Ricette e Lotti");
      ok.addEventListener("click", async () => {
        const nome = campo.value.trim(); if (!nome) { avviso("Scegli o scrivi il nome canonico."); campo.focus(); return; }
        ok.disabled = no.disabled = true;
        const esiste = nomiNostri.find((n) => n.nome.toLowerCase() === nome.toLowerCase());
        const { error } = await db.rpc("lotti_associa", esiste ? { p_articolo: x.id, p_nome_nostro: esiste.id } : { p_articolo: x.id, p_nuovo_nome: nome });
        if (error) { avviso("Non salvato: " + error.message); ok.disabled = no.disabled = false; return; }
        if (!esiste) await caricaNomi();
        await contaProdottiDaDecidere();
        asCoda = asCoda.filter((y) => y !== x); disegnaCoda();
      });
      const no = el("button", { type: "button", class: "small sec" }, "Escludi da Ricette e Lotti");
      no.addEventListener("click", async () => {
        ok.disabled = no.disabled = true;
        const { error } = await db.rpc("lotti_escludi", { p_articolo: x.id });
        if (error) { avviso("Non salvato: " + error.message); no.disabled = ok.disabled = false; return; }
        await contaProdottiDaDecidere();
        asCoda = asCoda.filter((y) => y !== x); disegnaCoda();
      });
      bb.append(ok, no); r.append(bb); l.append(r);
    });
    if (vis.length>100) l.append(el("p",{class:"muted"},"Primi 100 di " + vis.length + ". Cerca il prodotto o il fornitore per restringere la lista."));
  }
  let dizionario = [];
  async function caricaDizionario() {
    const { data: d, error } = await tutteLePagine(() => db.from("lotti_dizionario").select("*").order("nome").order("id"));
    if (error) { avviso("Questa pagina si attiva quando le tabelle dei Lotti sono nel database. (" + error.message + ")"); return; }
    dizionario = d || []; disegnaDizionario();
  }
  function disegnaDizionario() {
    const q = $("diz-cerca").value.trim().toLowerCase();
    const l = $("diz-lista"); l.replaceChildren();
    const vis = dizionario.filter((x) => !q || x.nome.toLowerCase().includes(q) || lista(x.articoli).some((a) => (a.descrizione || "").toLowerCase().includes(q)));
    if (!vis.length) { l.append(el("p", { class: "muted" }, dizionario.length ? "Nessun nome con questa ricerca." : "Il dizionario è vuoto: si riempie associando i prodotti.")); return; }
    vis.forEach((x) => {
      const r = el("div", { class: "inv" });
      r.append(el("span", { class: "f" }, x.nome), el("span", { class: "m", style: "text-align:right" }, x.fornitori + (x.fornitori === 1 ? " fornitore" : " fornitori")));
      lista(x.articoli).forEach((a) => {
        const riga = el("span", { class: "m", style: "grid-column:1/-1;display:flex;justify-content:space-between;gap:8px;align-items:center" });
        riga.append(el("span", {}, a.descrizione + " — " + a.fornitore + (a.ultima ? ", ultima " + data(a.ultima) : "")));
        const b = el("button", { type: "button", class: "small sec" }, "Togli");
        b.addEventListener("click", async () => {
          b.disabled = true;
          const { error } = await db.rpc("lotti_rimetti_in_coda", { p_articolo: a.id });
          if (error) { avviso("Non salvato: " + error.message); b.disabled = false; return; }
          caricaDizionario();
        });
        riga.append(b); r.append(riga);
      });
      l.append(r);
    });
  }

