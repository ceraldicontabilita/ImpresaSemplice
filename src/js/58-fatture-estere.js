  // ── Fatture estere: lette dai PDF (migrazione 0050). La pagina legge e basta. ──
  let estere = [];
  const importoValuta = (v, val) => v === null || v === undefined ? "non letto"
    : (val && val !== "EUR" ? Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + " " + val : euro(v));
  async function caricaEstere() {
    const copia = await listaCopia({ nome: "estere", lista: "fatture_estere", tabella: "fatture_estere_elenco", colData: "data", colChiave: "documento_id" });
    if (copia.error) { avviso("Lettura non riuscita: " + copia.error.message); return; }
    estere = copia.data;
    const anni = [...new Set(estere.map((x) => x.data ? x.data.slice(0, 4) : ""))].sort().reverse();
    const sel = $("fe-anno"); const prima = sel.value; sel.replaceChildren();
    anni.forEach((a) => sel.append(el("option", { value: a }, a ? "Anno " + a + (a < "2026" ? " (storico)" : "") : "Senza data")));
    const annoCorrente = String(new Date().getFullYear());
    const preferito = anni.includes(annoCorrente) ? annoCorrente : anni.find(Boolean);
    sel.value = sel.dataset.inizializzato && anni.includes(prima) ? prima : (preferito || "");
    if (anni.length) sel.dataset.inizializzato = "1";
    disegnaEstere();
  }
  function disegnaEstere() {
    const a = $("fe-anno").value, fl = $("fe-filtro").value;
    const righe = estere.filter((x) => (x.data ? x.data.slice(0, 4) : "") === a)
      .filter((x) => !fl || (fl === "commercialista" ? x.avviso_commercialista : fl === "pagamento" ? x.avviso_pagamento : x.anomalia));
    const eur = righe.filter((x) => x.valuta === "EUR" && x.totale !== null);
    $("fe-n").textContent = righe.length;
    $("fe-eur").textContent = eur.length ? euro(eur.reduce((s, x) => s + Number(x.totale), 0)) : "–";
    $("fe-com").textContent = righe.filter((x) => x.avviso_commercialista).length;
    $("fe-pag").textContent = righe.filter((x) => x.avviso_pagamento).length;
    const l = $("fe-lista"); l.replaceChildren();
    if (!righe.length) l.append(el("p", { class: "muted" }, "Nessuna fattura estera per questa scelta."));
    if (!righe.length) return;
    l.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (x) => x.fornitore + " · " + x.paese },
      { t: "Numero", v: (x) => x.numero ? x.numero : "non letto" },
      { t: "Data", v: (x) => x.periodo_documento_al === x.data && x.data ? data(x.data) + " · fine periodo" : (x.data ? data(x.data) : "non letta") },
      { t: "Stato", v: (x) => {
        const t = el("span", {});
        if (x.storica) t.append(etichettaGC("storica", "info"));
        if (x.avviso_commercialista) t.append(etichettaGC("da verificare con lo studio", "giallo"));
        if (x.canale_prova) t.append(etichettaGC(x.canale_prova, "info"));
        else if (x.paypal_id) t.append(etichettaGC("pagata con PayPal", "info"));
        else if (x.movimento_id) t.append(etichettaGC("pagata in banca", "info"));
        else if (x.avviso_pagamento) t.append(etichettaGC("pagamento da agganciare", "giallo"));
        if (x.anomalia) t.append(etichettaGC(x.anomalia, "rosso"));
        return t.childNodes.length ? t : ""; } },
      { t: "Tipo", v: (x) => x.servizi === true ? "servizi" : x.servizi === false ? "beni" : "" },
      { t: "Totale", n: true, v: (x) => el("b", {}, importoValuta(x.totale, x.valuta)) },
    ], righe, {
      classe: (x) => x.anomalia ? "rosso" : x.avviso_commercialista ? "giallo" : "",
      dettaglio: async (x, det) => {
      const tb = el("table", { style: "width:100%" }); det.replaceChildren(tb);
      [["Partita IVA estera", x.id_iva], ["Totale", importoValuta(x.totale, x.valuta)],
       ["Imponibile", x.imponibile === null ? "non letto" : importoValuta(x.imponibile, x.valuta)],
       ["IVA esposta", x.imposta === null ? (x.inversione_contabile ? "nessuna (inversione contabile o esente)" : "non letta") : importoValuta(x.imposta, x.valuta)],
       ["Proposta per il commercialista", x.tipo_proposto],
       ["Periodo fatturato nel PDF", x.periodo_documento_dal && x.periodo_documento_al ? data(x.periodo_documento_dal) + " – " + data(x.periodo_documento_al) : ""],
       ["Emissione indicata nel documento", x.periodo_documento_al === x.data && x.data ? "Data di emissione distinta da verificare" : ""],
       ["Ricezione del documento", x.data_ricezione ? data(x.data_ricezione) + (x.fonte_ricezione ? " (" + x.fonte_ricezione + ")" : "") : "Da documentare"],
       ["Promemoria per lo studio", x.data_promemoria_studio ? data(x.data_promemoria_studio) + " · data proposta dal gestionale" : (x.avviso_commercialista ? "Scadenza da verificare" : "")],
       ["Pagamento", x.pagamento || "Da verificare"],
       ["Riferimento ordine", x.ordine_fornitore],
       ["Transazione", x.paypal_id || x.movimento_sumup_codice || (x.movimento_id ? "Movimento banca " + x.movimento_id : "")],
       ["Data addebito", (x.data_carta || x.data_sumup || x.data_paypal || x.data_pagamento) ? data(x.data_carta || x.data_sumup || x.data_paypal || x.data_pagamento) : ""],
       ["Periodo del resoconto", x.periodo_commissioni_dal && x.periodo_commissioni_al ? data(x.periodo_commissioni_dal) + " – " + data(x.periodo_commissioni_al) : ""]].filter(([, v]) => v !== null && v !== undefined && v !== "").forEach(([k, v]) => { const r = el("tr"); r.append(el("td", {}, k), el("td", { style: "overflow-wrap:anywhere" }, v || "")); tb.append(r); });
      if (x.avviso_commercialista) det.append(el("p", { class: "muted" }, "Avviso per il commercialista: " + x.avviso_commercialista));
      const linkProva = (url, testo) => det.append(el("p", {}, el("a", { href: url, target: "_blank", rel: "noopener noreferrer" }, testo)));
      if (x.drive_prova_pagamento) linkProva(originaleArchivioUrl(x.drive_prova_pagamento), "Apri estratto o resoconto");
      const gmail = "https://mail.google.com/mail/u/" + (x.gmail_casella ? "?authuser=" + encodeURIComponent(x.gmail_casella) : "0/") + "#";
      if (x.gmail_messaggio) linkProva(gmail + "all/" + encodeURIComponent(x.gmail_messaggio), "Apri comunicazione originale");
      const termini = [x.ordine_fornitore, x.numero].filter(Boolean).map((s) => '"' + String(s).replace(/["{}]/g, " ").trim() + '"');
      if (termini.length) linkProva(gmail + "search/" + encodeURIComponent("{" + termini.join(" ") + "}"), "Cerca numero fattura o ordine in Gmail");
      if (x.fornitore) linkProva(gmail + "search/" + encodeURIComponent('"' + String(x.fornitore).replace(/["{}]/g, " ").trim() + '"'), "Cerca la corrispondenza del fornitore");
      if (x.documento_id || x.drive_id) det.append(el("a", { href: originaleArchivioDocumentoUrl(x.documento_id, x.drive_id), target: "_blank", rel: "noopener", class: "m" }, "Apri originale ›"));
      if (x.paypal_id) {
        const prova = el("p", { class: "muted" }, "Ricerca estratto PayPal…");
        det.append(prova);
        const { data: pagamento, error } = await db.from("paypal_elenco").select("drive_id").eq("transaction_id", x.paypal_id).maybeSingle();
        if (error) prova.textContent = "Lettura dell’estratto PayPal non riuscita.";
        else if (!pagamento || !pagamento.drive_id) prova.textContent = "Estratto PDF PayPal da reperire.";
        else prova.replaceChildren(el("a", { href: originaleArchivioUrl(pagamento.drive_id), target: "_blank", rel: "noopener noreferrer" }, "Apri estratto PayPal"));
      }
      },
    }));
  }
  $("fe-anno").addEventListener("change", disegnaEstere);
  $("fe-filtro").addEventListener("change", disegnaEstere);


