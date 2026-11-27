  // ── Ordini, Lavagna richieste, Comparatore prezzi: si usa l'applicazione Ordini del titolare (non le pagine del vecchio gestionale) ──
  function mostraEsterno(x) {
    $("es-titolo").textContent = x.titolo; $("es-nota").textContent = x.nota; $("es-apri").href = x.url;
    $("es-apri").textContent = "Apri " + x.titolo;
  }
