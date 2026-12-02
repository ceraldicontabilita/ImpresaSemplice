  // ── Lotti: ricette ────────────────────────────────────────────────────────
  let ricetteTutte = [], variantiRicetta = new Map(), letturaRicette = 0;
  const titoloRicetta = (r) => r.catalogo?.nome || r.nome;
  const confrontaRicette = (a,b) => titoloRicetta(a).localeCompare(titoloRicetta(b), "it", { sensitivity: "base" });
  const testoCercaRicetta = (v) => String(v ?? "").normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();
  const repartiRicette = { rosticceria: "Rosticceria", pasticceria: "Pasticceria", gelateria: "Gelateria" };
  async function caricaRicette() {
    const lettura = ++letturaRicette;
    const { data: d, error } = await tutteLePagine(() => db.from("ricette_elenco").select("*").eq("nascosta", false).order("nome").order("id"));
    if (lettura !== letturaRicette) return;
    if (error) { avviso("Lettura del ricettario non riuscita. " + error.message); return; }
    const uniche = [...new Map((d || []).map((r) => [r.id, r])).values()];
    ricetteTutte = uniche.filter((r) => !r.catalogo?.padre).sort(confrontaRicette);
    variantiRicetta = new Map();
    for (const r of uniche) {
      if (!r.catalogo?.padre) continue;
      if (!variantiRicetta.has(r.catalogo.padre)) variantiRicetta.set(r.catalogo.padre, []);
      variantiRicetta.get(r.catalogo.padre).push(r);
    }
    disegnaRicette();
  }
  function varianteSenzaBase(r) {
    return !r.catalogo && !r.base_id && /\(variante di:/i.test(r.nome || "");
  }
  function nelMenuRicetta(r) {
    return Boolean(r.prodotto_id && r.menu_visibilita !== "nascosto");
  }
  function disegnaRicette() {
    const cerca = $("ri-cerca"), f = $("ri-filtro").value, l = $("ri-lista");
    // Il browser può riproporre l'indirizzo di accesso anche in un campo di ricerca.
    if (/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cerca.value.trim())) cerca.value = "";
    const q = testoCercaRicetta(cerca.value.trim());
    l.replaceChildren();
    const vis = ricetteTutte.filter((r) => {
      const c = r.catalogo || {};
      const gruppo = [r, ...lista(variantiRicetta.get(r.id))];
      const corrisponde = !q || gruppo.some((v) => [titoloRicetta(v), v.prodotto_codice, v.catalogo?.testo_ingredienti,
        ...lista(v.righe).flatMap((i) => [i.testo, i.nome])].some((v) => testoCercaRicetta(v).includes(q))) ||
        lista(c.riferimenti).some((v) => testoCercaRicetta(v.nome).includes(q));
      return corrisponde && (f === "tutte" || f === c.reparto || (f === "menu" && nelMenuRicetta(r)) ||
        (f === "semi" && (c.base || r.semilavorato)) || (f === "varianti" && (gruppo.length > 1 || lista(c.riferimenti).length)));
    });
    $("ri-numero").textContent = vis.length === ricetteTutte.length ? vis.length + " ricette" : vis.length + " di " + ricetteTutte.length + " ricette";
    if (!vis.length) {
      l.append(el("p", { class: "muted" }, "Nessuna ricetta con questi filtri."));
      if (q) l.append(pulsanteGC("Svuota ricerca", () => {
        cerca.value = "";
        disegnaRicette();
        cerca.focus();
      }, "sec small"));
      return;
    }
    const griglia = el("div", { class: "gr-ric" });
    const continua = el("button", { type: "button", class: "sec" });
    let mostrate = 0;
    function altre() {
      const fine = Math.min(mostrate + 36, vis.length);
      for (const r of vis.slice(mostrate, fine)) {
        const c = r.catalogo || {}, v = lista(variantiRicetta.get(r.id)).length + lista(c.riferimenti).length;
        const b = el("button", { type: "button", class: "sc-ric" });
        b.append(r.foto_url ? el("img", { src: r.foto_url, alt: "", loading: "lazy", decoding: "async" }) :
          el("div", { class: "no-foto", "aria-hidden": "true" }, (titoloRicetta(r) || "?")[0].toUpperCase()));
        const t = el("div", { class: "sc-txt" }, el("b", {}, titoloRicetta(r)), el("span", { class: "m" },
          [repartiRicette[c.reparto], v ? v + (v === 1 ? " variante" : " varianti") : ""].filter(Boolean).join(" · ")));
        if (r.prodotto_id) t.append(el("span", { class: "m" }, "Banco " + (r.prezzo_banco == null ? "—" : euro(r.prezzo_banco)) +
          " · Sala " + (r.prezzo_tavolo == null ? "—" : euro(r.prezzo_tavolo))));
        if (nelMenuRicetta(r)) t.append(el("span", { class: "tag info" }, "Nel Menu"));
        if (c.base || r.semilavorato) t.append(el("span", { class: "tag" }, c.ruolo === "laboratorio" ? "Solo laboratorio" : "Base"));
        if (c.finito) t.append(el("span", { class: "tag" }, "Prodotto finito"));
        b.append(t); b.addEventListener("click", () => apriRicetta(r)); griglia.append(b);
      }
      mostrate = fine;
      continua.hidden = mostrate === vis.length;
      continua.textContent = "Mostra altre ricette (" + mostrate + " di " + vis.length + ")";
    }
    continua.addEventListener("click", altre);
    l.append(griglia, continua);
    altre();
  }
  function produciRicetta(r) {
    prDaScheda = r.id;
    mostra("v-elenco");
    vaiAPannello("produzione");
  }
  function preparaTestiRicetta(dati) {
    const area = el("div", {});
    if (dati?.testo_ingredienti) area.append(el("p", { class: "ricetta-testo" }, dati.testo_ingredienti));
    for (const p of lista(dati?.procedure)) {
      if (p.tipo === "review") {
        area.append(el("details", {}, el("summary", {}, "Procedimento storico da verificare"), el("p", { class: "ricetta-testo" }, p.testo)));
      } else {
        area.append(el("p", { class: "ricetta-testo" }, p.testo));
      }
    }
    return area;
  }
  function sezionePreparazioneRicetta(r) {
    const box = el("section", { class: "card" }, el("h3", {}, "Preparazione"));
    const testo = preparaTestiRicetta(r.catalogo);
    if (!testo.childElementCount) testo.append(el("p", { class: "muted" }, "Procedimento da aggiungere."));
    box.append(testo);
    return box;
  }
  function sezioneVariantiRicetta(r) {
    const box = el("section", { class: "card" }, el("h3", {}, "Varianti"));
    if (!r.catalogo?.consultazione) box.append(pulsanteGC("Nuova variante", () => editorVarianteRicetta(r), "small sec"));
    for (const v of lista(variantiRicetta.get(r.id)).sort(confrontaRicette)) {
      const nome = v.catalogo.etichetta || titoloRicetta(v);
      const azioni = el("div", { class: "row" }, pulsanteGC(nome, () => apriRicetta(v), "small sec"));
      if (!v.catalogo.consultazione) azioni.append(pulsanteGC("Produci " + nome, () => produciRicetta(v), "small"));
      azioni.append(pulsanteGC("Rimuovi " + nome, async (b) => {
        if (!window.confirm("Rimuovere " + titoloRicetta(v) + " dall’elenco delle varianti? I lotti già prodotti restano nello storico.")) return;
        b.disabled = true;
        const { error } = await db.rpc("ricettario_variante_archivia", { p_ricetta: v.id });
        if (error) { avviso(error.message); b.disabled = false; return; }
        await caricaRicette();
        apriRicetta(r);
      }, "small sec"));
      box.append(azioni);
    }
    for (const v of lista(r.catalogo?.riferimenti)) {
      const contenuto = preparaTestiRicetta(v);
      if (v.nota) contenuto.append(el("p", { class: "muted" }, v.nota));
      if (v.modalita === "proposal" && !r.catalogo?.consultazione) {
        contenuto.append(pulsanteGC("Imposta quantità e salva", () => editorVarianteRicetta(r, v), "small sec"));
      }
      box.append(el("details", {}, el("summary", {}, v.etichetta || v.nome), contenuto));
    }
    return box;
  }
  async function editorVarianteRicetta(r, proposta = {}) {
    const dlg = $("ri-variante"), corpo = $("ri-variante-corpo");
    $("ri-variante-titolo").textContent = "Nuova variante";
    corpo.replaceChildren(el("p", { class: "muted" }, "Caricamento ingredienti del magazzino…"));
    if (!dlg.open) dlg.showModal();
    const { data: ingredienti, error } = await tutteLePagine(() => db.from("nomi_nostri").select("id,nome").order("nome").order("id"));
    if (!dlg.open) return;
    if (error) { corpo.replaceChildren(el("p", { class: "msg" }, error.message)); return; }
    const opzioni = new Map(ingredienti.map((i) => [testoCercaRicetta(i.nome), i]));
    const datalist = el("datalist", { id: "ri-varianti-canonici" }, ingredienti.map((i) => el("option", { value: i.nome })));
    const nome = el("input", { type: "text", required: "", maxlength: "120" });
    nome.value = proposta.nome || "";
    const righe = el("div", {}), campi = [];
    function aggiungi(materiale = "") {
      const ing = el("input", { list: datalist.id, type: "text", required: "", placeholder: "Cerca nel magazzino" });
      const q = el("input", { type: "number", min: "0.001", step: "any", required: "", inputmode: "decimal" });
      const u = el("select", {}, ["g", "kg", "ml", "l", "pz"].map((unit) => el("option", { value: unit }, unit)));
      ing.value = opzioni.get(testoCercaRicetta(materiale))?.nome || materiale;
      const row = el("div", { class: "row" }, el("label", {}, "Ingrediente", ing), el("label", {}, "Quantità per dose", q), el("label", {}, "Unità", u));
      const camp = { ing, q, u };
      campi.push(camp);
      if (campi.length > 1) row.append(pulsanteGC("Rimuovi riga", () => { campi.splice(campi.indexOf(camp), 1); row.remove(); }, "small sec"));
      righe.append(row);
    }
    aggiungi(proposta.materiale);
    const stato = el("p", { role: "status", class: "muted" });
    corpo.replaceChildren(el("p", {}, "Base · " + titoloRicetta(r)), el("label", {}, "Nome della variante", nome), datalist, righe,
      pulsanteGC("Aggiungi ingrediente", () => aggiungi(), "small sec"),
      pulsanteGC("Salva variante", async (b) => {
        if (!nome.reportValidity()) return;
        const aggiunte = [];
        for (const { ing, q, u } of campi) {
          if (!ing.reportValidity() || !q.reportValidity()) return;
          const i = opzioni.get(testoCercaRicetta(ing.value.trim()));
          if (!i) { stato.textContent = "Scegli un nome dal magazzino per " + ing.value + "."; ing.focus(); return; }
          aggiunte.push({ id: i.id, q: Number(q.value), u: u.value });
        }
        b.disabled = true;
        const { error } = await db.rpc("ricettario_variante_crea", { p_base: r.id, p_nome: nome.value, p_ingredienti: aggiunte });
        if (error) { stato.textContent = error.message; b.disabled = false; return; }
        dlg.close();
        await caricaRicette();
        apriRicetta(r);
      }), stato);
    nome.focus();
  }
  async function editorSchedaRicetta(r) {
    const dlg = $("ri-variante"), corpo = $("ri-variante-corpo");
    $("ri-variante-titolo").textContent = "Modifica ricetta";
    const attesa = el("p", { class: "muted" }, "Caricamento…");
    corpo.replaceChildren(attesa);
    if (!dlg.open) dlg.showModal();
    const [righe, nomi] = await Promise.all([
      db.from("ricette_ingredienti").select("id,testo,quantita,unita,nome_nostro_id").eq("ricetta_id", r.id).order("ordine"),
      tutteLePagine(() => db.from("nomi_nostri").select("id,nome").order("nome").order("id"))
    ]);
    if (!dlg.open || !attesa.isConnected) return;
    if (righe.error || nomi.error) { corpo.replaceChildren(el("p", { class: "msg" }, "Lettura degli ingredienti non riuscita.")); return; }
    const canonici = new Map((nomi.data || []).map((i) => [testoCercaRicetta(i.nome), i]));
    const perId = new Map([...canonici.values()].map((i) => [i.id, i.nome]));
    const datalist = el("datalist", { id: "ri-modifica-canonici" }, [...canonici.values()].map((i) => el("option", { value: i.nome })));
    const unitaComuni = el("datalist", { id: "ri-unita-comuni" },
      ["g", "kg", "ml", "l", "pz"].map((u) => el("option", { value: u })));
    const nome = el("input", { type: "text", required: "", minlength: "2", maxlength: "120", autocomplete: "off" });
    nome.value = titoloRicetta(r);
    const campi = [];
    const elenco = el("div", {});
    if (r.base_id) elenco.append(el("p", { class: "muted" }, "Gli ingredienti della base si modificano nella sua scheda."));
    for (const i of lista(righe.data)) {
      const q = el("input", { type: "number", min: "0.001", step: "any", inputmode: "decimal" });
      const u = el("input", { list: unitaComuni.id, type: "text", maxlength: "20", autocomplete: "off" });
      const c = el("input", { list: datalist.id, type: "text", placeholder: "Cerca nel magazzino", autocomplete: "off" });
      q.value = i.quantita ?? ""; u.value = i.unita ?? ""; c.value = perId.get(i.nome_nostro_id) || "";
      campi.push({ i, q, u, c });
      elenco.append(el("fieldset", {}, el("legend", {}, i.testo), el("div", { class: "ri-edit-campi" },
        el("label", {}, "Quantità", q), el("label", {}, "Unità", u), el("label", {}, "Ingrediente di magazzino", c))));
    }
    const stato = el("p", { role: "status", class: "muted" });
    const salva = pulsanteGC("Salva modifiche", async (b) => {
      if (!nome.reportValidity()) return;
      const modifiche = [];
      for (const { i, q, u, c } of campi) {
        const canonico = canonici.get(testoCercaRicetta(c.value.trim()));
        if (c.value && !canonico) { stato.textContent = "Seleziona un ingrediente di magazzino per " + i.testo + "."; c.focus(); return; }
        const quantita = q.value ? Number(q.value) : null, unita = u.value.trim() || null;
        if (quantita === (i.quantita == null ? null : Number(i.quantita)) && unita === i.unita && (canonico?.id || null) === i.nome_nostro_id) continue;
        if (!q.reportValidity()) return;
        modifiche.push({ id: i.id, q: quantita, u: unita, canonico: canonico?.id || null });
      }
      b.disabled = true;
      const { error } = await db.rpc("ricettario_scheda_modifica", { p_ricetta: r.id, p_versione: r.aggiornata_il, p_nome: nome.value, p_righe: modifiche });
      if (error) { stato.textContent = error.message; b.disabled = false; return; }
      dlg.close();
      await caricaRicette();
      await apriRicettaDaId(r.id);
      avviso("Ricetta aggiornata.", true);
    });
    corpo.replaceChildren(el("label", {}, "Nome della ricetta", nome), datalist, unitaComuni, elenco,
      el("div", { class: "ri-edit-azioni" }, stato, salva));
    nome.focus();
  }
  const ricettaModificabile = (r) => Boolean(!r.nascosta && r.catalogo && !r.catalogo.consultazione);
  async function apriRicettaDaId(id, modifica = false) {
    const { data: d, error } = await db.from("ricette_elenco").select("*").eq("id", id).maybeSingle();
    if (error || !d) { avviso("Ricetta non trovata."); return; }
    apriRicetta(d);
    if (modifica && ricettaModificabile(d)) await editorSchedaRicetta(d);
    else if (modifica) avviso("Questa ricetta è disponibile in consultazione.");
  }
  const categorieAllergeniRicette = {glutine:"Cereali con glutine",crostacei:"Crostacei",uova:"Uova",pesce:"Pesce",
    arachidi:"Arachidi",soia:"Soia",latte:"Latte",frutta_guscio:"Frutta a guscio",sedano:"Sedano",senape:"Senape",
    sesamo:"Sesamo",solfiti:"Solfiti",lupini:"Lupini",molluschi:"Molluschi"};
  function etichetteAllergeniRicetta(codici) {
    return [...new Set(lista(codici))].map(c => categorieAllergeniRicette[c] || c).join(", ");
  }
  async function riscontroAllergeniRicetta(r, area) {
    const {data:ris,error} = await db.rpc("ricetta_riscontro_allergeni",{p_ricetta:r.id});
    if (!area.isConnected) return;
    if (error) { area.append(el("p",{class:"msg"},"Lettura degli allergeni non riuscita.")); return; }
    const ingredienti = lista(ris && ris.ingredienti);
    const mancanti = lista(ris && ris.senza_riscontro);
    if (!ingredienti.length && !mancanti.length) {
      area.append(el("p",{class:"muted"},"Nessun riscontro disponibile per gli ingredienti della ricetta."));
      return;
    }
    const riepilogo = el("div",{});
    const presenti = etichetteAllergeniRicetta(ingredienti.flatMap(i => lista(i.presenti)));
    const tracce = etichetteAllergeniRicetta(ingredienti.flatMap(i => lista(i.tracce)));
    if (presenti) riepilogo.append(el("p",{},el("b",{},"Dichiarati nelle referenze collegate · "),presenti));
    if (tracce) riepilogo.append(el("p",{},el("b",{},"Possibili tracce nelle referenze · "),tracce));
    area.append(riepilogo);
    if (ingredienti.length) {
      area.append(tabellaGC([
        {t:"Ingrediente",forte:true,v:i=>i.nome},
        {t:"Segnalazione del file",v:i=>i.si && i.no ? "Indicazioni discordanti" : i.si ? "Contiene allergeni" : i.no ? "Nessuna presenza segnalata nel file" : i.matrice ? "Matrice per referenza" : "Scheda tecnica"},
        {t:"Documentati nelle referenze",v:i=>etichetteAllergeniRicetta(i.presenti) || "—"},
        {t:"Possibili tracce",v:i=>etichetteAllergeniRicetta(i.tracce) || "—"},
        {t:"Da verificare",v:i=>[i.si && i.no ? "Dichiarazioni discordanti" : "",
          i.no && lista(i.presenti).length ? "Il documento segnala una presenza" : "",
          i.si && !lista(i.presenti).length ? "Tipo da identificare" : "",etichetteAllergeniRicetta(i.verifica)].filter(Boolean).join(" · ") || "—"},
        {t:"Fonti",az:true,v:(_,apri)=>pulsanteGC("Vedi referenze",apri,"small sec")}
      ],ingredienti,{dettaglio:async (i,det) => {
        det.replaceChildren(el("p",{class:"muted"},"Caricamento referenze…"));
        const {data:canonico,error} = await db.from("nomi_nostri").select("allergeni_matrice").eq("id",i.nome_nostro_id).maybeSingle();
        det.replaceChildren();
        if (error) { det.append(el("p",{class:"msg"},"Lettura delle referenze non riuscita.")); return; }
        const fonti = lista(canonico && canonico.allergeni_matrice && canonico.allergeni_matrice.referenze);
        if (!fonti.length) { det.append(el("p",{class:"muted"},"Nessuna referenza con categorie specificate nella matrice.")); return; }
        fonti.forEach(f=>{
          const contenuto = el("div",{class:"card"},el("b",{},f.descrizione),el("div",{class:"muted"},f.fornitore));
          for (const [chiave,titolo] of [["presenti","Dichiarati"],["tracce","Possibili tracce"],["da_verificare","Da verificare"]]) {
            const nomi=etichetteAllergeniRicetta(f[chiave]); if (nomi) contenuto.append(el("div",{},titolo+" · "+nomi));
          }
          contenuto.append(el("div",{class:"muted"},[f.stato_fonte,f.fonte].filter(Boolean).join(" · ")));
          const matrice = el("details",{});
          matrice.append(el("summary",{},"Vedi le 14 categorie della matrice"));
          const elenco = el("dl",{});
          for (const [codice,nome] of Object.entries(categorieAllergeniRicette)) {
            elenco.append(el("dt",{},el("b",{},nome)),el("dd",{},(f.stati || {})[codice] || "Nessun dato"));
          }
          matrice.append(elenco);
          if (f.nota) matrice.append(el("p",{class:"muted"},f.nota));
          contenuto.append(matrice);
          det.append(contenuto);
        });
      }}));
    }
    if (mancanti.length) area.append(el("p",{class:"muted"},el("b",{},"Ingredienti senza riscontro · "),mancanti.join(", ")));
  }
  async function apriFattureIngrediente(i) {
    const dialogo = $("ri-fatture"), corpo = $("ri-fatture-corpo");
    const attesa = el("p", { role: "status", class: "muted" }, "Cerco le righe XML associate a " + i.nome + "…");
    $("ri-fatture-titolo").textContent = "Fatture per " + i.nome;
    corpo.replaceChildren(attesa);
    if (!dialogo.open) dialogo.showModal();
    const { data: righe, error } = await db.rpc("ricetta_fatture_ingrediente", { p_nome: i.nome_nostro_id });
    if (!dialogo.open || !attesa.isConnected) return;
    if (error || !righe?.length) {
      attesa.textContent = error ? "Lettura non riuscita. Riprova." : "Nessuna riga XML dal 2026 associata a questo nome canonico.";
      return;
    }
    corpo.replaceChildren(tabellaGC([
      { t: "Fornitore", forte: true, v: (x) => x.fornitore },
      { t: "Descrizione XML", v: (x) => x.descrizione },
      { t: "Quantità in fattura", n: true, v: (x) => prNum(x.quantita) + (x.unita_misura ? " " + x.unita_misura : "") },
      { t: "Fattura", az: true, v: (x) => pulsanteGC(x.numero + " · " + data(x.data_fattura), () => {
        dialogo.close();
        apriFatturaDelLotto(x.fattura_id);
      }, "small sec") },
    ], righe.slice(0, 15)));
    if (righe.length > 15) corpo.append(el("p", { class: "muted" }, "Mostrate le 15 righe XML più recenti."));
  }
  function sezioneMenuRicetta(r) {
    const area = el("div", { class: "row ricetta-azioni" });
    const spunta = el("input", { type: "checkbox" });
    const etichetta = el("label", {}, spunta, " Mostra nel Menu");
    const nota = el("span", { class: "muted", role: "status" });
    const apri = pulsanteGC("Apri nel Menu", async () => {
      await caricaProdotti();
      const p = prodotti.find((x) => String(x.id) === String(r.prodotto_id));
      if (p) apriProdotto(p);
    }, "sec small");
    area.append(etichetta, apri, nota);
    function aggiorna(daQromo = false) {
      etichetta.hidden = daQromo;
      spunta.checked = nelMenuRicetta(r);
      apri.hidden = !daQromo && !spunta.checked;
      nota.textContent = daQromo ? "Importata da Qromo" : spunta.checked &&
        (r.prezzo_banco == null && r.prezzo_tavolo == null) ? "Per la carta clienti serve il prezzo." : "";
    }
    aggiorna();
    if (r.prodotto_id) {
      spunta.disabled = true;
      leggiImportatiQromo().then((qromo) => {
        aggiorna(qromo.has(String(r.prodotto_id)));
        spunta.disabled = false;
      }, () => { nota.textContent = "Origine del prodotto non disponibile. Riapri la ricetta."; });
    }
    spunta.addEventListener("change", async () => {
      const richiesta = spunta.checked;
      spunta.disabled = true;
      let errore;
      try {
        ({ error: errore } = await db.rpc("menu_seleziona_ricetta", { p_ricetta: r.id, p_visibile: richiesta }));
      } catch (e) { errore = e; }
      try {
        const { data, error } = await db.from("ricette_elenco").select("*").eq("id", r.id).maybeSingle();
        if (error || !data) throw error || new Error("Ricetta non trovata.");
        Object.assign(r, data);
        aggiorna();
        if (nelMenuRicetta(r) === richiesta) nota.textContent = richiesta
          ? "Nel Menu. Verifica categoria e prezzi per la carta clienti." : "Tolto dal Menu.";
        else nota.textContent = errore?.message || "La modifica non risulta salvata.";
      } catch {
        spunta.checked = nelMenuRicetta(r);
        nota.textContent = "Impossibile verificare il salvataggio. Riapri la ricetta.";
      } finally {
        spunta.disabled = false;
      }
    });
    return area;
  }
  function apriRicetta(r) {
    mostra("v-ricetta"); avviso("");
    const consultazione = r.nascosta || r.catalogo?.consultazione;
    const t = $("rr-testa"); t.dataset.ricetta = r.id; t.replaceChildren(el("h1", {}, titoloRicetta(r)));
    if (!consultazione) {
      const azioni = el("div", { class: "row ricetta-azioni" }, pulsanteGC("Produci questa ricetta", () => produciRicetta(r)));
      if (ricettaModificabile(r)) azioni.append(pulsanteGC("Modifica ricetta", () => editorSchedaRicetta(r), "small sec"));
      t.append(azioni);
    }
    else t.append(el("p", { class: "muted" }, "Scheda di consultazione"));
    if (r.foto_url) t.append(el("img", { src: r.foto_url, alt: r.nome, style: "max-width:100%;width:320px;border-radius:12px;display:block;margin:.4rem 0" }));
    t.append(el("p", { class: "muted" }, [r.base_nome ? "Variante di " + r.base_nome + (r.extra_per === "pezzo" ? ": qui solo gli extra per pezzo" : "") : "", r.porzioni ? r.porzioni + " pezzi per dose" : "", r.peso_pezzo_g ? num(r.peso_pezzo_g) + " g a pezzo" : ""].filter(Boolean).join(" · ")));
    t.append(sezionePreparazioneRicetta(r));
    if (r.catalogo?.card && !r.nascosta) t.append(sezioneVariantiRicetta(r));
    if (r.catalogo?.padre) t.append(pulsanteGC("Torna alla ricetta principale", () => apriRicettaDaId(r.catalogo.padre), "small sec"));
    const allergeni = el("details",{class:"card"});
    allergeni.append(el("summary",{},el("b",{},"Allergeni degli ingredienti e delle basi")));
    if (!consultazione) t.append(allergeni);
    allergeni.addEventListener("toggle",() => {
      if (allergeni.open && !allergeni.dataset.letto) {
        allergeni.dataset.letto = "1";
        riscontroAllergeniRicetta(r,allergeni);
      }
    });
    if (r.base_id && !r.catalogo?.padre) t.append(pulsanteGC("Apri la base · " + (r.base_nome || "ricetta"), () => apriRicettaDaId(r.base_id), "small sec"));
    if (varianteSenzaBase(r)) t.append(el("p", { class: "msg" }, "Questa variante riporta il nome della base, ma manca il collegamento. Verifica gli ingredienti della scheda prima di registrare."));
    if (!consultazione && r.catalogo?.unita !== "l" && (!(Number(r.porzioni) > 0) || !(Number(r.peso_pezzo_g) > 0))) {
      t.append(el("p", { class: "muted" }, !(Number(r.porzioni) > 0)
        ? "Mancano i pezzi per dose. Per produrla, indica in Produzione quante dosi hai lavorato e quanto hai ottenuto."
        : "Peso del pezzo da completare. Puoi produrre in pezzi oppure indicare kg ottenuti e dosi lavorate."));
    }
    if (!consultazione && !r.semilavorato && (!r.catalogo || r.catalogo.ruolo === "vendibile")) {
      t.append(sezioneMenuRicetta(r));
    }
    const tb = $("rr-righe"); tb.replaceChildren();
    const h = el("tr"); ["Ingrediente", "Nome canonico", "Quantità"].forEach((x, i) => h.append(el("th", i === 2 ? { class: "n" } : {}, x))); tb.append(h);
    (r.righe || []).forEach((i) => {
      const tr = el("tr"), canonico = el("td", {}, i.nome || "Da associare");
      if (!consultazione && i.nome_nostro_id) {
        const fatture = pulsanteGC("Fatture", () => apriFattureIngrediente(i), "small sec");
        fatture.setAttribute("aria-label", "Fatture per " + i.nome);
        canonico.replaceChildren(el("div", { class: "ri-ingrediente-azioni" }, el("span", {}, i.nome), fatture));
      }
      tr.append(el("td", {}, i.testo), canonico, el("td", { class: "n" }, i.q === null ? "non scritta" : num(i.q) + " " + (i.u || "")));
      tb.append(tr);
    });
    if (!(r.righe || []).length && !r.catalogo?.testo_ingredienti) tb.append(el("caption", { class: "muted" }, r.base_nome ? "Nessun extra: è la ricetta base." : "Nessun ingrediente scritto."));
    if (consultazione) {
      (tb.closest("table") || tb).parentElement.querySelectorAll(".rr-extra").forEach((x) => x.remove());
      return;
    }
    db.from("ricette_ingredienti_scheda").select("*").eq("ricetta_id", r.id).then(({ data: sc }) => {
      if (t.dataset.ricetta !== String(r.id)) return;
      const per = new Map((sc || []).map((x) => [x.testo, x])); const righe = [...tb.querySelectorAll("tr")];
      righe[0].append(el("th", {}, "Scheda tecnica"));
      (r.righe || []).forEach((i, k) => {
        const x = per.get(i.testo), td = el("td", { class: "muted", style: "font-size:.85rem" });
        if (x && x.scheda_ingredienti) { td.append(x.scheda_ingredienti); if ((x.scheda_additivi || []).length) td.append(el("div", {}, "Additivi: " + x.scheda_additivi.join(", "))); if ((x.scheda_allergeni || []).length) td.append(el("div", {}, el("b", {}, "Allergeni: " + x.scheda_allergeni.join(", ")))); if (!x.scheda_confermata) td.append(el("div", { class: "tag giallo" }, "da confermare")); }
        else if (x && x.scheda_mancante) td.append(el("span", { class: "tag rosso" }, "Manca la scheda tecnica"));
        else td.append("—");
        if (righe[k + 1]) righe[k + 1].append(td);
      });
    });
    costiRicetta(r, tb);
  }
  // Costo, margine e valori nutrizionali di una ricetta (viste ricette_margini, ricette_ingredienti_costo, ricette_nutrizione: migrazioni 0250-0252).
  // Il costo non vale mai zero per ciò che manca: gli ingredienti senza nome nostro o senza prezzo restano fuori e la ricetta è «parziale».
  async function costiRicetta(r, tb) {
    const tabella = tb.closest("table") || tb;
    tabella.parentElement.querySelectorAll(".rr-extra").forEach((x) => x.remove());
    const box = el("div", { class: "rr-extra" }); tabella.after(box);
    box.append(el("p", { class: "muted" }, "Calcolo costi e valori nutrizionali…"));
    const [rm, rn, ri] = await Promise.all([
      db.from("ricette_margini").select("*").eq("ricetta_id", r.id).maybeSingle(),
      db.from("ricette_nutrizione").select("*").eq("ricetta_id", r.id).maybeSingle(),
      db.from("ricette_ingredienti_costo").select("testo,ordine,stato,costo,prezzo_confronto,unita_confronto,prezzo_del,fonte_prezzo,convertito,conversione_nota").eq("ricetta_id", r.id).order("ordine")]);
    box.replaceChildren();
    const kv = (k, v) => el("div", { class: "kv" }, el("span", {}, k), el("b", {}, v));
    const m = rm.data;
    if (rm.error) box.append(el("p", { class: "msg" }, "Costi non disponibili: " + rm.error.message));
    else if (m) {
      const c = el("div", { class: "card" }); c.append(el("h4", { style: "margin:0 0 .3rem" }, "Costo e margine"));
      c.append(el("span", { class: "tag " + (m.completo ? "fatto" : "giallo") }, m.completo ? "costo completo" : "costo parziale: " + m.ingredienti_valorizzati + " ingredienti su " + m.ingredienti_totali));
      c.append(kv("Costo per dose", m.costo_dose === null ? "—" : euro(m.costo_dose)), kv("Costo per pezzo", m.costo_pezzo === null ? "—" : euro(m.costo_pezzo)),
        kv("Prezzo al banco", m.prezzo_banco === null ? "non indicato" : euro(m.prezzo_banco)),
        kv("Margine", m.margine_pct === null ? "—" : euro(m.margine_eur) + " · " + String(m.margine_pct).replace(".", ",") + "%"));
      const manca = [];
      if (m.senza_nome_nostro) manca.push(m.senza_nome_nostro + " senza nome nostro");
      if (m.senza_prezzo) manca.push(m.senza_prezzo + " senza prezzo di acquisto");
      if (m.non_valorizzabili) manca.push(m.non_valorizzabili + " con unità non confrontabile o «q.b.»");
      if (m.bagna_non_conteggiata) manca.push("la bagna (g per pezzo) non è conteggiata");
      if (m.pezzi_per_dose === null) manca.push("mancano i pezzi per dose");
      if (!m.completo) c.append(el("p", { class: "msg" }, "Il costo non conta: " + (manca.join(", ") || "alcuni dati") + ". Il margine è sovrastimato. Per completarlo: dare un «nome nostro» agli ingredienti e farli comparire in una fattura."));
      c.append(el("p", { class: "muted" }, "Il margine non è l'utile netto: contano solo le materie prime, dall'ultimo prezzo di acquisto."));
      const nAcqua = (ri.data || []).filter((x) => x.fonte_prezzo === "senza costo").length;
      if (nAcqua) c.append(el("p", { class: "msg info" }, nAcqua + (nAcqua === 1 ? " ingrediente è acqua di rubinetto" : " ingredienti sono acqua di rubinetto") + ": costo zero."));
      const nDaControllare = (ri.data || []).filter((x) => x.stato === "quantità da controllare").length;
      if (nDaControllare) c.append(el("p", { class: "msg" }, nDaControllare + (nDaControllare === 1 ? " quantità sembra sbagliata" : " quantità sembrano sbagliate") + " (oltre 30 kg o litri): il costo non conta finché non viene corretta."));
      const mancanti = (ri.data || []).filter((x) => !String(x.stato).startsWith("ok"));
      const nListino = (ri.data || []).filter((x) => x.stato === "ok da listino").length;
      if (nListino) c.append(el("p", { class: "msg info" }, nListino + (nListino === 1 ? " ingrediente usa" : " ingredienti usano") + " un prezzo di listino (indicativo) perché manca quello di fattura."));
      const nConv = (ri.data || []).filter((x) => x.convertito).length;
      if (nConv) c.append(el("p", { class: "msg info" }, nConv + (nConv === 1 ? " ingrediente è convertito" : " ingredienti sono convertiti") + " da grammi a pezzi o litri con un peso medio da confermare (per esempio un uovo = 55 g)."));
      if (mancanti.length) {
        const det = el("details", {}, el("summary", {}, "Cosa manca ingrediente per ingrediente (" + mancanti.length + ")"));
        mancanti.forEach((x) => det.append(el("div", { class: "kv" }, el("span", {}, x.testo), el("b", {}, x.stato))));
        c.append(det);
      }
      const ok = (ri.data || []).filter((x) => String(x.stato).startsWith("ok"));
      if (ok.length) {
        const det = el("details", {}, el("summary", {}, "Ingredienti valorizzati (" + ok.length + ")"));
        ok.forEach((x) => det.append(el("div", { class: "kv" }, el("span", {}, x.testo + " · " + euro(x.prezzo_confronto) + " " + String(x.unita_confronto || "").replace("€", "") + (x.prezzo_del ? " del " + data(x.prezzo_del) : "") + (x.fonte_prezzo === "listino" ? " · da listino" : "")), el("b", {}, euro(x.costo)))));
        c.append(det);
      }
      box.append(c);
    }
    const n = rn.data;
    if (rn.error) box.append(el("p", { class: "msg" }, "Valori nutrizionali non disponibili: " + rn.error.message));
    if (n && n.peso_totale_g) {
      const c = el("div", { class: "card" }); c.append(el("h4", { style: "margin:0 0 .3rem" }, "Stima nutrizionale della ricetta"));
      const cop = Number(n.copertura_pct);
      const pesoIncompleto = n.righe_pesate < n.righe_totali;
      c.append(el("span", { class: "tag info" }, "Copertura delle quantità in grammi: " + cop + "%"));
      if (pesoIncompleto) c.append(el("p", { class: "msg" }, "Peso da verificare per " + (n.righe_totali - n.righe_pesate) + " ingredienti."));
      const f1 = (v) => (v === null || v === undefined ? "—" : String(v).replace(".", ","));
      if (n.kcal_100g === null) c.append(el("p", { class: "muted" }, "Nessun ingrediente ha un valore nutrizionale: non si può calcolare."));
      else {
        c.append(el("p", { class: "muted" }, cop < 100 || pesoIncompleto ? "Per 100 g dei soli ingredienti con dati disponibili." : "Per 100 g di ingredienti prima della preparazione."));
        c.append(kv("Energia", n.kcal_100g + " kcal"), kv("Grassi", f1(n.grassi_100g) + " g (di cui saturi " + f1(n.saturi_100g) + " g)"),
          kv("Carboidrati", f1(n.carboidrati_100g) + " g (di cui zuccheri " + f1(n.zuccheri_100g) + " g)"), kv("Fibre", f1(n.fibre_100g) + " g"),
          kv("Proteine", f1(n.proteine_100g) + " g"), kv("Sale", f1(n.sale_100g) + " g"));
        if (n.kcal_pezzo !== null && cop >= 100 && !pesoIncompleto) c.append(kv("Energia per pezzo", n.kcal_pezzo + " kcal"));
        else if (n.e_variante) c.append(el("p", { class: "muted" }, "Variante: i valori per pezzo richiedono anche la base."));
        if (cop < 100) c.append(el("p", { class: "msg" }, "Solo il " + cop + "% del peso ha un valore nutrizionale: i numeri sono parziali. Gli ingredienti non coperti non contano."));
      }
      c.append(el("p", { class: "muted" }, "Per un’etichetta definitiva verifica le schede delle referenze usate e il peso del prodotto finito."));
      box.append(c);
    }
    if (n && !n.peso_totale_g) box.append(el("p", { class: "muted" }, "Stima nutrizionale sospesa. Servono ingredienti con quantità in grammi o chilogrammi."));
  }
  $("ri-variante-chiudi").addEventListener("click", () => $("ri-variante").close());
  $("ri-cerca").addEventListener("input", disegnaRicette); $("ri-filtro").addEventListener("change", disegnaRicette);

