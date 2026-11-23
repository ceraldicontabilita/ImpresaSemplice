  // ── Lotti: da associare e dizionario ──────────────────────────────────────
  let asFornitori = [], asCoda = [], nomiNostri = [];
  function modoAssocia(m) {
    $("as-modo").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.modo === m));
    $("as-fornitori").hidden = m !== "fornitori"; $("as-prodotti").hidden = m !== "prodotti"; $("as-proposte").hidden = m !== "proposte"; $("as-schede").hidden = m !== "schede"; $("as-dizionario").hidden = m !== "dizionario";
    ricorda("associa_modo", m);
    if (m === "fornitori") caricaFornitoriLotti(); else if (m === "dizionario") caricaDizionario(); else if (m === "proposte") caricaProposte(); else if (m === "schede") caricaSchede(); else caricaCoda();
  }
