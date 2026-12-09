  // ── Prima nota banca: acquisti di una rata della carta (09/12/2026) ──
  // Dall'addebito mensile «SPESA CON CARTA DI CREDITO NEXI» si apre l'elenco degli acquisti di quell'estratto (funzione carta_addebito_dettaglio),
  // con la fattura collegata. Per le fatture estere si usa lo stesso motore dell'autofattura della pagina Fatture estere:
  // registrazione dell'autofattura emessa su Aruba, «non dovuta», e l'avviso al commercialista che il controllo giornaliero crea da solo.
  const addebitoCarta = (x) => !!x && Number(x.uscita) > 0 && x.movimento_id != null && /carta di credito|nexi/i.test(x.descrizione || "");
  function bottoneAddebitoCarta(x) {
    const b = el("button", { type: "button", class: "btn small", title: "Acquisti e fatture di questa rata della carta" }, "Acquisti della carta");
    b.addEventListener("click", (e) => { e.stopPropagation(); apriAddebitoCarta(x); });
    return b;
  }
  function testoPerAruba(r, e) {
    const iva = Math.round(Number(r.importo) * 22) / 100;
    return ["Autofattura " + ((e.tipo_proposto || "").slice(0, 4) || "TD17") + " – dati per Aruba",
      "Fornitore: " + e.fornitore + " (" + e.paese + ")",
      "Fattura n. " + (e.numero || "–") + " del " + (e.data ? data(e.data) : "–") + " · " + importoValuta(e.totale, e.valuta),
      "Descrizione: integrazione della fattura n. " + (e.numero || "–") + " del " + (e.data ? data(e.data) : "–") + " di " + e.fornitore + " per servizi",
      "Imponibile in euro (addebito carta del " + data(r.data) + "): " + euro(r.importo) + " (da confermare col cambio del giorno della fattura)",
      "IVA 22%: " + euro(iva), "Scadenza: " + (e.scadenza_integrazione ? data(e.scadenza_integrazione) : "–")].join("\n");
  }
  async function apriAddebitoCarta(x) {
    const sopra = el("div", { style: "position:fixed;inset:0;z-index:90;background:#0006;overflow:auto;padding:16px;display:flex;align-items:flex-start;justify-content:center" });
    const box = el("div", { class: "card", style: "background:var(--pannello,#fff);width:min(1000px,100%);margin:3vh 0;padding:20px" });
    const corpo = el("div", {});
    box.append(el("div", { class: "row" }, el("h2", {}, "Acquisti della rata carta"), pulsanteGC("Chiudi", () => sopra.remove(), "small sec")), corpo);
    sopra.append(box); sopra.addEventListener("click", (e) => { if (e.target === sopra) sopra.remove(); }); document.body.append(sopra);
    const carica = async () => {
      corpo.textContent = "Carico gli acquisti…";
      const r = await db.rpc("carta_addebito_dettaglio", { p_movimento: x.movimento_id });
      if (r.error) { corpo.textContent = "Lettura non riuscita: " + r.error.message; return; }
      const d = r.data; corpo.replaceChildren();
      if (!d) { corpo.append(el("p", { class: "muted" }, "Questo movimento non è l'addebito di una carta.")); return; }
      if (!d.estratto) { corpo.append(el("p", {}, d.motivo || "Estratto carta non trovato.")); return; }
      const s = d.estratto, righe = d.righe || [];
      const quadra = Math.round((Number(s.acquisti) - Number(s.rimborsi) + Number(s.bollo || 0) + Number(s.spese_invio || 0) - Number(s.addebito)) * 100) / 100;
      corpo.append(
        el("p", {}, "Carta " + s.carta + " · estratto chiuso il " + data(s.chiusura) + " · addebitato in banca ", el("b", {}, euro(s.addebito))),
        el("p", { class: "muted" }, "Acquisti " + euro(s.acquisti) + " · rimborsi " + euro(s.rimborsi) + " · bollo e spese " + euro(Number(s.bollo || 0) + Number(s.spese_invio || 0)) + " · " + (quadra === 0 ? "quadra con l'addebito" : "differenza con l'addebito " + euro(quadra))));
      const estere = righe.filter((y) => y.estera);
      const daEmettere = estere.filter((y) => /da emettere/.test(y.estera.stato_autofattura || ""));
      if (estere.length) corpo.append(el("p", {}, etichettaGC(estere.length + (estere.length === 1 ? " fattura estera" : " fatture estere"), "info"), " ",
        daEmettere.length ? etichettaGC(daEmettere.length + " autofatture da emettere", "rosso") : etichettaGC("autofatture a posto", "fatto")));
      // Stato completo dell'autofattura per ogni fattura estera: serve al modulo di registrazione.
      const ids = estere.map((y) => y.estera.documento_id), pieni = new Map();
      if (ids.length) {
        const c = await db.from("fatture_estere_autofattura_controllo").select("*").in("documento_id", ids);
        if (!c.error) (c.data || []).forEach((v) => pieni.set(String(v.documento_id), v));
      }
      if (!righe.length) { corpo.append(el("p", { class: "muted" }, "L'estratto non ha righe di acquisto.")); return; }
      corpo.append(tabellaGC([
        { t: "Data", forte: true, v: (y) => data(y.data) },
        { t: "Acquisto", v: (y) => y.descrizione },
        { t: "Importo", n: true, v: (y) => el("b", { class: Number(y.importo) < 0 ? "pos" : "" }, euro(y.importo)) },
        { t: "Fornitore e fattura", v: (y) => y.estera ? y.estera.fornitore + " · n. " + (y.estera.numero || "–") + " · " + importoValuta(y.estera.totale, y.estera.valuta)
          : (y.fatture || []).length ? (y.fatture || []).map((f) => f.fornitore + " n. " + f.numero).join(" / ") + " (per importo)" : (y.tipo === "rimborso" ? "rimborso" : "nessuna fattura collegata") },
        { t: "Autofattura", v: (y) => y.estera ? etichettaGC(y.estera.stato_autofattura || "da verificare", AF_COLORE[y.estera.stato_autofattura] || "neutro") : "–" },
      ], righe, {
        classe: (y) => (y.estera && /da emettere/.test(y.estera.stato_autofattura || "") ? "giallo" : ""),
        dettaglio: (y, det) => {
          det.replaceChildren();
          if (!y.estera) {
            det.append(el("p", { class: "muted" }, (y.fatture || []).length ? "Fattura collegata solo per importo uguale in Prima nota carta: da confermare." : "Nessuna fattura collegata a questo acquisto."));
            return;
          }
          const e = y.estera, pieno = pieni.get(String(e.documento_id));
          det.append(el("p", {}, e.fornitore + " (" + e.paese + ") · fattura " + (e.numero || "–") + " del " + (e.data ? data(e.data) : "–") + " · " + importoValuta(e.totale, e.valuta) + " · addebitata " + euro(y.importo)),
            el("p", { class: "muted" }, (e.tipo_proposto || "") + (e.scadenza_integrazione ? " · scadenza " + data(e.scadenza_integrazione) : "")));
          if (!pieno) { det.append(el("p", { class: "muted" }, "Stato dell'autofattura non disponibile.")); return; }
          const copia = pulsanteGC("Copia i dati per Aruba", async () => {
            try { await navigator.clipboard.writeText(testoPerAruba(y, e)); avviso("Dati copiati: incollali in Aruba.", true); } catch (_) { window.prompt("Copia i dati per Aruba:", testoPerAruba(y, e)); }
          }, "small sec");
          det.append(el("div", { class: "row" }, copia));
          // Stesso modulo della pagina Fatture estere: registra l'autofattura emessa su Aruba, o la dichiara non dovuta.
          moduloAutofattura({ documento_id: e.documento_id, tipo_proposto: e.tipo_proposto, af: pieno }, det, carica);
          det.append(el("p", { class: "muted" }, "Il commercialista è avvisato dal controllo automatico delle fatture estere; l'avviso si chiude da solo quando l'autofattura è registrata."));
        },
      }));
    };
    await carica();
  }
