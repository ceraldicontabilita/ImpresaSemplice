  // ── Cose da guardare ────────────────────────────────────────────────────
  // Una funzione del database (cose_da_guardare) dice cosa c'è da guardare adesso; la pagina legge e basta.
  let cgFiltro = "tutte";
  async function caricaGuardare() {
    avviso(""); const box = $("p-guardare"); box.replaceChildren(el("p", { class: "muted" }, "Carico…"));
    const r = await db.rpc("cose_da_guardare"); if (r.error) { box.replaceChildren(); avviso("Lettura non riuscita: " + r.error.message); return; }
    const d = r.data || {}, voci = d.voci || [], ordine = { rosso: 0, giallo: 1, info: 2 };
    const NOME = { tutte: "Tutte", rosso: "Da fare", giallo: "Da controllare", info: "Da sapere" };
    const disegna = () => {
      box.replaceChildren();
      const pill = el("div", { class: "cg-pill", role: "group", "aria-label": "Quali mostrare" });
      Object.entries(NOME).forEach(([k, t]) => { const n = k === "tutte" ? voci.length : voci.filter((x) => x.gravita === k).length; const b = el("button", { type: "button", class: k === cgFiltro ? "on" : "", "aria-pressed": String(k === cgFiltro) }, t + " " + n); b.addEventListener("click", () => { cgFiltro = k; disegna(); }); pill.append(b); });
      const k = el("div", { class: "cg-kpi" }); (d.cifre || []).forEach((c) => k.append(el("div", {}, el("small", {}, c.etichetta), el("b", {}, c.valore), c.nota ? el("span", {}, c.nota) : ""))); box.append(k);
      const lista = voci.filter((x) => cgFiltro === "tutte" || x.gravita === cgFiltro).sort((a, b) => ordine[a.gravita] - ordine[b.gravita]);
      const coda = el("ul", { class: "cg-coda" });
      lista.forEach((x) => { const b = el("button", { type: "button", class: x.gravita === "rosso" ? "" : "sec" }, x.gravita === "rosso" ? "Apri" : "Vedi"); b.addEventListener("click", () => vaiA(x.pagina));
        coda.append(el("li", { class: x.gravita }, el("span", { class: "p", "aria-hidden": "true" }), el("div", {}, el("b", {}, x.titolo), el("span", { class: "d" }, x.dettaglio || "")), b)); });
      const serve = el("div", { class: "cg-card" }, el("div", { class: "cg-top" }, el("h3", { style: "margin:0" }, "Serve a te"), pill), lista.length ? coda : el("p", { class: "muted" }, "Niente da guardare con questa scelta."));
      const trib = d.tributi || [], mx = Math.max(1, ...trib.map((x) => x.quanti)), ET = { "torna": "La cifra torna" };
      const tb = el("div", { class: "cg-card" }, el("h3", {}, "Tributi: la cifra torna?"));
      trib.forEach((x) => tb.append(el("div", { class: "cg-bar" }, el("span", {}, ET[x.etichetta] || x.etichetta.charAt(0).toUpperCase() + x.etichetta.slice(1)), el("div", { class: "t" }, el("i", { class: x.etichetta === "torna" ? "" : "m", style: "width:" + Math.max(3, Math.round(x.quanti / mx * 100)) + "%" })), el("b", {}, String(x.quanti)))));
      tb.append(el("p", { class: "muted", style: "margin:10px 0 0" }, "Il «dovuto provvisorio» viene dal modello F24 del commercialista: si chiude con il 770 o la dichiarazione dell'anno."));
      box.append(el("div", { class: "cg-grid" }, serve, tb));
    };
    disegna();
  }
  async function caricaStato() {
    const e = await db.from("caricamento_estratti").select("*").order("file", { ascending: false });
    if (!e.error) tabella($("tab-stato-estratti"), [["Esito"], ["Motivo"], ["File", 1]], (e.data || []).map((x) => [x.esito, x.motivo, num(x.file)]));
    const { data: d, error } = await db.from("caricamento_stato").select("*").order("file", { ascending: false });
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    tabella($("tab-stato"), [["Esito"], ["Motivo"], ["File", 1]], (d || []).map((x) => [x.esito, x.motivo, num(x.file)]));
  }

