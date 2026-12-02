  // ── Prezzi del Menu ─────────────────────────────────────────────────────────
  function apriPrezzi(cerca = "") {
    if ($("v-elenco").hidden) mostra("v-elenco");
    $("pr-cerca").value = cerca;
    $("pr-filtro").value = cerca ? "tutti" : "prezzi";
    if (location.hash === "#/s18/prodotti") caricaProdotti();
    else vaiA("s18/prodotti");
  }
  $("prezzi-fab").addEventListener("click", () => apriPrezzi());
