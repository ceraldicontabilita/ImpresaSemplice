  // ── Corrispettivi e righe acquisti (sola lettura) ──
  async function caricaCorrispettivi() {
    const box = $("cor-box"); box.textContent = "Carico…";
    const r = await db.from("corrispettivi").select("data,progressivo,dispositivo,venduto,imposta,pagato_contanti,pagato_elettronico,non_riscosso,resi,annulli").gte("data", "2026-01-01").order("data", { ascending: false }).limit(400);
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    const somma = (k) => righe.reduce((t, x) => t + Number(x[k] || 0), 0);
    box.append(cifreGC([["Venduto dal 2026", soldi(somma("venduto"))], ["IVA", soldi(somma("imposta"))], ["Contanti", soldi(somma("pagato_contanti"))], ["Elettronico", soldi(somma("pagato_elettronico"))]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessuna chiusura dal 2026.")); return; }
    box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data), forte: true },
      { t: "N.", v: (x) => x.progressivo ?? "–" },
      { t: "Cassa", v: (x) => x.dispositivo || "" },
      { t: "Venduto", n: true, v: (x) => soldi(x.venduto) },
      { t: "IVA", n: true, v: (x) => soldi(x.imposta) },
      { t: "Contanti", n: true, v: (x) => soldi(x.pagato_contanti) },
      { t: "Elettronico", n: true, v: (x) => soldi(x.pagato_elettronico) },
    ], righe));
  }
  let raRichiesta = 0, raTimer;
  const RA_PAGINA = 100;
  // Andamento prezzi (titolare, 10/12/2026): righe di tutte le fatture ricevute, anche quelle dell'archivio storico.
  function caricaRigheAcquisti() {
    const anno = $("ra-anno");
    if (anno.options.length < 2) for (let a = 2026; a >= 2019; a--) anno.append(el("option", { value: String(a) }, String(a)));
    const forn = $("ra-forn"); const daFatt = ricorda("ra_fornitore"); if (daFatt) { ricorda("ra_fornitore", ""); forn.value = daFatt; }
    const rilancia = () => { raRichiesta++; clearTimeout(raTimer); $("ra-box").textContent = "Cerco…"; raTimer = setTimeout(() => caricaPaginaAcquisti(0), 250); };
    $("ra-cerca").oninput = rilancia; forn.oninput = rilancia; anno.onchange = rilancia;
    $("ra-dettaglio").replaceChildren();
    clearTimeout(raTimer);
    return caricaPaginaAcquisti(0);
  }
  async function caricaPaginaAcquisti(inizio) {
    const richiesta = ++raRichiesta;
    const box = $("ra-box"); box.textContent = "Carico…";
    const testo = $("ra-cerca").value.trim(), forn = $("ra-forn").value.trim(), anno = $("ra-anno").value;
    const esc = (v) => v.replace(/[\\%_,()]/g, "\\$&");
    let query = db.from("prezzi_acquisto_righe").select("*").eq("nota_credito", false);
    if (testo) query = query.ilike("descrizione", "%" + esc(testo) + "%");
    if (forn) query = /^\d{6,}$/.test(forn) ? query.eq("piva_fornitore", forn) : query.ilike("fornitore", "%" + esc(forn) + "%");
    if (anno) query = query.gte("data", anno + "-01-01").lte("data", anno + "-12-31");
    const r = await query.order("data", { ascending: false }).range(inizio, inizio + RA_PAGINA);
    if (richiesta !== raRichiesta) return;
    if (r.error) { box.textContent = "Lettura non riuscita: " + r.error.message; return; }
    const righe = r.data || [], sel = righe.slice(0, RA_PAGINA);
    box.replaceChildren();
    if (inizio || righe.length > RA_PAGINA) {
      const nav = el("div", { class: "row" });
      if (inizio) nav.append(pulsanteGC("Precedenti", () => caricaPaginaAcquisti(inizio - RA_PAGINA), "small sec"));
      if (sel.length) nav.append(el("span", {}, "Righe " + (inizio + 1) + "–" + (inizio + sel.length)));
      if (righe.length > RA_PAGINA) nav.append(pulsanteGC("Successive", () => caricaPaginaAcquisti(inizio + RA_PAGINA), "small sec"));
      box.append(nav);
    }
    if (!sel.length) { box.append(el("p", { class: "muted" }, "Nessuna riga con questa ricerca.")); return; }
    box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) },
      { t: "Fornitore", v: (x) => x.fornitore || "", forte: true },
      { t: "Descrizione", v: (x) => x.descrizione },
      { t: "Quantità", n: true, v: (x) => (x.quantita ?? "") + (x.unita_misura ? " " + x.unita_misura : "") },
      { t: "Prezzo", n: true, v: (x) => x.prezzo_unitario === null || x.prezzo_unitario === undefined ? "" : soldi(x.prezzo_unitario) },
      { t: "Totale", n: true, v: (x) => soldi(x.prezzo_totale) },
      { t: "Fonte", v: (x) => x.fonte === "storico" ? etichettaGC("archivio", "neutro") : "" },
    ], sel, { clic: apriAndamentoPrezzo }));
  }
  // Andamento nel tempo dello stesso prodotto: stesso nome nostro (tutti i fornitori) oppure stessa descrizione dello stesso fornitore.
  async function apriAndamentoPrezzo(x) {
    const box = $("ra-dettaglio"); box.replaceChildren(el("p", { class: "muted" }, "Carico l'andamento…"));
    let q = db.from("prezzi_acquisto_righe").select("*").eq("nota_credito", false).not("costo_netto", "is", null);
    q = x.nome_nostro_id ? q.eq("nome_nostro_id", x.nome_nostro_id) : q.eq("chiave", x.chiave).eq("piva_fornitore", x.piva_fornitore);
    const r = await tutteLePagine(() => q.order("data", { ascending: true }).order("numero"));
    if (r.error) { box.replaceChildren(el("p", { class: "msg" }, "Lettura non riuscita: " + r.error.message)); return; }
    const p = (r.data || []).filter((y) => Number(y.costo_netto) > 0);
    const card = el("div", { class: "card" });
    card.append(el("h2", { style: "margin-top:0" }, "Andamento prezzo: " + (x.nome_nostro || x.descrizione)));
    card.append(el("p", { class: "muted" }, x.nome_nostro_id ? "Stesso prodotto da tutti i fornitori (prezzo netto per unità)." : "Stessa descrizione dello stesso fornitore (prezzo netto per unità)."));
    if (p.length < 2) { card.append(el("p", {}, p.length ? "Una sola fattura: non c'è ancora un andamento." : "Nessun prezzo leggibile.")); card.append(pulsanteGC("Chiudi", () => box.replaceChildren(), "small sec")); box.replaceChildren(card); return; }
    const v = p.map((y) => Number(y.costo_netto)), prima = v[0], ultima = v[v.length - 1], mn = Math.min(...v), mx = Math.max(...v);
    const var_ = ((ultima - prima) / prima) * 100;
    card.append(cifreGC([["Primo prezzo " + data(p[0].data), soldi(prima)], ["Ultimo prezzo " + data(p[p.length - 1].data), soldi(ultima)], ["Variazione", (var_ > 0 ? "+" : "") + var_.toFixed(1).replace(".", ",") + " %"], ["Minimo / massimo", soldi(mn) + " / " + soldi(mx)]]));
    const W = 600, H = 140, pad = 8, t0 = new Date(p[0].data).getTime(), t1 = new Date(p[p.length - 1].data).getTime() || t0 + 1;
    const X = (d) => pad + ((new Date(d).getTime() - t0) / Math.max(1, t1 - t0)) * (W - 2 * pad), ord = v.slice().sort((a, b) => a - b), lo = ord[Math.floor(ord.length * 0.05)], hi = ord[Math.min(ord.length - 1, Math.ceil(ord.length * 0.95) - 1)], mrg = (hi - lo) * 0.1 || hi * 0.1 || 1, g0 = Math.max(mn, lo - mrg), g1 = Math.min(mx, hi + mrg), cl = (c) => Math.min(g1, Math.max(g0, c)), Y = (c) => H - pad - ((cl(c) - g0) / Math.max(1e-9, g1 - g0)) * (H - 2 * pad);
    const ns = "http://www.w3.org/2000/svg", svg = document.createElementNS(ns, "svg");
    svg.setAttribute("viewBox", "0 0 " + W + " " + H); svg.setAttribute("role", "img"); svg.setAttribute("aria-label", "Andamento del prezzo nel tempo"); svg.style.cssText = "width:100%;height:auto;max-height:180px";
    const pl = document.createElementNS(ns, "polyline"); pl.setAttribute("fill", "none"); pl.setAttribute("stroke", "currentColor"); pl.setAttribute("stroke-width", "2"); pl.setAttribute("points", p.map((y) => X(y.data).toFixed(1) + "," + Y(Number(y.costo_netto)).toFixed(1)).join(" ")); svg.append(pl);
    p.forEach((y) => { const c = document.createElementNS(ns, "circle"); c.setAttribute("cx", X(y.data).toFixed(1)); c.setAttribute("cy", Y(Number(y.costo_netto)).toFixed(1)); const fuori = Number(y.costo_netto) < g0 || Number(y.costo_netto) > g1; c.setAttribute("r", fuori ? "4" : "3"); c.setAttribute("fill", fuori ? "none" : "currentColor"); if (fuori) { c.setAttribute("stroke", "#b3261e"); c.setAttribute("stroke-width", "2"); } svg.append(c); });
    card.append(svg);
    if (mn < g0 || mx > g1) card.append(el("p", { class: "muted" }, "I cerchi rossi sono prezzi molto diversi dagli altri (di solito un'altra unità di misura, es. confezione al posto di kg): il grafico li tiene al bordo."));
    card.append(tabellaGC([
      { t: "Data", v: (y) => data(y.data) },
      { t: "Fornitore", v: (y) => y.fornitore || "", forte: true },
      { t: "Quantità", n: true, v: (y) => (y.quantita ?? "") + (y.unita_misura ? " " + y.unita_misura : "") },
      { t: "Prezzo netto", n: true, v: (y) => soldi(y.costo_netto) },
      { t: "Fattura", v: (y) => y.numero || "" },
    ], p.slice().reverse().slice(0, 200)));
    card.append(pulsanteGC("Chiudi", () => box.replaceChildren(), "small sec"));
    box.replaceChildren(card); card.scrollIntoView({ block: "nearest" });
  }
