  // ── Ordini ai fornitori sul database di ImpresaSemplice: catalogo dalle fatture, carrello, invio, lavagna, confronto prezzi ──
  let orTab = "ordina", orForn = [], orFornTutti = new Map(), orArt = [], orCarrello = [], orRichieste = [], orInviati = [], orConfrontoAll = [];
  const orEuro = (n) => euro(Number(n));
  const orMetricheOrdine = [["prezzo_per_pezzo","€/pezzo"],["prezzo_per_kg","€/kg"],["prezzo_per_litro","€/litro"]];
  const orMetrichePrezzo = [...orMetricheOrdine,["prezzo_per_collo","€/collo"],["prezzo_per_cartone","€/cartone"],["prezzo_per_confezione","€/confezione"]];
  function differenzaPrezzo(x, campo, righe) {
    if (x[campo] == null) return null;
    const concorrenti = righe.filter(y => y.soggetto_id !== x.soggetto_id && Number(y[campo]) > 0);
    if (!concorrenti.length) return null;
    const migliore = concorrenti.reduce((a, b) => Number(a[campo]) <= Number(b[campo]) ? a : b);
    const minimo = Number(migliore[campo]);
    const delta = Number(x[campo]) - minimo;
    if (!Number.isFinite(delta) || delta <= 0.00005) return null;
    return { euro: delta, percento: delta / minimo * 100, campo, minimo, migliore };
  }
  function bloccoOrdinePrezzo(x, righe = orConfrontoAll) {
    const corrente = righe.find(y => y.soggetto_id === x.soggetto_id && y.chiave === x.chiave);
    if (!corrente || !corrente.nome_nostro_id) return null;
    const gruppo = righe.filter(y => y.nome_nostro_id === corrente.nome_nostro_id &&
      orForn.some(f => f.soggetto_id === y.soggetto_id));
    for (const [campo, unita] of orMetricheOrdine) {
      const diff = differenzaPrezzo(corrente, campo, gruppo);
      if (diff) return { ...diff, unita, prodotto: corrente.prodotto };
    }
    return null;
  }
  function testoBloccoPrezzo(d) {
    return d ? "Costa " + orEuro(d.euro) + " in più (" + d.percento.toFixed(2).replace(".", ",") + "%). Ordine bloccato." : "";
  }
  function sceltaFornitoreConveniente(d) {
    const x = d.migliore;
    const fornitore = (orFornTutti.get(x.soggetto_id) || {}).denominazione || x.fornitore;
    const umConfronto = d.unita.replace("€", "");
    const umAcquisto = x.unita_acquisto || "unità";
    const dettagli = el("details", { class: "card", style: "grid-column:1/-1;margin:.25rem 0" });
    dettagli.append(el("summary", {},
      el("b", {}, "Più conveniente: " + fornitore + " · " + orEuro(d.minimo) + " " + umConfronto)));
    dettagli.append(el("p", { class: "msg avv" }, testoBloccoPrezzo(d)));
    dettagli.append(el("p", {}, el("b", {}, x.articolo_fornitore), el("br"),
      orEuro(x.prezzo_acquisto) + " / " + umAcquisto + " · Fattura " + x.fattura + " del " + data(x.data_fattura)));
    dettagli.append(el("p", { class: "muted" }, "Controlla articolo e confezione. Inserisci la quantità nell’unità di acquisto di questo fornitore."));
    const q = el("input", { type: "text", inputmode: "decimal", value: "1",
      "aria-label": "Quantità in " + umAcquisto, style: "width:80px;min-height:40px" });
    const azione = el("button", { type: "button", class: "btn small" }, "Aggiungi da " + fornitore);
    const stato = el("p", { class: "muted", role: "status" });
    azione.addEventListener("click", async () => {
      const n = Number(q.value.replace(",", "."));
      if (!Number.isFinite(n) || n <= 0) { stato.textContent = "Inserisci una quantità maggiore di zero."; q.focus(); return; }
      const blocco = bloccoOrdinePrezzo(x);
      if (blocco) { stato.textContent = testoBloccoPrezzo(blocco) + " Controlla il comparatore per le altre unità."; return; }
      azione.disabled = true; stato.textContent = "";
      try {
        const { error } = await db.rpc("ordini_carrello_aggiungi", { p_soggetto: x.soggetto_id, p_chiave: x.chiave,
          p_descrizione: x.articolo_fornitore, p_unita: x.unita_acquisto, p_quantita: n, p_prezzo: x.prezzo_acquisto, p_nota: null });
        if (error) { stato.textContent = error.message; return; }
        stato.textContent = "Aggiunto al carrello.";
        const r = await db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id");
        if (!r.error) { orCarrello = r.data || []; disegnaCarrelloOrdini(); }
      } catch {
        stato.textContent = "Verifica il carrello prima di riprovare.";
      } finally { azione.disabled = false; }
    });
    dettagli.append(el("div", { class: "row" }, q, el("span", {}, umAcquisto), azione), stato);
    return dettagli;
  }
  const orGiorni = (d) => Math.floor((Date.now() - new Date(d + "T12:00:00").getTime()) / 86400000);
  async function caricaOrdini(tab) {
    avviso(""); if (tab) orTab = tab;
    const [fo, ca, rq, iv, pc] = await Promise.all([
      tutteLePagine(() => db.from("fornitori_scheda").select("soggetto_id,denominazione,lotti_stato,escluso_magazzino,cessato,ultima_fattura,email,email_ordini,agente_email,telefono,agente_telefono,agente_nome").order("denominazione").order("soggetto_id")),
      db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id"),
      db.from("ordini_richieste").select("*").order("id", { ascending: false }).limit(300),
      db.from("ordini").select("*,righe:ordini_righe(descrizione,quantita,unita,prezzo_unitario)").order("id", { ascending: false }).limit(100),
      tutteLePagine(() => db.from("confronto_prezzi_fornitori").select("soggetto_id,nome_nostro_id,chiave,prodotto,fornitore,articolo_fornitore,unita_acquisto,prezzo_acquisto,fattura,data_fattura,prezzo_per_pezzo,prezzo_per_kg,prezzo_per_litro,prezzo_per_collo,prezzo_per_cartone,prezzo_per_confezione").order("prodotto").order("soggetto_id").order("chiave")),
    ]);
    const errore = fo.error || ca.error || rq.error || iv.error || pc.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    orFornTutti = new Map((fo.data || []).map((x) => [x.soggetto_id, x]));
    orForn = (fo.data || []).filter((x) => !x.escluso_magazzino && !x.cessato);
    orCarrello = ca.data || []; orRichieste = rq.data || []; orInviati = iv.data || []; orConfrontoAll = pc.data || [];
    const sel = $("or-forn"); const prima = sel.value || ricorda("or_forn") || ""; sel.replaceChildren(el("option", { value: "" }, "Scegli il fornitore…"));
    orForn.forEach((x) => sel.append(el("option", { value: x.soggetto_id }, x.denominazione))); if (prima && orForn.some((x) => x.soggetto_id === prima)) sel.value = prima;
    vaiTabOrdini(orTab);
  }
  function vaiTabOrdini(t) {
    orTab = t; $("or-tab").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.t === t));
    ["ordina", "lavagna", "confronta", "inviati"].forEach((x) => { $("or-" + x).hidden = x !== t; });
    if (t === "ordina") { caricaArticoliOrdini(); disegnaCarrelloOrdini(); } else if (t === "lavagna") disegnaRichieste(); else if (t === "confronta") disegnaConfronto(); else disegnaInviati();
  }
  $("or-tab").querySelectorAll("button").forEach((b) => b.addEventListener("click", () => vaiTabOrdini(b.dataset.t)));
  async function caricaArticoliOrdini() {
    const id = $("or-forn").value; ricorda("or_forn", id);
    if (!id) { orArt = []; disegnaArticoliOrdini(); return; }
    const r = await tutteLePagine(() => db.from("ordini_prezzi_ultimi").select("*").eq("soggetto_id", id).order("data_fattura", { ascending: false }).order("descrizione").order("chiave"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } orArt = r.data || []; disegnaArticoliOrdini();
  }
  function rigaArticolo(x, conForn) {
    const r = el("div", { class: "inv" });
    const vecchio = x.data_fattura && orGiorni(x.data_fattura) > 180;
    const blocco = bloccoOrdinePrezzo(x);
    r.append(el("span", { class: "f" }, x.descrizione), el("span", { class: "a" }, orEuro(x.prezzo_unitario) + (x.unita ? " / " + x.unita : "")));
    r.append(el("span", { class: "m", style: "grid-column:1/-1" }, (conForn ? (orFornTutti.get(x.soggetto_id) || {}).denominazione + " · " : "") + "fattura " + x.fattura + " del " + data(x.data_fattura) + (vecchio ? " · prezzo vecchio: controlla" : "") + (x.prezzo_confronto ? " · " + orEuro(x.prezzo_confronto) + " " + x.unita_confronto.replace("€", "") : " · non confrontabile")));
    if (blocco) { r.append(sceltaFornitoreConveniente(blocco)); return r; }
    const q = el("input", { type: "text", inputmode: "decimal", value: "1", "aria-label": "Quantità", style: "width:80px;min-height:40px" });
    const b = el("button", { type: "button", class: "btn small", disabled: !!blocco, title: testoBloccoPrezzo(blocco) }, blocco ? "Bloccato" : "+ Carrello");
    b.addEventListener("click", async () => {
      if (blocco) { avviso(testoBloccoPrezzo(blocco)); return; }
      const n = Number(q.value.replace(",", ".")); if (!(n > 0)) { avviso("Scrivi una quantità maggiore di zero."); return; }
      b.disabled = true; const { error } = await db.rpc("ordini_carrello_aggiungi", { p_soggetto: x.soggetto_id, p_chiave: x.chiave, p_descrizione: x.descrizione, p_unita: x.unita, p_quantita: n, p_prezzo: x.prezzo_unitario, p_nota: null });
      b.disabled = false; if (error) { avviso(error.message); return; }
      const c = await db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id"); orCarrello = c.data || []; disegnaCarrelloOrdini();
      b.textContent = "Aggiunto ✓"; setTimeout(() => { b.textContent = "+ Carrello"; }, 1200);
    });
    const w = el("div", { class: "row", style: "grid-column:1/-1;justify-content:flex-start;align-items:center" }, q, b); r.append(w); return r;
  }
  // nome del prodotto senza misure e confezioni: «MASCARPONE G.250 YMA» e «MASCARPONE KG.2» → «mascarpone yma» / «mascarpone»
  const baseProdotto = (d) => norm2(String(d || "").replace(/\b(?:CT|CF|CRT|KAR|PZ)\s*\.?\s*\d+\b/gi, " ").replace(/\b(?:CT|CF|CRT|KAR)\b/gi, " ").replace(/\bX\s*\d+\b/gi, " ").replace(/\d+(?:[.,]\d+)?\s*(?:KG|GR|G|LT|L|ML|CL|PZ)\b\.?/gi, " ").replace(/\b(?:KG|GR|G|LT|L|ML|CL)\.?\s*\d+(?:[.,]\d+)?/gi, " ").replace(/\d+/g, " ")).replace(/\s+/g, " ").trim();
  const misuraDi = (d) => { const m = String(d || "").replace(",", ".").match(/(\d+(?:\.\d+)?)\s*(KG|GR|G|LT|L|ML|CL)\b|\b(KG|GR|G|LT|L|ML|CL)\.?\s*(\d+(?:\.\d+)?)/i); if (!m) return null; const v = m[1] || m[4], u = (m[2] || m[3]).toLowerCase(); return v + " " + (u === "gr" ? "g" : u === "lt" ? "l" : u); };
  const NOME_UNITA = { CT: "collo", CRT: "cartone", KAR: "cartone", CF: "confezione", PZ: "pezzo", KG: "al kg", LT: "al litro", L: "al litro" };
  function schedaFormati(g) {
    const ordinati = [...g].sort((a, b) => (a.data_fattura < b.data_fattura ? 1 : -1));
    const nome = g.map((x) => x.descrizione).sort((a, b) => a.length - b.length)[0];
    const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, nome), el("span", { class: "a" }, g.length + " formati"));
    const unitaTutte = [...new Set(g.map((x) => (x.unita || "").toUpperCase()))];
    const aColli = unitaTutte.length === 1 && ["CT", "CRT", "KAR", "CF"].includes(unitaTutte[0]);
    r.append(el("span", { class: "m", style: "grid-column:1/-1" }, aColli ? "Lo compri sempre a " + (NOME_UNITA[unitaTutte[0]] || "collo") + ": in fattura trovi «1 " + unitaTutte[0] + "»." : unitaTutte.length > 1 ? "L'hai comprato in più modi (" + unitaTutte.map((u) => NOME_UNITA[u] || u || "senza unità").join(", ") + "): scegli come ordinarlo." : "Stesso prodotto in misure diverse: scegli il formato."));
    let scelto = ordinati[0];
    const lista = el("div", { style: "grid-column:1/-1;display:grid;gap:6px" });
    const gruppoRadio = "formati-" + crypto.randomUUID();
    ordinati.forEach((x, i) => {
      const id = "fmt" + Math.random().toString(36).slice(2, 8);
      const rb = el("input", { type: "radio", name: gruppoRadio, id, style: "width:auto;min-height:0;margin-right:8px" }); if (i === 0) rb.checked = true;
      rb.addEventListener("change", () => { scelto = x; aggiornaFormato(); });
      const mis = misuraDi(x.descrizione);
      const et = el("label", { for: id, style: "display:flex;align-items:center;flex-wrap:wrap;gap:4px;cursor:pointer" }, rb,
        el("b", {}, (mis ? mis + " · " : "") + (NOME_UNITA[(x.unita || "").toUpperCase()] || x.unita || "senza unità")),
        el("span", { class: "muted" }, " " + orEuro(x.prezzo_unitario) + (x.unita ? " / " + x.unita : "") + (x.prezzo_confronto ? " · " + orEuro(x.prezzo_confronto) + " " + x.unita_confronto.replace("€", "") : "") + " · ultimo " + data(x.data_fattura) + (i === 0 ? " · più recente" : "") + (bloccoOrdinePrezzo(x) ? " · " + testoBloccoPrezzo(bloccoOrdinePrezzo(x)) : "")));
      lista.append(et);
    });
    r.append(lista);
    const q = el("input", { type: "text", inputmode: "decimal", value: "1", "aria-label": "Quantità", style: "width:80px;min-height:40px" });
    const bloccoIni = bloccoOrdinePrezzo(scelto);
    const b = el("button", { type: "button", class: "btn small", disabled: !!bloccoIni, title: testoBloccoPrezzo(bloccoIni) }, bloccoIni ? "Bloccato" : "+ Carrello");
    b.addEventListener("click", async () => {
      const blocco = bloccoOrdinePrezzo(scelto); if (blocco) { avviso(testoBloccoPrezzo(blocco)); return; }
      const nq = Number(q.value.replace(",", ".")); if (!(nq > 0)) { avviso("Scrivi una quantità maggiore di zero."); return; }
      b.disabled = true; const { error } = await db.rpc("ordini_carrello_aggiungi", { p_soggetto: scelto.soggetto_id, p_chiave: scelto.chiave, p_descrizione: scelto.descrizione, p_unita: scelto.unita, p_quantita: nq, p_prezzo: scelto.prezzo_unitario, p_nota: null });
      b.disabled = false; if (error) { avviso(error.message); return; }
      const c = await db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id"); orCarrello = c.data || []; disegnaCarrelloOrdini();
      b.textContent = "Aggiunto ✓"; setTimeout(() => { b.textContent = "+ Carrello"; }, 1200);
    });
    const comandi = el("div", { style: "grid-column:1/-1" });
    const aggiunta = el("div", { class: "row", style: "justify-content:flex-start;align-items:center" }, q, b);
    function aggiornaFormato() {
      const blocco = bloccoOrdinePrezzo(scelto);
      b.disabled = !!blocco; b.title = testoBloccoPrezzo(blocco);
      b.textContent = blocco ? "Bloccato" : "+ Carrello";
      comandi.replaceChildren(blocco ? sceltaFornitoreConveniente(blocco) : aggiunta);
    }
    aggiornaFormato(); r.append(comandi);
    return r;
  }
  function disegnaArticoliOrdini() {
    const l = $("or-articoli"); l.replaceChildren(); const q = norm2(ricercaPulita($("or-cerca")));
    if (!$("or-forn").value) { l.append(el("p", { class: "muted" }, orForn.length ? "Scegli un fornitore." : "Nessun fornitore ordinabile: in Fornitori togli «Escludi dal magazzino».")); return; }
    const limite = new Date(Date.now() - 365 * 86400000).toISOString().slice(0, 10), tutti = $("or-vecchi").checked;
    const vis = orArt.filter((x) => (tutti || x.data_fattura >= limite) && (!q || norm2(x.descrizione).includes(q)));
    // stesso prodotto in più formati (250 g / 500 g, collo / pezzi): una scheda sola con la scelta del formato
    const gruppi = new Map();
    vis.forEach((x) => { const k = baseProdotto(x.descrizione); if (!gruppi.has(k)) gruppi.set(k, []); gruppi.get(k).push(x); });
    let n = 0;
    for (const g of gruppi.values()) {
      if (n >= 150) break;
      l.append(g.length > 1 ? schedaFormati(g) : rigaArticolo(g[0], false)); n++;
    }
    if (gruppi.size > 150) l.append(el("p", { class: "muted" }, "Mostrati 150 su " + gruppi.size + " prodotti: restringi la ricerca."));
    if (!vis.length) l.append(el("p", { class: "muted" }, orArt.length ? "Nessun prodotto con questa scelta (prova a includere i prodotti più vecchi)." : "Questo fornitore non ha righe con prezzo nelle fatture dal 2025."));
  }
  $("or-forn").addEventListener("change", caricaArticoliOrdini); $("or-cerca").addEventListener("input", disegnaArticoliOrdini); $("or-vecchi").addEventListener("change", disegnaArticoliOrdini);
  const numTel = (t) => { const d = String(t || "").replace(/[^\d+]/g, ""); if (!d) return ""; if (d.startsWith("+")) return d.slice(1); if (d.startsWith("00")) return d.slice(2); return d.startsWith("39") && d.length >= 11 ? d : "39" + d; };
  function disegnaCarrelloOrdini() {
    const box = $("or-carrello"); box.replaceChildren();
    if (!orCarrello.length) { box.append(el("p", { class: "muted" }, "Il carrello è vuoto.")); return; }
    const gruppi = new Map(); orCarrello.forEach((x) => gruppi.set(x.soggetto_id, [...(gruppi.get(x.soggetto_id) || []), x]));
    gruppi.forEach((righe, sid) => {
      const f = orFornTutti.get(sid) || {}; const c = el("div", { class: "card" });
      const tot = righe.reduce((a, x) => a + (x.prezzo_unitario ? x.quantita * x.prezzo_unitario : 0), 0);
      c.append(el("div", { style: "font-weight:700" }, f.denominazione || "Fornitore"), el("div", { class: "m" }, "Totale stimato (prezzi dell'ultima fattura): " + orEuro(tot)));
      c.append(tabellaGC([
        { t: "Prodotto", forte: true, v: (x) => { const t = el("span", {}, x.descrizione); if (x.automatica) t.append(etichettaGC("Sotto scorta: da confermare", "giallo")); return t; } },
        { t: "Quantità", v: (x) => { const q = el("input", { type: "text", inputmode: "decimal", value: String(x.quantita), "aria-label": "Quantità di " + x.descrizione });
          q.addEventListener("change", async () => { const n = Number(q.value.replace(",", ".")); const { error } = await db.rpc("ordini_carrello_quantita", { p_id: x.id, p_quantita: Number.isFinite(n) ? n : 0 }); if (error) { avviso(error.message); return; } const cc = await db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id"); orCarrello = cc.data || []; disegnaCarrelloOrdini(); });
          return el("span", {}, q, " " + (x.unita || "")); } },
        { t: "Totale", n: true, v: (x) => x.prezzo_unitario ? orEuro(x.quantita * x.prezzo_unitario) : "–" },
        { t: "Azione", az: true, v: (x) => pulsanteGC("Togli", async () => { await db.rpc("ordini_carrello_quantita", { p_id: x.id, p_quantita: 0 }); orCarrello = orCarrello.filter((y) => y.id !== x.id); disegnaCarrelloOrdini(); }, "small sec") },
      ], righe, { classe: (x) => x.automatica ? "giallo" : "" }));
      const nota = el("input", { type: "text", placeholder: "Nota per il fornitore (facoltativa)", "aria-label": "Nota per il fornitore", autocomplete: "off" }); c.append(nota);
      const testo = () => "Buongiorno" + (f.agente_nome ? " " + f.agente_nome : "") + ", vorrei ordinare per Ceraldi Caffè:\n" + righe.map((x) => "• " + x.descrizione + " × " + x.quantita + (x.unita ? " " + x.unita : "")).join("\n") + (nota.value.trim() ? "\nNota: " + nota.value.trim() : "") + "\nGrazie.";
      const invia = async (canale, apri) => {
        const t = testo(); const { error } = await db.rpc("ordine_invia", { p_soggetto: sid, p_canale: canale, p_nota: nota.value.trim() || null, p_testo: t });
        if (error) { avviso("Ordine non registrato: " + error.message); return; }
        if (apri) window.open(apri(t), "_blank", "noopener");
        avviso("Ordine registrato (" + canale + "). Controlla che il messaggio sia partito.", true); await caricaOrdini("ordina");
      };
      const mail = f.email_ordini || f.agente_email || f.email, tel = numTel(f.agente_telefono || f.telefono);
      const bw = el("button", { type: "button", class: "btn small" }, "Invia su WhatsApp"); bw.addEventListener("click", () => { if (!tel) { avviso("Manca il telefono di " + f.denominazione + ": completa la scheda in Fornitori."); return; } invia("whatsapp", (t) => "https://wa.me/" + tel + "?text=" + encodeURIComponent(t)); });
      const be = el("button", { type: "button", class: "btn small sec" }, "Invia per email"); be.addEventListener("click", async () => {
        if (!mail) { avviso("Manca l'email per gli ordini di " + f.denominazione + ": completa la scheda in Fornitori."); return; }
        if (!confirm("Inviare ora l'ordine a " + f.denominazione + " (" + mail + ")?")) return;
        be.disabled = true; let j = null;
        try { j = await chiamaFunzione("ordine-email", { soggetto_id: sid, testo: testo() }); } catch (e) { j = { ok: false, errore: e.message }; }
        be.disabled = false;
        if (j && j.ok) { await invia("email", null); avviso("Email inviata a " + j.a + " e ordine registrato.", true); return; }
        if (j && j.esito === "non_configurato") { avviso("Invio automatico non ancora attivo: apro il programma di posta."); invia("email", (t) => "mailto:" + mail + "?subject=" + encodeURIComponent("Ordine Ceraldi Caffè") + "&body=" + encodeURIComponent(t)); return; }
        avviso("Email NON inviata: " + ((j && j.errore) || "errore") + ". Ordine non registrato.");
      });
      const bt = el("button", { type: "button", class: "btn small sec" }, "Ordinato per telefono"); bt.addEventListener("click", () => { if (confirm("Registrare l'ordine come fatto per telefono?")) invia("telefono", null); });
      c.append(el("div", { class: "row", style: "margin-top:8px" }, bw, be, bt));
      const info = []; if (!tel) info.push("telefono"); if (!mail) info.push("email per gli ordini");
      if (info.length) c.append(el("div", { class: "m" }, "Nella scheda del fornitore manca: " + info.join(", ") + "."));
      box.append(c);
    });
  }
  function disegnaRichieste() {
    const l = $("rq-lista"); l.replaceChildren();
    const ord = { nuova: 0, in_carrello: 1, evasa: 2, scartata: 3 }; const vis = orRichieste.slice().sort((a, b) => ord[a.stato] - ord[b.stato] || b.id - a.id);
    if (vis.length) l.append(tabellaGC([
      { t: "Richiesta", forte: true, v: (x) => x.testo + (x.quantita ? " · " + x.quantita : "") },
      { t: "Stato", v: (x) => etichettaGC({ nuova: "Nuova", in_carrello: "In carrello", evasa: "Evasa", scartata: "Scartata" }[x.stato], x.stato === "nuova" ? "giallo" : "info") },
      { t: "Chi e quando", v: (x) => [x.reparto, x.richiesto_da, new Date(x.creato_il).toLocaleDateString("it-IT")].filter(Boolean).join(" · ") },
      { t: "Azioni", az: true, v: (x) => { const w = el("span", {});
        if (x.stato === "nuova") {
          w.append(pulsanteGC("Cerca il prodotto", () => { $("cf-cerca").value = x.testo; vaiTabOrdini("confronta"); disegnaConfronto(); }), " ",
            pulsanteGC("Messa nel carrello", async () => { await db.rpc("richiesta_stato", { p_id: x.id, p_stato: "in_carrello" }); await caricaOrdini("lavagna"); }, "small sec"), " ");
        }
        if (x.stato === "nuova" || x.stato === "in_carrello") {
          w.append(pulsanteGC("Evasa", async () => { await db.rpc("richiesta_stato", { p_id: x.id, p_stato: "evasa" }); await caricaOrdini("lavagna"); }, "small sec"), " ",
            pulsanteGC("Scarta", async () => { const m = window.prompt("Perché la scarti?"); if (!m || !m.trim()) return; await db.rpc("richiesta_stato", { p_id: x.id, p_stato: "scartata", p_nota: m }); await caricaOrdini("lavagna"); }, "small sec"));
        }
        return w; } },
    ], vis, { classe: (x) => x.stato === "nuova" ? "giallo" : "" }));
    if (!vis.length) l.append(el("p", { class: "muted" }, "Nessuna richiesta."));
  }
  $("rq-aggiungi").addEventListener("click", async () => {
    const t = $("rq-testo").value.trim(); if (!t) { avviso("Scrivi cosa serve."); return; }
    const { error } = await db.rpc("richiesta_aggiungi", { p_testo: t, p_quantita: $("rq-q").value, p_reparto: $("rq-rep").value, p_da: $("rq-da").value });
    if (error) { avviso(error.message); return; } ["rq-testo", "rq-q"].forEach((i) => { $(i).value = ""; }); await caricaOrdini("lavagna");
  });
  let cfTimer = null;
  async function disegnaConfronto() {
    const q = ricercaPulita($("cf-cerca")); const l = $("cf-lista"); l.replaceChildren();
    if (q.length < 3) { l.append(el("p", { class: "muted" }, "Scrivi almeno 3 lettere del prodotto normalizzato.")); return; }
    let qq = db.from("confronto_prezzi_fornitori").select("*").ilike("prodotto", "%" + q.replace(/[%_]/g, "") + "%").order("prodotto").order("fornitore").order("prezzo_acquisto").limit(600);
    if (!$("cf-vecchi").checked) qq = qq.gte("data_fattura", new Date(Date.now() - 365 * 86400000).toISOString().slice(0, 10));
    const r = await qq;
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const righe = r.data || [];
    if (!righe.length) { l.append(el("p", { class: "muted" }, "Nessun articolo associato a un prodotto normalizzato trovato nel periodo. Per confrontare fornitori diversi, associa prima gli articoli allo stesso «nome nostro».")); return; }
    const euroVal = (v) => v == null || !Number.isFinite(Number(v)) ? "—" : orEuro(v);
    const metrics = [
      ["prezzo_per_pezzo", "€/pezzo"], ["prezzo_per_kg", "€/kg"], ["prezzo_per_litro", "€/litro"],
      ["prezzo_per_collo", "€/collo"], ["prezzo_per_cartone", "€/cartone"], ["prezzo_per_confezione", "€/confezione"],
    ];
    const grouped = new Map();
    righe.forEach((x) => { const k = x.nome_nostro_id; if (!grouped.has(k)) grouped.set(k, []); grouped.get(k).push(x); });
    for (const g of grouped.values()) {
      const nome = g[0].prodotto;
      const card = el("div", { class: "card" });
      card.append(el("h3", { style: "margin:0 0 .25rem" }, nome));
      card.append(el("p", { class: "muted", style: "margin:.2rem 0 .6rem" }, "Confronto tra fornitori associati allo stesso prodotto. «—» indica che la fattura o la confezione non consente una conversione documentata."));
      const mins = {};
      metrics.forEach(([k]) => { const values = g.filter(x => x[k] != null).map(x => Number(x[k])).filter(Number.isFinite); if (values.length) mins[k] = Math.min(...values); });
      const t = el("table", { class: "tab", style: "width:100%;font-size:.88rem" });
      const th = el("thead", {}, el("tr", {}, el("th", {}, "Fornitore e articolo"), ...metrics.map(([,label]) => el("th", {}, label)), el("th", {}, "Prezzo fattura"), el("th", {}, "")));
      t.append(th); const tb = el("tbody");
      g.forEach((x) => {
        const blocco = bloccoOrdinePrezzo(x, g);
        const bt = el("button", { type: "button", class: "btn small", "aria-label": blocco ? "Ordine bloccato per sovrapprezzo" : "Aggiungi al carrello", disabled: !!blocco, title: testoBloccoPrezzo(blocco) }, blocco ? "Bloccato" : "+");
        bt.addEventListener("click", async () => {
          if (blocco) { avviso(testoBloccoPrezzo(blocco)); return; }
          bt.disabled = true;
          const { error } = await db.rpc("ordini_carrello_aggiungi", { p_soggetto: x.soggetto_id, p_chiave: x.chiave, p_descrizione: x.articolo_fornitore, p_unita: x.unita_acquisto, p_quantita: 1, p_prezzo: x.prezzo_acquisto, p_nota: null });
          bt.disabled = false;
          if (error) { avviso(error.message); return; }
          const c = await db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id");
          orCarrello = c.data || []; disegnaCarrelloOrdini(); bt.textContent = "✓"; setTimeout(() => { bt.textContent = "+"; }, 1200);
        });
        const age = orGiorni(x.data_fattura) > 180 ? " · prezzo vecchio" : "";
        const supplier = el("td", {}, el("b", {}, x.fornitore), el("br"), x.articolo_fornitore, el("br"), el("small", { class: "muted" }, "fattura " + (x.fattura || "") + " · " + data(x.data_fattura) + age));
        const cells = metrics.map(([k]) => {
          const td = el("td", { style: "white-space:nowrap" });
          if (x[k] == null || !Number.isFinite(Number(x[k]))) { td.textContent = "—"; return td; }
          const delta = differenzaPrezzo(x, k, g);
          td.append(el("b", {}, (Number(x[k]) === mins[k] && g.filter(z => z[k] != null && Number.isFinite(Number(z[k]))).length > 1 ? "★ " : "") + euroVal(x[k])));
          if (delta) td.append(el("small", { class: "rosso", style: "display:block" }, "↑ +" + orEuro(delta.euro) + " (+" + delta.percento.toFixed(2).replace(".", ",") + "%) vs migliore"));
          return td;
        });
        const paid = el("td", { style: "white-space:nowrap" }, euroVal(x.prezzo_acquisto) + (x.unita_acquisto ? " / " + x.unita_acquisto : ""));
        const azioni = el("td", {}, bt);
        if (blocco) {
          const apri = el("button", { type: "button", class: "btn small sec" }, "Vedi alternativa");
          apri.addEventListener("click", () => {
            const dettagli = sceltaFornitoreConveniente(blocco);
            dettagli.open = true; azioni.replaceChildren(dettagli);
          });
          azioni.replaceChildren(apri);
        }
        tb.append(el("tr", {}, supplier, ...cells, paid, azioni));
      });
      t.append(tb); card.append(t);
      l.append(card);
    }
  }
  $("cf-cerca").addEventListener("input", () => { clearTimeout(cfTimer); cfTimer = setTimeout(disegnaConfronto, 350); }); $("cf-vecchi").addEventListener("change", disegnaConfronto);
  function disegnaInviati() {
    const l = $("oi-lista"); l.replaceChildren();
    if (orInviati.length) l.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (o) => (orFornTutti.get(o.soggetto_id) || {}).denominazione || "Fornitore" },
      { t: "Quando", v: (o) => new Date(o.creato_il).toLocaleString("it-IT") },
      { t: "Come", v: (o) => o.canale },
      { t: "Righe", v: (o) => lista(o.righe).map((x) => x.descrizione + " × " + x.quantita).join(", ") + (o.stato === "annullato" ? " · ANNULLATO: " + o.annullato_motivo : "") },
      { t: "Totale stimato", n: true, v: (o) => o.totale_stimato ? orEuro(o.totale_stimato) : "–" },
      { t: "Azione", az: true, v: (o) => o.stato === "inviato" ? pulsanteGC("Annulla l'ordine", async () => { const m = window.prompt("Perché annulli l'ordine?"); if (!m || !m.trim()) return; const { error } = await db.rpc("ordine_annulla", { p_id: o.id, p_motivo: m }); if (error) { avviso(error.message); return; } await caricaOrdini("inviati"); }, "small sec") : "" },
    ], orInviati, { classe: (o) => o.stato === "annullato" ? "rosso" : "" }));
    if (!orInviati.length) l.append(el("p", { class: "muted" }, "Nessun ordine inviato."));
  }

