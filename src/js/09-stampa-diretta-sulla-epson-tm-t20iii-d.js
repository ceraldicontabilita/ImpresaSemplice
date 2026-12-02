  function disegnaEtichettaCanvas(x) {
    const d = datiEtichetta(x), W = EPOS_LARGHEZZA, P = 10, maxW = W - 2 * P;
    const prova = document.createElement("canvas"); prova.width = W; prova.height = 10; const c0 = prova.getContext("2d");
    const blocchi = [];
    const aggiungi = (testo, f, h) => {
      c0.font = f;
      righeCanvas(c0, testo, maxW).forEach((t) => blocchi.push({ t, f, h }));
    };
    const linea = () => blocchi.push({ linea: true, h: 14 });
    aggiungi(d.titolo, "bold 36px Arial", 44);
    aggiungi("Lotto " + d.lotto, "bold 27px Arial", 34);
    linea();
    d.righe.forEach(([k, v]) => aggiungi(k + ": " + v, "23px Arial", 29));
    linea();
    aggiungi(d.titoloIngredienti, "bold 24px Arial", 30);
    for (const i of d.ingredientiConOrigine) {
      aggiungi(i.testo, "bold 23px Arial", 29);
      i.forniture.forEach((f) => aggiungi(f, "21px Arial", 26));
    }
    if (d.ingredientiSenzaOrigine || !d.ingredientiConOrigine.length)
      aggiungi(d.ingredientiSenzaOrigine || "Da indicare", "23px Arial", 29);
    linea();
    aggiungi("Allergeni", "bold 24px Arial", 30);
    aggiungi(d.allergeni, "23px Arial", 29);
    linea();
    aggiungi(TESTO_PRODUTTORE, "20px Arial", 25);
    const H = blocchi.reduce((a, b) => a + b.h, 0) + 2 * P;
    const cv = document.createElement("canvas"); cv.width = W; cv.height = H; const c = cv.getContext("2d");
    c.fillStyle = "#fff"; c.fillRect(0, 0, W, H); c.fillStyle = "#000"; c.textBaseline = "top";
    let y = P;
    for (const b of blocchi) {
      if (b.linea) c.fillRect(P, y + 5, maxW, 2);
      else { c.font = b.f; c.fillText(b.t, P, y); }
      y += b.h;
    }
    return { cv, c, W, H };
  }
  async function stampaEpsonEtichetta(x, copie) {
    const ip = $("et-ip").value.trim(), devid = $("et-devid").value.trim() || "local_printer";
    for (let i = 0; i < copie; i++) { const { c, W, H } = disegnaEtichettaCanvas(x); const img = c.getImageData(0, 0, W, H); await inviaEpos(ip, devid, xmlEpos(rasterizza(img.data, W, H), W, H)); }
  }
  function impostaModoStampa() {
    const m = memoLocale.get("et_modo") === "epson" ? "epson" : "finestra"; $("et-modo").value = m; $("et-epson").hidden = m !== "epson";
    $("et-ip").value = memoLocale.get("et_ip") || "192.168.1.23"; $("et-devid").value = memoLocale.get("et_devid") || "local_printer_pasticceria";
  }
  $("et-modo").addEventListener("change", () => { memoLocale.set("et_modo", $("et-modo").value); $("et-epson").hidden = $("et-modo").value !== "epson"; disegnaEtichette(); });
  ["et-ip", "et-devid"].forEach((id) => $(id).addEventListener("change", () => memoLocale.set(id.replace("-", "_"), $(id).value.trim())));
  $("et-prova").addEventListener("click", async () => {
    const e = $("et-esito-epson"); e.textContent = "Invio la prova…"; memoLocale.set("et_ip", $("et-ip").value.trim()); memoLocale.set("et_devid", $("et-devid").value.trim());
    try { await stampaEpsonEtichetta({ ricetta: { nome: "Prova di stampa" }, ricetta_id: null, id: 0, lotto_codice: "PROVA", data_produzione: new Date().toLocaleDateString("sv-SE"), scadenza: null, quantita: 1, unita: "pz", modalita: "frigo" }, 1); e.textContent = "Prova inviata: se la stampante ha stampato, è tutto a posto."; }
    catch (err) { e.textContent = err.message; }
  });

  function disegnaEtichette() {
    const q = norm2(ricercaPulita($("et-cerca"))); const l = $("et-lista");
    const aperte = new Set([...l.querySelectorAll("details[open]")].map((d) => d.dataset.lotto));
    l.replaceChildren();
    const vis = etProd.filter((x) => !q || norm2(x.lotto_codice).includes(q) || norm2(x.ricetta && x.ricetta.nome).includes(q));
    vis.forEach((x) => {
      const volte = etStampe.get(x.id) || [];
      const r = el("details", { class: "inv", style: "display:block" });
      r.dataset.lotto = x.lotto_codice;
      r.open = aperte.has(x.lotto_codice) || (!!q && q === norm2(x.lotto_codice));
      const t = el("summary", {}, x.lotto_codice + " · " + ((x.ricetta && x.ricetta.nome) || "") + " · " + prNum(x.quantita) + " " + (x.unita === "kg" ? "kg" : "pz") + " · " + x.destinazione + " ");
      t.append(el("span", { class: "tag " + (volte.length ? "info" : "giallo") }, volte.length ? "Stampata " + volte.reduce((a, v) => a + v.copie, 0) + " copie in " + volte.length + (volte.length === 1 ? " volta" : " volte") : "Mai stampata")); r.append(t);
      r.append(el("div", { class: "et-anteprima" }, costruisciEtichetta(x)));
      const { mancanti, daConfermare } = datiEtichetta(x);
      if (mancanti.length) r.append(el("p", { class: "msg" }, "Schede tecniche mancanti · " + mancanti.join(", ")));
      if (daConfermare.length) r.append(el("p", { class: "msg" }, "Schede tecniche da confermare · " + daConfermare.join(", ")));
      const fatture = [...new Map(lista(etOrig.get(x.id)).filter((o) => o.fattura_id).map((o) => [o.fattura_id, o])).values()];
      if (fatture.length) r.append(el("div", { class: "row" }, el("span", { class: "muted" }, "Fatture utilizzate"),
        ...fatture.map((o) => pulsanteGC(o.fattura || "Apri fattura", () => apriFatturaDelLotto(o.fattura_id), "small sec"))));
      const origini = lista(etOrig.get(x.id));
      if (origini.length) r.append(el("details", { class: "et-origini" }, el("summary", {}, "Materie prime e lotti fornitore"), el("ul", {},
        origini.map((o) => el("li", {}, [o.descrizione, prNum(o.quantita) + " " + (o.unita || ""), o.fornitore,
          o.lotto_fornitore ? "lotto " + o.lotto_fornitore : "lotto fornitore da verificare", o.fattura ? "fattura " + o.fattura : ""].filter(Boolean).join(" · "))))));
      const f = el("div", { class: "row" });
      const copie = el("input", { type: "number", min: "1", max: "100", value: "1", inputmode: "numeric", "aria-label": "Copie" });
      const b = el("button", { type: "button", class: "btn small" }, volte.length ? "Ristampa" : "Stampa");
      const browser = el("button", {type:"button",class:"small sec"}, "Stampa dal browser");
      const stampa = async (epson) => {
        const n = Number(copie.value); if (!Number.isInteger(n) || n < 1 || n > 100) { avviso("Le copie vanno da 1 a 100."); return; }
        b.disabled = browser.disabled = true;
        const { data: out, error } = await db.rpc("etichetta_registra", { p_produzione: x.id, p_copie: n });
        if (error) { b.disabled = browser.disabled = false; avviso("Non registrata: " + error.message); return; }
        if (epson) {
          try { await stampaEpsonEtichetta(x, n); }
          catch (err) {
            b.disabled = browser.disabled = false;
            avviso(err.message + " Puoi usare «Stampa dal browser».");
            return;
          }
          await caricaEtichette();
          avviso("Stampa inviata alla Epson per " + out.lotto, true);
          return;
        }
        const box = $("et-stampa"); box.replaceChildren();
        const w = Number($("et-w").value), h = Number($("et-h").value);
        memoLocale.set("et_w", $("et-w").value); memoLocale.set("et_h", $("et-h").value);
        const stile = document.getElementById("et-pagina") || document.head.appendChild(el("style", { id: "et-pagina" }));
        stile.textContent = w > 0 && h > 0 ? "@media print{@page{size:" + w + "mm " + h + "mm;margin:0} #et-stampa .et-label{width:" + w + "mm}}" : "";
        for (let i = 0; i < n; i++) box.append(costruisciEtichetta(x));
        document.body.classList.add("stampa-etichetta");
        const fine = () => { document.body.classList.remove("stampa-etichetta"); box.replaceChildren(); window.removeEventListener("afterprint", fine); };
        window.addEventListener("afterprint", fine); window.print();
        await caricaEtichette();
        avviso("Finestra di stampa aperta per " + out.lotto, true);
      };
      b.addEventListener("click", () => stampa($("et-modo").value === "epson"));
      browser.addEventListener("click", () => stampa(false));
      f.append(copie, b);
      if ($("et-modo").value === "epson") f.append(browser);
      if (x.ricetta_id) f.append(pulsanteGC("Modifica ricetta", () => apriRicettaDaId(x.ricetta_id, true), "small sec"));
      r.append(f);
      if (volte.length) r.append(el("div", { class: "m" }, "Ultima stampa: " + new Date(volte.map((v) => v.stampata_il).sort().pop()).toLocaleString("it-IT")));
      l.append(r);
    });
    if (!vis.length) l.append(el("p", { class: "muted" }, etProd.length ? "Nessun lotto con questa ricerca." : "Nessuna etichetta in elenco. Per stampare un lotto destinato al banco, aprilo in Lotti e archivio."));
  }
  $("et-cerca").addEventListener("input", disegnaEtichette);

