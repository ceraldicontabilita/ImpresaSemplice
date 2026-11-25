  /* BONIFICI E REGOLE BANCA (19/11/2026) */
  const BF_VISTE = [["Bonifici", "Bonifici"], ["Stipendi: distinte ed esiti", "Stipendi: distinte ed esiti"], ["Altre operazioni", "Altre operazioni"], ["titolare", "Elenco del titolare"]];
  let bfVista = "Bonifici", bfRighe = [], bfTit = [], bfDir = "", bfAnno = "", bfTrov = "", bfCerca = "";
  const BF_L = lettureLazy({ Bonifici: ["righe"], "Stipendi: distinte ed esiti": ["righe"], "Altre operazioni": ["righe"], titolare: ["tit"] }, {
    righe: () => tutteLePagine(() => db.from("bonifici_elenco").select("*").order("data_operazione", { ascending: false, nullsFirst: false }).order("documento_id")),
    tit: () => db.from("elenco_bonifici_titolare").select("*").order("data", { ascending: false }).limit(1000),
  }, { righe: (d) => { bfRighe = d; }, tit: (d) => { bfTit = d; } });
  const bfMostra = async () => { if (await BF_L.assicura(bfVista)) disegnaBonifici(); };
  async function caricaBonifici() {
    avviso(""); bfVista = ricorda("scheda_s3") === "distinta-bonifici" ? "Stipendi: distinte ed esiti" : "Bonifici"; BF_L.azzera(); bfRighe = []; bfTit = []; await bfMostra();
  }
  function disegnaBonifici() { skTabs("bf-tabs", BF_VISTE, bfVista, (k) => { bfVista = k; bfDir = ""; bfAnno = ""; bfTrov = ""; bfCerca = ""; }, bfMostra); const box = $("bf-corpo"); box.replaceChildren(); (bfVista === "titolare" ? bfTitolare : bfGruppo)(box); }
  function bfGruppo(box) {
    const base = bfRighe.filter((x) => x.gruppo === bfVista), anni = [...new Set(base.map((x) => (x.data_operazione || "").slice(0, 4)).filter(Boolean))].sort().reverse();
    const sd = el("select", { "aria-label": "Direzione" }, el("option", { value: "" }, "Entrate e uscite"), el("option", { value: "uscita" }, "Uscite"), el("option", { value: "entrata" }, "Entrate")), sa = el("select", { "aria-label": "Anno" }, ...skOpzioni(anni, "Tutti gli anni")),
      st = el("select", { "aria-label": "Controllo banca" }, el("option", { value: "" }, "Tutti"), el("option", { value: "si" }, "Trovati in banca"), el("option", { value: "no" }, "Non trovati in banca")), ce = el("input", { type: "search", placeholder: "Controparte, causale o riferimento", autocomplete: "off", "aria-label": "Cerca" });
    sd.value = bfDir; sa.value = bfAnno; st.value = bfTrov; ce.value = bfCerca;
    box.append(skFiltro(["Direzione", sd], ["Anno", sa], ...(bfVista === "Bonifici" ? [["Controllo banca", st]] : []), ["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { bfDir = sd.value; bfAnno = sa.value; bfTrov = st.value; bfCerca = ce.value; out.replaceChildren(); const q = bfCerca.trim().toLowerCase();
      const r = base.filter((x) => (!bfDir || x.direzione === bfDir) && (!bfAnno || (x.data_operazione || "").startsWith(bfAnno)) && (!bfTrov || (bfTrov === "si") === x.trovato_in_banca) && (!q || ((x.controparte || "") + " " + (x.causale || "") + " " + (x.riferimento || "")).toLowerCase().includes(q)));
      const tot = (d) => r.filter((x) => x.direzione === d).reduce((t, x) => t + Number(x.importo || 0), 0);
      out.append(cifreGC([["Operazioni", String(r.length)], ["Uscite", euro(tot("uscita"))], ["Entrate", euro(tot("entrata"))], ...(bfVista === "Bonifici" ? [["Non trovati in banca", String(r.filter((x) => !x.trovato_in_banca).length)]] : [])]));
      out.append(el("p", { class: "muted" }, r.length > 300 ? "Mostro le prime 300 operazioni: restringi con i filtri." : "Tutte le operazioni scelte."));
      out.append(tabellaGC([
        { t: "Data", v: (x) => (x.data_operazione ? data(x.data_operazione) : "") },
        { t: "Controparte", forte: true, v: (x) => x.controparte || "" },
        { t: "Causale", v: (x) => x.causale || "" },
        { t: "Importo", n: true, v: (x) => (x.importo === null ? "" : (x.direzione === "uscita" ? "−" : "") + euro(x.importo)) },
        { t: "Banca", v: (x) => (bfVista === "Bonifici" && x.sottotipo === "ricevuta_bonifico_banco_bpm" ? etichettaGC(x.trovato_in_banca ? "trovato in banca" : "non trovato", x.trovato_in_banca ? "fatto" : "giallo") : "") },
        { t: "Originale", az: true, v: (x) => skOriginale(x) },
      ], r.slice(0, 300), { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [avNome(x.sottotipo), x.banca || "", x.riferimento ? "rif. " + x.riferimento : "", x.iban_controparte ? "IBAN " + x.iban_controparte : "", x.data_valuta ? "valuta " + data(x.data_valuta) : "", x.commissioni ? "commissioni " + euro(x.commissioni) : ""].filter(Boolean).join(" · ")), x.completo ? "" : el("p", { class: "muted" }, "Lettura incompleta: alcuni dati non erano nel documento."))); } })); };
    [sd, sa, st].forEach((c) => c.addEventListener("change", vai)); ce.addEventListener("input", vai); vai();
    if (ricorda("scheda_s3") === "distinta-bonifici" && bfVista.startsWith("Stipendi")) box.append(el("p", { class: "muted" }, "La distinta per la banca non si crea da qui: le distinte degli stipendi sono quelle dello studio paghe, già lette. Per pagare le fatture apri «Da pagare»."));
  }
  function bfTitolare(box) {
    const ce = el("input", { type: "search", placeholder: "Beneficiario o causale", autocomplete: "off", "aria-label": "Cerca" }); ce.value = bfCerca; box.append(skFiltro(["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { bfCerca = ce.value; out.replaceChildren(); const q = bfCerca.trim().toLowerCase(); const r = bfTit.filter((x) => !q || ((x.beneficiario || "") + " " + (x.causale || "")).toLowerCase().includes(q));
      out.append(cifreGC([["Bonifici dell'elenco", String(r.length)], ["Importo", euro(r.reduce((t, x) => t + Number(x.importo || 0), 0))]]));
      out.append(el("p", { class: "muted" }, "L'elenco dei bonifici fatti dal titolare (incollato il 16/11/2026), con le ultime cifre dell'IBAN. Serve a controllare i pagamenti degli stipendi."));
      out.append(tabellaGC([{ t: "N.", n: true, v: (x) => x.n }, { t: "Data", v: (x) => (x.data ? data(x.data) : "") }, { t: "Beneficiario", forte: true, v: (x) => x.beneficiario }, { t: "Causale", v: (x) => x.causale || "" }, { t: "Importo", n: true, v: (x) => euro(x.importo) }, { t: "IBAN (fine)", v: (x) => x.iban_fine || "" }], r.slice(0, 300)));
      if (r.length > 300) out.append(el("p", { class: "muted" }, "Mostro i primi 300: restringi con la ricerca.")); };
    ce.addEventListener("input", vai); vai();
  }

  // REGOLE BANCA
  const RB_FISSE = [["fattura", "Il movimento è collegato a una fattura (in «Da collegare»)."], ["prima nota", "Il movimento è registrato in prima nota."], ["F24", "Importo e data coincidono con un F24 versato."], ["PayPal", "Il movimento è collegato a un movimento PayPal."], ["giroconto", "La descrizione contiene «giroconto» (per esempio da SumUp al conto BPM)."], ["carta di credito", "Addebito «SPESA CON CARTA DI CREDITO NEXI»: da riscontrare con l'estratto Nexi."], ["incasso POS", "Entrata con sumup, numia, nexi, incasso pos o accredito pos (le uscite e i giroconti no)."], ["commissioni e spese", "La descrizione contiene commissioni, imposta di bollo, canone conto o internet banking, competenze, spese tenuta…"], ["stipendi", "La descrizione contiene «stipend»."]];
  let rbMov = [], rbReg = [], rbForm = null;
  async function caricaRegoleBanca() {
    avviso(""); const [m, r] = await Promise.all([tutteLePagine(() => db.from("banca_movimenti_spiegati").select("*").order("data_contabile", { ascending: false }).order("id")), db.from("banca_regole").select("*").order("id", { ascending: false }).limit(500)]);
    const err = m.error || r.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; } rbMov = m.data || []; rbReg = r.data || []; disegnaRegoleBanca();
  }
  function disegnaRegoleBanca() {
    const box = $("rb-corpo"); box.replaceChildren();
    const conteggi = new Map(); rbMov.forEach((x) => conteggi.set(x.spiegazione || "", (conteggi.get(x.spiegazione || "") || 0) + 1));
    const attive = rbReg.filter((x) => !x.annullata_il), nonSp = rbMov.filter((x) => !x.spiegazione);
    box.append(cifreGC([["Movimenti dal 1/1/2026", String(rbMov.length)], ["Spiegati", String(rbMov.length - nonSp.length)], ["Da insegnare", String(nonSp.length)], ["Regole tue attive", String(attive.length)]]));
    box.append(el("h3", {}, "Regole fisse"));
    box.append(tabellaGC([{ t: "Spiegazione", forte: true, v: (x) => x[0] }, { t: "Quando", v: (x) => x[1] }, { t: "Movimenti", n: true, v: (x) => String(conteggi.get(x[0]) || 0) }], RB_FISSE));
    box.append(el("h3", {}, "Le tue regole"));
    if (!rbReg.length) box.append(el("p", { class: "muted" }, "Non hai ancora insegnato nessuna regola."));
    else box.append(tabellaGC([
      { t: "Testo cercato", forte: true, v: (x) => x.pattern }, { t: "Categoria", v: (x) => x.categoria }, { t: "Movimenti", n: true, v: (x) => String(conteggi.get(x.categoria) || 0) },
      { t: "Stato", v: (x) => (x.annullata_il ? etichettaGC("annullata il " + data(x.annullata_il.slice(0, 10)), "neutro") : etichettaGC("attiva", "fatto")) },
      { t: "Azione", az: true, v: (x) => (x.annullata_il ? "" : pulsanteGC("Annulla", async () => { if (!confirm("Annullare la regola «" + x.pattern + "»? I movimenti tornano da insegnare.")) return; const r = await db.rpc("banca_regola_annulla", { p_id: x.id }); if (r.error) { avviso("Non annullata: " + r.error.message); return; } await caricaRegoleBanca(); }, "sec small")) },
    ], rbReg, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, "Creata il " + data(x.creata_il.slice(0, 10)) + (x.nota ? " · " + x.nota : "")))); } }));
    box.append(el("h3", {}, "Movimenti da insegnare (" + nonSp.length + ")"));
    if (rbForm) rbFormDisegna(box);
    if (!nonSp.length) { box.append(el("p", { class: "muted" }, "Tutti i movimenti sono spiegati.")); return; }
    box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data_contabile) }, { t: "Descrizione", forte: true, v: (x) => x.descrizione || "" }, { t: "Importo", n: true, v: (x) => euro(x.importo) },
      { t: "Azione", az: true, v: (x) => pulsanteGC("Insegna", () => { rbForm = { pattern: (x.descrizione || "").replace(/[^A-Za-zÀ-ü0-9 ]+/g, " ").trim().split(/\s+/).slice(0, 2).join(" "), categoria: "", nota: "", anteprima: null }; disegnaRegoleBanca(); window.scrollTo({ top: 0, behavior: "smooth" }); }, "small") },
    ], nonSp.slice(0, 200)));
    if (nonSp.length > 200) box.append(el("p", { class: "muted" }, "Mostro i primi 200 movimenti da insegnare: man mano che insegni, la lista si accorcia."));
  }
  function rbFormDisegna(box) {
    const f = rbForm, pat = el("input", { type: "text", value: f.pattern, maxlength: "120", autocomplete: "off", "aria-label": "Testo da cercare nella descrizione" }), cat = el("input", { type: "text", value: f.categoria, maxlength: "40", list: "rb-cat", autocomplete: "off", "aria-label": "Categoria" }), nota = el("input", { type: "text", value: f.nota, maxlength: "300", autocomplete: "off", "aria-label": "Nota facoltativa" });
    const dl = el("datalist", { id: "rb-cat" }, ...[...new Set([...RB_FISSE.map((x) => x[0]), ...rbReg.map((x) => x.categoria)])].map((c) => el("option", { value: c })));
    const anteprima = el("div", {}), salva = el("button", { type: "button" }, "Salva la regola"), prova = el("button", { type: "button", class: "sec" }, "Vedi quanti movimenti spiega"), chiudi = el("button", { type: "button", class: "sec" }, "Lascia stare");
    const mostra = (a) => { anteprima.replaceChildren(); if (!a) return; anteprima.append(el("p", {}, el("b", {}, a.n + " movimenti da insegnare")), ...(a.esempi || []).map((e) => el("p", { class: "muted" }, data(e.data) + " · " + euro(e.importo) + " · " + e.descrizione))); };
    mostra(f.anteprima);
    prova.addEventListener("click", async () => { f.pattern = pat.value; const r = await db.rpc("banca_regola_anteprima", { p_pattern: pat.value }); if (r.error) { avviso(r.error.message); return; } avviso(""); f.anteprima = r.data; mostra(r.data); });
    salva.addEventListener("click", async () => {
      if (!f.anteprima || f.pattern !== pat.value) { avviso("Prima premi «Vedi quanti movimenti spiega»."); return; } if (!cat.value.trim()) { avviso("Scrivi la categoria."); return; }
      salva.disabled = true; const r = await db.rpc("banca_regola_salva", { p_pattern: pat.value, p_categoria: cat.value, p_nota: nota.value }); if (r.error) { salva.disabled = false; avviso("Non salvata: " + r.error.message); return; }
      rbForm = null; await caricaRegoleBanca(); avviso("Regola salvata.");
    });
    chiudi.addEventListener("click", () => { rbForm = null; disegnaRegoleBanca(); });
    cat.addEventListener("input", () => { f.categoria = cat.value; }); nota.addEventListener("input", () => { f.nota = nota.value; });
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, "Nuova regola"), el("p", { class: "muted" }, "Scrivi una parte della descrizione (per esempio «ENEL ENERGIA»). Per più testi separali con | ."), el("label", {}, "Testo da cercare"), pat, el("label", {}, "Categoria"), cat, dl, el("label", {}, "Nota (facoltativa)"), nota, anteprima, el("div", { class: "row", style: "margin-top:10px" }, prova, salva, chiudi)));
  }
