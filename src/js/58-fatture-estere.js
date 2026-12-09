  // ── Fatture estere: lette dai PDF (migrazione 0050). Autofattura, ritardo e ravvedimento proposto (08/12/2026). ──
  let estere = [];
  let ravvedimenti = [];
  let statoAutofatture = "";
  const importoValuta = (v, val) => v === null || v === undefined ? "non letto"
    : (val && val !== "EUR" ? Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + " " + val : euro(v));
  const AF_COLORE = { "emessa nei termini": "fatto", "emessa in ritardo": "rosso", "da emettere": "giallo",
    "scaduta: da emettere": "rosso", "non dovuta": "info", "da verificare: IVA esposta": "giallo", "scadenza da verificare": "giallo", storica: "info" };
  const afMancante = (x) => x.af && (x.af.stato_autofattura === "da emettere" || x.af.stato_autofattura === "scaduta: da emettere");
  const afRitardo = (x) => x.af && (x.af.stato_autofattura === "emessa in ritardo" || x.af.stato_autofattura === "scaduta: da emettere");
  function testoAutofattura(af) {
    if (!af) return "";
    const s = af.stato_autofattura;
    if (s === "emessa nei termini" || s === "emessa in ritardo") return (af.autofattura_numero || "") + " · inviata il " + data(af.autofattura_inviata_il);
    if (s === "da emettere") return "entro il " + data(af.scadenza_integrazione);
    if (s === "scaduta: da emettere") return "scaduta il " + data(af.scadenza_integrazione) + " · " + af.giorni_ritardo + " giorni";
    return "";
  }
  async function caricaEstere() {
    const copia = await listaCopia({ nome: "estere", lista: "fatture_estere", tabella: "fatture_estere_elenco", colData: "data", colChiave: "documento_id" });
    if (copia.error) { avviso("Lettura non riuscita: " + copia.error.message); return; }
    // Stato dell'autofattura e ravvedimento proposto: viste piccole, lette per intero a ogni apertura.
    const [ctrl, rav] = await Promise.all([
      db.from("fatture_estere_autofattura_controllo").select("*"),
      db.from("fatture_estere_ravvedimento_proposto").select("*").order("violazione_il"),
    ]);
    statoAutofatture = ctrl.error || rav.error ? "Controllo dell’autofattura non disponibile: " + (ctrl.error || rav.error).message : "";
    const perDoc = new Map((ctrl.data || []).map((c) => [String(c.documento_id), c]));
    estere = copia.data.map((x) => ({ ...x, af: perDoc.get(String(x.documento_id)) || null }));
    ravvedimenti = rav.data || [];
    const anni = [...new Set(estere.map((x) => x.data ? x.data.slice(0, 4) : ""))].sort().reverse();
    const sel = $("fe-anno"); const prima = sel.value; sel.replaceChildren();
    anni.forEach((a) => sel.append(el("option", { value: a }, a ? "Anno " + a + (a < "2026" ? " (storico)" : "") : "Senza data")));
    const annoCorrente = String(new Date().getFullYear());
    const preferito = anni.includes(annoCorrente) ? annoCorrente : anni.find(Boolean);
    sel.value = sel.dataset.inizializzato && anni.includes(prima) ? prima : (preferito || "");
    if (anni.length) sel.dataset.inizializzato = "1";
    disegnaEstere();
  }
  function disegnaRavvedimenti(anno) {
    const box = $("fe-rav"); if (!box) return;
    box.replaceChildren();
    if (statoAutofatture) { box.append(el("p", { class: "muted" }, statoAutofatture)); return; }
    const righe = ravvedimenti.filter((r) => !anno || String(r.anno_riferimento) === anno);
    if (!righe.length) return;
    const totale = righe.reduce((s, r) => s + Number(r.sanzione_ridotta), 0);
    box.append(el("h3", {}, "Ravvedimento proposto: " + euro(totale) + " con codice tributo 8911"));
    box.append(el("p", { class: "muted" }, "Autofatture inviate dopo il 15 del mese successivo alla ricezione. Art. 6, c. 9-bis, D.Lgs. 471/1997: sanzione minima 500 € per fornitore e liquidazione, ridotta con il ravvedimento (1/9 entro 90 giorni, 1/8 entro il 30 aprile dell'anno dopo, poi 1/7). Nessun interesse: l'IVA si compensa nella stessa liquidazione. È una proposta da confermare con lo studio; il debito nasce solo con l'F24 pagato."));
    box.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (r) => r.fornitore },
      { t: "Liquidazione", v: (r) => r.mese_liquidazione ? r.mese_liquidazione.slice(5, 7) + "/" + r.mese_liquidazione.slice(0, 4) : "" },
      { t: "Scadenza mancata", v: (r) => data(r.violazione_il) },
      { t: "Fatture", n: true, v: (r) => String(r.fatture) },
      { t: "Riduzione", v: (r) => r.riduzione + " (" + r.lettera + ")" },
      { t: "Stato", v: (r) => etichettaGC(r.stato_proposta, r.da_emettere > 0 ? "rosso" : "giallo") },
      { t: "Sanzione F24", n: true, v: (r) => el("b", {}, euro(r.sanzione_ridotta)) },
    ], righe, {
      dettaglio: (r, det) => {
        det.replaceChildren(el("p", {}, "F24 sezione Erario: codice tributo 8911, anno di riferimento " + r.anno_riferimento + ", importo " + euro(r.sanzione_ridotta) + "."),
          el("p", { class: "muted" }, "Fatture: " + (r.numeri_fatture || []).filter(Boolean).join(", ") + (r.autofatture && r.autofatture.length ? " · autofatture: " + r.autofatture.join(", ") : "")),
          el("p", { class: "muted" }, r.da_emettere > 0 ? "Prima emettere su Aruba le autofatture mancanti: il ravvedimento si completa con l'autofattura e il pagamento." : "Calcolo a oggi: se il pagamento slitta oltre il 30 aprile dell'anno dopo la riduzione passa a 1/7."));
      },
    }));
  }
  function moduloAutofattura(x, det, dopo) {
    const af = x.af;
    if (!af) return;
    const riga = (k, v) => { const r = el("tr"); r.append(el("td", {}, k), el("td", { style: "overflow-wrap:anywhere" }, v)); return r; };
    const tb = el("table", { style: "width:100%" });
    tb.append(riga("Autofattura", etichettaGC(af.stato_autofattura, AF_COLORE[af.stato_autofattura] || "neutro")));
    if (af.autofattura_numero) {
      tb.append(riga("Numero e data", af.autofattura_numero + " del " + data(af.autofattura_data) + (af.autofattura_tipo ? " · " + af.autofattura_tipo : "")));
      tb.append(riga("Inviata allo SdI", data(af.autofattura_inviata_il) + " · " + (af.autofattura_fonte === "xml_sdi" ? "XML dello SdI" : "dichiarata da " + (af.autofattura_dichiarata_da || "titolare"))));
    }
    if (af.scadenza_integrazione) tb.append(riga("Scadenza", data(af.scadenza_integrazione) + (af.giorni_ritardo ? " · ritardo di " + af.giorni_ritardo + " giorni" : "")));
    if (af.autofattura_non_dovuta) tb.append(riga("Non dovuta", af.autofattura_non_dovuta));
    det.append(el("h4", {}, "Autofattura"), tb);
    const ricarica = async () => { if (dopo) await dopo(); else await caricaEstere(); };
    if (af.autofattura_numero) {
      det.append(pulsanteGC("Togli l'autofattura", async (b) => {
        const m = window.prompt("Perché togli l'autofattura " + af.autofattura_numero + "?"); if (!m || !m.trim()) return;
        b.disabled = true; const { error } = await db.rpc("fattura_estera_togli_autofattura", { p_fattura: x.documento_id, p_motivo: m.trim() });
        if (error) { avviso("Non salvato: " + error.message); b.disabled = false; return; }
        avviso("Autofattura tolta. La riga resta nella storia.", true); ricarica();
      }, "small sec"));
      return;
    }
    if (af.stato_autofattura === "non dovuta") {
      det.append(pulsanteGC("Torna dovuta", async (b) => {
        b.disabled = true; const { error } = await db.rpc("fattura_estera_autofattura_non_dovuta", { p_fattura: x.documento_id, p_motivo: null });
        if (error) { avviso("Non salvato: " + error.message); b.disabled = false; return; }
        ricarica();
      }, "small sec"));
      return;
    }
    // Registrare l'autofattura emessa su Aruba: numero, data del documento e data di invio allo SdI.
    const tipo = (x.tipo_proposto || "").slice(0, 4);
    const numero = el("input", { type: "text", placeholder: "Numero (es. AF01 15/26)", "aria-label": "Numero dell'autofattura" });
    const dataDoc = el("input", { type: "date", "aria-label": "Data del documento" });
    const inviata = el("input", { type: "date", "aria-label": "Data di invio allo SdI" });
    const selTipo = el("select", { "aria-label": "Tipo documento" });
    ["TD17", "TD18", "TD19"].forEach((t) => { const o = el("option", { value: t }, t); if (t === tipo) o.selected = true; selTipo.append(o); });
    const modulo = el("div", { class: "row" });
    modulo.append(numero, el("label", {}, "Data ", dataDoc), el("label", {}, "Inviata il ", inviata), selTipo,
      pulsanteGC("Registra l'autofattura", async (b) => {
        if (!numero.value.trim() || !dataDoc.value) { avviso("Servono numero e data dell'autofattura."); return; }
        b.disabled = true;
        const { error } = await db.rpc("fattura_estera_registra_autofattura", { p_fattura: x.documento_id, p_numero: numero.value.trim(),
          p_data: dataDoc.value, p_inviata_il: inviata.value || dataDoc.value, p_tipo: selTipo.value, p_fattura_xml: null, p_nota: null });
        if (error) { avviso("Non salvato: " + error.message); b.disabled = false; return; }
        avviso("Autofattura registrata.", true); ricarica();
      }),
      pulsanteGC("Non dovuta", async (b) => {
        const m = window.prompt("Perché l'autofattura non è dovuta? (per esempio: pagata con carta personale)"); if (!m || !m.trim()) return;
        b.disabled = true; const { error } = await db.rpc("fattura_estera_autofattura_non_dovuta", { p_fattura: x.documento_id, p_motivo: m.trim() });
        if (error) { avviso("Non salvato: " + error.message); b.disabled = false; return; }
        ricarica();
      }, "small sec"));
    det.append(el("p", { class: "muted" }, "Autofattura emessa su Aruba: scrivi numero, data e giorno di invio allo SdI. Il giorno di invio decide se è nei termini."), modulo);
  }
  function disegnaEstere() {
    const a = $("fe-anno").value, fl = $("fe-filtro").value;
    const righe = estere.filter((x) => (x.data ? x.data.slice(0, 4) : "") === a)
      .filter((x) => !fl || (fl === "commercialista" ? x.avviso_commercialista : fl === "pagamento" ? x.avviso_pagamento
        : fl === "autofattura" ? afMancante(x) : fl === "ritardo" ? afRitardo(x) : x.anomalia));
    const eur = righe.filter((x) => x.valuta === "EUR" && x.totale !== null);
    $("fe-n").textContent = righe.length;
    $("fe-eur").textContent = eur.length ? euro(eur.reduce((s, x) => s + Number(x.totale), 0)) : "–";
    $("fe-com").textContent = righe.filter((x) => x.avviso_commercialista).length;
    $("fe-pag").textContent = righe.filter((x) => x.avviso_pagamento).length;
    if ($("fe-af")) $("fe-af").textContent = statoAutofatture ? "–" : righe.filter(afMancante).length;
    disegnaRavvedimenti(a);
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
      { t: "Autofattura", v: (x) => {
        if (!x.af) return "";
        const t = el("span", {});
        t.append(etichettaGC(x.af.stato_autofattura, AF_COLORE[x.af.stato_autofattura] || "neutro"));
        const s = testoAutofattura(x.af); if (s) t.append(" " + s);
        return t; } },
      { t: "Tipo", v: (x) => x.servizi === true ? "servizi" : x.servizi === false ? "beni" : "" },
      { t: "Totale", n: true, v: (x) => el("b", {}, importoValuta(x.totale, x.valuta)) },
    ], righe, {
      classe: (x) => x.anomalia || (x.af && x.af.stato_autofattura === "scaduta: da emettere") ? "rosso" : x.avviso_commercialista ? "giallo" : "",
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
      moduloAutofattura(x, det);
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
