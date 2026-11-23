  // ── Tributi: dovuto (770), pagato con quietanza, residuo e stato per codice e periodo ──
  // Una sola fonte: la vista tributi_dovuto_versato (migrazione 0033). La pagina legge e basta.
  let tributi = [], trSolo = null;
  const COLORE_STATO = { "Pagato (quietanza)": "info", "Pagato in ritardo": "giallo", "Pagato con ravvedimento": "giallo", "Da pagare": "giallo",
    "Scaduto da verificare": "rosso", "Non trovato in archivio": "rosso", "Credito in compensazione": "info",
    "Chiuso con cartella": "info", "In cartella": "rosso" };
  const STATI_DA_GUARDARE = ["Scaduto da verificare", "Non trovato in archivio", "Da pagare", "In cartella"];
  // Pagina Tributi semplice (richiesta del titolare, 19/11/2026): un solo stato per riga, in poche parole; il resto sta nel dettaglio e dietro «Altri dettagli».
  const STATO_BREVE = { "Pagato (quietanza)": "Pagato", "Pagato in ritardo": "In ritardo", "Pagato con ravvedimento": "Ravveduto", "Da pagare": "Da pagare",
    "Scaduto da verificare": "Scaduto", "Non trovato in archivio": "Senza quietanza", "Credito in compensazione": "Credito",
    "Chiuso con cartella": "Con cartella", "In cartella": "In cartella" };
  // «Controllo importo» (0652): dice se la cifra torna, a parte lo stato. Solo i casi che non si spiegano da soli finiscono tra «da guardare».
  const CONTROLLI_DA_GUARDARE = ["pagato in più", "pagato meno del dovuto"];
  const controlloImporto = (x) => (x.fasc && x.fasc.controllo_importo) || "";
  const controlloBreve = (x) => { const c = controlloImporto(x), d = x.fasc && x.fasc.differenza !== null && x.fasc.differenza !== undefined ? Math.abs(Number(x.fasc.differenza)) : null;
    return c === "pagato in più" ? "in più " + euro(d) : c === "pagato meno del dovuto" ? "meno " + euro(d) : c === "pagato in più: dovuto provvisorio" ? "in più (dovuto provvisorio)" : ""; };
  const daGuardare = (x) => Boolean(x.anomalia) || STATI_DA_GUARDARE.includes(x.stato) || CONTROLLI_DA_GUARDARE.includes(controlloImporto(x));
  const ESITO_OK = "Corretto, controllato e pagato";
  const ESITO_OK_ATTESA = "Corretto e pagato: dichiarazione non ancora dovuta";
  const esitoBuono = (e) => e === ESITO_OK || e === ESITO_OK_ATTESA;
  const fascicoloAperto = (x) => x.fasc && x.fasc.natura === "tributo" && ![ESITO_OK, ESITO_OK_ATTESA, "Credito in compensazione"].includes(x.fasc.esito);
  const periodoTributo = (x) => (x.mese ? String(x.mese).padStart(2, "0") + "/" : "") + (x.anno || "senza anno");
  // Che cosa è un codice: dizionario della tabella codici_tributo (migrazione 0249). Etichetta del titolare, altrimenti descrizione dell'Agenzia delle Entrate.
  // Le etichette sono in MAIUSCOLO: si riscrivono in minuscolo con la prima lettera maiuscola, tenendo maiuscole le sigle (IRPEF, IVA, IMU, TARI…).
  let descrCodici = new Map();
  const SIGLE = /\b(irpef|ires|irap|iva|imu|tari|tares|tasi|tefa|inps|inail|tosap|cosap|isa|zes|dpr|dlgs|d\.lgs|dl|icp|dpa|cimp|tfr|ue|ris|dm10|dmra|cig)\b/gi;
  const frase = (s) => {
    s = String(s || "").replace(/\s+/g, " ").trim();
    if (!s || s !== s.toUpperCase()) return s;
    s = s.toLowerCase().replace(SIGLE, (m) => m.toUpperCase());
    return s.charAt(0).toUpperCase() + s.slice(1);
  };
  const descrizioneCodice = (c) => descrCodici.get(String(c || "")) || "";
  async function caricaTributi() {
    const [rt, rf, rc, rk] = await Promise.all([tutteLePagine(() => db.from("tributi_dovuto_versato").select("*").order("sezione").order("codice").order("anno").order("mese")), tutteLePagine(() => db.from("tributi_fascicolo").select("*").order("sezione").order("codice").order("anno").order("mese")),
      db.from("codici_tributo").select("tipo,codice,etichetta,descrizione_ade").limit(1000),
      tutteLePagine(() => db.from("cartelle_righe_tributi").select("*").not("codici_f24", "is", null).order("numero_cartella").order("riga"))]);
    const d = rt.data, error = rt.error || rf.error;
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    // Il dizionario è un aiuto: se non si legge, la pagina mostra solo il codice come prima.
    descrCodici = new Map();
    [...(rc.data || [])].sort((a, b) => (a.tipo === "codice_tributo" ? 0 : 1) - (b.tipo === "codice_tributo" ? 0 : 1)).forEach((r) => {
      const t = frase(r.etichetta || r.descrizione_ade);
      if (t && !descrCodici.has(r.codice)) descrCodici.set(r.codice, t);
    });
    const chiaveT = (x) => [x.sezione, x.codice, x.natura, x.anno, x.mese].join("|");
    const fasc = new Map((rf.data || []).map((x) => [chiaveT(x), x]));
    tributi = (d || []).map((x) => ({ ...x, fasc: fasc.get(chiaveT(x)) || null }));
    // Cartelle esattoriali (migrazione 0458): un tributo senza quietanza può essere finito in una cartella.
    // Si abbina per anno, codice e importo uguale al residuo; ogni riga di cartella si usa una volta sola.
    // Se le cartelle non si leggono, la pagina resta come prima.
    const righeCartella = rk.error ? [] : (rk.data || []);
    const usate = new Set();
    tributi.forEach((x) => {
      if (x.natura !== "tributo" || x.residuo === null || Number(x.residuo) <= 0) return;
      const c = righeCartella.find((r) => !usate.has(r.numero_cartella + "|" + r.riga) && r.anno === x.anno
        && (r.codici_f24 || []).includes(x.codice) && Math.abs(Number(r.importo) - Number(x.residuo)) < 0.005);
      if (!c) return;
      usate.add(c.numero_cartella + "|" + c.riga);
      x.cartella = c; x.stato_archivio = x.stato; x.stato = c.pagata ? "Chiuso con cartella" : "In cartella";
    });
    const anni = [...new Set(tributi.map((x) => x.anno))].sort((a, b) => (b || 0) - (a || 0));
    const sel = $("tr-anno"); const prima = sel.value; sel.replaceChildren();
    anni.forEach((a) => sel.append(el("option", { value: a === null ? "" : a }, a === null ? "Senza anno" : "Anno " + a)));
    if ([...sel.options].some((o) => o.value === prima)) sel.value = prima;
    const st = $("tr-stato"); const primaSt = st.value; st.replaceChildren();
    st.append(el("option", { value: "" }, "Tutti gli stati"), el("option", { value: "guardare" }, "Da guardare"), el("option", { value: "fascicolo" }, "Fascicolo da completare"));
    [...new Set(tributi.map((x) => x.stato))].sort().forEach((s) => st.append(el("option", { value: s }, STATO_BREVE[s] || s)));
    if ([...st.options].some((o) => o.value === primaSt)) st.value = primaSt;
    trSolo = null; const kp = chiavePratica("tributi"); if (kp) trPratica(kp); else disegnaTributi();
  }
  // #/s5/tributi/<codice>: codice del tributo, numero della cartella abbinata o parola della descrizione. Solo lettura.
  function trPratica(k) {
    const att = { chiave: k, trova: (x) => (x.codice && String(x.codice) === k) || (x.cartella && String(x.cartella.numero_cartella || "").startsWith(k)) || (descrizioneCodice(x.codice) || "").toLowerCase().includes(k.toLowerCase()) };
    if (!tributi.some(att.trova)) { disegnaTributi(); nessunaPratica(k); return; }
    trSolo = att; conPratica(att, disegnaTributi);
  }
  function rigaCalcolo(t, etichetta, importo, fonte, apri) {
    const tr = el("tr"), voce = el("td", { style: "overflow-wrap:anywhere" }, etichetta);
    if (fonte) voce.append(el("div", { class: "muted", style: "font-size:.82rem" }, fonte));
    const cella = el("td", { class: "n", style: "vertical-align:top" });
    if (apri) {
      const b = el("button", { type: "button", class: "small sec", title: "Tocca per vedere la quietanza" }, importo + " ›");
      cella.append(b);
      const dove = el("td", { colspan: "2", hidden: "" }), tr2 = el("tr"); tr2.append(dove);
      b.addEventListener("click", (e) => { e.stopPropagation(); apri(dove); });
      tr.append(voce, cella); t.append(tr, tr2); return;
    }
    cella.append(importo);
    tr.append(voce, cella); t.append(tr);
  }
  // Tocco sull'importo pagato: elenco delle quietanze (protocollo, data, importo) con il PDF su Drive
  async function mostraQuietanze(x, dove) {
    if (!dove.hidden) { dove.hidden = true; return; }
    dove.hidden = false; dove.replaceChildren(el("p", { class: "muted" }, "Cerco le quietanze…"));
    const prot = x.protocolli || [];
    const { data: f24, error } = prot.length ? await db.from("f24_unici").select("documento_id,protocollo,data_versamento,totale_debito,totale_credito,saldo").in("protocollo", prot) : { data: [], error: null };
    if (error) { dove.replaceChildren(el("p", { class: "msg" }, "Lettura non riuscita: " + error.message)); return; }
    const ids = (f24 || []).map((r) => r.documento_id).filter(Boolean);
    const { data: pos } = ids.length ? await db.from("documenti_posizioni").select("documento_id,drive_id").in("documento_id", ids) : { data: [] };
    const drive = new Map((pos || []).map((r) => [r.documento_id, r.drive_id]));
    dove.replaceChildren();
    if (!(f24 || []).length) { dove.append(el("p", { class: "muted" }, "Nessuna quietanza trovata per i protocolli di questo tributo.")); return; }
    f24.forEach((r) => {
      const box = el("div", { class: "card", style: "margin:.3rem 0" });
      box.append(el("div", {}, "Quietanza " + r.protocollo + " · versata il " + data(r.data_versamento)),
        el("div", { class: "muted" }, "Debito " + euro(r.totale_debito) + " · credito " + euro(r.totale_credito) + " · saldo " + euro(r.saldo)),
        el("div", { class: "muted" }, "Con il protocollo dell'Agenzia delle Entrate il pagamento è eseguito."));
      const id = drive.get(r.documento_id);
      if (id) box.append(el("a", { href: "https://drive.google.com/file/d/" + encodeURIComponent(id) + "/view", target: "_blank", rel: "noopener", class: "m" }, "Apri la quietanza su Drive ›"));
      else box.append(el("div", { class: "muted" }, "Il file della quietanza non è collegato a Drive."));
      dove.append(box);
    });
  }
  function bloccoFascicolo(x, box) {
    const f = x.fasc; if (!f || f.natura !== "tributo") return;
    const spunta = (ok, testo) => el("li", { style: "list-style:none" }, (ok ? "✅ " : "❌ ") + testo);
    const c = el("div", { class: "card", style: "margin:.5rem 0" });
    c.append(el("h4", { style: "margin:0 0 .3rem" }, "Fascicolo del tributo"), el("ul", { style: "margin:0;padding:0" },
      spunta(f.f24_presente, "F24 con quietanza " + (f.f24_presente ? "presente" : "mancante")),
      f.fonte_non_ancora_dovuta
        ? el("li", { style: "list-style:none" }, "⏳ Fonte originaria (" + f.fonte_attesa + "): non ancora dovuta. Si presenta entro il " + data(f.fonte_termine) + "; solo dopo si chiede. Per ora si controlla l'F24 del commercialista contro la quietanza.")
        : f.fonte_attesa === "modello F24 del commercialista" ? spunta(f.dichiarazione_presente, "Modello F24 della commercialista " + (f.dichiarazione_presente ? "presente" : "mancante"))
        : spunta(f.dichiarazione_presente, "Fonte originaria (" + f.fonte_attesa + ") " + (f.dichiarazione_presente ? "presente" : "mancante" + (f.fonte_termine ? " (termine chiuso il " + data(f.fonte_termine) + ")" : "") + (f.fonte_dovuto ? ": il dovuto oggi viene da «" + f.fonte_dovuto + "», che dichiara ma non è la fonte" : ""))),
      spunta(f.estratto_presente, "Riga di estratto conto " + (f.estratto_presente ? "trovata (stesso importo e data di incasso)" : "non trovata"))));
    // Ravvedimento: sì/no e avviso se il pagamento è in ritardo o maggiore del dovuto senza ravvedimento
    const ravv = Boolean(f.ravvedimento_registrato || f.ravvedimento_rilevato);
    const inRitardo = /ritardo|ravvedimento/i.test(x.stato || "") || (x.pagato !== null && x.dovuto !== null && Number(x.pagato) > Number(x.dovuto) + 0.005);
    if (x.pagato !== null) c.append(ravv
      ? el("p", { class: "msg ok" }, "✅ Ravvedimento: SÌ" + (f.ravv_sanzione !== null && f.ravv_sanzione !== undefined ? " (sanzione " + euro(f.ravv_sanzione || 0) + ", interessi " + euro(f.ravv_interessi || 0) + ")" : "") + ". Resta in archivio per i controlli sulle cartelle esattoriali.")
      : inRitardo
        ? el("p", { class: "msg" }, "⚠️ Ravvedimento: NO. Il pagamento è in ritardo o maggiore del dovuto e non risulta ravveduto: possibile sanzione, da controllare con la commercialista.")
        : el("p", { class: "muted" }, "Ravvedimento: non serve (pagato entro la scadenza, quietanza con protocollo dell'Agenzia delle Entrate)."));
    c.append(el("p", { class: esitoBuono(f.esito) ? "msg ok" : "msg" }, "Esito: " + f.esito + "."));
    const salva = async (campi) => {
      const { error } = await db.rpc("tributo_fascicolo_salva", { p_sezione: x.sezione, p_codice: x.codice, p_anno: x.anno, p_mese: x.mese,
        p_via: campi.via ?? f.via ?? null, p_stato: campi.stato ?? f.fonte_stato, p_documento: campi.documento ?? f.documento ?? null, p_nota: campi.nota ?? f.nota_fascicolo ?? null,
        p_ravvedimento: campi.ravvedimento ?? f.ravvedimento_registrato, p_sanzione: campi.sanzione ?? f.ravv_sanzione ?? null, p_interessi: campi.interessi ?? f.ravv_interessi ?? null, p_ravv_nota: campi.ravv_nota ?? f.ravvedimento_nota ?? null });
      if (error) { avviso(error.message); return false; } avviso("Fascicolo salvato.", true); await caricaTributi(); return true;
    };
    const soloModello = f.fonte_attesa === "modello F24 del commercialista";
    if (!f.dichiarazione_presente && !f.fonte_non_ancora_dovuta && soloModello) {
      // Per questi tributi la fonte è il modello F24 della commercialista: non si chiede al titolare, arriva dalla posta e si collega da solo.
      c.append(el("p", { class: "muted" }, "Manca il modello F24 della commercialista per questo periodo. Appena arriva dalla posta viene letto e collegato da solo."));
    } else if (!f.dichiarazione_presente && !f.fonte_non_ancora_dovuta) {
      c.append(el("p", {}, "Termine di presentazione chiuso e fonte originaria mancante. Come la procuriamo?"));
      const vie = [["scaricare_dal_sito", "La scarico dal sito (cassetto fiscale)"], ["chiedere_commercialista", "La chiedo alla commercialista"], ["in_possesso", "Ce l'ho io: la carico"]];
      const r = el("div", { class: "row" });
      vie.forEach(([v, t]) => { const b = el("button", { type: "button", class: "small " + (f.via === v ? "" : "sec") }, (f.via === v ? "✓ " : "") + t); b.addEventListener("click", () => salva({ via: v, stato: "richiesta" })); r.append(b); });
      c.append(r);
      if (f.via) c.append(el("p", { class: "muted" }, ({ scaricare_dal_sito: "Da scaricare dal cassetto fiscale (Agenzia delle Entrate).", chiedere_commercialista: "Da chiedere alla commercialista.", in_possesso: "Mettila nella cartella Drive «00 DA LEGGERE», poi scrivi qui il nome del file." })[f.via] + " Resta «richiesta» finché non segni il documento come caricato."));
      const doc = el("input", { type: "text", placeholder: "Nome del documento ricevuto o caricato (es. IRAP 2024.pdf)", value: f.documento || "", autocomplete: "off", "aria-label": "Documento ricevuto" });
      const bc = el("button", { type: "button", class: "small" }, "Segna la fonte come ricevuta"); bc.addEventListener("click", () => salva({ stato: "caricata", documento: doc.value }));
      c.append(doc, bc);
    } else if (f.documento) c.append(el("p", { class: "muted" }, "Fonte registrata: " + f.documento + "."));
    if (f.pagato !== null && (/maggiore|ritardo/.test(f.esito) || f.ravvedimento_registrato)) {
      c.append(el("p", {}, f.ravvedimento_registrato ? "Ravvedimento registrato (sanzione " + euro(f.ravv_sanzione || 0) + ", interessi " + euro(f.ravv_interessi || 0) + "): resta in archivio per i controlli sulle cartelle esattoriali." : "Se il versamento è stato ravveduto, registralo: serve per i controlli futuri sulle cartelle esattoriali."));
      const sz = el("input", { type: "text", inputmode: "decimal", placeholder: "Sanzione pagata", value: f.ravv_sanzione ?? "", "aria-label": "Sanzione" }), it = el("input", { type: "text", inputmode: "decimal", placeholder: "Interessi pagati", value: f.ravv_interessi ?? "", "aria-label": "Interessi" });
      const nt = el("input", { type: "text", placeholder: "Nota (es. F24 della sanzione, protocollo)", value: f.ravvedimento_nota || "", autocomplete: "off", "aria-label": "Nota ravvedimento" });
      const num2 = (v) => (v.trim() === "" ? null : Number(v.replace(",", ".")));
      const br = el("button", { type: "button", class: "small" }, f.ravvedimento_registrato ? "Aggiorna il ravvedimento" : "Registra il ravvedimento");
      br.addEventListener("click", () => salva({ ravvedimento: true, sanzione: num2(sz.value), interessi: num2(it.value), ravv_nota: nt.value }));
      c.append(el("div", { class: "row" }, sz, it), nt, br);
    }
    box.append(c);
  }
  function dettaglioTributoCompleto(x, box) {
    const t = el("table", { style: "width:100%" }); box.replaceChildren(t);
    const dc = descrizioneCodice(x.codice);
    if (dc) box.prepend(el("p", { style: "margin:.2rem 0 .5rem" }, "Che cosa è: " + dc.replace(/\.$/, "") + "."));
    const h = el("tr"); h.append(el("th", {}, "Voce e fonte"), el("th", { class: "n" }, "Importo")); t.append(h);
    rigaCalcolo(t, "Dovuto", x.dovuto === null ? "manca" : euro(x.dovuto), x.dovuto === null ? (x.dovuto_mancante || "le sanzioni e gli interessi non hanno un dovuto proprio") : x.fonte_dovuto + " · " + x.righi_770 + (x.righi_770 === 1 ? " rigo" : " righi"));
    rigaCalcolo(t, "Pagato con quietanza", x.pagato === null ? "nessuna quietanza" : euro(x.pagato),
      x.pagato === null ? "nessuna quietanza in archivio per questo codice e periodo" : x.quietanze + (x.quietanze === 1 ? " quietanza " : " quietanze ") + (x.protocolli || []).join(", ") + " · versato il " + data(x.ultimo_versamento) + (x.primo_versamento !== x.ultimo_versamento ? " (dal " + data(x.primo_versamento) + ")" : "") + " · quietanza con protocollo dell'Agenzia delle Entrate: pagato",
      x.pagato === null ? null : (dove) => mostraQuietanze(x, dove));
    if (x.modelli) rigaCalcolo(t, x.modelli === 1 ? "Modello F24 del commercialista" : x.modelli + " modelli F24 del commercialista", x.dovuto_modello === null ? "discordanti" : euro(x.dovuto_modello),
      (x.modelli > 1 ? "importi dei modelli: " + (x.modello_importi || []).map(euro).join(" · ") + ". " : "") + "Il modello dichiara, non prova il pagamento." + (x.modello_diverso_dal_770 ? " Diverso dal 770: vale il 770." : ""));
    if (controlloImporto(x)) rigaCalcolo(t, "La cifra torna?", controlloImporto(x) === "torna" ? "sì" : x.fasc.differenza === null || x.fasc.differenza === undefined ? "no" : (Number(x.fasc.differenza) > 0 ? "+" : "−") + euro(Math.abs(Number(x.fasc.differenza))),
      ({ "torna": "il pagato è uguale al dovuto", "pagato senza dovuto": "c'è la quietanza ma non il dovuto (manca la dichiarazione o il modello)", "pagato meno del dovuto": "la quietanza è inferiore al dovuto", "pagato in più (ravvedimento)": "il di più è atteso: ravvedimento (interessi e sanzioni)", "pagato in più: dovuto provvisorio": "il dovuto viene dal modello F24 del commercialista e può essere incompleto: confrontare con la dichiarazione", "pagato in più": "pagato più del dovuto senza un ravvedimento che lo spieghi" })[controlloImporto(x)] || "");
    if (x.residuo !== null) rigaCalcolo(t, (x.stato_archivio || x.stato) === "Non trovato in archivio" ? "Senza quietanza in archivio" : "Residuo", euro(x.residuo), "dovuto meno pagato con quietanza, mai sotto zero");
    if (x.cartella) {
      const c = x.cartella;
      rigaCalcolo(t, "Cartella esattoriale", euro(c.importo), "cartella n. " + c.numero_cartella + (c.ente_creditore ? " (" + c.ente_creditore + ")" : "") + ", riga " + c.riga + ", codice " + c.codice_ruolo
        + " · " + (c.ha_ricevuta ? "pagata il " + data(c.data_pagamento) + (c.importo_pagato !== null ? ", " + euro(c.importo_pagato) + " in tutto" : "") + ": ricevuta in archivio"
          : c.pagata && c.pagato_portale !== null && c.pagato_portale !== undefined ? "pagata per intero secondo il portale della riscossione al " + data(c.data_portale) + (c.rateizzata ? ", con rateizzazione" : "")
            + " (pagato " + euro(c.pagato_portale) + (Number(c.sgravio_portale) > 0 ? ", sgravato " + euro(c.sgravio_portale) : "") + ")" + (Number(c.residuo_portale) > 0 ? "; restano " + euro(c.residuo_portale) + " di interessi o oneri" : "")
          : c.pagata ? "chiusa: il portale della riscossione dice residuo zero (pagata o annullata, la ricevuta non è in archivio)" : "non risulta pagata")
        + " · abbinata per anno, codice e importo");
    }
    if (x.versato_dichiarato !== null) rigaCalcolo(t, "Versato dichiarato nel 770", euro(x.versato_dichiarato), (x.data_dichiarata ? "data dichiarata " + data(x.data_dichiarata) : "") + (x.interessi_dichiarati !== null ? " · di cui interessi " + euro(x.interessi_dichiarati) : ""));
    if (x.compensato !== null) rigaCalcolo(t, "Usato in compensazione (credito)", euro(x.compensato), "righe a credito delle quietanze");
    if (x.sanzione !== null) rigaCalcolo(t, "Sanzione di ravvedimento", euro(x.sanzione), "codice " + x.codici_sanzione + " nella stessa delega e per lo stesso periodo");
    if (x.scarto !== null) {
      const ecc = Number(x.pagato) - Number(x.dovuto);
      rigaCalcolo(t, "Pagato meno dovuto", euro(ecc), "confronto al centesimo (solo codice 1040)");
      if (x.interessi_calcolati !== null) rigaCalcolo(t, "Interessi legali calcolati", euro(x.interessi_calcolati), "dalla scadenza " + data(x.scadenza) + " al versamento " + data(x.ultimo_versamento));
      if (x.interessi_cumulati !== null) rigaCalcolo(t, "Interessi cumulati al tributo", euro(x.interessi_cumulati), "eccedenza uguale agli interessi legali: accettata");
      rigaCalcolo(t, "Scarto", euro(x.scarto), Number(x.scarto) === 0 ? "nessuno scarto" : (x.interessi_calcolati !== null ? "l'eccedenza non coincide con gli interessi legali: da guardare" : "pagato e dovuto non coincidono: da guardare"));
    }
    const note = [];
    if (x.scadenza) note.push("Scadenza " + data(x.scadenza) + ".");
    if (x.ravvedimento) note.push("Ravvedimento: risulta da " + x.ravvedimento_fonte + ".");
    if (x.periodo_dedotto) note.push("Periodo ricavato dalla rata dell'F24 (00/mese) e dalla data di versamento: l'F24 delle addizionali riporta l'anno d'imposta, non il mese.");
    if (x.anomalia) note.push("Da guardare: " + x.anomalia + ".");
    if (note.length) box.append(el("p", { class: "muted" }, note.join(" ")));
    bloccoFascicolo(x, box);
  }
  function dettaglioTributo(x, box) {
    box.replaceChildren();
    const t = el("table", { style: "width:100%" }); box.append(t);
    rigaCalcolo(t, "Dovuto", x.dovuto === null ? "manca" : euro(x.dovuto));
    rigaCalcolo(t, "Pagato", x.pagato === null ? "nessuna quietanza" : euro(x.pagato), null, x.pagato === null ? null : (dove) => mostraQuietanze(x, dove));
    if (x.residuo !== null && x.stato !== "Credito in compensazione") rigaCalcolo(t, "Residuo", euro(x.residuo));
    if (x.scadenza) rigaCalcolo(t, "Scadenza", data(x.scadenza));
    // Il resto (che cosa è il codice, fonti, calcoli, fascicolo, ravvedimento) sta dietro il tasto; si apre da solo se la riga richiede un'azione.
    const altro = el("div", { hidden: "" });
    const apri = (aperto) => { altro.hidden = !aperto; b.textContent = aperto ? "Nascondi i dettagli" : "Altri dettagli"; if (aperto && !altro.childNodes.length) dettaglioTributoCompleto(x, altro); };
    const b = pulsanteGC("Altri dettagli", () => apri(altro.hidden), "small sec");
    box.append(el("div", { class: "row" }, b), altro);
    if (daGuardare(x) || fascicoloAperto(x)) apri(true);
  }
  function disegnaTributi() {
    const a = $("tr-anno").value, st = $("tr-stato").value, q = $("tr-cerca").value.trim().toLowerCase();
    const anno = trSolo ? tributi.filter(trSolo.trova) : tributi.filter((x) => String(x.anno === null ? "" : x.anno) === a);
    const pillBox = $("tr-pill"); pillBox.replaceChildren();
    [["", "Tutti", anno.length], ["guardare", "Da guardare", anno.filter(daGuardare).length], ["fascicolo", "Fascicolo da completare", anno.filter(fascicoloAperto).length]].forEach(([v, nome, n]) => {
      const b = el("button", { type: "button", class: !trSolo && st === v ? "on" : "" }, nome + " " + n);
      b.addEventListener("click", () => { $("tr-stato").value = v; trSolo = null; disegnaTributi(); });
      pillBox.append(b);
    });
    const righe = anno.filter((x) => trSolo || (!st || (st === "guardare" ? daGuardare(x) : st === "fascicolo" ? fascicoloAperto(x) : x.stato === st)) && (!q || ((x.codice || "") + " " + descrizioneCodice(x.codice)).toLowerCase().includes(q)))
      .sort((x, y) => (x.mese || 99) - (y.mese || 99) || String(x.codice || "").localeCompare(String(y.codice || "")));
    const somma = (campo) => { const v = righe.filter((x) => x[campo] !== null); return v.length ? euro(v.reduce((s, x) => s + Number(x[campo]), 0)) : "manca"; };
    $("tr-dovuto").textContent = somma("dovuto");
    $("tr-pagato").textContent = somma("pagato");
    $("tr-guardare").textContent = righe.filter(daGuardare).length;
    const l = $("tr-lista"); l.replaceChildren();
    if (trSolo) { const bt = el("button", { type: "button", class: "small sec" }, "Togli il filtro"); bt.addEventListener("click", () => { trSolo = null; disegnaTributi(); }); l.append(el("div", { class: "msg" }, "Pratica " + trSolo.chiave + ": " + righe.length + (righe.length === 1 ? " riga " : " righe "), bt)); }
    if (!righe.length) l.append(el("p", { class: "muted" }, "Nessuna riga per questa scelta."));
    if (!righe.length) return;
    const coloreT = (x) => x.anomalia ? "rosso" : COLORE_STATO[x.stato] || "";
    l.append(tabellaGC([
      { t: "Codice e periodo", forte: true, v: (x) => { const t = el("div", {}, (x.codice ? "Codice " + x.codice : x.sezione) + " · " + periodoTributo(x) + (x.natura !== "tributo" ? " · " + x.natura : ""));
        const dc = descrizioneCodice(x.codice);
        if (dc) t.append(el("div", { class: "muted", style: "font-weight:400;font-size:.9rem" }, dc.length > 40 ? dc.slice(0, 38).trimEnd() + "…" : dc));
        return t; } },
      { t: "Stato", v: (x) => x.anomalia ? etichettaGC("Da guardare", "rosso")
        : fascicoloAperto(x) ? etichettaGC(x.fasc.esito, /inferiore|Manca la fonte|Manca la quietanza/.test(x.fasc.esito) ? "rosso" : "giallo")
        : (() => { const w = el("span", {}, etichettaGC(STATO_BREVE[x.stato] || x.stato, COLORE_STATO[x.stato] || "neutro")), cb = controlloBreve(x); if (cb) w.append(" ", etichettaGC(cb, CONTROLLI_DA_GUARDARE.includes(controlloImporto(x)) ? "giallo" : "neutro")); return w; })() },
      { t: "Dovuto", n: true, v: (x) => x.stato === "Credito in compensazione" ? "" : x.natura === "tributo" ? (x.dovuto === null ? "manca" : euro(x.dovuto)) : "" },
      { t: "Pagato", n: true, v: (x) => x.stato === "Credito in compensazione" ? "credito " + euro(x.compensato) : el("b", {}, x.pagato === null ? "nessuna quietanza" : euro(x.pagato)) },
      { t: "Residuo", n: true, v: (x) => x.residuo !== null && x.stato !== "Credito in compensazione" ? euro(x.residuo) : "" },
    ], righe, { classe: (x) => { const c = coloreT(x); return c === "rosso" || c === "giallo" ? c : ""; }, dettaglio: (x, det) => dettaglioTributo(x, det) }));
  }
  $("tr-anno").addEventListener("change", () => { trSolo = null; disegnaTributi(); });
  $("tr-stato").addEventListener("change", () => { trSolo = null; disegnaTributi(); });
  $("tr-cerca").addEventListener("input", () => { trSolo = null; disegnaTributi(); });
  $("tr-filtri-b").addEventListener("click", () => document.querySelector(".tr-barra").classList.toggle("aperto"));
  $("tr-aiuto-b").addEventListener("click", () => { const a = $("tr-aiuto"); a.hidden = !a.hidden; $("tr-aiuto-b").textContent = a.hidden ? "Come si legge" : "Nascondi"; });

