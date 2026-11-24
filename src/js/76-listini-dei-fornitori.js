  // ── Listini dei fornitori (sola lettura): vista listini_elenco, migrazioni 0253-0260. Prezzi indicativi, non pagati. ──
  let liTutti = [], liNomi = [];
  const prezzoListino = (v) => v === null || v === undefined ? "—" : Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 4 }) + " €";
  // Costi dei prodotti acquistati e rivenduti (vista prodotti_acquistati_costi, migrazioni 0277, 0287, 0291)
  let caTutti = [];
  async function caricaCostiAcquistati() {
    const box = $("ca-box"); box.textContent = "Carico…";
    const r = await db.from("prodotti_acquistati_costi").select("*").order("nome_nostro").limit(500);
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    caTutti = r.data || [];
    if (!$("ca-cerca").dataset.legato) { $("ca-cerca").dataset.legato = "1"; $("ca-cerca").addEventListener("input", disegnaCostiAcquistati); $("ca-filtro").addEventListener("change", disegnaCostiAcquistati); }
    disegnaCostiAcquistati();
  }
  function disegnaCostiAcquistati() {
    const box = $("ca-box"); box.textContent = "";
    const q = norm2($("ca-cerca").value.trim()), fl = $("ca-filtro").value;
    const vis = caTutti.filter((x) => (!q || norm2(x.nome_nostro + " " + (x.prodotto || "")).includes(q)) && (fl === "tutti" || (fl === "banco" ? x.collegato_al_banco : x.prezzo_da_controllare)));
    const conPrezzo = caTutti.filter((x) => x.costo_pezzo !== null && !x.prezzo_da_controllare);
    box.append(cifreGC([["Prodotti acquistati", String(caTutti.length)], ["Con costo a pezzo", String(conPrezzo.length)], ["Collegati al banco", String(caTutti.filter((x) => x.collegato_al_banco).length)], ["Prezzo da controllare", String(caTutti.filter((x) => x.prezzo_da_controllare).length)]]));
    if (!vis.length) { box.append(el("p", { class: "muted" }, "Nessun prodotto con questa scelta.")); return; }
    const e2 = (v) => v === null || v === undefined ? "" : new Intl.NumberFormat("it-IT", { style: "currency", currency: "EUR", minimumFractionDigits: 2, maximumFractionDigits: 3 }).format(Number(v));
    box.append(tabellaGC([
      { t: "Prodotto acquistato", forte: true, v: (x) => x.nome_nostro },
      { t: "Peso pezzo", n: true, v: (x) => x.grammi_pezzo ? prNum(x.grammi_pezzo) + " g" : "" },
      { t: "Prezzo al kg", n: true, v: (x) => x.prezzo_kg === null ? "" : e2(x.prezzo_kg) + (x.prezzo_da_controllare ? " ⚠" : "") },
      { t: "Costo a pezzo", n: true, v: (x) => x.prezzo_da_controllare ? "da controllare" : (x.costo_pezzo === null ? "nessun prezzo" : e2(x.costo_pezzo)) },
      { t: "Prodotto del banco", v: (x) => x.prodotto || "" },
      { t: "Prezzo banco", n: true, v: (x) => e2(x.prezzo_banco) },
      { t: "Margine", n: true, v: (x) => x.margine_pct === null || x.prezzo_da_controllare ? "" : e2(x.margine_eur) + " (" + prNum(x.margine_pct) + "%)" },
      { t: "Prezzo del", v: (x) => x.prezzo_del ? data(x.prezzo_del) : "" },
    ], vis));
  }
  async function caricaListini() {
    const box = $("li-box"); box.textContent = "Carico…";
    const r = await tutteLePagine(() => db.from("listini_elenco").select("id,fornitore,fornitore_key,partita_iva,data_listino,codice,descrizione,prezzo,unita_ordine,categoria,sottocategoria,iva_pct,nome_nostro_id,nome_nostro,nome_nostro_stato,prezzo_base,unita_base,base_nota").order("descrizione").order("id"));
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    liTutti = r.data || [];
    if (!liNomi.length) { const nn = await db.from("nomi_nostri").select("id,nome").order("nome"); liNomi = nn.data || []; }
    const fs = $("li-forn"), prima = fs.value; fs.replaceChildren(el("option", { value: "" }, "Tutti i fornitori"));
    const per = new Map(); liTutti.forEach((x) => per.set(x.fornitore_key, { n: x.fornitore, c: ((per.get(x.fornitore_key) || {}).c || 0) + 1 }));
    [...per.entries()].sort((a, b) => a[1].n.localeCompare(b[1].n)).forEach(([k, v]) => fs.append(el("option", { value: k }, v.n + " (" + v.c + ")")));
    if ([...fs.options].some((o) => o.value === prima)) fs.value = prima;
    const cs = $("li-cat"), primaC = cs.value; cs.replaceChildren(el("option", { value: "" }, "Tutte le categorie"));
    [...new Set(liTutti.map((x) => x.categoria).filter(Boolean))].sort().forEach((c) => cs.append(el("option", { value: c }, c)));
    if ([...cs.options].some((o) => o.value === primaC)) cs.value = primaC;
    if (!$("li-cerca").dataset.legato) {
      $("li-cerca").dataset.legato = "1";
      $("li-cerca").addEventListener("input", disegnaListini); fs.addEventListener("change", disegnaListini); cs.addEventListener("change", disegnaListini); $("li-conf").addEventListener("change", disegnaListini); $("li-nn").addEventListener("change", disegnaListini);
    }
    disegnaListini();
  }
  function disegnaListini() {
    const box = $("li-box"); box.textContent = "";
    const q = $("li-cerca").value.trim().toLowerCase(), fk = $("li-forn").value, cat = $("li-cat").value, conf = $("li-conf").checked, nnf = $("li-nn").value;
    const base = liTutti.filter((x) => (!cat || x.categoria === cat) && (!nnf || (nnf === "coll" ? x.nome_nostro_id : nnf === "prop" ? x.nome_nostro_stato === "proposto" : !x.nome_nostro_id)) && (!q || (String(x.descrizione || "") + " " + String(x.codice || "")).toLowerCase().includes(q)));
    if (conf) {
      // Confronto: stesso codice del catalogo in più listini. Il confronto vale solo se l'unità d'ordine è la stessa.
      const gr = new Map(); base.forEach((x) => { if (x.codice) { if (!gr.has(x.codice)) gr.set(x.codice, []); gr.get(x.codice).push(x); } });
      const gruppi = [...gr.values()].filter((g) => new Set(g.map((x) => x.fornitore_key)).size > 1 && (!fk || g.some((x) => x.fornitore_key === fk)))
        .map((g) => { const pr = g.map((x) => Number(x.prezzo)).filter((v) => v > 0); const min = Math.min(...pr), max = Math.max(...pr); return { g, min, max, spread: min > 0 ? (max - min) / min : 0, stessaUnita: new Set(g.map((x) => x.unita_ordine || "")).size === 1 }; })
        .sort((a, b) => b.spread - a.spread);
      if (!gruppi.length) { box.append(el("p", { class: "muted" }, "Nessun prodotto presente in più listini con questa ricerca.")); return; }
      box.append(el("p", { class: "muted" }, gruppi.length + " prodotti presenti in più listini, dal più diverso al più simile. Se le unità d'ordine non coincidono il confronto non è attendibile."));
      gruppi.slice(0, 80).forEach(({ g, min, max, spread, stessaUnita }) => {
        const c = el("div", { class: "card" });
        c.append(el("b", {}, g[0].descrizione), el("div", { class: "muted" }, g[0].codice + (stessaUnita ? "" : " · unità d'ordine diverse")));
        if (stessaUnita) c.append(el("span", { class: "tag " + (spread > 0.15 ? "giallo" : "info") }, "differenza " + Math.round(spread * 100) + "% tra il più basso e il più alto"));
        else c.append(el("span", { class: "tag giallo" }, "confronto non attendibile"));
        [...g].sort((a, b) => Number(a.prezzo) - Number(b.prezzo)).forEach((x) => {
          const piuBasso = stessaUnita && Number(x.prezzo) === min && max > min;
          c.append(el("div", { class: "kv" }, el("span", {}, x.fornitore + (x.unita_ordine ? " · " + x.unita_ordine : "")), el("b", {}, prezzoListino(x.prezzo) + (piuBasso ? " ✓ più basso" : ""))));
        });
        box.append(c);
      });
      if (gruppi.length > 80) box.append(el("p", { class: "muted" }, "Mostrati 80 prodotti su " + gruppi.length + ": restringi la ricerca."));
      return;
    }
    const sel = base.filter((x) => !fk || x.fornitore_key === fk);
    if (!sel.length) { box.append(el("p", { class: "muted" }, "Nessuna riga con questa scelta.")); return; }
    // Prezzo migliore: il più basso tra i fornitori dello stesso prodotto (stesso codice del catalogo e stessa unità d'ordine),
    // calcolato su tutti i listini e non solo sulle righe filtrate. Si segna solo se i fornitori sono almeno due e i prezzi diversi.
    const chiaveConfronto = (x) => x.codice ? x.codice + "|" + (x.unita_ordine || "") : null;
    const perProdotto = new Map();
    liTutti.forEach((x) => { const k = chiaveConfronto(x), v = Number(x.prezzo); if (!k || !(v > 0)) return;
      const g = perProdotto.get(k) || { min: v, max: v, forn: new Set() }; g.min = Math.min(g.min, v); g.max = Math.max(g.max, v); g.forn.add(x.fornitore_key); perProdotto.set(k, g); });
    const migliore = new Map(); perProdotto.forEach((g, k) => { if (g.forn.size > 1 && g.max > g.min) migliore.set(k, g.min); });
    if (migliore.size) box.append(el("p", { class: "muted" }, el("b", { class: "prezzo-migliore" }, "In verde"), " il prezzo più basso tra i fornitori dello stesso prodotto (stesso codice e stessa unità d'ordine)."));
    box.append(el("p", { class: "muted" }, sel.length + " righe" + (sel.length > 150 ? ": mostrate le prime 150, restringi la ricerca." : ".")));
    box.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => { const t = el("span", {}, x.descrizione);
        if (x.categoria) t.append(etichettaGC(x.categoria, "neutro"));
        if (x.nome_nostro_id) t.append(etichettaGC("→ " + x.nome_nostro + (x.nome_nostro_stato === "confermato" ? "" : " (da confermare)"), x.nome_nostro_stato === "confermato" ? "fatto" : "giallo"));
        return t; } },
      { t: "Fornitore", v: (x) => x.fornitore },
      { t: "Codice", v: (x) => x.codice || "" },
      { t: "Ordine", v: (x) => [x.unita_ordine ? "ordine " + x.unita_ordine : "", x.iva_pct ? "IVA " + x.iva_pct + "%" : ""].filter(Boolean).join(" · ") },
      { t: "Listino", v: (x) => x.data_listino ? data(x.data_listino) : "2026" },
      { t: "Prezzo", n: true, v: (x) => { const m = migliore.get(chiaveConfronto(x));
        return m !== undefined && Number(x.prezzo) === m ? el("b", { class: "prezzo-migliore", title: "Prezzo più basso tra i fornitori di questo prodotto" }, prezzoListino(x.prezzo)) : el("b", {}, prezzoListino(x.prezzo)); } },
    ], sel.slice(0, 150), { dettaglio: (x, det) => dettaglioListino(x, det) }));
  }
  // Dettaglio di una riga: collegamento al nome nostro (proposta o scelta del titolare) e prezzo base per unità (kg, l, pz) usato dalle ricette.
  function dettaglioListino(x, det) {
    det.replaceChildren();
    if (x.prezzo_base !== null && x.prezzo_base !== undefined) det.append(el("p", { class: "msg info" }, "Prezzo base: " + prezzoListino(x.prezzo_base) + " per " + (x.unita_base === "pz" ? "pezzo" : x.unita_base) + (x.base_nota ? " (" + x.base_nota + ")" : "") + ". Le ricette lo usano solo se manca il prezzo di fattura, e lo segnano «da listino»."));
    else if (x.nome_nostro_id) det.append(el("p", { class: "msg" }, "Collegata, ma senza prezzo base: le ricette non possono usarla. " + (x.base_nota || "")));
    const sel = el("select", { "aria-label": "Nome nostro" }, el("option", { value: "" }, "— scegli il nome nostro —"));
    liNomi.forEach((n) => sel.append(el("option", { value: n.id }, n.nome))); if (x.nome_nostro_id) sel.value = x.nome_nostro_id;
    const pb = el("input", { type: "text", inputmode: "decimal", placeholder: "Prezzo per kg, l o pezzo (facoltativo)", "aria-label": "Prezzo base", autocomplete: "off" });
    const un = el("select", { "aria-label": "Unità del prezzo base" }, el("option", { value: "" }, "unità"), el("option", { value: "kg" }, "€/kg"), el("option", { value: "l" }, "€/l"), el("option", { value: "pz" }, "€/pezzo"));
    if (x.unita_base) un.value = x.unita_base;
    const salva = async (nome, stato) => {
      const v = pb.value.trim() === "" ? null : Number(pb.value.replace(",", "."));
      if (v !== null && (Number.isNaN(v) || !un.value)) { avviso("Scrivi un numero e scegli l'unità del prezzo base."); return; }
      const { error } = await db.rpc("listino_collega", { p_riga: x.id, p_nome: nome, p_stato: stato, p_prezzo_base: v, p_unita_base: v === null ? null : un.value });
      if (error) { avviso("Non salvato: " + error.message); return; }
      avviso("Collegamento salvato.", true); await caricaListini();
    };
    const b1 = el("button", { type: "button", class: "small" }, x.nome_nostro_id && x.nome_nostro_stato === "proposto" ? "Conferma il collegamento" : "Collega");
    b1.addEventListener("click", () => { if (!sel.value) { avviso("Scegli il nome nostro."); return; } salva(sel.value, "confermato"); });
    const r = el("div", { class: "row" }, sel, pb, un); b1.style.margin = ".6rem .5rem 0 0"; det.append(r, b1);
    if (x.nome_nostro_id) { const b2 = el("button", { type: "button", class: "small sec" }, "Togli il collegamento"); b2.style.marginTop = ".6rem"; b2.addEventListener("click", () => salva(null, "confermato")); det.append(b2); }
  }

