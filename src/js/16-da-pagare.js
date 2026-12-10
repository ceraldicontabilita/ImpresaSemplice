  // ── Da pagare ──
  let daPagare = [];
  async function caricaDaPagare() {
    avviso(""); const r = await tutteLePagine(() => db.from("fatture_da_pagare").select("*").order("data").order("id")); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    daPagare = r.data || []; disegnaDaPagare();
  }
  function disegnaDaPagare() {
    const st = $("dp-stato").value, q = norm2(ricercaPulita($("dp-cerca")) || ""); const vis = daPagare.filter((x) => (!st || x.stato === st) && (!q || norm2(x.fornitore + " " + x.numero).includes(q)));
    const sum = (a) => a.reduce((s2, x) => s2 + Number(x.importo || 0), 0);
    const storico = daPagare.filter((x) => x.stato === "storico_pagata_da_verificare");
    const gruppo = daPagare.filter((x) => x.stato === "saldo_cumulativo_documentato");
    const aperte = daPagare.filter((x) => !["storico_pagata_da_verificare", "saldo_cumulativo_documentato"].includes(x.stato));
    $("dp-gruppo").textContent = gruppo.length + " · " + euro(sum(gruppo));
    $("dp-storico").textContent = storico.length + " · " + euro(sum(storico));
    $("dp-n").textContent = aperte.length; $("dp-tot").textContent = euro(sum(aperte)); $("dp-np").textContent = daPagare.filter((x) => x.stato === "pagata_in_parte").length; $("dp-nu").textContent = daPagare.filter((x) => x.stato === "senza_metodo").length;
    const l = $("dpg-lista"); l.replaceChildren(); const per = new Map(); vis.forEach((x) => { if (!per.has(x.fornitore)) per.set(x.fornitore, []); per.get(x.fornitore).push(x); });
    if (!vis.length) { l.append(el("p", { class: "muted" }, "Nessuna fattura con questa scelta.")); return; }
    const ordine = [...per.entries()].sort((a, b) => sum(b[1]) - sum(a[1])).flatMap(([, fa]) => fa);
    const STATI_DP = {
      banca_da_collegare: ["Attesa riscontro banca", "info"],
      cassa_da_verificare: ["Cassa da confermare", "giallo"],
      misto_da_decidere: ["Misto da decidere", "giallo"],
      saldo_cumulativo_documentato: ["Saldo documentato per il gruppo · riparto aperto · nessuna nuova uscita", "info"],
      storico_pagata_da_verificare: ["Storico indica pagata · prova da verificare", "giallo"],
      pagata_in_parte: ["Pagata in parte", "info"],
      senza_metodo: ["Metodo da impostare in scheda", "giallo"],
    };
    l.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (x) => x.fornitore },
      { t: "Fattura", v: (x) => x.numero },
      { t: "Data", v: (x) => data(x.data) },
      { t: "Giorni", n: true, v: (x) => x.giorni },
      { t: "Metodo del fornitore", v: (x) => x.metodo || "non scritto" },
      { t: "Stato", v: (x) => { const [t, c] = STATI_DP[x.stato] || [x.stato || "", "neutro"]; return etichettaGC(t, c); } },
      { t: "Origine del metodo storico", v: (x) => x.stato === "storico_pagata_da_verificare" ? x.origine_pagamento_storico || "non indicata" : "–" },
      { t: "Importo da verificare", n: true, v: (x) => el("b", {}, euro(x.importo)) },
    ], ordine, { classe: (x) => x.giorni > 60 ? "giallo" : "", clic: (x) => apriFatturaDelLotto(x.id) }));
  }
  $("dp-stato").addEventListener("change", disegnaDaPagare); $("dp-cerca").addEventListener("input", disegnaDaPagare);

