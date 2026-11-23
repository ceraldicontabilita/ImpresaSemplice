  // ── B&B · ricariche e rimborsi da seguire ──
  async function caricaBbRicariche() {
    avviso("");
    const [ri, rb] = await Promise.all([
      db.from("bb_ricariche").select("id,importo,metodo,stato,nota,creato_il,struttura:bb_strutture(nome)").in("stato", ["in_attesa", "da_verificare"]).order("creato_il", { ascending: false }).limit(300),
      db.from("bb_rimborsi").select("id,importo,metodo,stato,nota,motivo,creato_il,struttura:bb_strutture(nome)").in("stato", ["richiesto", "fallito"]).order("creato_il", { ascending: false }).limit(300),
    ]);
    if (ri.error || rb.error) { avviso("Lettura non riuscita: " + (ri.error || rb.error).message); return; }
    const r = ri.data || [], b = rb.data || [];
    $("br-ver").textContent = r.filter((x) => x.stato === "da_verificare").length; $("br-att").textContent = r.filter((x) => x.stato === "in_attesa").length; $("br-rim").textContent = b.length;
    const l = $("lista-br"); l.replaceChildren();
    const voci = [...r.map((x) => ({ tipo: "ricarica", x })), ...b.map((x) => ({ tipo: "rimborso", x }))];
    if (voci.length) l.append(tabellaGC([
      { t: "Struttura", forte: true, v: ({ x }) => (x.struttura && x.struttura.nome) || "–" },
      { t: "Che cosa", v: ({ tipo, x }) => tipo === "ricarica" ? "Ricarica · " + x.metodo : "Rimborso" },
      { t: "Stato", v: ({ tipo, x }) => tipo === "ricarica" ? (x.stato === "da_verificare" ? etichettaGC("Da verificare", "giallo") : etichettaGC("In attesa", "info")) : etichettaGC(x.stato, "rosso") },
      { t: "Data e nota", v: ({ tipo, x }) => tipo === "ricarica" ? data(x.creato_il.slice(0, 10)) + (x.nota ? " · " + x.nota : "") : x.motivo + (x.nota ? " · " + x.nota : "") },
      { t: "Importo", n: true, v: ({ x }) => el("b", {}, euro(x.importo)) },
    ], voci, { classe: ({ tipo, x }) => tipo === "rimborso" ? "rosso" : x.stato === "da_verificare" ? "giallo" : "" }));
    if (!r.length && !b.length) l.append(el("p", { class: "muted" }, "Niente da seguire."));
  }

