  // ── Calendario e scadenze (20/11/2026): vista calendario_scadenze ──
  let caOrigine = "", caVecchie = false;
  async function caricaCalendario() {
    avviso(""); const r = await tutteLePagine(() => db.from("calendario_scadenze").select("*").order("scadenza").order("origine").order("titolo").order("importo").order("dettaglio"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const tutte = r.data || [], c = $("ca-corpo"); c.replaceChildren();
    const limite = new Date(oggiRoma() + "T12:00:00"); limite.setFullYear(limite.getFullYear() - 1); const limS = limite.toISOString().slice(0, 10);
    const filtrate = tutte.filter((x) => (!caOrigine || x.origine === caOrigine) && (caVecchie || x.scadenza >= limS));
    const nascoste = tutte.filter((x) => (!caOrigine || x.origine === caOrigine) && x.scadenza < limS).length;
    const sel = el("select", { "aria-label": "Fonte" }); [["", "Tutte le fonti"], ["Tributi", "Tributi"], ["Mutui", "Mutui"], ["INPS", "INPS"], ["Avvisi", "Avvisi"], ["Riscossione", "Riscossione"], ["Calendario fiscale", "Calendario fiscale"]].forEach(([v, t]) => sel.append(el("option", { value: v }, t))); sel.value = caOrigine;
    sel.addEventListener("change", () => { caOrigine = sel.value; caricaCalendario(); });
    const cb = el("input", { type: "checkbox", id: "ca-vecchie" }); cb.checked = caVecchie; cb.addEventListener("change", () => { caVecchie = cb.checked; caricaCalendario(); });
    c.append(el("div", { class: "row" }, sel, el("label", {}, cb, " Mostra anche le scadute da più di un anno" + (nascoste ? " (" + nascoste + ")" : ""))));
    const somma = (a) => a.reduce((t, x) => t + Number(x.importo || 0), 0), scad = filtrate.filter((x) => x.stato === "scaduta"), arr = filtrate.filter((x) => x.stato === "in arrivo"), entro30 = arr.filter((x) => x.giorni <= 30);
    c.append(cifreGC([["Scadute da verificare", String(scad.length) + " · " + euro(somma(scad))], ["In arrivo entro 30 giorni", String(entro30.length) + " · " + euro(somma(entro30))], ["In arrivo in tutto", String(arr.length) + " · " + euro(somma(arr))]]));
    const VAI = { tributi: "s5/tributi", mutui: "s4/beni", inps: "s6/inps", cartelle: "s5/avvisi" };
    const tab = (righe) => tabellaGC([
      { t: "Scadenza", forte: true, v: (x) => data(x.scadenza) }, { t: "Fonte", v: (x) => x.origine }, { t: "Che cosa", v: (x) => x.titolo + (x.origine === "Riscossione" ? " · pagamento da riscontrare" : "") },
      { t: "Importo", n: true, v: (x) => (x.importo === null ? "" : euro(x.importo)) },
      { t: "Quando", v: (x) => (x.giorni < 0 ? etichettaGC(Math.abs(x.giorni) + " giorni fa", x.giorni < -30 ? "rosso" : "giallo") : etichettaGC(x.giorni === 0 ? "oggi" : "tra " + x.giorni + " giorni", x.giorni <= 7 ? "giallo" : "info")) },
      { t: "Azione", az: true, v: (x) => (VAI[x.pagina] ? pulsanteGC("Apri ›", () => vaiA(VAI[x.pagina]), "btn small") : "") },
    ], righe, { classe: (x) => (x.stato === "scaduta" ? "giallo" : ""), dettaglio: (x, d) => { d.replaceChildren(el("p", {}, x.dettaglio || "Nessun dettaglio.")); } });
    c.append(el("h3", {}, "In arrivo"));
    c.append(arr.length ? tab(arr) : el("p", { class: "muted" }, "Nessuna scadenza in arrivo."));
    c.append(el("h3", {}, "Scadute da verificare"));
    c.append(scad.length ? tab([...scad].reverse()) : el("p", { class: "muted" }, "Nessuna scadenza passata da verificare."));
  }

