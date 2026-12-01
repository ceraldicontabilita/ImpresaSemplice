  // Importazione di fatture e chiusure RT.
  const IM_ESITI = { letto: "Registrati", gia_presente: "Già presenti", fuori_periodo: "Fuori periodo",
    conservato: "Solo archiviati", scartato: "Scartati", errore: "Da riprovare" };
  function bytesInBase64(buf) {
    const bytes = new Uint8Array(buf);
    let binario = "";
    for (let i = 0; i < bytes.length; i += 0x8000) binario += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
    return btoa(binario);
  }
  async function preparaFileImporta(files, esiti) {
    const voci = [];
    for (const f of files) {
      try {
        if (/\.(xml|p7m)$/i.test(f.name)) {
          voci.push({ nome: f.name, leggi: () => f.arrayBuffer() });
        } else if (/\.zip$/i.test(f.name)) {
          if (!window.JSZip) throw new Error("Lettore ZIP non disponibile. Ricarica la pagina.");
          const zip = await window.JSZip.loadAsync(await f.arrayBuffer());
          const documenti = Object.values(zip.files).filter((v) => !v.dir && /\.(xml|p7m)$/i.test(v.name));
          if (!documenti.length) {
            esiti.push({ nome: f.name, esito: "scartato", motivo: "Lo ZIP non contiene file XML o P7M." });
          }
          documenti.forEach((v) => voci.push({ nome: v.name.split("/").pop(), leggi: () => v.async("arraybuffer") }));
        } else {
          esiti.push({ nome: f.name, esito: "scartato", motivo: "Formato diverso da XML, P7M o ZIP." });
        }
      } catch (err) { esiti.push({ nome: f.name, esito: "errore", motivo: err.message }); }
    }
    return voci;
  }
  function mostraEsitiImporta(esiti) {
    const totali = new Map(), problemi = [];
    for (const e of esiti) {
      const voce = IM_ESITI[e.esito] || "Da verificare";
      totali.set(voce, (totali.get(voce) || 0) + 1);
      if (e.motivo || !["letto", "gia_presente"].includes(e.esito)) {
        const motivo = e.esito === "fuori_periodo" && e.categoria === "fatture"
          ? "Data mancante, non valida o anteriore al 1° gennaio 2026."
          : e.motivo;
        problemi.push(el("li", {}, el("b", {}, e.nome), " · " + (motivo || voce)));
      }
    }
    $("im-esito").textContent = [...totali].map(([voce, n]) => voce + " " + n).join(" · ");
    const dettagli = $("im-dettagli");
    dettagli.hidden = !problemi.length;
    dettagli.open = false;
    $("im-problemi").replaceChildren(...problemi);
  }
  async function mostraProdottiImportati(esiti) {
    const impronte = [...new Set(esiti.filter((e) => e.categoria === "fatture" &&
      ["letto", "gia_presente"].includes(e.esito) && e.impronta_xml).map((e) => e.impronta_xml))];
    if (!impronte.length) return;
    const azioni = $("im-azioni");
    const { data: riepilogo, error } = await db.rpc("lotti_riepilogo_import", { p_impronte: impronte });
    if (error) {
      azioni.append(el("a", { class: "btn sec", href: "#/s14/associa" }, "Apri il dizionario"));
      $("im-esito").append(" · Verifica delle associazioni non disponibile.");
      return;
    }
    const pendenti = lista(riepilogo?.articoli);
    if (pendenti.length) azioni.append(pulsanteGC("Decidi i prodotti (" + pendenti.length + ")", () => {
      asImportati = new Set(pendenti);
      $("as-cerca-p").value = "";
      ricorda("associa_modo", "prodotti");
      vaiNav("s14/associa");
    }));
    if (riepilogo?.fornitori > 0) azioni.append(pulsanteGC("Classifica fornitori (" + riepilogo.fornitori + ")", () => {
      $("as-stato").value = "da_decidere";
      $("as-cerca-f").value = "";
      ricorda("associa_modo", "fornitori");
      vaiNav("s14/associa");
    }, pendenti.length ? "sec" : ""));
  }
  $("im-form").addEventListener("submit", async (evento) => {
    evento.preventDefault();
    const input = $("im-file"), out = $("im-esito"), btn = $("im-avvia");
    if (btn.disabled || !input.files.length) return;
    btn.disabled = input.disabled = true;
    out.textContent = "Preparo i file.";
    $("im-dettagli").hidden = true;
    $("im-azioni").replaceChildren();
    const esiti = [];
    try {
      const voci = await preparaFileImporta([...input.files], esiti);
      for (let i = 0; i < voci.length; i += 4) {
        const gruppo = voci.slice(i, i + 4);
        const letti = await Promise.allSettled(gruppo.map(async (v) => ({ nome: v.nome, base64: bytesInBase64(await v.leggi()) })));
        const file = [];
        letti.forEach((r, indice) => {
          if (r.status === "fulfilled") file.push(r.value);
          else esiti.push({ nome: gruppo[indice].nome, esito: "errore", motivo: "Impossibile leggere il file." });
        });
        if (file.length) {
          try {
            const r = await chiamaFunzione("fatture-carica", { file });
            if (!Array.isArray(r.esiti) || r.esiti.length !== file.length) throw new Error("Risposta incompleta. Riprova.");
            esiti.push(...r.esiti);
          } catch (err) {
            file.forEach((f) => esiti.push({ nome: f.nome, esito: "errore", motivo: err.message }));
          }
        }
        out.textContent = "Elaborati " + (i + gruppo.length) + " di " + voci.length + ".";
      }
      mostraEsitiImporta(esiti);
      if (esiti.every((e) => ["letto", "gia_presente"].includes(e.esito))) input.value = "";
      await mostraProdottiImportati(esiti);
    } catch (err) {
      out.append(" · " + err.message);
    } finally { btn.disabled = input.disabled = false; }
  });
