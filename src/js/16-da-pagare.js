  // ── Da pagare ──
  let daPagare = [];
  async function caricaDaPagare() {
    avviso(""); const r = await tutteLePagine(() => db.from("fatture_da_pagare").select("*").order("data").order("id")); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    daPagare = r.data || []; disegnaDaPagare();
  }
  function disegnaDaPagare() {
    const st = $("dp-stato").value, q = norm2(ricercaPulita($("dp-cerca")) || ""); const vis = daPagare.filter((x) => (!st || x.stato === st) && (!q || norm2(x.fornitore + " " + x.numero).includes(q)));
    const sum = (a) => a.reduce((s2, x) => s2 + Number(x.importo || 0), 0);
    $("dp-n").textContent = daPagare.length; $("dp-tot").textContent = euro(sum(daPagare)); $("dp-np").textContent = daPagare.filter((x) => x.stato === "non_pagata_nel_rapporto").length; $("dp-nu").textContent = daPagare.filter((x) => x.stato === "nuova").length;
    const l = $("dpg-lista"); l.replaceChildren(); const per = new Map(); vis.forEach((x) => { if (!per.has(x.fornitore)) per.set(x.fornitore, []); per.get(x.fornitore).push(x); });
    if (!vis.length) { l.append(el("p", { class: "muted" }, "Nessuna fattura con questa scelta.")); return; }
    const ordine = [...per.entries()].sort((a, b) => sum(b[1]) - sum(a[1])).flatMap(([, fa]) => fa);
    const STATI_DP = { nuova: ["nuova, non ancora nel rapporto", "info"], non_pagata_nel_rapporto: ["il rapporto la dà non pagata", "giallo"], da_verificare: ["il rapporto la dà pagata: manca la riga di pagamento", "rosso"] };
    l.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (x) => x.fornitore },
      { t: "Fattura", v: (x) => x.numero },
      { t: "Data", v: (x) => data(x.data) },
      { t: "Giorni", n: true, v: (x) => x.giorni },
      { t: "Stato", v: (x) => { const [t, c] = STATI_DP[x.stato] || [x.stato || "", "neutro"]; return etichettaGC(t, c); } },
      { t: "Importo", n: true, v: (x) => el("b", {}, euro(x.importo)) },
    ], ordine, { classe: (x) => x.giorni > 60 ? "giallo" : "" }));
  }
  $("dp-stato").addEventListener("change", disegnaDaPagare); $("dp-cerca").addEventListener("input", disegnaDaPagare);

