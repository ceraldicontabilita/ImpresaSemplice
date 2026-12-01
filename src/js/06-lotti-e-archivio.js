  // ── Lotti e archivio: ricerca dei lotti prodotti, scadenze e rintracciabilità (richiamo) ──
  let arProd = [], arOrig = [];
  const norm2 = (t) => String(t || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
  async function apriFatturaDelLotto(id) {
    const { data: fattura, error } = await db.from("fatture_elenco").select("*").eq("id", id).maybeSingle();
    if (error || !fattura) { avviso("Fattura del lotto non disponibile."); return; }
    await apri(fattura);
  }
  async function caricaArchivio() {
    avviso("");
    const [pr, og] = await Promise.all([
      tutteLePagine(() => db.from("produzioni").select("id,lotto_codice,quantita,unita,destinazione,modalita,prodotto_registrato:web_dati->>product,conservazione_numero:web_dati->>storageEquipment,data_produzione,scadenza,scadenza_stato,stato,annullata_motivo,ricetta:ricette(nome),ingredienti:produzioni_ingredienti(testo,esito)").order("id", { ascending: false })),
      tutteLePagine(() => db.from("produzioni_origini").select("*").order("produzione_id").order("riga_id")),
    ]);
    const errore = pr.error || og.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    arProd = pr.data || []; arOrig = og.data || [];
    disegnaArchivio();
  }
  const oggiRoma = () => new Date().toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
  function statoScadenza(x) {
    if (x.stato === "annullata") return "annullato";
    if (!x.scadenza) return "definire";
    const oggi = oggiRoma(); const lim = new Date(oggi + "T12:00:00"); lim.setDate(lim.getDate() + 3);
    if (x.scadenza < oggi) return "scaduto";
    if (x.scadenza <= lim.toLocaleDateString("sv-SE")) return "scadenza";
    return "ok";
  }
  function disegnaArchivio() {
    const q = norm2(ricercaPulita($("ar-cerca")));
    const fl = $("ar-filtro").value;
    const orig = new Map(); arOrig.forEach((o) => orig.set(o.produzione_id, [...(orig.get(o.produzione_id) || []), o]));
    const conteggi = { scadenza: 0, scaduto: 0, definire: 0 };
    arProd.forEach((x) => { const s = statoScadenza(x); if (conteggi[s] !== undefined) conteggi[s]++; });
    $("ar-n").textContent = arProd.length; $("ar-sc").textContent = conteggi.scadenza; $("ar-sd").textContent = conteggi.scaduto; $("ar-df").textContent = conteggi.definire;
    const corrisponde = (x) => {
      if (!q) return true;
      const campi = [x.lotto_codice, prNomeLotto(x), ...(x.ingredienti || []).map((i) => i.testo), ...(orig.get(x.id) || []).flatMap((o) => [o.lotto_fornitore, o.fornitore, o.fattura, o.descrizione])];
      return campi.some((c) => norm2(c).includes(q));
    };
    const origineDaVerificare = (o) => Number(o.quantita) > 0 && !String(o.lotto_fornitore || "").trim();
    const vis = arProd.filter((x) => { const s = statoScadenza(x); return corrisponde(x) && (fl === "tutti" || (fl === "scadenza" && s === "scadenza") || (fl === "scaduti" && s === "scaduto") || (fl === "definire" && s === "definire") || (fl === "annullati" && s === "annullato") || (fl === "xml-da-verificare" && s !== "annullato" && (orig.get(x.id) || []).some(origineDaVerificare))); });
    // Richiamo: se la ricerca coincide con un lotto fornitore, elenco di chi lo ha usato
    const rb = $("ar-richiamo"); rb.replaceChildren();
    if (q.length >= 3) {
      const trovati = arOrig.filter((o) => o.stato !== "annullata" && Number(o.quantita) > 0 && (norm2(o.lotto_fornitore).includes(q) || norm2(o.fornitore).includes(q) || norm2(o.fattura) === q));
      if (trovati.length) {
        const prodotti = [...new Set(trovati.map((o) => o.lotto_codice))];
        const box = el("div", { class: "card" });
        box.append(el("h3", { style: "margin:0 0 6px" }, "Rintracciabilità: " + prodotti.length + (prodotti.length === 1 ? " lotto prodotto" : " lotti prodotti") + " con «" + $("ar-cerca").value.trim() + "»"));
        const righe = prodotti.map((c) => { const p = arProd.find((x) => x.lotto_codice === c) || {}; const o = trovati.find((t) => t.lotto_codice === c);
          return c + " · " + (o.ricetta || "") + " · prodotto il " + data(o.data_produzione) + " · " + (p.destinazione || "") + " · " + (p.quantita !== undefined ? prNum(p.quantita) + " " + prUnita(p.unita) : "") + " · scadenza " + (p.scadenza ? data(p.scadenza) : "da definire") + " · da " + o.fornitore + (o.lotto_fornitore ? " lotto " + o.lotto_fornitore : " fattura " + o.fattura); });
        righe.forEach((r) => box.append(el("div", { class: "m", style: "padding:3px 0" }, r)));
        const cp = el("button", { type: "button", class: "btn small sec", style: "margin-top:8px" }, "Copia l'elenco");
        cp.addEventListener("click", async () => { try { await navigator.clipboard.writeText(righe.join("\n")); cp.textContent = "Copiato"; } catch { avviso("Copia non riuscita: selezionate il testo a mano."); } });
        box.append(cp); rb.append(box);
      }
    }
    const l = $("ar-lista"); l.replaceChildren();
    const ETICH_AR = { annullato: ["Annullato", "rosso"], scaduto: ["Scaduto", "rosso"], scadenza: ["Scade a breve", "giallo"], definire: ["Scadenza da definire", "giallo"], ok: ["In corso", "info"] };
    if (vis.length) l.append(tabellaGC([
      { t: "Lotto", forte: true, v: (x) => x.lotto_codice + " · " + prNomeLotto(x) },
      { t: "Prodotto il", v: (x) => data(x.data_produzione) },
      { t: "Destinazione", v: (x) => x.destinazione + " · " + prConservazione(x) },
      { t: "Scadenza", v: (x) => x.scadenza ? data(x.scadenza) : "da definire" },
      { t: "Stato", v: (x) => { const e = ETICH_AR[statoScadenza(x)]; return etichettaGC(e[0], e[1]); } },
      { t: "Quantità", n: true, v: (x) => el("b", {}, prNum(x.quantita) + " " + prUnita(x.unita)) },
    ], vis, { classe: (x) => { const s = statoScadenza(x); return s === "scaduto" ? "rosso" : s === "scadenza" || s === "definire" ? "giallo" : ""; }, dettaglio: (x, det) => {
      const pannello = el("section", { class: "ar-scheda", "aria-label": "Tracciabilità del lotto " + x.lotto_codice });
      const testa = el("div", { class: "ar-testa" }, el("h3", {}, "Tracciabilità del lotto"));
      if (x.stato === "registrata") {
        testa.append(pulsanteGC("Stampa / ristampa etichetta", () => apriEtichettaLotto(x), "btn small"));
      }
      pannello.append(testa);
      if (x.annullata_motivo) pannello.append(el("p", {}, "Motivo dell’annullamento: " + x.annullata_motivo));
      const origini = (orig.get(x.id) || []).filter((o) => Number(o.quantita) > 0);
      if (origini.length) {
        pannello.append(el("h4", {}, "Ingredienti scaricati"));
        const righe = el("ul", { class: "ar-origini" });
        const campo = (titolo, valore) => el("div", {}, el("small", {}, titolo), valore);
        for (const o of origini) {
          const fattura = [o.fattura, data(o.data_fattura)].filter(Boolean).join(" · ");
          righe.append(el("li", {},
            el("div", {}, el("strong", {}, o.descrizione || "Ingrediente"), el("span", { class: "ar-fornitore" }, o.fornitore || "Fornitore non indicato")),
            campo("Quantità", [prNum(o.quantita), o.unita].filter(Boolean).join(" ")),
            campo("Fattura", o.fattura_id
              ? pulsanteGC(fattura || "Apri fattura", () => apriFatturaDelLotto(o.fattura_id), "small sec")
              : fattura || "Non indicata"),
            campo("Lotto fornitore", o.lotto_fornitore || "Lotto non rilevato nell’XML · da verificare su etichetta o DDT")));
        }
        pannello.append(righe);
      }
      const mancanti = lista(x.ingredienti).filter((i) => !["scaricato", "saltato"].includes(i.esito));
      if (mancanti.length) {
        pannello.append(el("h4", {}, "Ingredienti senza scarico automatico"),
          el("ul", { class: "ar-mancanti" }, mancanti.map((i) => el("li", {}, i.testo))));
      }
      if (!origini.length && !mancanti.length) pannello.append(el("p", { class: "muted" }, "Nessun ingrediente registrato per questo lotto."));
      det.replaceChildren(pannello);
    } }));
    if (!vis.length) l.append(el("p", { class: "muted" }, arProd.length ? "Nessun lotto con questa ricerca." : "Nessun lotto: si creano da Lotti › Produzione."));
  }
  $("ar-cerca").addEventListener("input", disegnaArchivio); $("ar-filtro").addEventListener("change", disegnaArchivio);

