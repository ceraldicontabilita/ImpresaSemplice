  // ── Fornitori: anagrafica unica (Fatture, Banca, Lotti) con richiesta dei dati mancanti ──
  let fornTutti = [], fornApri = null;
  async function caricaBannerFornitori() {
    const { data: d } = await db.from("fornitori_scheda").select("soggetto_id,denominazione,mancanti").eq("origine", "fattura").eq("cessato", false).limit(200);
    const nuovi = (d || []).filter((x) => (x.mancanti || []).length);
    document.querySelectorAll(".forn-banner").forEach((b) => {
      b.replaceChildren();
      if (!nuovi.length) return;
      const m = el("div", { class: "msg" }, nuovi.length + (nuovi.length === 1 ? " fornitore nuovo da completare: " : " fornitori nuovi da completare: ") + nuovi.slice(0, 3).map((x) => x.denominazione).join(", ") + (nuovi.length > 3 ? "…" : "") + ". Servono email, PEC, telefono, agente, email agente, email per gli ordini e modalità di pagamento. ");
      const bt = el("button", { type: "button", class: "small sec" }, "Completa ora");
      bt.addEventListener("click", () => { ricorda("forn_filtro", "nuovi"); location.hash = "#/s2/fornitori"; });
      m.append(bt); b.append(m);
    });
  }
  async function caricaFornitori() {
    avviso("");
    $("fo-filtro").value = ricorda("forn_filtro") || "tutti";
    const r = await tutteLePagine(() => db.from("fornitori_scheda").select("*").order("ultima_fattura", { ascending: false, nullsFirst: false }).order("soggetto_id"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    fornTutti = r.data || [];
    disegnaFornitori(); caricaBannerFornitori();
  }
  function disegnaFornitori() {
    const q = norm2(ricercaPulita($("fo-cerca"))), fl = $("fo-filtro").value; ricorda("forn_filtro", fl);
    const nuovi = fornTutti.filter((x) => x.origine === "fattura" && (x.mancanti || []).length && !x.cessato);
    $("fo-n").textContent = fornTutti.length; $("fo-nu").textContent = nuovi.length;
    $("fo-ma").textContent = fornTutti.filter((x) => (x.mancanti || []).length && !x.cessato && x.origine !== "storico").length;
    $("fo-me").textContent = fornTutti.filter((x) => x.lotti_stato === "merce").length;
    const vis = fornTutti.filter((x) => {
      if (q && !(norm2(x.denominazione).includes(q) || String(x.partita_iva || "").includes(q))) return false;
      if (fl === "nuovi") return x.origine === "fattura" && (x.mancanti || []).length && !x.cessato;
      if (fl === "mancanti") return (x.mancanti || []).length && !x.cessato && x.origine !== "storico";
      if (fl === "merce" || fl === "non_merce" || fl === "da_decidere") return x.lotti_stato === fl;
      if (fl === "fuori_magazzino") return x.escluso_magazzino;
      if (fl === "cessati") return x.cessato;
      if (fl === "m_cassa") return x.metodo === "cassa" && !x.cessato;
      if (fl === "m_banca") return x.metodo === "banca" && !x.cessato;
      if (fl === "m_misto") return x.metodo === "misto" && !x.cessato;
      if (fl === "m_nonsipaga") return x.metodo === "non si paga" && !x.cessato;
      if (fl === "m_nessuno") return !x.metodo && !x.cessato;
      return true;
    });
    const l = $("fo-lista"); l.replaceChildren();
    if (vis.length) l.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (x) => x.denominazione },
      { t: "Partita IVA", v: (x) => x.partita_iva || "–" },
      { t: "Stato", v: (x) => {
        const t = el("span", {});
        if (x.origine === "fattura") t.append(etichettaGC("Nuovo", "giallo"));
        if (lista(x.mancanti).length) t.append(el("span", { class: "tag giallo", title: lista(x.mancanti).join(", ") }, "Mancano " + lista(x.mancanti).length));
        t.append(etichettaGC(({ merce: "Merce", non_merce: "Fuori da Lotti", da_decidere: "Lotti: da decidere" })[x.lotti_stato] || "Lotti: –", x.lotti_stato === "merce" ? "info" : "neutro"));
        if (x.escluso_magazzino) t.append(etichettaGC("Fuori dal magazzino", "neutro"));
        if (x.cessato) t.append(etichettaGC("Cessato", "rosso"));
        return t; } },
      { t: "Metodo di pagamento", v: (x) => x.metodo ? etichettaGC(({ cassa: "Cassa (contanti)", banca: "Banca", misto: "Misto", "non si paga": "Non si paga" })[x.metodo] || x.metodo, x.metodo === "banca" ? "info" : x.metodo === "cassa" ? "giallo" : "neutro") : etichettaGC("non scritto", "neutro") },
      { t: "Fatture", n: true, v: (x) => num(x.n_fatture) },
      { t: "Ultima", v: (x) => x.ultima_fattura ? data(x.ultima_fattura) : "" },
      { t: "Scheda", az: true, v: (x) => el("span", { class: "tag " + ((x.mancanti || []).length && x.origine === "fattura" ? "giallo" : "neutro") }, "Apri e completa") },
    ], vis.slice(0, 300), { classe: (x) => (x.mancanti || []).length && x.origine === "fattura" ? "giallo" : "", aperta: (x) => fornApri === x.soggetto_id, dettaglio: (x, det) => { det.replaceChildren(rigaFornitore(x)); } }));
    if (vis.length > 300) l.append(el("p", { class: "muted" }, "Mostrati i primi 300 su " + vis.length + ": restringi la ricerca."));
    if (!vis.length) l.append(el("p", { class: "muted" }, fornTutti.length ? "Nessun fornitore con questa scelta." : "Nessun fornitore: nascono dalle fatture ricevute."));
  }
  function rigaFornitore(x) {
    const d = el("div", {});
    if (lista(x.mancanti).length) d.append(el("div", { class: "msg" }, "Mancano: " + lista(x.mancanti).join(", ") + "."));
    const na = new Set(x.non_applicabile || []);
    const campi = {}, nac = {};
    const blocco = (chiave, etichetta, valore, tipo, naChiave) => {
      const w = el("div", { style: "margin:6px 0" });
      w.append(el("label", { style: "margin:0 0 2px" }, etichetta));
      const i = el("input", { type: tipo === "email" ? "email" : tipo === "tel" ? "tel" : "text", value: valore || "", autocomplete: "off", "aria-label": etichetta + " di " + x.denominazione });
      campi[chiave] = i; w.append(i);
      if (naChiave) {
        const c = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:6px" }); c.checked = na.has(naChiave); nac[naChiave] = c;
        c.addEventListener("change", () => { i.disabled = c.checked; }); i.disabled = c.checked;
        w.append(el("label", { style: "display:flex;align-items:center;margin:4px 0 0" }, c, "Non c'è / non serve"));
      }
      return w;
    };
    const f = el("div", { style: "margin-top:6px" });
    f.append(blocco("email", "Email", x.email, "email", "email"), blocco("pec", "PEC", x.pec, "email", "pec"), blocco("telefono", "Telefono", x.telefono, "tel", "telefono"));
    f.append(blocco("agente_nome", "Agente (nome)", x.agente_nome, "text", "agente"), blocco("agente_telefono", "Telefono dell'agente", x.agente_telefono, "tel", null), blocco("agente_email", "Email dell'agente", x.agente_email, "email", "email_agente"));
    f.append(blocco("email_ordini", "Email per gli ordini", x.email_ordini, "email", "email_ordini"), blocco("iban", "IBAN", x.iban, "text", null));
    const sm = el("select", { "aria-label": "Modalità di pagamento" }); sm.append(el("option", { value: "" }, "— scegli —"));
    [["cassa", "Cassa (contanti)"], ["banca", "Banca (pagamento tracciato)"], ["misto", "Misto (si decide fattura per fattura)"], ["non si paga", "Non si paga"]].forEach(([v, n]) => sm.append(el("option", { value: v }, n))); sm.value = x.metodo || "";
    f.append(el("label", { style: "margin:8px 0 2px" }, "Metodo di pagamento (decide dove va la fattura)"), sm,
      el("p", { class: "muted", style: "margin:2px 0 6px" }, "Solo questo campo decide: «Cassa» → la fattura va in Prima nota cassa; «Banca» → resta in attesa del movimento in Prima nota banca; «Misto» → si decide fattura per fattura. Il metodo scritto nella fattura XML non si legge mai."));
    // Due scelte indipendenti (come nel vecchio gestionale): «Escludi da Lotti» e «Escludi dal magazzino». Nulla viene cancellato: si può sempre tornare indietro.
    const sl = el("select", { "aria-label": "Escludi da Lotti" });
    [["merce", "No: è merce, alimenta Lotti"], ["non_merce", "Sì: non è merce, fuori da Lotti"], ["da_decidere", "Da decidere"]].forEach(([v, n]) => sl.append(el("option", { value: v }, n))); sl.value = x.lotti_stato || "da_decidere";
    f.append(el("label", { style: "margin:10px 0 2px" }, "Escludi da Lotti (non entra nelle ricette, nei nomi nostri e nella coda «da associare»; resta ordinabile)"), sl);
    const cm = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:6px" }); cm.checked = !!x.escluso_magazzino;
    const lm = el("label", { style: "display:flex;align-items:center;margin:8px 0 2px" }, cm, "Escludi dal magazzino (non compare in lavagna e carrello; esclude anche da Lotti)");
    f.append(lm);
    const sMot = el("select", { "aria-label": "Motivo dell'esclusione" }); sMot.append(el("option", { value: "" }, "— motivo (facoltativo) —"));
    [["servizi_utenze", "Servizi / utenze"], ["non_alimentare", "Non alimentare"], ["consumo_diretto", "Consumo diretto (non va a scorta)"], ["occasionale", "Acquisto occasionale"], ["bevande", "Bevande / liquori"], ["pulizia", "Pulizia / detersivi"], ["attrezzature", "Attrezzature / minuteria"], ["altro", "Altro"]].forEach(([v, n]) => sMot.append(el("option", { value: v }, n)));
    sMot.value = x.motivo_esclusione || x.motivo_magazzino || "";
    const aggiornaEsclusioni = () => {
      if (cm.checked) { sl.value = "non_merce"; sl.disabled = true; } else { sl.disabled = false; }
      sMot.style.display = (sl.value === "non_merce" || cm.checked) ? "" : "none";
    };
    sl.addEventListener("change", aggiornaEsclusioni); cm.addEventListener("change", aggiornaEsclusioni); aggiornaEsclusioni();
    f.append(sMot);
    const quando = [x.lotti_deciso_il ? "Lotti deciso il " + data(x.lotti_deciso_il) : "", x.magazzino_deciso_il ? "magazzino deciso il " + data(x.magazzino_deciso_il) : ""].filter(Boolean).join(" · ");
    if (quando) f.append(el("p", { class: "muted", style: "margin:4px 0" }, quando + "."));
    const ce = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:6px" }); ce.checked = !!x.cessato;
    f.append(el("label", { style: "display:flex;align-items:center;margin:8px 0" }, ce, "Fornitore cessato"));
    const esito = el("span", { class: "m" });
    const sv = el("button", { type: "button", class: "btn", style: "margin-top:8px" }, "Salva la scheda");
    sv.addEventListener("click", async () => {
      sv.disabled = true; esito.textContent = "Salvo…";
      const corpo = {}; Object.keys(campi).forEach((k) => { corpo[k] = campi[k].value.trim() || null; });
      corpo.metodo = sm.value || null; corpo.cessato = ce.checked;
      corpo.non_applicabile = Object.keys(nac).filter((k) => nac[k].checked);
      let { error } = await db.rpc("fornitore_salva", { p_soggetto: x.soggetto_id, p_campi: corpo });
      if (!error) ({ error } = await db.rpc("fornitore_esclusioni_salva", { p_soggetto: x.soggetto_id, p_lotti_stato: sl.value, p_escludi_magazzino: cm.checked, p_motivo: sMot.value || null }));
      sv.disabled = false;
      if (error) { esito.textContent = "Non salvata: " + error.message; return; }
      fornApri = x.soggetto_id; await caricaFornitori();
    });
    f.append(sv, el("div", {}, esito)); d.append(f);
    const collegati = el("div", { style: "margin-top:12px" });
    const esitoCollegati = el("div", { role: "status" });
    const mostra = pulsanteGC("Mostra preventivi e acconti collegati", async (b) => {
      b.disabled = true;
      esitoCollegati.textContent = "Caricamento…";
      const { data: pratiche, error } = await tutteLePagine(() => db.from("preventivi_pagamenti")
        .select("id,numero,tipo,importo,documenti,fatture!preventivi_pagamenti_fattura_id_albero_fk(numero,documento_id)")
        .eq("soggetto_id", x.soggetto_id)
        .order("id", { ascending: false }));
      if (error) {
        esitoCollegati.textContent = "Lettura dei collegamenti non riuscita. Riprova.";
        b.disabled = false;
        return;
      }
      b.remove();
      esitoCollegati.textContent = pratiche.length
        ? pratiche.length + (pratiche.length === 1 ? " pratica collegata al fornitore" : " pratiche collegate al fornitore")
        : "Nessun preventivo o acconto collegato a questo fornitore.";
      if (!pratiche.length) return;
      collegati.append(tabellaGC([
        { t: "Pratica", forte: true, v: (p) => [p.tipo, p.numero].filter(Boolean).join(" ") || "Rif. " + p.id },
        { t: "Importo pratica", n: true, v: (p) => euro(p.importo) },
        { t: "Documenti della pratica", az: true, v: (p) => {
          const ids = [...new Set(lista(p.documenti).filter(Boolean))];
          return ids.length ? el("div", {}, ...ids.map((id, i) =>
            pulsanteGC("Apri documento" + (ids.length > 1 ? " " + (i + 1) : ""), () => apriDocumento(id)))) : "—";
        } },
        { t: "Fattura collegata", az: true, v: (p) => p.fatture?.documento_id
          ? pulsanteGC("Apri fattura" + (p.fatture.numero ? " " + p.fatture.numero : ""), () => apriDocumento(p.fatture.documento_id))
          : p.fatture?.numero || "-" },
      ], pratiche));
    }, "small sec");
    collegati.append(mostra, esitoCollegati);
    d.append(collegati);
    // Volume d'affari per anno con questo fornitore (archivio storico + anno in corso): ogni anno apre l'andamento dei prezzi.
    if (x.partita_iva) {
      const vol = el("div", { class: "card", style: "margin-top:10px" }, el("b", {}, "Volume d'affari per anno"), el("p", { class: "muted" }, "Carico…"));
      d.append(vol);
      Promise.resolve(db.from("fornitori_volume_anni").select("*").eq("piva_fornitore", x.partita_iva).order("anno", { ascending: false })).then((r) => {
        vol.querySelector("p").remove();
        if (r.error || !(r.data || []).length) { vol.append(el("p", { class: "muted" }, r.error ? "Non disponibile: " + r.error.message : "Nessuna fattura in archivio.")); return; }
        vol.append(tabellaGC([
          { t: "Anno", v: (y) => String(y.anno), forte: true },
          { t: "Fatture", n: true, v: (y) => String(y.fatture) },
          { t: "Totale", n: true, v: (y) => euro(y.totale) },
        ], r.data, { clic: (y) => { ricorda("ra_fornitore", x.partita_iva); location.hash = "#/s2/righeacquisti"; } }));
        vol.append(el("p", { class: "muted" }, "Tocca un anno per vedere cosa hai comprato e come è cambiato il prezzo."));
      });
    }
    // Note del titolare sul fornitore (come la timeline di un CRM): restano registrate e si rileggono.
    if (x.soggetto_id) {
      const nb = el("div", { class: "card", style: "margin-top:10px" }, el("b", {}, "Note su questo fornitore"), el("p", { class: "muted" }, "Quello che spieghi qui resta registrato: non va ripetuto."));
      const lista_ = el("div", {}); const ta = el("textarea", { rows: 2, placeholder: "Scrivi una nota (es. perché si paga in contanti, accordi, cosa è successo)", "aria-label": "Nuova nota su " + x.denominazione });
      const esitoN = el("span", { class: "muted" });
      const carica = async () => {
        const r = await db.from("note_record").select("*").eq("tipo", "fornitore").eq("chiave", String(x.soggetto_id)).order("creato_il", { ascending: false });
        lista_.replaceChildren();
        if (r.error) { lista_.append(el("p", { class: "muted" }, "Non disponibile: " + r.error.message)); return; }
        (r.data || []).forEach((n) => { const t = pulsanteGC("Togli", async () => { const e = await db.rpc("nota_record_elimina", { p_id: n.id }); if (e.error) { esitoN.textContent = "Non tolta: " + e.error.message; return; } carica(); }, "small sec");
          lista_.append(el("div", { style: "border-top:1px solid var(--line);padding:6px 0" }, el("div", { class: "muted" }, data(n.creato_il.slice(0, 10)) + (n.creato_da ? " · " + n.creato_da : "")), el("div", {}, n.testo), t)); });
        if (!(r.data || []).length) lista_.append(el("p", { class: "muted" }, "Nessuna nota."));
      };
      const aggiungi = pulsanteGC("Salva la nota", async () => { if (!ta.value.trim()) return; const e = await db.rpc("nota_record_aggiungi", { p_tipo: "fornitore", p_chiave: String(x.soggetto_id), p_testo: ta.value }); if (e.error) { esitoN.textContent = "Non salvata: " + e.error.message; return; } ta.value = ""; esitoN.textContent = "Salvata"; carica(); }, "btn small");
      nb.append(ta, aggiungi, esitoN, lista_); d.append(nb); carica();
    }
    // Fatture 2026 del fornitore con stato di pagamento: ogni riga apre la fattura (partite aperte del fornitore).
    if (x.partita_iva) {
      const fat = el("div", { class: "card", style: "margin-top:10px" }, el("b", {}, "Fatture del fornitore (2026) e cosa resta da pagare"), el("p", { class: "muted" }, "Carico…"));
      d.append(fat);
      Promise.all([
        db.from("fatture_elenco").select("id,numero,data,importo,nota_credito").eq("verso", "ricevuta").eq("partita_iva", x.partita_iva).order("data", { ascending: false }).limit(60),
        x.soggetto_id ? db.from("fatture_da_pagare").select("id,importo,stato").eq("soggetto_id", x.soggetto_id) : { data: [] },
      ]).then(([fa, dp]) => {
        fat.querySelector("p").remove();
        if (fa.error || dp.error) { fat.append(el("p", { class: "muted" }, "Non disponibile: " + (fa.error || dp.error).message)); return; }
        const aperte = new Map((dp.data || []).map((y) => [y.id, y]));
        const tot = (dp.data || []).filter((y) => !["storico_pagata_da_verificare", "saldo_cumulativo_documentato"].includes(y.stato)).reduce((t, y) => t + Number(y.importo || 0), 0);
        fat.append(cifreGC([["Fatture 2026", String((fa.data || []).length)], ["Da pagare", euro(tot), () => { ricorda("fat_stato", ""); location.hash = "#/s3/pagare"; }]]));
        if (!(fa.data || []).length) { fat.append(el("p", { class: "muted" }, "Nessuna fattura 2026.")); return; }
        fat.append(tabellaGC([
          { t: "Data", v: (y) => data(y.data) },
          { t: "Numero", forte: true, v: (y) => y.numero },
          { t: "Importo", n: true, v: (y) => euro(y.importo) },
          { t: "Pagamento", v: (y) => { const a = aperte.get(y.id); return a ? etichettaGC("Da pagare · " + euro(a.importo), "giallo") : etichettaGC(y.nota_credito ? "Nota di credito" : "Chiusa", "neutro"); } },
        ], fa.data, { clic: (y) => apriFatturaDelLotto(y.id) }));
      });
    }
    return d;
  }
  $("fo-cerca").addEventListener("input", disegnaFornitori); $("fo-filtro").addEventListener("change", disegnaFornitori);

