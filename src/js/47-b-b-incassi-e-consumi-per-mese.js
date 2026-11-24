  // ── B&B · incassi e consumi per mese ──
  let bbMesi = [];
  async function caricaBbIncassi() {
    avviso("");
    const [r, b] = await Promise.all([db.from("bb_riepilogo_mensile").select("*").order("mese", { ascending: false }).limit(1000), db.from("bb_borsellino").select("saldo")]);
    if (r.error || b.error) { avviso("Lettura non riuscita: " + (r.error || b.error).message); return; }
    bbMesi = r.data || [];
    const mesi = [...new Set(bbMesi.map((x) => x.mese))];
    const sel = $("bi-mese"), prima = sel.value; sel.replaceChildren();
    mesi.forEach((m) => sel.append(el("option", { value: m }, new Date(m + "T12:00:00Z").toLocaleDateString("it-IT", { month: "long", year: "numeric", timeZone: "UTC" }))));
    if (prima && mesi.includes(prima)) sel.value = prima;
    $("bi-mese").dataset.credito = String((b.data || []).reduce((s, x) => s + Number(x.saldo || 0), 0));
    disegnaBbIncassi();
  }
  function disegnaBbIncassi() {
    const m = $("bi-mese").value, righe = bbMesi.filter((x) => x.mese === m);
    const somma = (k) => righe.reduce((s, x) => s + Number(x[k] || 0), 0);
    $("bi-ric").textContent = euro(somma("ricariche")); $("bi-rim").textContent = euro(somma("rimborsi")); $("bi-qr").textContent = euro(somma("consumi_qr")); $("bi-asp").textContent = euro(somma("consumi_asporto"));
    const l = $("lista-bi"); l.replaceChildren();
    righe.sort((x, y) => bbNaturale(x.nome, y.nome)).forEach((x) => {
      const c = el("div", { class: "inv" });
      c.append(el("span", { class: "f" }, x.nome), el("span", { class: "a" }, euro(x.ricariche)));
      c.append(el("span", { class: "m", style: "grid-column:1/-1" }, "Ricariche " + euro(x.ricariche) + " · rimborsi " + euro(x.rimborsi) + " · colazioni " + x.colazioni + " (" + euro(x.consumi_qr) + ") · asporto " + euro(x.consumi_asporto) + (Number(x.storni) ? " · storni " + euro(x.storni) : "")));
      l.append(c);
    });
    if (!righe.length) l.append(el("p", { class: "muted" }, "Nessun movimento del credito ancora."));
    else l.append(el("p", { class: "muted" }, "Credito totale degli albergatori adesso: " + euro(Number($("bi-mese").dataset.credito || 0)) + "."));
  }
  $("bi-mese").addEventListener("change", disegnaBbIncassi);

