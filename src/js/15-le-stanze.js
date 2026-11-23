  // ── Le stanze: pagina di partenza. Solo letture da viste già usate nelle altre pagine. ──
  async function caricaStanze() {
    avviso("");
    const [fp, pr, fc, di, ca, lv] = await Promise.all([
      tutteLePagine(() => db.from("fatture_da_pagare").select("importo").order("id")),
      tutteLePagine(() => db.from("banca_proposte_collegamento").select("fattura_id").order("fattura_id").order("movimento_id")),
      tutteLePagine(() => db.from("fatture_pagamento_controllo").select("id").in("stato", ["banca_da_collegare", "misto_da_decidere", "senza_metodo", "cassa_da_verificare"]).order("id")),
      db.from("dipendenti_elenco").select("attivo,pin_impostato").limit(500),
      db.from("ordini_carrello").select("automatica").is("ordine_id", null).is("rimossa_il", null),
      db.from("lavagna_magazzino").select("id").eq("stato", "da_prendere")]);
    // dato non letto = vuoto, mai zero
    const n = (r, f) => r.error ? null : (f ? (r.data || []).filter(f) : (r.data || [])).length;
    const tot = fp.error ? null : (fp.data || []).reduce((a, x) => a + Number(x.importo || 0), 0);
    const stanze = [
      { nome: "Contabilità", cosa: "Fatture, banca, cassa e pagamenti.",
        aspetta: [[n(fp), "fatture del 2026 senza pagamento" + (tot === null ? "" : " (" + euro(tot) + ")"), "s3/pagare"], [n(pr), "proposte di collegamento tra banca e fatture", "s3/collegare"], [n(fc), "fatture con il pagamento da decidere", "s3/collegare"]],
        vai: [["Fatture", "s2/fatture"], ["Da pagare", "s3/pagare"], ["Da collegare", "s3/collegare"], ["Conti", "s3/conti"], ["Prima nota", "s3/registrazioni"], ["Assegni", "s3/assegni"]] },
      { nome: "Personale", cosa: "Collaboratori e paghe.",
        aspetta: [[n(di, (x) => x.attivo), "collaboratori attivi", "s11/anagrafica"], [n(di, (x) => x.attivo && !x.pin_impostato), "collaboratori attivi senza PIN per il tablet", "s11/anagrafica"]],
        vai: [["Paghe", "s12/cedolini"], ["Anagrafica", "s11/anagrafica"]] },
      { nome: "Laboratorio", cosa: "Magazzino, ricette, produzione e HACCP.",
        aspetta: [[n(ca), "righe nel carrello da confermare", "s14/ordini"], [n(lv), "prodotti sulla lavagna da prendere", "s14/lavagna"]],
        vai: [["Magazzino", "s14/magazzino"], ["Ricette", "s14/ricette"], ["Produzione", "s14/produzione"], ["Ordini", "s14/ordini"], ["HACCP", "s15/haccp"]] },
      { nome: "Menu", cosa: "La carta, i prodotti e il QR.", aspetta: [],
        vai: [["Vetrina", "s18/vetrina"], ["Prodotti", "s18/prodotti"], ["Carta e QR", "s18/carta"]] },
      { nome: "B&B", cosa: "Colazioni per le strutture.", aspetta: [],
        vai: [["Ordini del giorno", "s19/ordini-del-giorno"], ["Strutture", "s19/strutture"], ["Camere", "s19/camere"], ["Incassi", "s19/incassi"]] },
    ];
    const l = $("st-porte"); l.replaceChildren();
    stanze.forEach((z) => {
      const p = el("section", { class: "porta" }, el("h2", {}, z.nome), el("p", { class: "cosa" }, z.cosa));
      if (z.aspetta.length) {
        const ul = el("ul", { class: "aspetta" });
        z.aspetta.forEach(([k, t]) => ul.append(el("li", { class: k ? "" : "calmo" }, el("b", {}, k === null ? "" : String(k)), el("span", {}, k === null ? t + ": non letto" : t))));
        p.append(ul);
      }
      const riga = el("div", { class: "vai" });
      z.vai.forEach(([t, h]) => { const b = el("button", { type: "button", class: "sec" }, t); b.addEventListener("click", () => vaiA(h)); riga.append(b); });
      p.append(riga); l.append(p);
    });
  }
