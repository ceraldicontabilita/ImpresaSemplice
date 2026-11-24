  // ── Ordini, Lavagna richieste, Comparatore prezzi: si usa l'applicazione Ordini del titolare (non le pagine del vecchio gestionale) ──
  const APP_ORDINI = "https://valerioceraldi-hub.github.io/Ceraldi/ceraldi_ordini.html", APP_RICHIESTE = "https://valerioceraldi-hub.github.io/Ceraldi/ceraldi_richieste.html";
  function mostraEsterno(x) {
    $("es-titolo").textContent = x.titolo; $("es-nota").textContent = x.nota; $("es-apri").href = x.url;
    $("es-apri").textContent = "Apri " + x.titolo;
  }
