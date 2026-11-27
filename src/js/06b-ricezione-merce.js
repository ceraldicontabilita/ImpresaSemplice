  // ── Carico merci: righe documentate e verifica del codice di lotto ──
  let rmRighe = [], rmVisibili = 50;
  const rmHaLotto = (r) => Boolean(String(r.lotto_fornitore || "").trim());
  function rmCellaLotto(r) {
    if (!rmHaLotto(r)) return etichettaGC("Lotto non riportato nell’XML", "giallo");
    if (r.lotto_fonte !== "PDF") return String(r.lotto_fornitore);
    const date = [...new Set((r.lotti_pdf || []).map((lotto) => lotto.scadenza).filter(Boolean))];
    const fonte = date.length ? "PDF · Scadenza " + date.map(data).join(" / ") : "Da PDF";
    return el("div", {}, String(r.lotto_fornitore), el("small", { class: "lavoro-secondario" }, fonte));
  }
  async function caricaRicezioneMerce() {
    $("rm-conteggi").replaceChildren();
    $("rm-lista").textContent = "Caricamento dei carichi…";
    const { data: righe, error } = await tutteLePagine(() =>
      db.from("magazzino_lotti")
        .select("riga_id,numero,data_fattura,fornitore,descrizione,nome_nostro,lotto_fornitore,lotto_fonte,lotti_pdf,carico,giacenza,unita")
        .order("data_fattura", { ascending: false }).order("riga_id", { ascending: false }));
    rmRighe = error ? [] : righe || [];
    if (error) { $("rm-lista").textContent = "Carichi non disponibili: " + error.message; return; }
    rmVisibili = 50;
    disegnaRicezioneMerce();
  }
  function disegnaRicezioneMerce() {
    const testo = norm2(ricercaPulita($("rm-cerca")));
    const filtro = $("rm-filtro").value;
    const vis = rmRighe.filter((r) => {
      if (filtro !== "tutti" && rmHaLotto(r) !== (filtro === "presente")) return false;
      return !testo || [r.descrizione, r.nome_nostro, r.fornitore, r.numero, r.lotto_fornitore].some((v) => norm2(v).includes(testo));
    });
    const daVerificare = vis.filter((r) => !rmHaLotto(r)).length;
    $("rm-conteggi").replaceChildren(cifreGC([["Righe trovate", String(vis.length)], ["Da verificare", String(daVerificare)]]));
    const box = $("rm-lista");
    box.replaceChildren();
    if (!vis.length) { box.textContent = "Nessun carico corrispondente."; return; }
    if (daVerificare) {
      box.append(el("p", { class: "m" }, "Per verificare i lotti mancanti, carica il PDF della fattura o il DDT. Per una fattura firmata, usa il file .p7m."));
    }
    box.append(tabellaGC([
      { t: "Prodotto e fornitore", forte: true, v: (r) => el("div", {}, r.nome_nostro || r.descrizione, el("small", { class: "lavoro-secondario" }, r.fornitore || "–")) },
      { t: "Fattura", v: (r) => el("div", {}, String(r.numero || "–"), el("small", { class: "lavoro-secondario" }, r.data_fattura ? data(r.data_fattura) : "–")) },
      { t: "Lotto fornitore", v: rmCellaLotto },
      { t: "Carico / residuo", v: (r) => [prNum(r.carico), prNum(r.giacenza)].join(" / ") + " " + (r.unita || "") },
    ], vis.slice(0, rmVisibili)));
    if (rmVisibili < vis.length) box.append(pulsanteGC("Mostra altre righe", () => {
      rmVisibili += 50;
      disegnaRicezioneMerce();
      $("rm-lista").querySelector("button")?.focus();
    }, "btn sec"));
  }
  ["rm-cerca", "rm-filtro"].forEach((id) => {
    $(id).addEventListener(id === "rm-cerca" ? "input" : "change", () => {
      rmVisibili = 50;
      disegnaRicezioneMerce();
    });
  });
