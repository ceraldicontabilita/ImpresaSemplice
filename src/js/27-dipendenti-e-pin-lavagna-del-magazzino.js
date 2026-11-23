  // ── Dipendenti e PIN, Lavagna del magazzino, Scorte minime ──
  const UM = { massa: [["g", 1], ["kg", 1000]], volume: [["ml", 1], ["l", 1000]], pezzi: [["pz", 1]] };
  // Mostra il PIN appena creato: una volta sola, poi non si rivede più.
  function mostraPin(nome, pin) {
    const n = $("dp-nuovo");
    n.replaceChildren(el("div", { class: "msg ok" }, "PIN di " + nome + ": ", el("b", { style: "font-size:1.4rem;letter-spacing:.2em" }, pin), " — comunicalo ora al dipendente: non si rivede più (si può solo generarne uno nuovo)."));
    n.scrollIntoView({ block: "center" });
  }
