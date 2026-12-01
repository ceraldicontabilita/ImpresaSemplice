  // ── Lotti: da associare e dizionario ──────────────────────────────────────
  let asFornitori = [], asCoda = [], nomiNostri = [], asImportati = null;
  function modoAssocia(m) {
    $("as-modo").querySelectorAll("button").forEach((b) => {
      const attiva = b.dataset.modo === m;
      b.classList.toggle("on", attiva);
      b.setAttribute("aria-pressed", String(attiva));
    });
    $("as-fornitori").hidden = m !== "fornitori"; $("as-prodotti").hidden = m !== "prodotti"; $("as-proposte").hidden = m !== "proposte"; $("as-schede").hidden = m !== "schede"; $("as-dizionario").hidden = m !== "dizionario";
    if (m !== "prodotti") asImportati = null;
    ricorda("associa_modo", m);
    if (m === "fornitori") caricaFornitoriLotti(); else if (m === "dizionario") caricaDizionario(); else if (m === "proposte") caricaProposte(); else if (m === "schede") caricaSchede(); else caricaCoda();
  }
