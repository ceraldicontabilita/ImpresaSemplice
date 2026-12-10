  // ── Analitiche: solo con i dati che esistono (corrispettivi e righe di fattura) ──
  let anDati = null, anTab = "vendite", anPeriodo = "90";
  const MESI_IT = ["gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic"];
  const etMese = (m) => MESI_IT[Number(m.slice(5, 7)) - 1] + " " + m.slice(2, 4);
  // Ogni scheda legge solo le sue fonti, una volta sola (tappa 2, 23/11/2026): vendite = mesi; prezzi = prezzi; acquisti = articoli; spreco = spreco + banco.
  const AN_SERVE = { vendite: ["mesi"], margine: ["conto"], prezzi: ["prezzi"], acquisti: ["articoli"], spreco: ["spreco", "banco"] };
  const AN_LEGGI = {
    conto: async () => { const [r, nt] = await Promise.all([db.from("conto_economico_mesi").select("*").order("mese", { ascending: true }), db.from("mesi_note").select("*")]); anNote = new Map((nt.data || []).map((x) => [x.mese, x])); return { error: r.error || nt.error, data: r.data || [] }; },
    mesi: async () => { const r = await db.from("analitiche_mesi").select("*").order("mese", { ascending: false }).limit(48); return { error: r.error, data: (r.data || []).filter((x) => x.mese >= "2025-01").sort((x, y) => (x.mese < y.mese ? -1 : 1)) }; },
    prezzi: () => tutteLePagine(() => db.from("analitiche_prezzi").select("*").order("fornitore").order("descrizione").order("unita")),
    articoli: () => tutteLePagine(() => db.from("analitiche_articoli").select("*").order("spesa", { ascending: false }).order("fornitore").order("descrizione")),
    spreco: () => tutteLePagine(() => db.from("smaltimenti").select("*").is("annullato_il", null).order("id")),
    banco: () => tutteLePagine(() => db.from("banco_vendite_elenco").select("*").order("data").order("ricetta_id")),
  };
  let anCaricati = new Set(), anNote = new Map();
  async function anAssicura() {
    const mancano = (AN_SERVE[anTab] || []).filter((k) => !anCaricati.has(k));
    const r = await Promise.all(mancano.map((k) => AN_LEGGI[k]()));
    const er = r.find((x) => x.error); if (er) { avviso("Lettura non riuscita: " + er.error.message); return false; }
    mancano.forEach((k, n) => { anDati[k] = r[n].data || []; anCaricati.add(k); }); return true;
  }
  const anMostra = async () => { if (await anAssicura()) disegnaAnalitiche(); };
  async function caricaAnalitiche() {
    avviso(""); anDati = { conto: [], mesi: [], prezzi: [], articoli: [], spreco: [], banco: [] }; anCaricati = new Set();
    await anMostra();
  }
  const barra = (v, max, col) => el("div", { style: "background:var(--line);border-radius:4px;height:14px;position:relative" }, el("div", { style: "background:" + col + ";height:100%;border-radius:4px;width:" + Math.max(0, Math.min(100, (Number(v) / (max || 1)) * 100)) + "%" }));
  function disegnaAnalitiche() {
    if (!anDati) return; $("an-tab").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.t === anTab));
    const c = $("an-corpo"); c.replaceChildren();
    if (anTab === "margine") {
      const m = anDati.conto, n = (v) => Number(v) || 0;
      c.append(el("p", { class: "muted" }, "Conto economico gestionale del 2026, al netto dell'IVA. Ricavi = corrispettivi + fatture emesse. Costi = fatture ricevute (note di credito in meno): «merce» sono i fornitori che alimentano Lotti, «altri costi» tutto il resto (affitti, utenze, servizi, noleggi…). Non comprende stipendi, ammortamenti e imposte: è il margine prima del personale."));
      if (!m.length) { c.append(el("p", { class: "muted" }, "Nessun dato.")); return; }
      const tot = m.reduce((a, x) => ({ r: a.r + n(x.ricavi_corrispettivi) + n(x.ricavi_fatture), cm: a.cm + n(x.costi_merce), ca: a.ca + n(x.costi_altri) }), { r: 0, cm: 0, ca: 0 });
      c.append(cifreGC([["Ricavi 2026", euro(tot.r), () => { location.hash = "#/s2/corrispettivi"; }], ["Costi merce", euro(tot.cm), () => { location.hash = "#/s2/fatture"; }], ["Altri costi", euro(tot.ca), () => { location.hash = "#/s2/fatture"; }], ["Margine prima del personale", euro(tot.r - tot.cm - tot.ca) + " · " + (tot.r ? Math.round(((tot.r - tot.cm - tot.ca) / tot.r) * 100) : 0) + " %"]]));
      c.append(tabellaGC([
        { t: "Mese", forte: true, v: (x) => etMese(x.mese) + (n(x.ricavi_corrispettivi) === 0 && !(anNote.get(x.mese) || {}).stato ? " · senza corrispettivi" : "") },
        { t: "Ricavi", n: true, v: (x) => euro(n(x.ricavi_corrispettivi) + n(x.ricavi_fatture)) },
        { t: "Merce", n: true, v: (x) => euro(x.costi_merce) },
        { t: "Merce / ricavi", n: true, v: (x) => (n(x.ricavi_corrispettivi) + n(x.ricavi_fatture)) > 0 ? Math.round((n(x.costi_merce) / (n(x.ricavi_corrispettivi) + n(x.ricavi_fatture))) * 100) + " %" : "—" },
        { t: "Altri costi", n: true, v: (x) => euro(x.costi_altri) },
        { t: "Margine", n: true, v: (x) => { const mg = n(x.ricavi_corrispettivi) + n(x.ricavi_fatture) - n(x.costi_merce) - n(x.costi_altri); return el("b", { style: mg < 0 ? "color:#b3261e" : "" }, euro(mg)); } },
        { t: "Spiegazione del mese (resta registrata)", az: true, v: (x) => {
          const att = anNote.get(x.mese) || {};
          const sel = el("select", { "aria-label": "Stato di " + x.mese }, ...[["", "— nessuna —"], ["chiuso", "Mese chiuso (attività ferma)"], ["mancano_chiusure", "Mancano le chiusure"], ["altro", "Altro"]].map(([v, t]) => el("option", { value: v }, t)));
          sel.value = att.stato || "";
          const nota = el("input", { type: "text", value: att.nota || "", placeholder: "nota", autocomplete: "off", "aria-label": "Nota di " + x.mese });
          const esito = el("span", { class: "muted" }, att.aggiornato_da ? "scritto da " + att.aggiornato_da + " il " + data(att.aggiornato_il.slice(0, 10)) : "");
          const salva = async () => { const e = await db.rpc("mese_nota_salva", { p_mese: x.mese, p_stato: sel.value, p_nota: nota.value }); if (e.error) { esito.textContent = "Non salvato: " + e.error.message; return; } esito.textContent = "Salvato"; if (sel.value) anNote.set(x.mese, { mese: x.mese, stato: sel.value, nota: nota.value, aggiornato_il: new Date().toISOString() }); else anNote.delete(x.mese); };
          sel.addEventListener("change", salva); nota.addEventListener("change", salva);
          [sel, nota].forEach((i) => i.addEventListener("click", (e) => e.stopPropagation()));
          return el("div", {}, sel, nota, esito);
        } },
      ], m.slice().reverse(), { clic: (x) => { ricorda("fat_mese", x.mese); location.hash = "#/s2/corrispettivi"; } }));
      c.append(el("p", { class: "muted" }, "Tocca un mese per aprire i corrispettivi. Un mese senza corrispettivi mostra un margine falso: prima si controlla che le chiusure siano state caricate."));
      return;
    }
    if (anTab === "vendite") {
      const mesi = anDati.mesi.slice(-14); const max = Math.max(...mesi.map((x) => Math.max(Number(x.venduto_netto) || 0, Number(x.merce) || 0)), 1);
      c.append(el("p", { class: "muted" }, "Vendite al netto dell'IVA (dai corrispettivi) e acquisti di merce (righe di fattura dei fornitori «merce», IVA esclusa). Il rapporto è l'incidenza della merce sulle vendite: non è ancora il food cost, che richiede costo e vendite per ricetta."));
      const t = el("table"); t.append(el("tr", {}, ["Mese", "Vendite", "Acquisti merce", "Merce / vendite"].map((h, i) => el("th", i > 0 ? { class: "n" } : {}, h))));
      mesi.reverse().forEach((x) => {
        const inc = x.venduto_netto > 0 && x.merce ? Math.round((x.merce / x.venduto_netto) * 100) : null, parz = x.giorni !== null && x.giorni < 25 && x.mese !== "2025-02";
        t.append(el("tr", {}, el("td", { style: "min-width:110px" }, etMese(x.mese), parz ? el("span", { class: "tag giallo", title: "Pochi giorni di corrispettivi: mese incompleto?" }, x.giorni + " gg") : ""), el("td", { class: "n" }, x.venduto_netto === null ? "—" : euro(x.venduto_netto)), el("td", { class: "n" }, x.merce === null ? "—" : euro(x.merce)), el("td", { class: "n" }, inc === null ? "—" : inc + "%")));
        t.append(el("tr", {}, el("td", { colspan: 4, style: "padding-top:0" }, barra(x.venduto_netto, max, "var(--accent)"), el("div", { style: "height:3px" }), barra(x.merce, max, "#c98a2b"))));
      });
      c.append(el("div", { class: "tw ced-tw" }, t), el("p", { class: "muted" }, "Barra verde: vendite · barra arancione: acquisti di merce. Un mese con pochi giorni di corrispettivi è segnato: il dato può mancare."));
    } else if (anTab === "prezzi") {
      const pz = anDati.prezzi, vv = pz.map((x) => Number(x.variazione)).sort((a, b) => a - b), med = vv.length ? vv[Math.floor(vv.length / 2)] : null, media = vv.length ? vv.reduce((s, x) => s + x, 0) / vv.length : null;
      c.append(el("p", { class: "muted" }, "Articoli dei fornitori «merce» comprati almeno due volte negli ultimi 12 mesi con la stessa unità: primo prezzo contro ultimo prezzo."));
      c.append(el("div", { class: "kpis" }, el("div", {}, el("span", {}, "Articoli confrontati"), el("b", {}, String(pz.length))), el("div", {}, el("span", {}, "Variazione mediana"), el("b", {}, med === null ? "—" : med.toFixed(1) + "%")), el("div", {}, el("span", {}, "Variazione media"), el("b", {}, media === null ? "—" : media.toFixed(1) + "%")), el("div", {}, el("span", {}, "Aumentati / calati"), el("b", {}, pz.filter((x) => x.variazione > 0).length + " / " + pz.filter((x) => x.variazione < 0).length))));
      const lista = (titolo, righe) => { c.append(el("h3", { style: "margin:1rem 0 .3rem" }, titolo)); righe.forEach((x) => { const r = el("div", { class: "inv" + (Math.abs(x.variazione) > 100 ? " giallo" : "") }); r.append(el("span", { class: "f" }, x.descrizione), el("span", { class: "a" }, (x.variazione > 0 ? "+" : "") + x.variazione + "%")); r.append(el("span", { class: "m", style: "grid-column:1/-1" }, x.fornitore + " · " + euro(x.primo) + " → " + euro(x.ultimo) + (x.unita ? " / " + x.unita : "") + " · " + x.acquisti + " acquisti dal " + data(x.dal) + (Math.abs(x.variazione) > 100 ? " · controlla: può essere un cambio di formato" : ""))); c.append(r); }); };
      lista("I rincari più forti", [...pz].filter((x) => x.variazione > 0).sort((a, b) => b.variazione - a.variazione).slice(0, 15));
      lista("I cali più forti", [...pz].filter((x) => x.variazione < 0).sort((a, b) => a.variazione - b.variazione).slice(0, 8));
    } else if (anTab === "acquisti") {
      const tot = anDati.articoli.reduce((s, x) => s + Number(x.spesa || 0), 0), perForn = new Map(); anDati.articoli.forEach((x) => perForn.set(x.fornitore, (perForn.get(x.fornitore) || 0) + Number(x.spesa || 0)));
      const forn = [...perForn.entries()].sort((a, b) => b[1] - a[1]).slice(0, 12), maxF = forn[0] ? forn[0][1] : 1;
      c.append(el("p", { class: "muted" }, "Ultimi 12 mesi, fornitori «merce»: spesa totale " + euro(tot) + " (IVA esclusa)."));
      c.append(el("h3", { style: "margin:1rem 0 .3rem" }, "Spesa per fornitore")); forn.forEach(([n, v]) => { const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, n), el("span", { class: "a" }, euro(v)), el("div", { style: "grid-column:1/-1" }, barra(v, maxF, "var(--accent)"))); c.append(r); });
      c.append(el("h3", { style: "margin:1rem 0 .3rem" }, "Gli articoli su cui spendi di più")); anDati.articoli.slice(0, 20).forEach((x) => { const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, x.descrizione), el("span", { class: "a" }, euro(x.spesa))); r.append(el("span", { class: "m", style: "grid-column:1/-1" }, x.fornitore + " · " + x.acquisti + (x.acquisti === 1 ? " acquisto" : " acquisti") + " · ultimo " + data(x.ultimo_acquisto))); c.append(r); });
      c.append(el("p", { class: "muted" }, "La spesa per categoria arriverà quando il dizionario avrà le categorie dei prodotti (oggi sono associati pochissimi articoli)."));
    } else if (anTab === "spreco") {
      const sp = anDati.spreco; const tot = sp.reduce((x, y) => x + Number(y.valore || 0), 0);
      if (!sp.length) { c.append(el("div", { class: "msg" }, el("b", {}, "Nessuno smaltimento registrato. "), "Registrali in Lotti › Smaltimenti, con il motivo: qui compariranno incidenti, valore perso, prodotto più sprecato e cause.")); return; }
      const perMotivo = new Map(), perProd = new Map(); sp.forEach((x) => { const v = Number(x.valore || 0); perMotivo.set(x.motivo, (perMotivo.get(x.motivo) || { n: 0, v: 0 })); perMotivo.get(x.motivo).n++; perMotivo.get(x.motivo).v += v; perProd.set(x.descrizione, (perProd.get(x.descrizione) || { n: 0, v: 0 })); perProd.get(x.descrizione).n++; perProd.get(x.descrizione).v += v; });
      const prodotti = [...perProd.entries()].sort((a, b) => b[1].v - a[1].v), motivi = [...perMotivo.entries()].sort((a, b) => b[1].v - a[1].v);
      c.append(el("div", { class: "kpis" }, el("div", {}, el("span", {}, "Incidenti"), el("b", {}, String(sp.length))), el("div", {}, el("span", {}, "Valore perso"), el("b", {}, euro(tot))), el("div", {}, el("span", {}, "Più sprecato"), el("b", { style: "font-size:.95rem" }, prodotti[0] ? prodotti[0][0] : "–")), el("div", {}, el("span", {}, "Causa principale"), el("b", {}, motivi[0] ? MOTIVI_SPRECO[motivi[0][0]] || motivi[0][0] : "–"))));
      c.append(el("h3", { style: "margin:1rem 0 .3rem" }, "Per causa")); motivi.forEach(([k, x]) => { const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, MOTIVI_SPRECO[k] || k), el("span", { class: "a" }, euro(x.v)), el("span", { class: "m", style: "grid-column:1/-1" }, x.n + (x.n === 1 ? " incidente" : " incidenti")), el("div", { style: "grid-column:1/-1" }, barra(x.v, motivi[0][1].v || 1, "#b5472f"))); c.append(r); });
      c.append(el("h3", { style: "margin:1rem 0 .3rem" }, "Prodotti più sprecati")); prodotti.slice(0, 12).forEach(([k, x]) => { const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, k), el("span", { class: "a" }, euro(x.v)), el("span", { class: "m", style: "grid-column:1/-1" }, x.n + (x.n === 1 ? " incidente" : " incidenti"))); c.append(r); });
    } else {
      const sel = el("select", { "aria-label": "Periodo" }); [["30", "Ultimi 30 giorni"], ["90", "Ultimi 90 giorni"], ["365", "Ultimi 12 mesi"], ["0", "Tutto"]].forEach(([v, t]) => sel.append(el("option", { value: v }, t))); sel.value = anPeriodo; sel.addEventListener("change", () => { anPeriodo = sel.value; disegnaAnalitiche(); });
      const dal = anPeriodo === "0" ? "" : new Date(Date.now() - Number(anPeriodo) * 86400000).toISOString().slice(0, 10); const righe = (anDati.banco || []).filter((x) => !dal || x.data >= dal);
      c.append(el("p", { class: "muted" }, "Venduto = mandato al banco meno quanto avanza e si butta, come lo registri tu la sera o il giorno dopo (Lotti › Vendite al banco). Non viene dai corrispettivi."), sel);
      if (!righe.length) { c.append(el("div", { class: "msg" }, el("b", {}, "Ancora nessun dato. "), "Quando mandi i prodotti al banco e la sera scrivi quanti ne hai venduti, qui compaiono la classifica, lo scarto medio e le medie giornaliera e mensile.")); return; }
      const per = new Map(); righe.forEach((x) => { const k = x.ricetta_id + "|" + x.unita; if (!per.has(k)) per.set(k, { nome: x.ricetta, unita: x.unita, categoria: x.categoria, prezzo: x.prezzo_banco, mandati: 0, venduti: 0, scarto: 0, giorni: new Set(), mesi: new Set() }); const o = per.get(k); o.mandati += Number(x.mandati); o.venduti += Number(x.venduti); o.scarto += Number(x.scarto); o.giorni.add(x.data); o.mesi.add(x.data.slice(0, 7)); });
      const lista = [...per.values()].sort((a, b) => b.venduti - a.venduti), maxV = Math.max(...lista.map((x) => x.venduti), 1);
      const totM = lista.reduce((s2, x) => s2 + x.mandati, 0), totS = lista.reduce((s2, x) => s2 + x.scarto, 0);
      c.append(el("div", { class: "kpis" }, el("div", {}, el("span", {}, "Prodotti"), el("b", {}, String(lista.length))), el("div", {}, el("span", {}, "Scarto medio"), el("b", {}, totM > 0 ? Math.round((totS / totM) * 100) + "%" : "–")), el("div", {}, el("span", {}, "Più venduto"), el("b", { style: "font-size:.95rem" }, lista[0].nome)), el("div", {}, el("span", {}, "Più scartato (%)"), el("b", { style: "font-size:.95rem" }, [...lista].filter((x) => x.mandati >= 5).sort((a, b) => b.scarto / b.mandati - a.scarto / a.mandati)[0]?.nome || "–"))));
      c.append(el("h3", { style: "margin:1rem 0 .3rem" }, "Classifica dei più venduti"));
      lista.slice(0, 40).forEach((x, i) => { const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, (i + 1) + ". " + x.nome), el("span", { class: "a" }, prNum(x.venduti) + " " + x.unita));
        r.append(el("span", { class: "m", style: "grid-column:1/-1" }, "Scarto " + Math.round((x.scarto / x.mandati) * 100) + "% (" + prNum(x.scarto) + " su " + prNum(x.mandati) + ") · media al giorno " + prNum(Math.round((x.venduti / x.giorni.size) * 10) / 10) + " · media al mese " + prNum(Math.round((x.venduti / x.mesi.size) * 10) / 10) + " · " + x.giorni.size + (x.giorni.size === 1 ? " giorno" : " giorni") + " di dati"), el("div", { style: "grid-column:1/-1" }, barra(x.venduti, maxV, "var(--accent)"))); c.append(r); });
      const cat = new Map(); lista.filter((x) => x.unita === "pz" && x.prezzo).forEach((x) => { const o = cat.get(x.categoria) || { v: 0, ric: 0 }; o.v += x.venduti; o.ric += x.venduti * Number(x.prezzo); cat.set(x.categoria, o); });
      if (cat.size) { c.append(el("h3", { style: "margin:1rem 0 .3rem" }, "Ricavo stimato per categoria")); [...cat.entries()].sort((a, b) => b[1].ric - a[1].ric).forEach(([k, o]) => { const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, k), el("span", { class: "a" }, euro(o.ric)), el("span", { class: "m", style: "grid-column:1/-1" }, prNum(o.v) + " pezzi venduti × prezzo banco")); c.append(r); }); c.append(el("p", { class: "muted" }, "Il margine per categoria arriverà quando ogni ricetta avrà il costo: servono le associazioni del dizionario e le schede degli ingredienti. Per ora è il ricavo, non il margine.")); }
    }
  }
  $("an-tab").addEventListener("click", (e) => { const b = e.target.closest("button"); if (!b) return; anTab = b.dataset.t; anMostra(); });

