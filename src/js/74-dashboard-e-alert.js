  // ── Dashboard e Alert (sola lettura: funzioni dashboard_riepilogo e alert_riepilogo) ──
  const soldi = (n) => "€ " + Number(n || 0).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  function vaiAPannello(pannello) {
    for (const sez of SEZIONI) for (const sc of sez.schede || []) if (sc.pannello === pannello) { location.hash = "#/" + sez.id + "/" + sc.id; return; }
    avviso("Pagina non trovata nel menu: " + pannello);
  }
  async function caricaDashboard() {
    const box = $("db-box"); box.textContent = "Carico…";
    const r = await db.rpc("dashboard_riepilogo");
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const d = r.data || {}; box.textContent = "";
    const pn = d.prima_nota_2026 || [], fs = d.fatture_stati || {}, doc = d.documenti || {};
    box.append(cifreGC([["Documenti", String(doc.totali ?? 0)], ["Senza categoria", String(doc.senza_categoria ?? 0)], ["Alert aperti", String(d.alert ?? 0)], ["Registri in prima nota", String(pn.length)]]));
    box.append(el("h2", {}, "Prima nota 2026"));
    if (!pn.length) box.append(el("p", { class: "muted" }, "Nessuna registrazione dal 01/01/2026."));
    else box.append(tabellaGC([
      { t: "Registro", forte: true, v: (x) => x.registro },
      { t: "Righe", n: true, v: (x) => x.righe },
      { t: "Entrate", n: true, v: (x) => soldi(x.entrate) },
      { t: "Uscite", n: true, v: (x) => soldi(x.uscite) },
    ], pn));
    box.append(el("h2", {}, "Fatture: stato dei pagamenti"));
    if (!Object.keys(fs).length) box.append(el("p", { class: "muted" }, "Nessuna fattura."));
    else box.append(tabellaGC([
      { t: "Stato", forte: true, v: ([k]) => k.replace(/_/g, " ") },
      { t: "Fatture", n: true, v: ([, n]) => el("b", {}, String(n)) },
    ], Object.entries(fs).sort((a, b) => b[1] - a[1])));
    const b = el("button", { type: "button", class: "btn" }, "Vedi gli alert (" + (d.alert ?? 0) + ")");
    b.onclick = () => vaiAPannello("alert");
    box.append(el("div", { class: "row", style: "margin-top:8px" }, b));
  }
  async function caricaAlert() {
    const box = $("al-box"); box.textContent = "Carico…";
    const r = await db.rpc("alert_riepilogo");
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessun alert aperto.")); return; }
    const ordine = { alta: 0, media: 1, bassa: 2 };
    box.append(tabellaGC([
      { t: "Gravità", v: (x) => etichettaGC(x.gravita, x.gravita === "alta" ? "rosso" : x.gravita === "media" ? "giallo" : "neutro") },
      { t: "Alert", forte: true, v: (x) => x.titolo },
      { t: "Dettaglio", v: (x) => x.dettaglio },
      { t: "Quantità", n: true, v: (x) => x.quantita },
      { t: "Azione", az: true, v: (x) => pulsanteGC("Apri", () => vaiAPannello(x.pannello), "btn small") },
    ], righe.sort((a, b) => (ordine[a.gravita] ?? 9) - (ordine[b.gravita] ?? 9)), { classe: (x) => x.gravita === "alta" ? "rosso" : x.gravita === "media" ? "giallo" : "" }));
  }

