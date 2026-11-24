  // ── Carte personali (20/11/2026): pagamenti con carte personali e rimborso agganciato alla Prima nota cassa ──
  async function caricaCartePers() {
    avviso("");
    const [pe, ri, rc] = await Promise.all([
      db.from("carte_personali_elenco").select("*").order("data", { ascending: false }).limit(1000),
      db.from("carte_personali_riepilogo").select("*"),
      db.from("carte_personali_rimborsi_cassa").select("*").order("data", { ascending: false }).limit(200)]);
    const err = pe.error || ri.error || rc.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    const ele = pe.data || [], rie = ri.data || [], cas = rc.data || [];
    const c = $("cp-corpo"); c.replaceChildren();
    const somma = (a, k) => a.reduce((t, x) => t + Number(x[k] || 0), 0);
    c.append(cifreGC([["Da rimborsare", euro(somma(rie, "da_rimborsare"))], ["Pagato con carte personali", euro(somma(rie, "pagato"))], ["Già rimborsato", euro(somma(rie, "rimborsato"))]]));
    if (rie.length) c.append(el("h3", {}, "Per persona"), tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.intestatario }, { t: "Pagamenti", n: true, v: (x) => x.n_pagamenti },
      { t: "Pagato", n: true, v: (x) => euro(x.pagato) }, { t: "Rimborsato", n: true, v: (x) => euro(x.rimborsato) }, { t: "Da rimborsare", n: true, v: (x) => el("b", {}, euro(x.da_rimborsare)) },
    ], rie, { classe: (x) => Number(x.da_rimborsare) > 0.004 ? "giallo" : "" }));
    const ST = { da_rimborsare: ["da rimborsare", "giallo"], rimborsato_in_parte: ["rimborsato in parte", "info"], rimborsato: ["rimborsato", "fatto"] };
    c.append(el("h3", {}, "Pagamenti con carta personale"));
    if (!ele.length) c.append(el("p", { class: "muted" }, "Nessun pagamento registrato."));
    else c.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) }, { t: "Persona", v: (x) => x.intestatario },
      { t: "Fattura", forte: true, v: (x) => (x.fornitore ? x.fornitore + " · " : "") + (x.fattura_numero || x.descrizione) },
      { t: "Importo", n: true, v: (x) => euro(x.importo) }, { t: "Rimborsato", n: true, v: (x) => euro(x.rimborsato) + (x.rimborsi ? " (" + x.rimborsi + ")" : "") },
      { t: "Da rimborsare", n: true, v: (x) => el("b", {}, euro(x.da_rimborsare)) },
      { t: "Stato", v: (x) => { const [t, k] = ST[x.stato] || [x.stato, "neutro"]; return etichettaGC(t, k); } },
    ], ele, { classe: (x) => x.stato === "da_rimborsare" ? "giallo" : "", dettaglio: (x, d) => { d.replaceChildren(el("p", {}, x.descrizione), el("p", { class: "muted" }, x.fonte || "")); } }));
    c.append(el("h3", {}, "Rimborsi in Prima nota cassa"));
    if (!cas.length) c.append(el("p", { class: "muted" }, "Nessuna uscita di cassa «rimborso carte personali». Registra il rimborso qui sotto: esce dalla cassa e si aggancia da solo."));
    else c.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) }, { t: "Uscita di cassa", n: true, v: (x) => euro(x.importo) }, { t: "Agganciato", n: true, v: (x) => euro(x.assegnato) },
      { t: "Da agganciare", n: true, v: (x) => euro(x.residuo) }, { t: "Nota", v: (x) => x.nota || "" },
    ], cas, { classe: (x) => Number(x.residuo) > 0.004 ? "giallo" : "" }));
    c.append(pulsanteGC("Aggancia ora i rimborsi", async () => { const r = await db.rpc("carte_personali_abbina_rimborsi"); if (r.error) { avviso(r.error.message); return; } avviso("Agganciati " + r.data + " rimborsi."); caricaCartePers(); }, "small sec"));
    // Registrare un rimborso: esce dalla cassa (dal contante prelevato) e si aggancia ai pagamenti
    const persone = [...new Set(rie.map((x) => x.intestatario))];
    const fr = el("div", { class: "row" });
    const sel = el("select", { "aria-label": "Persona" }); (persone.length ? persone : ["Valerio Ceraldi"]).forEach((p2) => sel.append(el("option", { value: p2 }, p2)));
    const fd = el("input", { type: "date", value: oggiRoma(), "aria-label": "Data" });
    const fi = el("input", { type: "text", inputmode: "decimal", placeholder: "Importo €", "aria-label": "Importo", value: somma(rie, "da_rimborsare") > 0 ? String(somma(rie, "da_rimborsare")).replace(".", ",") : "" });
    const fn2 = el("input", { type: "text", placeholder: "Nota (facoltativa)", "aria-label": "Nota" });
    fr.append(sel, fd, fi, fn2, pulsanteGC("Registra il rimborso dalla cassa", async () => {
      const imp = Number(fi.value.replace(",", ".")); if (!(imp > 0)) { avviso("Scrivi l'importo del rimborso."); return; }
      const r = await db.rpc("rimborso_carte_personali_registra", { p_intestatario: sel.value, p_data: fd.value, p_importo: imp, p_nota: fn2.value || null }); if (r.error) { avviso(r.error.message); return; }
      avviso("Rimborso registrato nella Prima nota cassa e agganciato ai pagamenti."); caricaCartePers();
    }, "btn small"));
    c.append(el("h3", {}, "Registra un rimborso"), el("p", { class: "muted" }, "L'importo esce dalla Prima nota cassa (contanti) con categoria «rimborso carte personali»."), fr);
    // Registrare un pagamento fatto con una carta personale
    const gr = el("div", { class: "row" });
    const gp = el("input", { type: "text", placeholder: "Persona", "aria-label": "Persona", value: persone[0] || "Valerio Ceraldi" });
    const gd = el("input", { type: "date", value: oggiRoma(), "aria-label": "Data del pagamento" });
    const gi = el("input", { type: "text", inputmode: "decimal", placeholder: "Importo €", "aria-label": "Importo pagato" });
    const gf = el("input", { type: "text", placeholder: "Numero fattura (facoltativo)", "aria-label": "Numero fattura" });
    const gn = el("input", { type: "text", placeholder: "Che cosa è stato pagato", "aria-label": "Descrizione" });
    gr.append(gp, gd, gi, gf, gn, pulsanteGC("Registra il pagamento", async () => {
      const imp = Number(gi.value.replace(",", ".")); if (!(imp > 0) || !gp.value.trim() || !gn.value.trim()) { avviso("Scrivi persona, importo e che cosa è stato pagato."); return; }
      let fid = null; const num = gf.value.trim();
      if (num) { const f = await db.from("fatture").select("id").eq("numero", num).eq("verso", "ricevuta").limit(3); if (f.error) { avviso(f.error.message); return; } if ((f.data || []).length !== 1) { avviso((f.data || []).length ? "Più fatture con questo numero: lascia vuoto il numero e scrivilo nella descrizione." : "Fattura non trovata: controlla il numero."); return; } fid = f.data[0].id; }
      const r = await db.rpc("carta_personale_registra", { p_intestatario: gp.value, p_fattura: fid, p_data: gd.value, p_importo: imp, p_descrizione: gn.value, p_fonte: "inserito nella pagina Carte personali" }); if (r.error) { avviso(r.error.message); return; }
      avviso("Pagamento registrato: la società deve rimborsare " + euro(imp) + "."); caricaCartePers();
    }, "btn small"));
    c.append(el("h3", {}, "Registra un pagamento con carta personale"), el("p", { class: "muted" }, "Con il numero di una fattura ricevuta, la fattura risulta pagata («pagata con carta personale»)."), gr);
  }

