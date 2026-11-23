  // ── Oggi: una sola lista di ciò che chiede una risposta, ogni voce porta alla sua scheda ──
  const vaiA = (h) => { location.hash = "#/" + h; };
  async function caricaOggi() {
    avviso(""); $("og-data").textContent = new Date().toLocaleDateString("it-IT", { weekday: "long", day: "numeric", month: "long", year: "numeric", timeZone: "Europe/Rome" });
    const ieri = new Date(oggiRoma() + "T12:00:00"); ieri.setDate(ieri.getDate() - 1); const ieriS = ieri.toISOString().slice(0, 10);
    const [ar, ca, lv, bv, sc, fp, di, cm, cp] = await Promise.all([
      tutteLePagine(() => db.from("magazzino_articoli").select("prima_data,nome_nostro_id").order("soggetto_id").order("chiave").order("unita").order("nome_nostro_id")), db.from("ordini_carrello").select("automatica").is("ordine_id", null).is("rimossa_il", null),
      db.from("lavagna_magazzino").select("id").eq("stato", "da_prendere"), db.from("banco_giornata_elenco").select("chiuso,data").in("data", [oggiRoma(), ieriS]),
      db.from("schede_tecniche_mancanti").select("nome_nostro_id"), tutteLePagine(() => db.from("fatture_da_pagare").select("importo,stato").order("id")), db.from("dipendenti_elenco").select("attivo,pin_impostato").limit(500),
      tutteLePagine(() => db.from("controllo_mattina").select("tipo,residuo").order("tipo").order("fattura_id")), db.from("carte_personali_riepilogo").select("da_rimborsare")]);
    const n = (r) => (r.data || []).length, l = $("og-lista"); l.replaceChildren(); const pl = (k, u, m) => k + " " + (k === 1 ? u : m);
    // Controllo di ogni mattina (20/11/2026): ancora da pagare e addebiti diretti (vista controllo_mattina, scritta ogni giorno in controllo_mattina_giorni)
    const cmRighe = (t) => (cm.data || []).filter((x) => x.tipo === t), cmTot = (t) => cmRighe(t).reduce((a, x) => a + Number(x.residuo || 0), 0);
    const voci = [
      [pl(n(fp), "fattura", "fatture") + " del 2026 senza pagamento registrato (" + euro((fp.data || []).reduce((a, x) => a + Number(x.importo || 0), 0)) + ")", n(fp), "s3/pagare", "rosso"],
      [pl(cmRighe("ancora_da_pagare").length, "fattura", "fatture") + " ancora da pagare o da chiarire, residuo " + euro(cmTot("ancora_da_pagare")), cmRighe("ancora_da_pagare").length, "s3/collegare", "rosso"],
      ["Addebiti diretti non arrivati dopo oltre 45 giorni dalla fattura: " + cmRighe("addebito_diretto_in_ritardo").length + ", residuo " + euro(cmTot("addebito_diretto_in_ritardo")) + " (da controllare in banca)", cmRighe("addebito_diretto_in_ritardo").length, "s3/collegare", "rosso"],
      ["Da rimborsare con carte personali: " + euro((cp.data || []).reduce((t, x) => t + Number(x.da_rimborsare || 0), 0)) + " (registra il rimborso dalla cassa)", (cp.data || []).filter((x) => Number(x.da_rimborsare) > 0.004).length, "s3/cartepers", "giallo"],
      ["Addebiti diretti non ancora scaduti (fattura di 45 giorni o meno): " + cmRighe("addebito_diretto_atteso").length + ", " + euro(cmTot("addebito_diretto_atteso")) + " (si aspetta l'addebito in banca)", cmRighe("addebito_diretto_atteso").length, "s3/collegare", "info"],
      [pl((ca.data || []).filter((x) => x.automatica).length, "prodotto sotto scorta", "prodotti sotto scorta") + " nel carrello da confermare, " + pl(n(ca), "riga", "righe") + " in tutto", (ca.data || []).length, "s14/ordini", "giallo"],
      [pl(n(lv), "prodotto", "prodotti") + " sulla lavagna da prendere dal magazzino", n(lv), "s14/lavagna", "giallo"],
      [pl((bv.data || []).filter((x) => !x.chiuso).length, "prodotto mandato", "prodotti mandati") + " al banco senza i venduti registrati (oggi e ieri)", (bv.data || []).filter((x) => !x.chiuso).length, "s3/cassa", "giallo"],
      [pl((ar.data || []).filter((x) => giorniDa(x.prima_data) > 30).length, "articolo", "articoli") + " in magazzino con il lotto più vecchio oltre 30 giorni", (ar.data || []).filter((x) => giorniDa(x.prima_data) > 30).length, "s14/magazzino", "giallo"],
      [pl(n(sc), "prodotto usato", "prodotti usati") + " nelle ricette senza scheda tecnica confermata", n(sc), "s14/associa", "giallo"],
      [pl((ar.data || []).filter((x) => !x.nome_nostro_id).length, "articolo", "articoli") + " in magazzino senza nome nostro (dizionario)", (ar.data || []).filter((x) => !x.nome_nostro_id).length, "s14/associa", "info"],
      [pl((di.data || []).filter((x) => x.attivo && !x.pin_impostato).length, "dipendente attivo", "dipendenti attivi") + " senza PIN per il tablet", (di.data || []).filter((x) => x.attivo && !x.pin_impostato).length, "s11/anagrafica", "info"],
    ];
    const aperte = voci.filter((v) => v[1] > 0);
    if (!aperte.length) l.append(el("p", { class: "msg ok" }, "Niente da fare: tutto in ordine."));
    if (aperte.length) l.append(tabellaGC([
      { t: "Priorità", v: ([, , , c]) => etichettaGC(c === "rosso" ? "Urgente" : c === "giallo" ? "Da guardare" : "Quando puoi", c === "rosso" ? "rosso" : c === "giallo" ? "giallo" : "info") },
      { t: "Da fare", forte: true, v: ([t]) => t },
      { t: "Azione", az: true, v: ([, , h]) => pulsanteGC("Apri ›", () => vaiA(h), "btn small") },
    ], aperte, { classe: ([, , , c]) => c === "rosso" || c === "giallo" ? c : "", clic: ([, , h]) => vaiA(h) }));
  }
