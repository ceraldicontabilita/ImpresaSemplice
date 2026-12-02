  // ── Stampa diretta sulla Epson TM-T20III di rete (ePOS-Print XML), come nel vecchio gestionale ──
  const EPOS_LARGHEZZA = 576, EPOS_NS = "http://www.epson-pos.com/schemas/2011/03/epos-print";
  const MSG_EPOS = { DeviceNotFound: "risponde ma non trova il dispositivo con questo ID: controlla l'ID dispositivo ePOS nella configurazione web", SchemaError: "non ha accettato il comando", PrintSystemError: "segnala un errore del sistema di stampa: spegnila e riaccendila", EPTR_COVER_OPEN: "ha il coperchio aperto", EPTR_REC_EMPTY: "ha finito la carta", EPTR_CUTTER: "ha la taglierina bloccata", EPTR_MECHANICAL: "ha un errore meccanico", EX_DEVICE_BUSY: "è occupata con un altro lavoro: riprova tra qualche secondo", EX_TIMEOUT: "non ha finito di stampare in tempo: controlla carta e coperchio" };
  function righeCanvas(ctx, testo, maxW) { const out = []; let cur = ""; String(testo || "").split(/\s+/).filter(Boolean).forEach((w) => { const t = cur ? cur + " " + w : w; if (cur && ctx.measureText(t).width > maxW) { out.push(cur); cur = w; } else cur = t; }); if (cur) out.push(cur); return out; }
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
  function rasterizza(data, w, h, soglia) { const per = Math.ceil(w / 8), out = new Uint8Array(per * h); for (let y = 0; y < h; y++) for (let xx = 0; xx < w; xx++) { const i = (y * w + xx) * 4; const lum = data[i + 3] === 0 ? 255 : 0.299 * data[i] + 0.587 * data[i + 1] + 0.114 * data[i + 2]; if (lum < (soglia || 160)) out[y * per + (xx >> 3)] |= 0x80 >> (xx & 7); } return out; }
  function eposImmagine(bytes, w, h) { let b = ""; for (let i = 0; i < bytes.length; i += 0x8000) b += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
    return '<image width="' + w + '" height="' + h + '" color="color_1" mode="mono">' + btoa(b) + '</image>';
  }
  function eposDocumentoImmagini(immagini) {
    return '<?xml version="1.0" encoding="utf-8"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><epos-print xmlns="' + EPOS_NS + '">' + immagini.join('') + '<feed line="2"/><cut type="feed"/></epos-print></s:Body></s:Envelope>'; }
  function xmlEpos(bytes, w, h) { return eposDocumentoImmagini([eposImmagine(bytes, w, h)]); }
  async function inviaEpos(ip, devid, xml) {
    if (!ip) throw new Error("Scrivi l'indirizzo IP della stampante.");
    if (!/^[A-Za-z0-9_.-]{1,30}$/.test(devid)) throw new Error("ID dispositivo ePOS non valido: solo lettere, cifre, «_», «.» e «-», al massimo 30 caratteri.");
    const ctrl = new AbortController(); const t = setTimeout(() => ctrl.abort(), 12000); let res;
    try { res = await fetch("https://" + ip + "/cgi-bin/epos/service.cgi?devid=" + encodeURIComponent(devid) + "&timeout=10000", { method: "POST", headers: { "Content-Type": "text/xml; charset=utf-8", SOAPAction: '""' }, body: xml, signal: ctrl.signal, targetAddressSpace: "local" }); }
    catch (e) { throw new Error(e.name === "AbortError" ? "La stampante non risponde (" + ip + "): controlla che sia accesa, nella stessa rete wifi e che l'IP sia giusto." : "Non riesco a parlare con la stampante. Controlla: 1) apri https://" + ip + " in Chrome e accetta il certificato; 2) consenti a Chrome l'accesso alla rete locale (lucchetto accanto all'indirizzo); 3) stampante accesa e IP giusto; 4) ePOS-Print attivo nella configurazione web."); }
    finally { clearTimeout(t); }
    if (!res.ok) throw new Error("La stampante ha risposto con errore " + res.status + ": verifica che ePOS-Print sia attivo nella sua configurazione web.");
    const corpo = await res.text(); if (/success="true"/i.test(corpo)) return true;
    const code = (corpo.match(/code="([^"]*)"/i) || [])[1] || ""; throw new Error("La stampante " + (MSG_EPOS[code] || "ha rifiutato il lavoro" + (code ? " (" + code + ")" : "")) + ".");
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

