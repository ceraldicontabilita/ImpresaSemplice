  // ── HR: Assunzione e contratti ──
  // Dati: vista rapporti_dettaglio (cedolino più recente e contratto archiviato), modelli: tabella contratti_modelli (testo dei contratti del titolare, migrazione 0373).
  const CT_VISTE = [["rapporti", "Rapporti"], ["genera", "Genera contratto"], ["modelli", "Modelli"]];
  let ctVista = "rapporti", ctRap = [], ctAna = new Map(), ctModelli = [], ctForm = {}, ctStato = "attivi";
  /* PAGINE DELLO SCHELETRO COLLEGATE AL DATABASE NUOVO (19/11/2026): IVA, INPS, Verbali dei noleggi, PayPal, Soci */
  const schermoFiltri = window.matchMedia("(max-width:900px)");
  function filtroAdattivo(griglia) {
    const d = el("details", { class: "card filtri-adattivi" }, el("summary", {}, "Filtri"), griglia);
    d.open = !schermoFiltri.matches;
    return d;
  }
  function aggiornaFiltriAdattivi() {
    document.querySelectorAll("details.filtri-adattivi").forEach((d) => { d.open = !schermoFiltri.matches; });
  }
  schermoFiltri.addEventListener("change", aggiornaFiltriAdattivi);
  document.querySelectorAll("#v-elenco .fp-filtri").forEach((g) => { const d = filtroAdattivo(g.cloneNode(false)); g.replaceWith(d); d.lastChild.replaceWith(g); });
  aggiornaFiltriAdattivi();
  const skFiltro = (...campi) => {
    const griglia = el("div", { class: "fp-filtri" }, ...campi.map(([etichetta, ctl]) => {
      if (!ctl.getAttribute("aria-label") && !ctl.id) ctl.setAttribute("aria-label", etichetta);
      return el("div", {}, el("label", ctl.id ? { for: ctl.id } : {}, etichetta), ctl);
    }));
    return campi.length > 1 ? filtroAdattivo(griglia) : griglia;
  };
  const skOpzioni = (valori, tutti) => [el("option", { value: "" }, tutti), ...valori.map((v) => el("option", { value: v }, v))];
  const skOriginale = (r, testo = "Apri originale") => (r.drive_id ? fpLink(r.drive_id, testo) : "");
  const skTabs = (idTabs, viste, corrente, imposta, ridisegna) => { const t = $(idTabs); t.replaceChildren(); viste.forEach(([k, n]) => { const b = el("button", { type: "button", class: k === corrente ? "on" : "" }, n); b.addEventListener("click", () => { imposta(k); ridisegna(); }); t.append(b); }); };

  // IVA
  const IV_VISTE = [["mesi", "Mesi (LIPE)"], ["credito", "Credito per anno"]];
  let ivVista = "mesi", ivAnno = "", ivLipe = [], ivVers = [], ivCatena = [];
  const IV_L = lettureLazy({ mesi: ["lipe", "vers"], credito: ["catena"] }, {
    lipe: () => db.from("lipe_periodi").select("*").order("anno", { ascending: false }).order("mese", { ascending: false }).limit(500),
    vers: () => db.from("iva_liquidazioni_versamenti").select("*").limit(500),
    catena: () => db.from("iva_credito_catena").select("*").order("periodo_imposta").limit(100),
  }, { lipe: (d) => { ivLipe = d; }, vers: (d) => { ivVers = d; }, catena: (d) => { ivCatena = d; } });
  const ivMostra = async () => { if (await IV_L.assicura(ivVista)) disegnaIva(); };
  async function caricaIva() { avviso(""); IV_L.azzera(); ivLipe = []; ivVers = []; ivCatena = []; await ivMostra(); }
  function disegnaIva() {
    skTabs("iv-tabs", IV_VISTE, ivVista, (k) => { ivVista = k; }, ivMostra);
    const box = $("iv-corpo"); box.replaceChildren(); (ivVista === "mesi" ? ivMesi : ivCredito)(box);
  }
  const ivMeseNome = (x) => MESI[x.mese - 1] + " " + x.anno;
  function ivMesi(box) {
    const anni = [...new Set(ivLipe.map((x) => String(x.anno)))].sort().reverse(); if (!ivAnno || !anni.includes(ivAnno)) ivAnno = anni[0] || "";
    const sa = el("select", { "aria-label": "Anno" }, ...anni.map((a) => el("option", { value: a }, a))); sa.value = ivAnno;
    const righe = ivLipe.filter((x) => String(x.anno) === ivAnno).sort((a, b) => a.mese - b.mese);
    const ver = (x) => ivVers.find((y) => y.anno === x.anno && y.mese === x.mese) || {};
    const ultimo = righe[righe.length - 1];
    box.append(skFiltro(["Anno", sa]));
    sa.addEventListener("change", () => { ivAnno = sa.value; disegnaIva(); });
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessuna LIPE letta per questo anno.")); return; }
    box.append(cifreGC([["Ultimo mese letto", ivMeseNome(ultimo)], ["Credito residuo calcolato", euro(ultimo.credito_residuo_calcolato)], ["IVA da versare calcolata", euro(ultimo.da_versare_calcolato)], ["Mesi con versioni discordanti", String(righe.filter((x) => x.discordanti).length)]]));
    box.append(tabellaGC([
      { t: "Mese", forte: true, v: (x) => ivMeseNome(x) },
      { t: "IVA esigibile", n: true, v: (x) => euro(x.vp4_iva_esigibile) },
      { t: "IVA detratta", n: true, v: (x) => euro(x.vp5_iva_detratta) },
      { t: "Importo VP14", n: true, v: (x) => euro(x.vp14_iva_da_versare_o_credito) },
      { t: "Segno", v: (x) => { const e = x.esito_segno || ""; return e.startsWith("a credito") ? etichettaGC("a credito", "fatto") : e.startsWith("a debito") ? etichettaGC("da versare", "rosso") : etichettaGC((x.segno === "a credito" ? "a credito" : "da versare") + " (non verificato)", "giallo"); } },
      { t: "Esito", v: (x) => { const e = x.esito_segno || ""; return etichettaGC(e.startsWith("incerto") ? "incerto" : e ? "verificato" : "non verificato", e.startsWith("incerto") ? "giallo" : e ? "fatto" : "neutro"); } },
      { t: "F24 di versamento", v: (x) => (ver(x).f24_data ? data(ver(x).f24_data) + " · " + euro(ver(x).f24_importo) : "nessuno in archivio") },
    ], righe, { dettaglio: (x, td) => { td.replaceChildren(); const d = el("div", { class: "fp-dett" }); const v = ver(x);
      d.append(el("p", {}, "Operazioni attive (VP2) " + euro(x.vp2_operazioni_attive) + " · passive (VP3) " + euro(x.vp3_operazioni_passive) + " · IVA dovuta o a credito del mese (VP6) " + euro(x.vp6_iva_dovuta_o_credito) + "."));
      if (x.esito_segno) d.append(el("p", {}, x.esito_segno + ".")); if (v.lipe_data_invio) d.append(el("p", {}, "LIPE inviata il " + data(v.lipe_data_invio) + (x.versioni > 1 ? " (" + x.versioni + " versioni in archivio" + (x.discordanti ? ", discordanti" : "") + ")" : "") + "."));
      if (v.nota) d.append(el("p", {}, v.nota)); td.append(d); } }));
  }
  function ivCredito(box) {
    box.append(el("p", { class: "muted" }, "Il credito IVA anno per anno, dalle dichiarazioni annuali: il credito che arriva dall'anno prima (VL8), quello usato in F24 (codice 6099) e quello che resta (VX2). Dove il PDF non si legge, le cifre restano vuote."));
    box.append(tabellaGC([
      { t: "Anno d'imposta", forte: true, v: (x) => x.periodo_imposta },
      { t: "Stato", v: (x) => etichettaGC(x.stato, x.stato === "valida" ? "fatto" : x.stato === "sostituita" ? "neutro" : "giallo") },
      { t: "Credito dall'anno prima", n: true, v: (x) => (x.vl8_credito_anno_precedente === null ? "—" : euro(x.vl8_credito_anno_precedente)) },
      { t: "IVA a debito", n: true, v: (x) => (x.vl1_iva_debito === null ? "—" : euro(x.vl1_iva_debito)) },
      { t: "IVA detraibile", n: true, v: (x) => (x.vl2_iva_detraibile === null ? "—" : euro(x.vl2_iva_detraibile)) },
      { t: "Credito che resta (VX2)", n: true, v: (x) => (x.vx2_credito_risultante === null ? "—" : euro(x.vx2_credito_risultante)) },
      { t: "Usato in F24 (6099)", n: true, v: (x) => (x.f24_6099_compensato === null ? "—" : euro(x.f24_6099_compensato)) },
      { t: "Differenza", n: true, v: (x) => { const d = x.differenza_f24_credito === null ? null : Number(x.differenza_f24_credito); return d === null ? "—" : d === 0 ? "nessuna" : etichettaGC(euro(d), "giallo"); } },
    ], ivCatena, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.nota || "Nessuna nota."), x.identificativo ? el("p", { class: "muted" }, "Trasmissione " + x.identificativo + (x.data_invio ? " del " + data(x.data_invio) : "") + ".") : "")); } }));
  }

  // INPS
  // Letture per scheda (tappa 2, 24/11/2026): ogni scheda legge solo le sue fonti, una volta sola.
  // serve = scheda → chiavi; leggi = chiave → lettura; metti = chiave → funzione che salva i dati nella pagina.
  function lettureLazy(serve, leggi, metti) {
    const fatti = new Set();
    return {
      azzera() { fatti.clear(); },
      async assicura(vista, extra) {
        const chiavi = [...new Set([...(serve[vista] || []), ...(extra || [])])].filter((k) => !fatti.has(k));
        const r = await Promise.all(chiavi.map((k) => leggi[k]()));
        const err = r.find((x) => x.error); if (err) { avviso("Lettura non riuscita: " + err.error.message); return false; }
        chiavi.forEach((k, n) => { metti[k](r[n].data || []); fatti.add(k); }); return true;
      },
    };
  }
  const IP_VISTE = [["versato", "Versato per anno"], ["dilazioni", "Dilazioni"], ["diffide", "Diffide e inviti"], ["tutte", "Tutte le comunicazioni"]];
  let ipVista = "versato", ipRiep = [], ipDocF24 = [], ipCom = [], ipTipo = "", ipCerca = "", ipDil = [], ipRate = [];
  const IP_DILIGENTI = ["diffida INPS", "invito a regolarizzare (regolarità contributiva)", "comunicazione di pagamento su avviso di addebito", "nota di rettifica denuncia mensile (DM10)", "assegno ordinario FIS: reiezione"];
  const IP_L = lettureLazy({ versato: ["riep", "f24"], dilazioni: ["dil", "rate"], diffide: ["com"], tutte: ["com"] }, {
    riep: () => db.from("inps_f24_riepilogo_annuo").select("*").order("anno", { ascending: false }).limit(200),
    f24: () => db.from("inps_f24_documenti_elenco").select("*").limit(200),
    com: () => tutteLePagine(() => db.from("inps_comunicazioni_elenco").select("*").order("data_documento", { ascending: false, nullsFirst: false })),
    dil: () => db.from("inps_dilazioni_elenco").select("*").order("data_domanda", { ascending: false }).limit(100),
    rate: () => db.from("inps_dilazioni_rate_stato").select("*").order("scadenza").limit(500),
  }, { riep: (d) => { ipRiep = d; }, f24: (d) => { ipDocF24 = d; }, com: (d) => { ipCom = d; }, dil: (d) => { ipDil = d; }, rate: (d) => { ipRate = d; } });
  const ipMostra = async () => { if (await IP_L.assicura(ipVista)) disegnaInps(); };
  async function caricaInps() {
    avviso(""); IP_L.azzera(); ipRiep = []; ipDocF24 = []; ipCom = []; ipDil = []; ipRate = [];
    const kp = chiavePratica("inps");
    if (kp) { if (await IP_L.assicura(ipVista, ["dil", "rate", "com"])) ipPratica(kp); } else await ipMostra();
  }
  function ipPratica(k) {
    const att = { chiave: k };
    if (ipDil.some((x) => corrispondePratica(x, att))) ipVista = "dilazioni";
    else if (ipCom.some((x) => corrispondePratica(x, att))) { ipVista = "tutte"; ipTipo = ""; ipCerca = k; }
    else { disegnaInps(); nessunaPratica(k); return; }
    if (!conPratica(att, disegnaInps)) { ipCerca = ""; disegnaInps(); nessunaPratica(k); }
  }
  function disegnaInps() { skTabs("ip-tabs", IP_VISTE, ipVista, (k) => { ipVista = k; }, ipMostra); const box = $("ip-corpo"); box.replaceChildren(); ({ versato: ipVersato, dilazioni: ipDilazioni, diffide: ipDiffide, tutte: ipTutte })[ipVista](box); }
  function ipDilazioni(box) {
    const acc = ipDil.filter((x) => x.esito !== "domanda"), oggi = hrOggi(), mancano = ipRate.filter((x) => !x.pagata_il && x.scadenza < oggi).length;
    box.append(cifreGC([["Dilazioni lette", String(ipDil.length)], ["Rate nei piani", String(ipRate.length)], ["Rate scadute senza F24 trovato", String(mancano)]]));
    if (!ipDil.length) { box.append(el("p", { class: "muted" }, "Nessuna dilazione letta.")); return; }
    box.append(el("p", { class: "muted" }, "Domande di rateazione dei contributi INPS, lettere di accoglimento col piano delle rate e revoche. Ogni rata è cercata tra gli F24 dell'azienda (sezione INPS, causale RC01, stesso importo, vicino alla scadenza): «F24 non trovato» non vuol dire non pagata, vuol dire che non c'è un F24 con quell'importo. Tocca una riga per vedere le rate."));
    const esito = (x) => (x.esito === "accolta" ? etichettaGC("accolta", "fatto") : x.esito === "revocata" ? etichettaGC("revocata il " + data(x.data_revoca), "rosso") : etichettaGC("solo domanda", "giallo"));
    box.append(tabellaGC([
      { t: "Domanda del", forte: true, v: (x) => (x.data_domanda ? data(x.data_domanda) : "") }, { t: "Esito", v: esito },
      { t: "Totale debito", n: true, v: (x) => (x.totale_debito == null ? (x.importo_domanda == null ? "" : euro(x.importo_domanda) + " (domanda)") : euro(x.totale_debito)) },
      { t: "Rate", n: true, v: (x) => (x.rate_nel_piano || x.rate_richieste || "") }, { t: "Tasso", n: true, v: (x) => (x.tasso == null ? "" : String(x.tasso).replace(".", ",") + " %") },
      { t: "Originali", az: true, v: (x) => el("span", {}, skOriginale({ drive_id: x.drive_domanda }, "Domanda"), " ", skOriginale({ drive_id: x.drive_accoglimento }, "Piano"), " ", skOriginale({ drive_id: x.drive_revoca }, "Revoca")) },
    ], ipDil, { dettaglio: (x, td) => { td.replaceChildren(); const r = ipRate.filter((y) => y.protocollo === x.protocollo);
      td.append(el("div", { class: "fp-dett" }, el("p", { class: "muted" }, "Protocollo " + x.protocollo + (x.sanzioni_civili != null ? " · contributi " + euro(x.contributi) + ", sanzioni " + euro(x.sanzioni_civili) + (x.interessi != null ? ", interessi " + euro(x.interessi) : "") : "")),
        r.length ? tabellaGC([{ t: "Rata", v: (y) => y.n }, { t: "Scadenza", v: (y) => data(y.scadenza) }, { t: "Totale", n: true, v: (y) => euro(y.totale) }, { t: "Capitale", n: true, v: (y) => euro(y.quota_capitale) }, { t: "Interessi", n: true, v: (y) => euro(y.quota_interessi) }, { t: "F24", v: (y) => (y.pagata_il ? etichettaGC("versato il " + data(y.pagata_il), "fatto") : y.scadenza < hrOggi() ? etichettaGC("F24 non trovato", "giallo") : etichettaGC("da scadere", "neutro")) }], r) : el("p", { class: "muted" }, x.esito === "domanda" ? "C'è solo la domanda: la lettera di accoglimento con il piano non è tra i documenti." : "Piano non letto con sicurezza.") ));
    } }));
  }
  function ipVersato(box) {
    const tot = ipRiep.reduce((t, x) => t + Number(x.importo_pagato || 0), 0);
    box.append(cifreGC([["Versato in totale (cassetto)", euro(tot)], ["Anni letti", String(ipRiep.length)]]));
    if (!ipRiep.length) { box.append(el("p", { class: "muted" }, "Nessun riepilogo annuo letto.")); return; }
    const doc = (x) => ipDocF24.find((d) => d.documento_id === x.documento_id) || {};
    box.append(tabellaGC([
      { t: "Anno", forte: true, v: (x) => x.anno },
      { t: "Gestione", v: (x) => x.gestione || "" },
      { t: "Matricola", v: (x) => x.matricola || "" },
      { t: "Versato", n: true, v: (x) => euro(x.importo_pagato) },
      { t: "Originale", az: true, v: (x) => skOriginale(doc(x), "Apri elenco F24") },
    ], ipRiep));
    box.append(el("p", { class: "muted" }, "Cifre del riepilogo annuo F24 del cassetto previdenziale INPS: sono i versamenti dell'azienda per anno, non quanto era dovuto."));
  }
  function ipRigheCom(box, righe) {
    box.append(tabellaGC([
      { t: "Data", v: (x) => (x.data_documento ? data(x.data_documento) : "") },
      { t: "Tipo", forte: true, v: (x) => x.sottotipo },
      { t: "Oggetto", v: (x) => x.oggetto || x.periodo || "" },
      { t: "Importo", n: true, v: (x) => (x.importo === null ? "" : euro(x.importo)) },
      { t: "Scadenza", v: (x) => (x.scadenza ? data(x.scadenza) : "") },
      { t: "Esito", v: (x) => x.esito || x.stato || "" },
      { t: "Originale", az: true, v: (x) => skOriginale(x) },
    ], righe, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [x.protocollo ? "Protocollo " + x.protocollo : "", x.numero ? "numero " + x.numero : "", x.canale ? "canale " + x.canale : ""].filter(Boolean).join(" · ") || "Nessun altro dato letto."), x.note ? el("p", {}, x.note) : "")); } }));
  }
  function ipDiffide(box) {
    const righe = ipCom.filter((x) => IP_DILIGENTI.includes(x.sottotipo));
    box.append(cifreGC([["Comunicazioni da guardare", String(righe.length)], ["Importi indicati", euro(righe.reduce((t, x) => t + Number(x.importo || 0), 0))]]));
    box.append(el("p", { class: "muted" }, "Diffide, inviti a regolarizzare la posizione contributiva, avvisi di addebito, note di rettifica DM10 e reiezioni FIS. Ogni riga apre il documento."));
    ipRigheCom(box, righe);
  }
  function ipTutte(box) {
    const tipi = [...new Set(ipCom.map((x) => x.sottotipo))].sort(), st = el("select", { "aria-label": "Tipo" }, ...skOpzioni(tipi, "Tutti i tipi")), ce = el("input", { type: "search", placeholder: "Cerca nell'oggetto", autocomplete: "off", "aria-label": "Cerca" });
    st.value = ipTipo; ce.value = ipCerca; box.append(skFiltro(["Tipo", st], ["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { ipTipo = st.value; ipCerca = ce.value; out.replaceChildren(); const q = ipCerca.trim().toLowerCase(); const r = ipCom.filter((x) => (!ipTipo || x.sottotipo === ipTipo) && (!q || ((x.oggetto || "") + " " + (x.periodo || "") + " " + (x.protocollo || "")).toLowerCase().includes(q)));
      out.append(el("p", { class: "muted" }, r.length + " comunicazioni" + (r.length > 300 ? " (le prime 300)" : ""))); ipRigheCom(out, r.slice(0, 300)); };
    st.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }

  // VERBALI DEI NOLEGGI

  let vbRighe = [], vbVecchi = [], vbRicevute = [], vbPecSospese = [], vbFiltro = "", vbCerca = "";
  const vbLink = (n) => "#/s8/verbali-dei-noleggi/" + encodeURIComponent(n);
  const vbProve = (x) => Array.isArray(x.prove_pagamento) ? x.prove_pagamento : [];
  const vbAssegnati = (x) => Array.isArray(x.assegnati) ? x.assegnati : [];
  const vbPagato = (x) => x.saldo_5gg === true || x.saldo_60gg === true;
  function vbStato(x) {
    if (x.saldo_5gg === true) return "Pagato entro 5 giorni";
    if (x.saldo_60gg === true) return "Pagato entro 60 giorni";
    if (x.alert_5_giorni === true) return "Controlla nei primi 5 giorni";
    return vbProve(x).length ? "Importo e termine da verificare" : "Prova di pagamento da trovare";
  }
  const chiaveNoleggio = (valore) => String(valore || "").toUpperCase().replace(/[^A-Z0-9]/g, "");
  async function esclusioniNoleggi() {
    const [auto, verbali] = await Promise.all([
      tutteLePagine(() => db.from("veicoli_personali").select("targa").order("targa")),
      tutteLePagine(() => db.from("verbali_personali").select("numero_verbale").order("numero_verbale")),
    ]);
    const errore = auto.error || verbali.error;
    if (errore) return { errore };
    const targhe = new Set((auto.data || []).map((x) => chiaveNoleggio(x.targa)).filter(Boolean));
    const numeri = new Set((verbali.data || []).map((x) => chiaveNoleggio(x.numero_verbale)).filter(Boolean));
    return { targhe, numeri };
  }
  async function caricaVerbali() {
    avviso(""); $("vb-corpo").textContent = "Carico verbali e ricevute…";
    const [r, v, p, pec, personali] = await Promise.all([
      tutteLePagine(() => db.from("verbali_adempimenti_operativo").select("*").order("data_violazione", { ascending: false, nullsFirst: false }).order("numero")),
      tutteLePagine(() => db.from("verbali_altri").select("*").order("numero")),
      tutteLePagine(() => db.from("verbali_ricevute_operativo").select("*").order("data_pagamento", { ascending: false, nullsFirst: false }).order("documento_id")),
      tutteLePagine(() => db.from("verbali_pec_adempimenti").select("*").is("numero_collegato", null).in("stato", ["consegnata", "protocollata"]).order("data", { ascending: false }).order("message_id")),
      esclusioniNoleggi(),
    ]);
    const errore = r.error || v.error || p.error || pec.error || personali.errore;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); $("vb-corpo").textContent = ""; return; }
    const letture = [...(r.data || []), ...(v.data || [])];
    for (const x of letture) {
      const numero = chiaveNoleggio(x.numero);
      if (numero && (x.veicolo_personale === true || personali.targhe.has(chiaveNoleggio(x.targa)))) personali.numeri.add(numero);
    }
    const aziendale = (x) => x.veicolo_personale !== true && !personali.targhe.has(chiaveNoleggio(x.targa)) &&
      !personali.numeri.has(chiaveNoleggio(x.numero || x.numero_verbale || x.numero_citato));
    vbRighe = (r.data || []).filter(aziendale);
    vbRicevute = (p.data || []).filter(aziendale);
    vbPecSospese = (pec.data || []).filter((x) => aziendale(x) &&
      ![...personali.targhe].some((t) => chiaveNoleggio(x.oggetto).includes(t)));
    const letti = new Set(vbRighe.map((x) => String(x.numero)));
    vbVecchi = (v.data || []).filter((x) => aziendale(x) && !letti.has(String(x.numero)));
    const k = chiavePratica("verbali-dei-noleggi");
    if (!k) { vbFiltro = ""; vbCerca = ""; disegnaVerbali(); return; }
    const att = { chiave: k, trova: (x) => String(x.numero || "").toLowerCase() === k.toLowerCase() };
    vbFiltro = ""; vbCerca = k;
    if (!conPratica(att, disegnaVerbali)) { vbCerca = ""; disegnaVerbali(); nessunaPratica(k); }
  }
  const VB_PUNTI = {
    protocollata: "Protocollata dall’ente", consegnata: "PEC consegnata", accettata: "Accettata dal gestore PEC, consegna da verificare",
    ricevuta_da_trovare: "Obbligo citato nel verbale. Ricevuta da trovare", obbligo_da_verificare: "Obbligo e comunicazione da verificare",
  };
  function vbApriPec(id, label) {
    if (typeof id !== "string" || !/^<[^<>\s]+@[^<>\s]+>$/.test(id)) return "";
    return el("a", { class: "btn small sec", target: "_blank", rel: "noopener",
      href: "https://mail.google.com/mail/u/?authuser=ceraldigroupsrl%40gmail.com#search/" + encodeURIComponent("rfc822msgid:" + id.slice(1, -1)) }, label);
  }
  function vbTrattenuta(x) {
    if (x.stato_trattenuta === "riscontro_cedolino") return el("span", {}, "Riferimento trovato nel cedolino. ",
      skOriginale({ drive_id: x.prova_cedolino_drive }, "Apri cedolino"));
    if (x.stato_trattenuta === "proposta") {
      const domanda = x.stato_promemoria === "chiuso" ? "Promemoria chiuso" : "Domanda al titolare" + (x.promemoria_id ? " n. " + x.promemoria_id : "");
      const link = el("a", { href: "#/s9/controlli-e-consulente" }, domanda);
      link.addEventListener("click", () => { coVista = "domande"; });
      return el("span", {}, link, " · " + x.cedolini_controllati + " cedolini controllati");
    }
    if (x.stato_trattenuta === "conducente_discordante") return "Conducente dichiarato diverso dall’assegnatario. Verifica prima della trattenuta.";
    if (x.stato_trattenuta === "veicolo_personale") return "Veicolo personale";
    if (x.stato_trattenuta === "cedolini_da_trovare") return "Cedolini del periodo da trovare";
    if (x.stato_trattenuta === "conducente_da_verificare") return "Conducente da verificare nell’anagrafica paghe";
    return "Pagamento da verificare";
  }
  function vbDettaglio(x) {
    const assegnati = vbAssegnati(x);
    return el("div", { class: "fp-dett" },
      el("p", {}, [x.ente, x.articolo ? "Articolo " + x.articolo : "", x.data_notifica ? "Notificato il " + data(x.data_notifica) : "Data di notifica da trovare"].filter(Boolean).join(" · ")),
      el("p", {}, "Assegnazione alla data · ", x.conducente || (assegnati.length > 1 ? "Assegnazioni sovrapposte: " + assegnati.join(", ") : "Assegnazione da verificare"),
        x.targa ? el("a", { class: "btn small sec", href: "#/s8/auto-e-conducenti/" + encodeURIComponent(x.targa) }, "Assegnazioni " + x.targa) : ""),
      x.conducente_dichiarato ? el("p", {}, "Conducente dichiarato nel modulo firmato · " + x.conducente_dichiarato,
        x.data_dichiarazione_conducente ? " · " + data(x.data_dichiarazione_conducente) + " " : " ",
        skOriginale(x, "Apri modulo e verbale")) : "",
      el("p", {}, "Pagamento · " + vbStato(x), x.importo_5gg != null ? " · importo a 5 giorni " + euro(x.importo_5gg) : "",
        x.importo_60gg != null ? " · importo a 60 giorni " + euro(x.importo_60gg) : ""),
      vbProve(x).length ? el("ul", {}, ...vbProve(x).map((p) => el("li", {}, data(p.data) + " · " + euro(p.importo) + " ", skOriginale(p, "Apri prova di pagamento")))) : "",
      el("p", {}, "Sanzione accessoria · " + (x.sanzione_riferimento ? "Riferimento da verificare nel verbale" : "Da verificare nel verbale")),
      x.sanzione_riferimento ? el("blockquote", {}, x.sanzione_riferimento) : "",
      el("p", {}, "Comunicazione punti · " + (VB_PUNTI[x.stato_punti] || VB_PUNTI.obbligo_da_verificare),
        x.punti_data ? " · " + data(x.punti_data) + " " : " ", vbApriPec(x.punti_message_id, "Apri evidenza PEC")),
      el("p", {}, "Trattenuta in busta · ", vbTrattenuta(x))
    );
  }
  function vbRaggruppaRicevute(righe) {
    const gruppi = new Map();
    for (const x of righe) {
      const codice = String(x.codice_avviso || "").replace(/\s/g, "");
      const chiave = /^\d{15,25}$/.test(codice) ? "avviso:" + codice : "documento:" + x.documento_id;
      if (!gruppi.has(chiave)) gruppi.set(chiave, []);
      gruppi.get(chiave).push(x);
    }
    return [...gruppi.values()].map((fonti) => {
      const eseguite = fonti.filter((x) => /^eseguit[oa]$/i.test(x.esito || ""));
      const scelta = eseguite[0] || fonti[0];
      const importi = new Set(eseguite.map((x) => x.importo_totale).filter((v) => v != null).map(Number));
      return { ...scelta, fontiRicevute: fonti, discordanti: importi.size > 1 };
    });
  }
  function disegnaVerbali() {
    const box = $("vb-corpo"); box.replaceChildren();
    const filtri = {
      urgente: ["Controllo nei primi 5 giorni", (x) => x.alert_5_giorni === true],
      pagato: ["Pagamento documentato nei termini", vbPagato],
      senza: ["Prova di pagamento da trovare", (x) => !vbProve(x).length],
      trattenuta: ["Domande sulla trattenuta", (x) => x.stato_trattenuta === "proposta" && x.stato_promemoria === "aperto"],
      punti: ["Comunicazione punti da verificare", (x) => x.stato_punti === "ricevuta_da_trovare" || x.stato_punti === "accettata"],
    };
    const se = el("select", { "aria-label": "Controllo" }, el("option", { value: "" }, "Tutti i controlli"),
      ...Object.entries(filtri).map(([k,[nome]]) => el("option", { value: k }, nome)));
    const ce = el("input", { type: "search", placeholder: "Numero, targa o conducente", autocomplete: "off", "aria-label": "Cerca" });
    se.value = vbFiltro; ce.value = vbCerca; box.append(skFiltro(["Controllo", se], ["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => {
      vbFiltro = se.value; vbCerca = ce.value; out.replaceChildren();
      const q = vbCerca.trim().toLowerCase(), trova = (...v) => v.join(" ").toLowerCase().includes(q);
      const cerca = vbRighe.filter((x) => trova(x.numero, x.targa, x.conducente, x.conducente_dichiarato));
      const r = filtri[vbFiltro] ? cerca.filter(filtri[vbFiltro][1]) : cerca;
      out.append(cifreGC([["Verbali", String(cerca.length)],
        ...["urgente", "senza", "trattenuta"].map((k) => [filtri[k][0], String(cerca.filter(filtri[k][1]).length)])]));
      out.append(tabellaGC([
        { t: "Verbale", forte: true, v: (x) => x.numero },
        { t: "Targa", v: (x) => x.targa || "" },
        { t: "Violazione", v: (x) => x.data_violazione ? data(x.data_violazione) : "" },
        { t: "Conducente", v: (x) => x.conducente_dichiarato || x.conducente || (vbAssegnati(x).length > 1 ? "Assegnazioni sovrapposte" : "Da verificare") },
        { t: "Pagamento", v: (x) => etichettaGC(vbStato(x), vbPagato(x) ? "fatto" : x.alert_5_giorni === true ? "rosso" : "giallo") },
        { t: "Documenti", az: true, v: (x, mostra) => el("div", {}, skOriginale(x, "Apri verbale"), pulsanteGC("Verifiche", mostra, "ghost")) },
      ], r, { dettaglio: (x, td) => td.replaceChildren(vbDettaglio(x)) }));
      if (vbFiltro) return;
      const pecSospese = vbPecSospese.filter((x) => trova(x.numero_citato, x.oggetto));
      if (pecSospese.length) {
        out.append(el("h3", {}, "PEC punti da collegare al verbale (" + pecSospese.length + ")"),
          tabellaGC([
            { t: "Data", v: (x) => x.data ? data(x.data) : "" },
            { t: "Numero citato", forte: true, v: (x) => x.numero_citato || "Da identificare" },
            { t: "Oggetto", v: (x) => x.oggetto },
            { t: "Evidenza", az: true, v: (x) => vbApriPec(x.message_id, "Apri ricevuta PEC") },
          ], pecSospese));
      }
      const altri = vbVecchi.filter((x) => trova(x.numero, x.targa, x.driver_nel_file));
      if (altri.length) {
        out.append(el("h3", {}, "Verbali senza originale collegato (" + altri.length + ")"));
        out.append(tabellaGC([
          { t: "Verbale", forte: true, v: (x) => x.numero },
          { t: "Targa", v: (x) => x.targa || "" },
          { t: "Infrazione", v: (x) => x.data_infrazione ? data(x.data_infrazione) : "" },
          { t: "Fonte", v: (x) => x.prova || (x.nel_vecchio_gestionale ? "Vecchio gestionale" : "Documento collegato") },
        ], altri, { dettaglio: (x, td) => td.replaceChildren(el("div", { class: "fp-dett" }, el("p", {}, x.situazione || "Originale da trovare"), el("p", {}, x.documenti || ""))) }));
      }
      const ricevute = vbRicevute.filter((x) => trova(x.numero_verbale, x.targa, x.codice_avviso, x.oggetto));
      if (ricevute.length) {
        const gruppi = vbRaggruppaRicevute(ricevute);
        out.append(el("h3", {}, "Pagamenti e ricevute delle sanzioni stradali (" + gruppi.length + ")"));
        out.append(tabellaGC([
          { t: "Data", v: (x) => x.data_pagamento ? data(x.data_pagamento) : "" },
          { t: "Importo", n: true, v: (x) => x.discordanti || x.importo_totale == null ? "" : euro(x.importo_totale) },
          { t: "Esito della ricevuta", v: (x) => x.discordanti ? "Importi discordanti" : x.esito || "Da verificare" },
          { t: "Verbale", v: (x) => x.numero_verbale ? el("a", { href: vbLink(x.numero_verbale) }, x.numero_verbale) : "Da collegare" },
          { t: "Ricevute", az: true, v: (x, mostra) => x.fontiRicevute.length > 1
            ? pulsanteGC("Documenti (" + x.fontiRicevute.length + ")", mostra, "ghost")
            : skOriginale(x, "Apri ricevuta") },
        ], gruppi, { dettaglio: (x, td) => td.replaceChildren(el("ul", {}, ...x.fontiRicevute.map((p) =>
          el("li", {}, [p.data_pagamento ? data(p.data_pagamento) : "", p.esito, p.importo_totale == null ? "" : euro(p.importo_totale)].filter(Boolean).join(" · "), " ", skOriginale(p, "Apri ricevuta"))
        ))) }));
      }
    };
    se.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }

  // PayPal: il versamento sul conto e il pagamento al fornitore hanno identificativi propri.
  let ppRighe = [], ppAnno = "2026", ppTipo = "", ppStato = "", ppCerca = "";
  const ppStati = { S: "Completata", P: "In sospeso", D: "Negata", V: "Stornata" };
  const ppEsito = (x) => ppStati[x.stato] || x.stato || "Stato API non disponibile";
  function ppImporto(importo, valuta) {
    if (importo == null || importo === "" || !Number.isFinite(Number(importo))) return "Non disponibile";
    const numero = Number(importo).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
    return numero + (valuta ? " " + valuta : "");
  }
  function ppUnisci(movimenti, osservazioni, fatture, banche, riscontri) {
    const perId = new Map(movimenti.map((x) => [x.transaction_id, x]));
    const osservati = new Set();
    const refs = (x) => x.info || {};
    const riga = (obs, libro) => {
      const info = refs(obs);
      const x = { ...libro, ...obs };
      x.codice_evento ||= info.transaction_event_code;
      x.stato ||= info.transaction_status;
      x.paypal_reference_id = info.paypal_reference_id;
      x.bank_reference_id = info.bank_reference_id;
      x.invoice_id = info.invoice_id;
      x.contabile = Boolean(libro) && (!x.stato || x.stato === "S") && obs.incide_saldo !== false;
      const id = x.transaction_id;
      const ris = riscontri.filter((r) => r.pagamento_id === id && r.valuta_pagamento === x.valuta && x.lordo != null && Number(r.importo_pagamento) === Number(x.lordo) && (!x.stato || x.stato === "S"));
      x.provviste = ris;
      x.storico_fondi = libro?.finanziamento_id;
      x.storico_banca = libro?.movimento_banca_id;
      x.finanziamento = [...new Set(ris.map((r) => r.mezzo).filter(Boolean))].join(", ");
      x.finanziamento_id = [...new Set(ris.map((r) => r.finanziamento_id).filter(Boolean))].join(", ");
      x.banche = [...new Set(ris.map((r) => r.movimento_id).filter(Boolean))].map((i) => banche.get(i) || { id: i });
      x.fatture = libro ? fatture.filter((f) => f.paypal_id === id) : [];
      x.fonte = [libro?.fonte, obs.aggiornato_api && "Reporting API"].filter(Boolean).join(" · ");
      return x;
    };
    const candidati = new Map();
    for (const obs of osservazioni) {
      const k = JSON.stringify([obs.transaction_id, obs.valuta, obs.lordo]);
      candidati.set(k, (candidati.get(k) || 0) + 1);
    }
    const out = osservazioni.map((obs) => {
      const libro = perId.get(obs.transaction_id);
      const stesso = libro && libro.valuta === obs.valuta &&
        (refs(libro).transaction_event_code === obs.codice_evento ||
         (!refs(libro).transaction_event_code && candidati.get(JSON.stringify([obs.transaction_id, obs.valuta, obs.lordo])) === 1)) &&
        Number(libro.lordo) === Number(obs.lordo);
      if (stesso) osservati.add(libro.transaction_id);
      return riga(obs, stesso ? libro : null);
    });
    for (const libro of movimenti) if (!osservati.has(libro.transaction_id)) out.push(riga(libro, libro));
    return out.sort((a, b) => String(b.data).localeCompare(String(a.data)) || a.transaction_id.localeCompare(b.transaction_id));
  }
  async function caricaPaypal() {
    avviso("");
    const box = $("pay-corpo");
    box.replaceChildren(el("p", { class: "muted" }, "Carico i movimenti PayPal…"));
    try {
      const leggi = async (tabella, colonne, ordine) => {
        const r = await tutteLePagine(() => ordine(db.from(tabella).select(colonne)));
        if (r.error) throw new Error(tabella + ": " + r.error.message);
        return r.data || [];
      };
      const [movimenti, elementi, osservazioni, fatture, riscontri] = await Promise.all([
        leggi("paypal_movimenti", "transaction_id,data,tipo,controparte,email,valuta,lordo,tariffa,netto,fonte,documento_id,movimento_banca_id,finanziamento,finanziamento_id,info:dati_api->transaction_info", (q) => q.order("transaction_id")),
        leggi("paypal_elenco", "transaction_id,drive_id", (q) => q.order("transaction_id")),
        leggi("paypal_api_osservazioni", "transaction_id,codice_evento,valuta,stato,aggiornato_api,data,lordo,tariffa,netto,tipo,controparte,email,info:dati_api->transaction_info,incide_saldo", (q) => q.order("transaction_id").order("codice_evento").order("valuta")),
        leggi("fatture_estere_elenco", "paypal_id,documento_id,fornitore,numero,data,drive_id", (q) => q.order("documento_id")),
        leggi("paypal_riscontri_certi", "pagamento_id,finanziamento_id,movimento_id,mezzo,valuta_pagamento,valuta_fondi,importo_pagamento,importo_fondi,data_fondi", (q) => q.order("pagamento_id").order("finanziamento_id").order("movimento_id"))
      ]);
      const originali = new Map(elementi.map((x) => [x.transaction_id, x.drive_id]));
      const ids = [...new Set(riscontri.map((x) => x.movimento_id).filter(Boolean))];
      const banche = new Map();
      for (let i = 0; i < ids.length; i += 80) {
        const righe = await leggi("movimenti_banca", "id,estratto_id,data_contabile,importo", (q) => q.in("id", ids.slice(i, i + 80)).order("id"));
        const estratti = [...new Set(righe.map((x) => x.estratto_id).filter(Boolean))];
        const documenti = estratti.length ? await leggi("estratti_elenco", "id,drive_id", (q) => q.in("id", estratti).order("id")) : [];
        const drive = new Map(documenti.map((x) => [x.id, x.drive_id]));
        for (const x of righe) banche.set(x.id, { ...x, drive_id: drive.get(x.estratto_id) });
      }
      ppRighe = ppUnisci(movimenti.map((x) => ({ ...x, drive_id: originali.get(x.transaction_id) })), osservazioni, fatture, banche, riscontri);
      disegnaPaypal();
    } catch (err) {
      ppRighe = [];
      box.replaceChildren(el("p", { class: "msg" }, "Lettura PayPal non riuscita: " + err.message));
    }
  }
  function ppDettaglio(x, td) {
    const d = el("div", { class: "fp-dett" });
    const riga = (titolo, valore) => {
      if (valore !== null && valore !== undefined && valore !== "") d.append(el("p", {}, el("b", {}, titolo + " · "), valore));
    };
    riga("Transazione PayPal", x.transaction_id);
    riga("Stato API", x.stato ? ppEsito(x) + " (" + x.stato + ")" : ppEsito(x));
    riga("Tipo", x.tipo);
    riga("Codice evento", x.codice_evento);
    riga("Riferimento PayPal", x.paypal_reference_id);
    riga("Riferimento banca PayPal", x.bank_reference_id);
    riga("Riferimento fattura comunicato a PayPal", x.invoice_id);
    riga("Controparte", [x.controparte, x.email].filter(Boolean).join(" · "));
    riga("Lordo", ppImporto(x.lordo, x.valuta));
    riga("Tariffa", ppImporto(x.tariffa, x.valuta));
    riga("Netto", ppImporto(x.netto, x.valuta));
    for (const f of x.provviste) riga("Provvista documentata", [
      f.finanziamento_id, f.mezzo, ppImporto(f.importo_fondi, f.valuta_fondi), f.data_fondi && data(f.data_fondi)
    ].filter(Boolean).join(" · "));
    if (!x.provviste.length) riga("Provvista", "Collegamento da verificare");
    for (const b of x.banche) {
      riga("Movimento bancario", [b.id, b.data_contabile && data(b.data_contabile), b.importo != null && euro(b.importo)].filter(Boolean).join(" · "));
      if (b.drive_id) d.append(fpLink(b.drive_id, "Apri estratto bancario"));
    }
    if (!x.banche.length) riga("Movimento bancario", "Riscontro bancario da verificare");
    if (x.storico_fondi && !x.finanziamento_id.split(", ").includes(x.storico_fondi))
      riga("Provvista storica da verificare", x.storico_fondi);
    if (x.storico_banca && !x.banche.some((b) => b.id === x.storico_banca))
      riga("Movimento bancario storico da verificare", x.storico_banca);
    riga("Fonte PayPal", x.fonte);
    if (x.drive_id) d.append(fpLink(x.drive_id, "Apri estratto PayPal"));
    for (const f of x.fatture || []) {
      riga("Fattura collegata", [f.fornitore, f.numero, f.data && data(f.data)].filter(Boolean).join(" · "));
      if (f.drive_id) d.append(fpLink(f.drive_id, "Apri fattura " + (f.numero || "")));
      else if (f.documento_id) riga("Documento in archivio", f.documento_id);
    }
    if (!(x.fatture || []).length) riga("Fattura collegata", "Nessun collegamento documentato in questa vista");
    td.replaceChildren(d);
  }
  function disegnaPaypal() {
    const box = $("pay-corpo"); box.replaceChildren();
    const anni = [...new Set(["2026", ...ppRighe.map((x) => String(x.data || "").slice(0, 4)).filter(Boolean)])].sort().reverse();
    const tipi = [...new Set(ppRighe.map((x) => x.tipo).filter(Boolean))].sort();
    const stati = [...new Set(ppRighe.map(ppEsito))].sort();
    const sa = el("select", { "aria-label": "Anno" }, ...skOpzioni(anni, "Tutti gli anni"));
    const st = el("select", { "aria-label": "Tipo" }, ...skOpzioni(tipi, "Tutti i tipi"));
    const se = el("select", { "aria-label": "Stato" }, ...skOpzioni(stati, "Tutti gli stati"));
    const ce = el("input", { type: "search", placeholder: "ID, riferimento, fattura o controparte", autocomplete: "off", "aria-label": "Ricerca PayPal" });
    sa.value = ppAnno; st.value = ppTipo; se.value = ppStato; ce.value = ppCerca;
    const out = el("div", {});
    box.append(skFiltro(["Anno", sa], ["Tipo", st], ["Stato", se], ["Cerca", ce]), out);
    const tabella = (righe) => tabellaGC([
      { t: "Data", v: (x) => x.data ? data(x.data) : "Non disponibile" },
      { t: "Transazione", forte: true, v: (x) => x.transaction_id },
      { t: "Controparte", v: (x) => x.controparte || x.email || "–" },
      { t: "Tipo", v: (x) => x.tipo || x.codice_evento || "Da verificare" },
      { t: "Stato", v: (x) => etichettaGC(ppEsito(x), x.stato === "S" ? "fatto" : x.stato === "P" ? "giallo" : "neutro") },
      { t: "Netto", n: true, v: (x) => ppImporto(x.netto, x.valuta) },
    ], righe, { dettaglio: ppDettaglio });
    const vai = () => {
      ppAnno = sa.value; ppTipo = st.value; ppStato = se.value; ppCerca = ce.value;
      const q = ppCerca.trim().toLowerCase();
      const r = ppRighe.filter((x) => {
        if ((ppAnno && !String(x.data || "").startsWith(ppAnno)) || (ppTipo && x.tipo !== ppTipo) || (ppStato && ppEsito(x) !== ppStato)) return false;
        if (!q) return true;
        const riferimenti = [x.transaction_id, x.paypal_reference_id, x.bank_reference_id, x.invoice_id, x.finanziamento_id, x.storico_fondi, x.storico_banca,
          ...x.banche.flatMap((b) => [b.id, b.estratto_id]), x.codice_evento, x.controparte, x.email, ...(x.fatture || []).flatMap((f) => [f.numero, f.documento_id])];
        return riferimenti.some((v) => v != null && String(v).toLowerCase().includes(q));
      });
      out.replaceChildren();
      if (!r.length) { out.append(el("p", { class: "muted" }, "Nessun movimento PayPal con questi filtri.")); return; }
      const pendenti = r.filter((x) => x.stato === "P");
      const altri = r.filter((x) => x.stato !== "P");
      out.append(cifreGC([["Righe trovate", String(r.length)], ["In sospeso", String(pendenti.length)]]));
      const contabili = r.filter((x) => x.contabile);
      for (const valuta of new Set(contabili.map((x) => x.valuta))) {
        const gruppo = contabili.filter((x) => x.valuta === valuta);
        const somma = (campo, scegli) => gruppo.every((x) => x[campo] != null)
          ? ppImporto(gruppo.reduce((tot, x) => tot + scegli(Number(x[campo])), 0), valuta) : "Dato parziale";
        out.append(el("h3", {}, "Movimenti del conto · " + (valuta || "Valuta da verificare")), cifreGC([
          ["Entrate nette", somma("netto", (v) => Math.max(v, 0))],
          ["Uscite nette", somma("netto", (v) => Math.min(v, 0))],
          ["Tariffe", somma("tariffa", (v) => v)]
        ]));
      }
      if (pendenti.length) out.append(el("h3", {}, "Transazioni in sospeso"), tabella(pendenti));
      if (altri.length) out.append(el("h3", {}, "Altri movimenti PayPal"), tabella(altri));
    };
    [sa, st, se].forEach((s) => s.addEventListener("change", vai));
    ce.addEventListener("input", vai); vai();
  }

  // SOCI (dividendi, finanziamenti, prestiti)
  const SO_VISTE = [["movimenti", "Movimenti dei soci"], ["finanziamenti", "Finanziamenti e rimborsi"]];
  let soVista = "movimenti", soMov = [], soFin = [];
  const SO_NOMI = { distribuzione_utili: "Distribuzione di utili", finanziamento_socio: "Finanziamento dal socio", prestito_personale: "Prestito personale al socio", rimborso_finanziamento: "Rimborso del finanziamento", rimborso_prestito: "Rimborso del prestito" };
  const SO_L = lettureLazy({ movimenti: ["mov"], finanziamenti: ["fin"] }, {
    mov: () => db.from("movimenti_soci").select("*").order("data", { ascending: false, nullsFirst: false }).limit(1000),
    fin: () => db.from("finanziamenti_soci").select("*").order("data", { ascending: false }).limit(1000),
  }, { mov: (d) => { soMov = d; }, fin: (d) => { soFin = d; } });
  const soMostra = async () => { if (await SO_L.assicura(soVista)) disegnaSoci(); };
  async function caricaSoci() { avviso(""); SO_L.azzera(); soMov = []; soFin = []; await soMostra(); }
  function disegnaSoci() { skTabs("so-tabs", SO_VISTE, soVista, (k) => { soVista = k; }, soMostra); const box = $("so-corpo"); box.replaceChildren(); (soVista === "movimenti" ? soMovimenti : soFinanziamenti)(box); }
  function soMovimenti(box) {
    const per = new Map(); soMov.forEach((x) => { const k = x.socio + "|" + x.categoria; per.set(k, (per.get(k) || 0) + Number(x.importo || 0)); });
    box.append(cifreGC([["Utili distribuiti", euro(soMov.filter((x) => x.categoria === "distribuzione_utili").reduce((t, x) => t + Number(x.importo), 0))], ["Finanziamenti dai soci", euro(soMov.filter((x) => x.categoria === "finanziamento_socio").reduce((t, x) => t + Number(x.importo), 0))], ["Prestiti personali ai soci", euro(soMov.filter((x) => x.categoria === "prestito_personale").reduce((t, x) => t + Number(x.importo), 0))]]));
    box.append(tabellaGC([
      { t: "Data", v: (x) => (x.data ? data(x.data) : "senza data") },
      { t: "Socio", forte: true, v: (x) => x.socio },
      { t: "Cosa", v: (x) => SO_NOMI[x.categoria] || x.categoria },
      { t: "Causale", v: (x) => x.causale || "" },
      { t: "Importo", n: true, v: (x) => euro(x.importo) },
    ], soMov, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [x.periodo ? "Periodo " + x.periodo : "", x.fonte ? "fonte: " + x.fonte : "", x.nota || ""].filter(Boolean).join(" · ") || "Nessun altro dato."))); } }));
    box.append(el("p", { class: "muted" }, "Dove la data non è stata trovata nel documento il movimento è mostrato «senza data»: non ne ho scritta una."));
  }
  function soFinanziamenti(box) {
    const soci = [...new Set(soFin.map((x) => x.socio))].sort();
    box.append(tabellaGC([
      { t: "Socio", forte: true, v: (s) => s },
      { t: "Versato alla società", n: true, v: (s) => euro(soFin.filter((x) => x.socio === s && x.direzione === "finanziamento_da_socio").reduce((t, x) => t + Number(x.importo), 0)) },
      { t: "Restituito", n: true, v: (s) => euro(soFin.filter((x) => x.socio === s && x.direzione === "rimborso_a_socio").reduce((t, x) => t + Number(x.importo), 0)) },
      { t: "Ancora da restituire", n: true, v: (s) => el("b", {}, euro(soFin.filter((x) => x.socio === s).reduce((t, x) => t + (x.direzione === "finanziamento_da_socio" ? 1 : -1) * Number(x.importo), 0))) },
    ], soci));
    box.append(el("h3", {}, "Movimenti"));
    box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) },
      { t: "Socio", forte: true, v: (x) => x.socio },
      { t: "Direzione", v: (x) => (x.direzione === "finanziamento_da_socio" ? "dal socio alla società" : "dalla società al socio") },
      { t: "Importo", n: true, v: (x) => euro(x.importo) },
      { t: "Riferimento", v: (x) => x.riferimento || "" },
    ], soFin));
  }

  /* AVVISI E CARTELLE (19/11/2026): riscossione, atti pagati con F24, tributi locali */
  const AV_VISTE = [["riscossione", "Cartelle e avvisi"], ["rateizzi", "Rateizzi"], ["atti", "Atti pagati con F24"], ["locali", "Tributi locali"]];
  let avVista = "riscossione", avRis = [], avAtti = [], avLoc = [], avRz = [], avRate = [], avFam = "", avTipo = "", avCerca = "", avAnno = "";
  const avNome = (s) => (s || "senza tipo").replace(/_/g, " ");

  const AV_DOCUMENTI_PORTALE = {
    dettaglio_cartella: "Dettaglio della cartella",
    situazione_debitoria_portale: "Situazione debitoria",
    dettaglio_importi_portale: "Dettaglio degli importi",
  };
  const avDaPortale = (tipo) => Object.hasOwn(AV_DOCUMENTI_PORTALE, tipo);
  const avDocumenti = (x) => Array.isArray(x.documentiCartella) ? x.documentiCartella : [x];
  const avNumeroCartella = (numero) => {
    const cifre = String(numero || "").trim().replace(/[ .\/-]/g, "");
    return /^\d{20}$/.test(cifre) ? cifre : "";
  };
  const avDataAtto = (x) => x.sottotipo === "cartella_pagamento" ? x.data_notifica || x.data_atto : x.data_atto || x.data_notifica;
  const avApriDocumento = (x) => skOriginale(x, x.sottotipo === "cartella_pagamento" ? "Apri cartella" : avDaPortale(x.sottotipo) ? "Apri dettaglio scaricato" : "Apri documento");

  function avRaggruppaCartelle(righe) {
    const cartelle = new Map(), altri = [];
    for (const x of righe) {
      const numero = avNumeroCartella(x.numero_atto);
      if (!numero || (x.sottotipo !== "cartella_pagamento" && !avDaPortale(x.sottotipo))) {
        altri.push(x);
        continue;
      }
      if (!cartelle.has(numero)) cartelle.set(numero, []);
      cartelle.get(numero).push(x);
    }
    for (const [numero, documenti] of cartelle) {
      const intestatari = new Set(documenti.map((x) => x.codice_fiscale?.trim().toUpperCase()).filter(Boolean));
      if (intestatari.size > 1) {
        altri.push(...documenti);
        continue;
      }
      const atti = documenti.filter((x) => x.sottotipo === "cartella_pagamento");
      const principale = atti.find((x) => x.drive_id && x.completo) || atti.find((x) => x.drive_id) || atti[0] || documenti[0];
      const notifiche = new Set(documenti.map((x) => x.data_notifica).filter(Boolean));
      const notifica = principale.data_notifica || (notifiche.size === 1 ? [...notifiche][0] : null);
      altri.push({ ...principale, numero_atto: numero, data_notifica: notifica, documentiCartella: documenti });
    }
    return altri.sort((a, b) => (avDataAtto(b) || "").localeCompare(avDataAtto(a) || ""));
  }

  let avLegami = [], avLettere = [], avVersamenti = [], avScadenzeF24 = [], avDebiti = [], avStrada = new Set();
  const avHref = (id) => "#/s5/avvisi/" + encodeURIComponent(id);
  const avLettereDi = (protocollo) => avLettere.filter((x) => x.protocollo === protocollo);
  function avDocumentiPiano(protocollo) {
    const fonti = avLettereDi(protocollo);
    return el("div", {}, ...fonti.map((x) => skOriginale(x, fonti.length === 1 ? "Lettera di accoglimento" : "Lettera" + (x.importo_lettera ? " · " + euro(String(x.importo_lettera).replace(",", ".")) : ""))));
  }
  function avDebitiPiano(protocollo) {
    return el("div", {}, ...avLegami.filter((x) => x.protocollo === protocollo).map((x) =>
      el("p", {}, avRis.some((r) => r.numero_atto === x.numero_cartella) ? el("a", { href: avHref(x.numero_cartella) }, x.numero_cartella) : x.numero_cartella + " · originale da trovare",
        x.importo_cartella != null ? " · importo originario " + euro(x.importo_cartella) : "")
    ));
  }
  function avControlloCartella(x) {
    const raw = String(x.numero_atto || "").replace(/[ .\/-]/g, "");
    const numero = avNumeroCartella(raw) || (/^\d{17}$/.test(raw) ? raw + "000" : "");
    if (!numero || (!["cartella_pagamento", "avviso_addebito_inps", "scheda_avviso_cartella_inps"].includes(x.sottotipo) && !avDaPortale(x.sottotipo))) return "";
    const debito = avDebiti.find((d) => d.numero_cartella === numero);
    const legami = avLegami.filter((l) => l.numero_cartella === numero);
    return el("div", {},
      debito?.residuo_portale != null && debito.data_portale ? el("p", {}, "Residuo da prospetto · " + euro(debito.residuo_portale) + " al " + data(debito.data_portale)) : "",
      legami.length ? el("ul", {}, ...legami.map((l) => {
        const piano = avRz.find((p) => p.protocollo === l.protocollo);
        return el("li", {}, el("a", { href: avHref(l.protocollo) }, "Piano " + l.protocollo),
          piano ? " · " + piano.n_rate + " rate previste · " + piano.rate_pagate + " con prova collegata" : " · prospetto da verificare");
      })) : el("p", {}, debito?.rateizzata === true ? "Il portale indica una rateizzazione. Piano da collegare." : "Nessun piano di rate collegato.")
    );
  }
  const AV_L = lettureLazy({
    riscossione: ["ris", "legami", "debiti", "rz"], rateizzi: ["rz", "rate", "lettere", "legami", "ris"],
    atti: ["atti", "versamenti", "scadenzeF24", "ris"], locali: ["loc", "strada"],
  }, {
    ris: () => tutteLePagine(() => db.from("riscossione_elenco").select("*").order("data_atto", { ascending: false, nullsFirst: false }).order("documento_id")),
    atti: () => tutteLePagine(() => db.from("atti_riscossione").select("*").order("primo_versamento").order("codice_atto")),
    loc: () => tutteLePagine(() => db.from("tributi_locali_elenco").select("*").order("data_atto", { ascending: false, nullsFirst: false }).order("documento_id")),
    rz: () => tutteLePagine(() => db.from("riscossione_rateizzi_elenco").select("*").order("prima_scadenza", { ascending: false }).order("protocollo")),
    rate: () => tutteLePagine(() => db.from("riscossione_rate_stato").select("*").order("protocollo").order("scadenza").order("n")),
    legami: () => tutteLePagine(() => db.from("riscossione_legami_cartella_operativo").select("*").order("protocollo").order("numero_cartella")),
    lettere: () => tutteLePagine(() => db.from("riscossione_lettere_operativo").select("*").order("protocollo").order("documento_id")),
    versamenti: () => tutteLePagine(() => db.from("riscossione_versamenti_operativo").select("*").order("codice_atto").order("data_versamento").order("documento_id")),
    scadenzeF24: () => tutteLePagine(() => db.from("riscossione_scadenze_f24_operativo").select("*").order("codice_atto").order("n")),
    debiti: () => tutteLePagine(() => db.from("cartelle_stato").select("numero_cartella,residuo_portale,data_portale,rateizzata").order("numero_cartella")),
    strada: () => tutteLePagine(() => db.from("verbali_ricevute_operativo").select("documento_id").order("documento_id")),
  }, {
    ris: (d) => { avRis = avRaggruppaCartelle(d.filter((x) => x.sottotipo !== "rateizzazione_accoglimento")); }, atti: (d) => { avAtti = d; }, loc: (d) => { avLoc = d; },
    rz: (d) => { avRz = d; }, rate: (d) => { avRate = d; }, legami: (d) => { avLegami = d; },
    lettere: (d) => { avLettere = d; }, versamenti: (d) => { avVersamenti = d; }, debiti: (d) => { avDebiti = d; },
    scadenzeF24: (d) => { avScadenzeF24 = d; },
    strada: (d) => { avStrada = new Set(d.filter((x) => x.documento_id).map((x) => x.documento_id)); },
  });
  const avMostra = async () => { if (await AV_L.assicura(avVista)) disegnaCartelle(); };
  async function caricaCartelle() {
    avviso(""); AV_L.azzera(); avRis = []; avAtti = []; avLoc = []; avRz = []; avRate = [];
    avLegami = []; avLettere = []; avVersamenti = []; avScadenzeF24 = []; avDebiti = []; avStrada = new Set();
    const kp = chiavePratica("avvisi");
    if (kp) { if (await AV_L.assicura(avVista, ["rz", "rate", "ris", "atti", "legami", "lettere", "versamenti", "scadenzeF24", "debiti"])) avPratica(kp); } else await avMostra();
  }
  // #/s5/avvisi/<codice>: rateizzazione (protocollo o cartella), cartella o avviso (numero atto, codice rateizzazione), atto pagato con F24 (codice atto)
  function avPratica(k) {
    const numero = avNumeroCartella(k);
    const stessaCartella = (x) => Array.isArray(x.documentiCartella) && x.numero_atto === numero;
    const esatta = numero && avRis.some(stessaCartella);
    const att = { chiave: k };
    const stessaPratica = (x) => avDocumenti(x).some((d) => corrispondePratica(d, att));
    if (!esatta && (avRz.some((x) => x.protocollo === k) || avLettere.some((x) => x.protocollo === k))) avVista = "rateizzi";
    else if (esatta) { avVista = "riscossione"; avFam = ""; avTipo = ""; avAnno = ""; avCerca = k; }
    else if (avAtti.some((x) => x.codice_atto === k)) avVista = "atti";
    else if (avRz.some((x) => corrispondePratica(x, att))) avVista = "rateizzi";
    else if (avRis.some(stessaPratica)) { avVista = "riscossione"; avFam = ""; avTipo = ""; avAnno = ""; avCerca = k; }
    else { disegnaCartelle(); nessunaPratica(k); return; }
    const pratica = avVista === "riscossione" ? { ...att, trova: esatta ? stessaCartella : stessaPratica } : att;
    if (!conPratica(pratica, disegnaCartelle)) { avCerca = ""; disegnaCartelle(); nessunaPratica(k); }
  }
  function disegnaCartelle() { skTabs("av-tabs", AV_VISTE, avVista, (k) => { avVista = k; avFam = ""; avTipo = ""; avCerca = ""; avAnno = ""; }, avMostra); const box = $("av-corpo"); box.replaceChildren(); ({ riscossione: avRiscossione, rateizzi: avRateizzi, atti: avAttiF24, locali: avLocali })[avVista](box); }
  function avRiscossione(box) {
    const documenti = avRis.flatMap(avDocumenti);
    const fam = [...new Set(documenti.map((x) => x.famiglia))].sort(), sf = el("select", { "aria-label": "Famiglia" }, ...skOpzioni(fam, "Tutte le famiglie")), st = el("select", { "aria-label": "Tipo di documento" }), ce = el("input", { type: "search", placeholder: "Numero atto o intestatario", autocomplete: "off", "aria-label": "Cerca" });
    const riempiTipi = () => { const tipi = [...new Set(documenti.filter((x) => !sf.value || x.famiglia === sf.value).map((x) => x.sottotipo))].sort(); st.replaceChildren(el("option", { value: "" }, "Tutti i tipi"), ...tipi.map((t) => el("option", { value: t || "" }, avNome(t)))); if (tipi.includes(avTipo)) st.value = avTipo; else avTipo = ""; };
    sf.value = avFam; riempiTipi(); box.append(skFiltro(["Famiglia", sf], ["Tipo", st], ["Cerca", ce])); ce.value = avCerca;
    const out = el("div", {}); box.append(out);
    const vai = () => { avFam = sf.value; avTipo = st.value; avCerca = ce.value; out.replaceChildren(); const q = avCerca.trim().toLowerCase();
      const numero = avNumeroCartella(q);
      const r = avRis.filter((x) => avDocumenti(x).some((d) =>
        (!avFam || d.famiglia === avFam) && (!avTipo || d.sottotipo === avTipo) &&
        (!q || (numero && x.numero_atto === numero) || [d.numero_atto, d.intestatario, d.codice_rateizzazione].join(" ").toLowerCase().includes(q))
      ));
      const conScad = r.filter((x) => x.scadenza && x.scadenza >= new Date().toISOString().slice(0, 10));
      out.append(cifreGC([["Pratiche e documenti", String(r.length)], ["Con scadenza futura", String(conScad.length)], ["Da completare (dati mancanti)", String(r.filter((x) => !x.completo).length)]]));
      if (r.length > 300) out.append(el("p", { class: "muted" }, "Mostro le prime 300 righe. Restringi la ricerca con i filtri."));
      out.append(tabellaGC([
        { t: "Data / notifica", v: (x) => avDataAtto(x) ? data(avDataAtto(x)) : "" },
        { t: "Tipo", forte: true, v: (x) => avNome(x.sottotipo) },
        { t: "Numero atto", v: (x) => x.numero_atto || "" },
        { t: "Importo", n: true, v: (x) => (x.importo_totale === null ? "" : euro(x.importo_totale)) },
        { t: "Residuo", n: true, v: (x) => (x.importo_residuo === null ? "" : euro(x.importo_residuo)) },
        { t: "Scadenza", v: (x) => (x.scadenza ? data(x.scadenza) : "") },
        { t: "Lettura", v: (x) => (x.completo ? "" : etichettaGC("incompleta", "giallo")) },
        { t: "Documenti", az: true, v: (x, mostra) => el("div", {},
          avApriDocumento(x),
          avDocumenti(x).length > 1 ? pulsanteGC("Tutti (" + avDocumenti(x).length + ")", mostra, "ghost") : "",
        ) },
      ], r.slice(0, 300), { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" },
        el("p", {}, [x.famiglia, x.ente_emittente ? "emesso da " + x.ente_emittente : "", x.ente_creditore ? "creditore " + x.ente_creditore : "", x.anno ? "anno " + x.anno : ""].filter(Boolean).join(" · ")),
        el("p", {}, [x.intestatario ? "Intestatario " + x.intestatario : "", x.codice_rateizzazione ? "rateizzazione " + x.codice_rateizzazione : "", x.numero_rate ? x.numero_rate + " rate" : "", x.data_notifica ? "notificato il " + data(x.data_notifica) : ""].filter(Boolean).join(" · ") || "Nessun altro dato letto."),
        x.campi_mancanti && x.campi_mancanti.length ? el("p", { class: "muted" }, "Dati non trovati nel documento: " + x.campi_mancanti.join(", ") + ".") : "", x.note_lettura ? el("p", { class: "muted" }, x.note_lettura) : "",
        avControlloCartella(x),
        avDocumenti(x).length > 1 ? el("ul", {}, ...avDocumenti(x).map((d) =>
          el("li", {}, (AV_DOCUMENTI_PORTALE[d.sottotipo] || avNome(d.sottotipo)) + (avDataAtto(d) ? " · " + data(avDataAtto(d)) : "") + " ", avApriDocumento(d))
        )) : "")); } }));
    };
    sf.addEventListener("change", () => { avTipo = ""; riempiTipi(); vai(); }); st.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }
  // RATEIZZI DELLA RISCOSSIONE (22/11/2026): piano rata per rata, letto dalla lettera di accoglimento
  function avRateizzi(box) {
    const scadute = avRz.reduce((t, x) => t + Number(x.rate_scadute_da_associare || 0), 0), pagate = avRz.reduce((t, x) => t + Number(x.rate_pagate || 0), 0);
    box.append(cifreGC([["Piani letti", String(avRz.length)], ["Rate pagate collegate", String(pagate)], ["Rate scadute senza pagamento collegato", String(scadute)]]));
    box.append(el("p", { class: "muted" }, "Le rate seguono la scadenza del piano. La scelta manuale è una dichiarazione. I pagamenti collegati si verificano nei movimenti, negli F24 e nelle ricevute."));
    const daVerificare = [...new Set(avLettere.map((x) => x.protocollo))].filter((p) => p && !avRz.some((x) => x.protocollo === p));
    if (daVerificare.length) {
      box.append(el("h3", {}, "Prospetti da verificare"), tabellaGC([
        { t: "Protocollo", forte: true, v: (x) => x.protocollo },
        { t: "Cartelle", v: (x) => avDebitiPiano(x.protocollo) },
        { t: "Lettere", az: true, v: (x) => avDocumentiPiano(x.protocollo) },
        { t: "Controllo", v: (x) => avLettereDi(x.protocollo).length > 1 ? "Versioni diverse da confrontare" : "Importi delle rate da verificare" },
      ], daVerificare.map((protocollo) => ({ protocollo }))));
    }
    if (!avRz.length) return;
    box.append(tabellaGC([
      { t: "Protocollo", forte: true, v: (x) => x.protocollo },
      { t: "Istanza del", v: (x) => (x.data_istanza ? data(x.data_istanza) : "") },
      { t: "Cartelle collegate", v: (x) => avDebitiPiano(x.protocollo) },
      { t: "Importo rateizzato", n: true, v: (x) => euro(x.importo_rateizzato) },
      { t: "Rate", n: true, v: (x) => x.n_rate + " (" + data(x.prima_scadenza) + " – " + data(x.ultima_scadenza) + ")" },
      { t: "Pagamenti collegati", v: (x) => etichettaGC(x.rate_pagate + " di " + x.n_rate, x.rate_pagate >= x.n_rate ? "fatto" : x.rate_scadute_da_associare ? "giallo" : "neutro") },
      { t: "Lettera", az: true, v: (x) => avDocumentiPiano(x.protocollo) },
    ], avRz, { dettaglio: (x, td) => { td.replaceChildren(); const out = el("div", {});
      const pannello = el("div", {}), pagBox = el("div", {}), f24Prot = {};
      const ratePiano = () => avRate.filter((y) => y.protocollo === x.protocollo);
      // rate pagate: data, importo e F24 collegato (solo lettura); se non c'è nulla lo dice
      const disegnaPagate = () => { pagBox.replaceChildren(); const pg = ratePiano().filter((y) => y.stato === "pagata");
        if (!pg.length) { pagBox.append(el("p", { class: "muted" }, "Rate pagate: nessun pagamento di rata collegato.")); return; }
        pagBox.append(el("p", {}, "Rate pagate: " + pg.length + " di " + x.n_rate));
        pagBox.append(tabellaGC([{ t: "Rata", v: (y) => y.n }, { t: "Pagata il", v: (y) => (y.pagata_il ? data(y.pagata_il) : "") }, { t: "Importo pagato", n: true, v: (y) => (y.importo_pagato === null || y.importo_pagato === undefined ? "" : euro(y.importo_pagato)) },
          { t: "Come", v: (y) => ({ banca: "banca", f24: "F24", bollettino: "bollettino", cassa: "cassa" }[y.via] || y.via || "") }, { t: "F24 collegato", v: (y) => (y.f24_id ? (f24Prot[y.f24_id] || "collegato") : "") }], pg)); };
      const leggiF24 = async () => { const ids = [...new Set(ratePiano().filter((y) => y.f24_id).map((y) => y.f24_id))]; if (ids.length) { const r = await db.from("f24_elenco").select("id,protocollo,data_versamento").in("id", ids); (r.data || []).forEach((f) => { f24Prot[f.id] = (f.protocollo || "F24") + (f.data_versamento ? " del " + data(f.data_versamento) : ""); }); } disegnaPagate(); };
      td.append(el("div", { class: "fp-dett" }, el("p", { class: "muted" }, "Totale delle rate " + euro(x.totale_piano) + ": comprende gli interessi di dilazione, che si sommano all'importo rateizzato di " + euro(x.importo_rateizzato) + "."), pagBox, out, pannello));
      const via = { banca: "banca", f24: "F24", bollettino: "bollettino", cassa: "cassa", altro: "altro" };
      const sceltaManuale = (rata) => {
        if (rata.stato === "pagata" || rata.revisione_manuale == null) return "";
        const scelta = el("select", { "aria-label": "Scelta manuale rata " + rata.n },
          el("option", { value: "da_verificare" }, "Da verificare"),
          el("option", { value: "pagata" }, "Pagata · conferma manuale"),
          el("option", { value: "da_pagare" }, "Da pagare"));
        scelta.value = rata.esito_manuale || "da_verificare";
        scelta.addEventListener("change", async () => {
          scelta.disabled = true;
          avviso("");
          const esito = await db.rpc("riscossione_dichiara_rata", {
            p_protocollo: rata.protocollo, p_n: rata.n, p_esito: scelta.value, p_revisione: rata.revisione_manuale,
          });
          if (esito.error) {
            scelta.value = rata.esito_manuale || "da_verificare";
            avviso(esito.error.message);
          } else {
            await ricarica();
          }
          scelta.disabled = false;
        });
        return scelta;
      };
      const disegna = () => { out.replaceChildren(); out.append(tabellaGC([
        { t: "Rata", v: (y) => y.n }, { t: "Scadenza", v: (y) => data(y.scadenza) },
        { t: "Capitale e compensi", n: true, v: (y) => euro(Number(y.quota_capitale) + Number(y.quota_compensi) + Number(y.quota_mora)) },
        { t: "Interessi", n: true, v: (y) => euro(y.quota_interessi) }, { t: "Importo", n: true, v: (y) => euro(y.importo) },
        { t: "Pagamento", v: (y) => (y.stato === "pagata" ? etichettaGC("pagata " + (y.pagata_il ? data(y.pagata_il) : "") + " (" + (via[y.via] || "") + ")", "fatto") : etichettaGC(y.scaduta_senza_pagamento ? "da collegare" : "non ancora scaduta", y.scaduta_senza_pagamento ? "giallo" : "neutro")) },
        { t: "Scelta manuale", v: sceltaManuale },
        { t: "", az: true, v: (y) => { const b = el("button", { type: "button", class: "ghost" }, y.stato === "pagata" ? "Scollega" : "Collega"); b.addEventListener("click", () => (y.stato === "pagata" ? scollega(y) : apri(y))); return b; } },
      ], ratePiano())); };
      const ricarica = async () => { const r = await db.from("riscossione_rate_stato").select("*").eq("protocollo", x.protocollo).order("scadenza").order("n"); if (r.error) { avviso(r.error.message); return; }
        avRate = avRate.filter((y) => y.protocollo !== x.protocollo).concat(r.data || []); pannello.replaceChildren(); disegna(); leggiF24(); };
      const scollega = async (y) => { const r = await db.rpc("riscossione_scollega_rata", { p_protocollo: y.protocollo, p_n: y.n }); if (r.error) { avviso(r.error.message); return; } await ricarica(); };
      const collega = async (y, vi, quando, importo, mov, f24, ric, nota) => { const r = await db.rpc("riscossione_collega_rata", { p_protocollo: y.protocollo, p_n: y.n, p_via: vi, p_pagata_il: quando, p_importo: importo, p_movimento: mov, p_f24: f24, p_ricevuta: ric, p_nota: nota || null }); if (r.error) { avviso(r.error.message); return; } await ricarica(); };
      const apri = async (y) => {
        pannello.replaceChildren(el("p", { class: "muted" }, "Cerco pagamenti con lo stesso importo (" + euro(y.importo) + ") vicino alla scadenza…"));
        const c = await db.rpc("riscossione_rata_candidati", { p_protocollo: y.protocollo, p_n: y.n }); if (c.error) { avviso(c.error.message); return; }
        const cand = c.data || [];
        pannello.replaceChildren(el("p", {}, "Rata " + y.n + " del " + data(y.scadenza) + ", " + euro(y.importo) + ". " + (cand.length ? "Pagamenti con lo stesso importo: guardali prima di collegare." : "Nessun pagamento con lo stesso importo in banca, F24 o ricevute. Se l'hai pagata con un bollettino, collega a mano dopo aver visto la ricevuta.")));
        if (cand.length) pannello.append(tabellaGC([{ t: "Fonte", v: (z) => z.fonte }, { t: "Data", v: (z) => (z.data ? data(z.data) : "") }, { t: "Importo", n: true, v: (z) => euro(z.importo) }, { t: "Descrizione", v: (z) => z.testo || "" },
          { t: "", az: true, v: (z) => { const b = el("button", { type: "button" }, "Collega"); b.addEventListener("click", () => collega(y, z.fonte === "banca" ? "banca" : z.fonte === "F24" ? "f24" : "bollettino", z.data, z.importo, z.fonte === "banca" ? Number(z.riferimento) : null, z.fonte === "F24" ? z.riferimento : null, z.fonte === "ricevuta" ? z.riferimento : null, null)); return b; } }], cand));
        const sv = el("select", { "aria-label": "Come è stata pagata" }, ...Object.entries(via).map(([k, n]) => el("option", { value: k }, n))), dd = el("input", { type: "date", "aria-label": "Data del pagamento" }), im = el("input", { type: "number", step: "0.01", value: y.importo, "aria-label": "Importo pagato" }), nt = el("input", { type: "text", placeholder: "Nota (per esempio numero del bollettino)", "aria-label": "Nota" });
        const ok = el("button", { type: "button" }, "Collega a mano"); ok.addEventListener("click", () => { if (!dd.value) { avviso("Scrivi la data del pagamento letta nel documento."); return; } collega(y, sv.value, dd.value, Number(im.value), null, null, null, nt.value); });
        pannello.append(el("details", {}, el("summary", {}, "Collega a mano (dopo aver visto la ricevuta)"), skFiltro(["Come", sv], ["Data", dd], ["Importo", im], ["Nota", nt]), ok));
      };
      disegna(); leggiF24();
    } }));
  }
  function avAttiF24(box) {
    box.append(cifreGC([["Atti con versamenti", String(avAtti.length)], ["Imposta pagata (cod. 9001)", euro(avAtti.reduce((t, x) => t + Number(x.imposta_9001 || 0), 0))], ["Sanzioni e interessi (9002)", euro(avAtti.reduce((t, x) => t + Number(x.sanzioni_interessi_9002 || 0), 0))], ["Da confermare", String(avAtti.filter((x) => x.da_confermare).length)]]));
    box.append(el("p", { class: "muted" }, "Pagamenti in F24 con codice atto (tributi 9001 e 9002): avvisi bonari, comunicazioni 36-bis, piani di rateazione. «Da confermare» = il codice atto è nei versamenti ma non ancora collegato a un avviso letto; «da associare» = manca l'avviso originale."));
    if (!avAtti.length) { box.append(el("p", { class: "muted" }, "Nessun atto letto.")); return; }
    box.append(tabellaGC([
      { t: "Codice atto", forte: true, v: (x) => x.codice_atto },
      { t: "Anno d'imposta", n: true, v: (x) => x.anno_imposta },
      { t: "F24", n: true, v: (x) => x.n_f24 },
      { t: "Primo versamento", v: (x) => (x.primo_versamento ? data(x.primo_versamento) : "") },
      { t: "Ultimo", v: (x) => (x.ultimo_versamento ? data(x.ultimo_versamento) : "") },
      { t: "Imposta (9001)", n: true, v: (x) => euro(x.imposta_9001) },
      { t: "Sanz. e int. (9002)", n: true, v: (x) => (x.sanzioni_interessi_9002 === null ? "" : euro(x.sanzioni_interessi_9002)) },
      { t: "Origine e versamenti", v: (x, mostra) => pulsanteGC("Verifiche", mostra, "ghost") },

    ], avAtti, { dettaglio: (x, td) => {
      const debiti = avRis.filter((d) => d.numero_atto === x.codice_atto && ["comunicazione_irregolarita","comunicazione_54bis_iva"].includes(d.sottotipo));
      const scadenze = avScadenzeF24.filter((r) => r.codice_atto === x.codice_atto);
      const perData = new Map();
      for (const v of avVersamenti.filter((r) => r.codice_atto === x.codice_atto)) {
        if (!perData.has(v.data_versamento)) perData.set(v.data_versamento, []);
        perData.get(v.data_versamento).push(v);
      }
      td.replaceChildren(el("div", { class: "fp-dett" },
        x.evidenza ? el("p", {}, x.evidenza) : "",
        debiti.length ? el("div", {}, ...debiti.map((d) => el("p", {}, "Avviso di origine ",
          skOriginale(d, "Apri avviso dell’Agenzia"), d.importo_totale == null ? "" : " · importo originario " + euro(d.importo_totale)
        ))) : el("p", {}, "Avviso di origine da collegare al codice atto."),
        scadenze.length ? el("div", {}, el("h3", {}, "Scadenze dal prospetto"),
          skOriginale({ drive_id: scadenze[0].piano_drive_id }, "Apri prospetto delle rate"),
          tabellaGC([
            { t: "Rata", v: (r) => r.n },
            { t: "Scadenza", v: (r) => data(r.scadenza) },
            { t: "Capitale", n: true, v: (r) => euro(r.capitale) },
            { t: "Interessi", n: true, v: (r) => euro(r.interessi) },
            { t: "Versamento corrispondente", v: (r) => r.data_versamento ? data(r.data_versamento) : "Prova da trovare" },
            { t: "Fonte", az: true, v: (r) => skOriginale(r, "Apri fonte F24") },
          ], scadenze)
        ) : el("p", {}, "Prospetto delle scadenze da trovare."),
        perData.size ? el("div", {}, el("h3", {}, "Versamenti e quietanze collegati"),
          el("ul", {}, ...[...perData].map(([giorno, prove]) => el("li", {},
            giorno ? data(giorno) : "Data da verificare",
            el("ul", {}, ...prove.map((p) => el("li", {},
              [p.fonte, p.imposta_9001 == null ? "" : "9001 " + euro(p.imposta_9001), p.sanzioni_9002 == null ? "" : "9002 " + euro(p.sanzioni_9002)].filter(Boolean).join(" · "), " ",
              skOriginale(p, "Apri fonte F24")
            )))
          )))) : el("p", {}, "Fonti dei versamenti da trovare.")
      ));
    } }));
  }
  function avLocali(box) {
    const fiscali = avLoc.filter((x) => !avStrada.has(x.documento_id));
    const fam = [...new Set(fiscali.map((x) => x.famiglia))].sort(), anni = [...new Set(fiscali.map((x) => x.anno).filter(Boolean))].sort().reverse().map(String);
    const sf = el("select", { "aria-label": "Famiglia" }, ...skOpzioni(fam, "Tutte le famiglie")), sa = el("select", { "aria-label": "Anno" }, ...skOpzioni(anni, "Tutti gli anni")), ce = el("input", { type: "search", placeholder: "Oggetto, numero o codice avviso", autocomplete: "off", "aria-label": "Cerca" });
    sf.value = avFam; sa.value = avAnno; ce.value = avCerca; box.append(skFiltro(["Famiglia", sf], ["Anno", sa], ["Cerca", ce]));
    const out = el("div", {});
    if (avStrada.size) box.append(el("p", {}, el("a", { href: "#/s8/verbali-dei-noleggi" }, "Vai alle ricevute delle sanzioni stradali")));
    box.append(out);
    const vai = () => { avFam = sf.value; avAnno = sa.value; avCerca = ce.value; out.replaceChildren(); const q = avCerca.trim().toLowerCase();
      const r = fiscali.filter((x) => (!avFam || x.famiglia === avFam) && (!avAnno || String(x.anno) === avAnno) && (!q || ((x.oggetto || "") + " " + (x.numero_atto || "") + " " + (x.codice_avviso || "")).toLowerCase().includes(q)));
      out.append(cifreGC([["Documenti letti", String(r.length)], ["Importo dei documenti con cifra", euro(r.reduce((t, x) => t + Number(x.importo_totale || 0), 0))], ["Da completare", String(r.filter((x) => !x.completo).length)]]));
      out.append(el("p", { class: "muted" }, r.length > 300 ? "Mostro i primi 300 documenti: restringi con i filtri." : "Tutti i documenti scelti."));
      out.append(tabellaGC([
        { t: "Data", v: (x) => { const d = x.data_pagamento || x.data_atto || x.scadenza; return d ? data(d) : ""; } },
        { t: "Documento", forte: true, v: (x) => avNome(x.sottotipo) },
        { t: "Tributo", v: (x) => x.tributo || "" },
        { t: "Anno", n: true, v: (x) => x.anno || "" },
        { t: "Importo", n: true, v: (x) => (x.importo_totale === null ? "" : euro(x.importo_totale)) },
        { t: "Esito", v: (x) => x.esito || "" },
        { t: "Originale", az: true, v: (x) => skOriginale(x) },
      ], r.slice(0, 300), { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [x.famiglia, x.ente_creditore ? "ente " + x.ente_creditore : "", x.oggetto || "", x.numero_atto ? "atto " + x.numero_atto : "", x.codice_avviso ? "codice avviso " + x.codice_avviso : "", x.intestatario ? "intestatario " + x.intestatario : ""].filter(Boolean).join(" · ")),
        x.scadenza ? el("p", {}, "Scadenza " + data(x.scadenza) + (x.importo_commissioni ? " · commissioni " + euro(x.importo_commissioni) : "") + ".") : "", x.note_lettura ? el("p", { class: "muted" }, x.note_lettura) : "")); } })); };
    sf.addEventListener("change", vai); sa.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }

  /* RICONCILIAZIONE: STIPENDI E DOCUMENTI (19/11/2026) */
  const RS_VISTE = [["anni", "Quadro per anno"], ["chiarire", "Pagamenti da chiarire"], ["escluse", "Escluse"]];
  let rsVista = "anni", rsCed = [], rsPag = [], rsAnno = "";
  const RS_L = lettureLazy({ anni: ["ced", "pag"], chiarire: ["pag"], escluse: ["pag"] }, {
    ced: () => tutteLePagine(() => db.from("paghe_cedolini").select("dipendente,anno,mese,dovuto,tipo_cedolino,drive_id").order("anno").order("mese").order("dipendente")),
    pag: () => tutteLePagine(() => db.from("paghe_pagamenti").select("*").order("data", { ascending: false }).order("partitario_id")),
  }, { ced: (d) => { rsCed = d; }, pag: (d) => { rsPag = d; } });
  const rsMostra = async () => { if (await RS_L.assicura(rsVista)) disegnaRiconcStip(); };
  async function caricaRiconcStip() { avviso(""); RS_L.azzera(); rsCed = []; rsPag = []; await rsMostra(); }
  function disegnaRiconcStip() { skTabs("rs-tabs", RS_VISTE, rsVista, (k) => { rsVista = k; rsAnno = ""; }, rsMostra); const box = $("rs-corpo"); box.replaceChildren(); ({ anni: rsAnni, chiarire: rsChiarire, escluse: rsEscluse })[rsVista](box); }
  const rsAttivi = () => rsPag.filter((x) => !x.escluso);
  function rsAnni(box) {
    const anni = [...new Set([...rsCed.map((x) => x.anno), ...rsAttivi().map((x) => Number(x.data.slice(0, 4)))])].sort((a, b) => b - a);
    const righe = anni.map((a) => { const ced = rsCed.filter((x) => x.anno === a), pag = rsAttivi().filter((x) => x.data.startsWith(String(a)));
      return { anno: a, cedolini: ced.length, dovuto: ced.reduce((t, x) => t + Number(x.dovuto || 0), 0), pagamenti: pag.length, pagato: pag.reduce((t, x) => t + Number(x.importo || 0), 0), senzaMov: pag.filter((x) => !x.movimento_id).length, daConf: pag.filter((x) => x.certezza !== "certo").length }; });
    const tot = (f) => righe.reduce((t, x) => t + x[f], 0);
    box.append(cifreGC([["Pagamenti con bonifico in banca", String(rsAttivi().filter((x) => x.movimento_id).length)], ["Senza movimento in banca", String(rsAttivi().filter((x) => !x.movimento_id).length)], ["Da confermare", String(rsAttivi().filter((x) => x.certezza !== "certo").length)], ["Escluse dal calcolo", String(rsPag.filter((x) => x.escluso).length)]]));
    box.append(tabellaGC([
      { t: "Anno", forte: true, v: (x) => x.anno }, { t: "Cedolini", n: true, v: (x) => x.cedolini }, { t: "Dovuto", n: true, v: (x) => euro(x.dovuto) }, { t: "Pagamenti", n: true, v: (x) => x.pagamenti }, { t: "Pagato", n: true, v: (x) => euro(x.pagato) },
      { t: "Senza banca", n: true, v: (x) => (x.senzaMov ? etichettaGC(String(x.senzaMov), "giallo") : "0") }, { t: "Da confermare", n: true, v: (x) => (x.daConf ? etichettaGC(String(x.daConf), "giallo") : "0") },
    ], righe));
    box.append(el("p", { class: "muted" }, "Totale dovuto " + euro(tot("dovuto")) + " · pagato " + euro(tot("pagato")) + ". Dovuto e pagato di un anno non si sottraggono: acconti, 13ª e 14ª, TFR, prestiti e pagamenti fatti in anni diversi li spostano. Il saldo vero, persona per persona, è nel Fascicolo paghe."));
    box.append(el("div", { class: "row" }, pulsanteGC("Apri il Fascicolo paghe ›", () => vaiA("s12/fascicolo-paghe"), "btn small")));
  }
  function rsRighePag(box, righe) {
    box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) }, { t: "Persona", forte: true, v: (x) => x.dipendente }, { t: "Importo", n: true, v: (x) => euro(x.importo) }, { t: "Causale", v: (x) => x.causale || "" },
      { t: "Prova", v: (x) => (x.movimento_id ? etichettaGC("bonifico in banca", "fatto") : x.prova_tipo ? etichettaGC(avNome(x.prova_tipo), "info") : etichettaGC("nessuna", "giallo")) },
      { t: "Certezza", v: (x) => (x.certezza === "certo" ? "certo" : etichettaGC(x.certezza || "da confermare", "giallo")) },
      { t: "Originale", az: true, v: (x) => (x.prova_drive_id ? fpLink(x.prova_drive_id, "Apri prova") : "") },
    ], righe, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [x.riferimento ? "Riferimento " + x.riferimento : "", x.mov_descrizione ? "movimento: " + x.mov_descrizione : "", x.fonti ? "fonti: " + x.fonti : ""].filter(Boolean).join(" · ") || "Nessun altro dato."), x.nota ? el("p", {}, x.nota) : "", x.motivo_esclusione ? el("p", {}, "Esclusa perché: " + x.motivo_esclusione) : "")); } }));
  }
  function rsChiarire(box) {
    const r = rsAttivi().filter((x) => !x.movimento_id || x.certezza !== "certo");
    box.append(cifreGC([["Pagamenti da chiarire", String(r.length)], ["Importo", euro(r.reduce((t, x) => t + Number(x.importo || 0), 0))], ["Senza movimento in banca", String(r.filter((x) => !x.movimento_id).length)], ["Da confermare", String(r.filter((x) => x.certezza !== "certo").length)]]));
    box.append(el("p", { class: "muted" }, "Pagamenti degli stipendi che non hanno un bonifico trovato in banca, oppure che aspettano la tua conferma. Il pagamento è comunque nel partitario: qui vedi con quale prova. Le domande aperte sono nei promemoria."));
    if (!r.length) { box.append(el("p", { class: "muted" }, "Tutti i pagamenti hanno il bonifico in banca e sono certi.")); return; }
    rsRighePag(box, r);
  }
  function rsEscluse(box) {
    const r = rsPag.filter((x) => x.escluso);
    box.append(cifreGC([["Pagamenti esclusi", String(r.length)], ["Importo", euro(r.reduce((t, x) => t + Number(x.importo || 0), 0))]]));
    box.append(el("p", { class: "muted" }, "Pagamenti presenti nei documenti ma lasciati fuori dal calcolo del dovuto, ognuno con il motivo (per esempio un bonifico poi riassegnato a un'altra persona)."));
    if (!r.length) { box.append(el("p", { class: "muted" }, "Nessun pagamento escluso.")); return; }
    rsRighePag(box, r);
  }

  const RD_VISTE = [["collegamenti", "Collegamenti"], ["attesi", "Documenti attesi"], ["ricevute", "Ricevute senza movimento"]];
  let rdVista = "collegamenti", rdColl = [], rdAttese = [], rdRic = [], rdEsito = "", rdFam = "", rdAnno = "";
  const RD_L = lettureLazy({ collegamenti: ["coll"], attesi: ["att"], ricevute: ["ric"] }, {
    coll: () => db.from("collegamenti_riepilogo").select("*").order("n", { ascending: false }).limit(200),
    att: () => db.from("attese_documentali_elenco").select("*").order("famiglia").order("periodo").limit(500),
    ric: () => tutteLePagine(() => db.from("bonifici_elenco").select("*").eq("sottotipo", "ricevuta_bonifico_banco_bpm").eq("trovato_in_banca", false).order("data_operazione", { ascending: false, nullsFirst: false }).order("documento_id")),
  }, { coll: (d) => { rdColl = d; }, att: (d) => { rdAttese = d; }, ric: (d) => { rdRic = d; } });
  const rdMostra = async () => { if (await RD_L.assicura(rdVista)) disegnaRiconcDoc(); };
  async function caricaRiconcDoc() { avviso(""); RD_L.azzera(); rdColl = []; rdAttese = []; rdRic = []; await rdMostra(); }
  function disegnaRiconcDoc() { skTabs("rd-tabs", RD_VISTE, rdVista, (k) => { rdVista = k; rdEsito = ""; rdFam = ""; rdAnno = ""; }, rdMostra); const box = $("rd-corpo"); box.replaceChildren(); ({ collegamenti: rdCollegamenti, attesi: rdAttesi, ricevute: rdRicevute })[rdVista](box); }
  const RD_TIPI = { movimento: "movimento bancario", documento: "documento", fattura: "fattura", prima_nota: "prima nota", f24: "F24", avviso: "avviso", ravvedimento: "ravvedimento", fascicolo_credito: "fascicolo del credito" };
  function rdCollegamenti(box) {
    const tot = rdColl.reduce((t, x) => t + Number(x.n), 0);
    box.append(cifreGC([["Collegamenti in totale", num(tot)], ["Tipi di collegamento", String(rdColl.length)]]));
    box.append(tabellaGC([
      { t: "Da", v: (x) => RD_TIPI[x.da_tipo] || x.da_tipo }, { t: "A", v: (x) => RD_TIPI[x.a_tipo] || x.a_tipo }, { t: "Relazione", forte: true, v: (x) => x.relazione }, { t: "Collegamenti", n: true, v: (x) => num(x.n) },
    ], rdColl));
    box.append(el("p", { class: "muted" }, "Ogni collegamento unisce due cose già lette dai documenti: per esempio un movimento della banca e la sua ricevuta di bonifico."));
  }
  const RD_ESITI = { candidato: ["trovato un candidato", "info"], non_trovato: ["non trovato", "rosso"], da_chiedere: ["da chiedere", "giallo"] };
  function rdAttesi(box) {
    const fam = [...new Set(rdAttese.map((x) => x.famiglia))].sort(), se = el("select", { "aria-label": "Esito" }, el("option", { value: "" }, "Tutti gli esiti"), ...Object.entries(RD_ESITI).map(([k, v]) => el("option", { value: k }, v[0]))), sf = el("select", { "aria-label": "Famiglia" }, ...skOpzioni(fam, "Tutte le famiglie"));
    se.value = rdEsito; sf.value = rdFam; box.append(skFiltro(["Esito", se], ["Famiglia", sf]));
    const out = el("div", {}); box.append(out);
    const vai = () => { rdEsito = se.value; rdFam = sf.value; out.replaceChildren(); const r = rdAttese.filter((x) => (!rdEsito || x.esito === rdEsito) && (!rdFam || x.famiglia === rdFam));
      out.append(cifreGC([["Documenti attesi", String(r.length)], ["Non trovati", String(r.filter((x) => x.esito === "non_trovato").length)], ["Da chiedere", String(r.filter((x) => x.esito === "da_chiedere").length)], ["Con un candidato", String(r.filter((x) => x.esito === "candidato").length)]]));
      out.append(tabellaGC([
        { t: "Famiglia", forte: true, v: (x) => avNome(x.famiglia) }, { t: "Periodo", v: (x) => x.periodo || "" }, { t: "Che cosa manca", v: (x) => x.attesa || "" },
        { t: "Esito", v: (x) => { const e = RD_ESITI[x.esito] || [x.esito || "", "neutro"]; return etichettaGC(e[0], e[1]); } },
        { t: "Candidati", az: true, v: (x) => { const b = el("span", { class: "row" }); lista(x.drive_ids).slice(0, 3).forEach((d, i) => b.append(fpLink(d, "Apri " + (i + 1)))); return b; } },
      ], r, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.note || "Nessuna nota."), lista(x.drive_ids).length > 3 ? el("p", { class: "muted" }, "Candidati in tutto: " + lista(x.drive_ids).length + ".") : "")); } })); };
    se.addEventListener("change", vai); sf.addEventListener("change", vai); vai();
  }
  function rdRicevute(box) {
    const anni = [...new Set(rdRic.map((x) => (x.data_operazione || "").slice(0, 4)).filter(Boolean))].sort().reverse(), sa = el("select", { "aria-label": "Anno" }, ...skOpzioni(anni, "Tutti gli anni")); sa.value = rdAnno; box.append(skFiltro(["Anno", sa]));
    const out = el("div", {}); box.append(out);
    const vai = () => { rdAnno = sa.value; out.replaceChildren(); const r = rdRic.filter((x) => !rdAnno || (x.data_operazione || "").startsWith(rdAnno));
      out.append(cifreGC([["Ricevute senza movimento", String(r.length)], ["Importo", euro(r.reduce((t, x) => t + Number(x.importo || 0), 0))]]));
      out.append(el("p", { class: "muted" }, "Ricevute di bonifico Banco BPM il cui codice MB non compare tra i movimenti dell'estratto conto: quasi sempre manca l'estratto di quel periodo. " + (r.length > 300 ? "Mostro le prime 300." : "")));
      out.append(tabellaGC([{ t: "Data", v: (x) => (x.data_operazione ? data(x.data_operazione) : "") }, { t: "Controparte", forte: true, v: (x) => x.controparte || "" }, { t: "Causale", v: (x) => x.causale || "" }, { t: "Importo", n: true, v: (x) => (x.importo === null ? "" : (x.direzione === "uscita" ? "−" : "") + euro(x.importo)) }, { t: "Rif.", v: (x) => x.riferimento || "" }, { t: "Originale", az: true, v: (x) => skOriginale(x, "Apri ricevuta") }], r.slice(0, 300))); };
    sa.addEventListener("change", vai); vai();
  }

  /* CATALOGHI FORNITORI (19/11/2026) */
  let cgForn = [], cgScelto = null, cgArt = [], cgSoloMerce = true, cgCercaF = "", cgStato = "", cgCercaA = "", cgSoloPrezzo = false;
  async function caricaCataloghi() {
    avviso(""); const r = await tutteLePagine(() => db.from("cataloghi_fornitori_riepilogo").select("*").order("denominazione"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } cgForn = r.data || []; cgScelto = null; disegnaCataloghi();
  }
  function disegnaCataloghi() { const box = $("cg-corpo"); box.replaceChildren(); (cgScelto ? cgCatalogo : cgFornitori)(box); }
  function cgFornitori(box) {
    const solo = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:6px", id: "cg-merce" }); solo.checked = cgSoloMerce;
    const ce = el("input", { type: "search", placeholder: "Cerca un fornitore", autocomplete: "off", "aria-label": "Cerca un fornitore" }); ce.value = cgCercaF;
    box.append(el("label", { style: "display:flex;align-items:center;margin:4px 0 8px", title: "Esclude bollette e servizi" }, solo, "Solo fornitori di merce"), skFiltro(["Cerca", ce]), pulsanteGC("Confronto prezzi ›", () => vaiA("s14/comparatore"), "btn small"));
    const out = el("div", {}); box.append(out);
    const vai = () => { cgSoloMerce = solo.checked; cgCercaF = ce.value; out.replaceChildren(); const q = cgCercaF.trim().toLowerCase();
      const r = cgForn.filter((x) => (!cgSoloMerce || x.stato_fornitore === "merce") && (!q || (x.denominazione || "").toLowerCase().includes(q))).sort((a, b) => b.articoli - a.articoli);
      out.append(cifreGC([["Fornitori", String(r.length)], ["Articoli", num(r.reduce((t, x) => t + Number(x.articoli), 0))], ["Associati a un nome nostro", num(r.reduce((t, x) => t + Number(x.associati), 0))], ["Da associare", num(r.reduce((t, x) => t + Number(x.da_associare), 0))]]));
      out.append(tabellaGC([
        { t: "Fornitore", forte: true, v: (x) => (x.denominazione || "").replace(/^"|"$/g, "") }, { t: "Articoli", n: true, v: (x) => num(x.articoli) }, { t: "Associati", n: true, v: (x) => num(x.associati) }, { t: "Da associare", n: true, v: (x) => num(x.da_associare) },
        { t: "Listino", v: (x) => (Number(x.righe_listino) ? etichettaGC(x.righe_listino + " righe", "fatto") : "") }, { t: "Ultimo acquisto", v: (x) => (x.ultima_data ? data(x.ultima_data) : "") },
        { t: "Azione", az: true, v: (x) => pulsanteGC("Apri il catalogo ›", () => { cgScelto = x; cgArt = []; cgStato = ""; cgCercaA = ""; cgSoloPrezzo = false; caricaCatalogoForn(); }, "btn small") },
      ], r.slice(0, 200), { clic: (x) => { cgScelto = x; cgArt = []; cgStato = ""; cgCercaA = ""; cgSoloPrezzo = false; caricaCatalogoForn(); } }));
      if (r.length > 200) out.append(el("p", { class: "muted" }, "Mostro i primi 200 fornitori: restringi con la ricerca.")); };
    solo.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }
  async function caricaCatalogoForn() {
    avviso(""); const box = $("cg-corpo"); box.replaceChildren(el("p", { class: "muted" }, "Carico il catalogo…"));
    const r = await tutteLePagine(() => db.from("cataloghi_fornitori_articoli").select("*").eq("soggetto_id", cgScelto.soggetto_id).order("descrizione").order("id"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); cgScelto = null; disegnaCataloghi(); return; } cgArt = r.data || []; disegnaCataloghi();
  }
  const cgDiff = (x) => { if (x.prezzo_confronto == null || x.prezzo_listino_base == null) return null; if (!x.unita_confronto || x.unita_confronto !== x.unita_listino_base) return null; const l = Number(x.prezzo_listino_base); return l > 0 ? (Number(x.prezzo_confronto) - l) / l * 100 : null; };
  function cgCatalogo(box) {
    const f = cgScelto; const indietro = el("button", { type: "button", class: "sec" }, "← Tutti i fornitori"); indietro.addEventListener("click", () => { cgScelto = null; disegnaCataloghi(); });
    box.append(el("div", { class: "row" }, indietro), el("h3", {}, (f.denominazione || "").replace(/^"|"$/g, "")));
    const ss = el("select", { "aria-label": "Stato" }, el("option", { value: "" }, "Tutti gli articoli"), el("option", { value: "associato" }, "Associati"), el("option", { value: "da_associare" }, "Da associare"), el("option", { value: "escluso" }, "Esclusi")), ce = el("input", { type: "search", placeholder: "Cerca un articolo", autocomplete: "off", "aria-label": "Cerca un articolo" });
    const sp = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:6px" }); sp.checked = cgSoloPrezzo; ss.value = cgStato; ce.value = cgCercaA;
    box.append(skFiltro(["Stato", ss], ["Cerca", ce]), el("label", { style: "display:flex;align-items:center;margin:4px 0 8px" }, sp, "Solo articoli con un prezzo pagato"));
    const out = el("div", {}); box.append(out);
    const vai = () => { cgStato = ss.value; cgCercaA = ce.value; cgSoloPrezzo = sp.checked; out.replaceChildren(); const q = cgCercaA.trim().toLowerCase();
      const r = cgArt.filter((x) => (!cgStato || x.stato === cgStato) && (!cgSoloPrezzo || x.prezzo_unitario != null) && (!q || ((x.descrizione || "") + " " + (x.nome_nostro || "")).toLowerCase().includes(q)));
      out.append(cifreGC([["Articoli", String(r.length)], ["Con prezzo pagato", String(r.filter((x) => x.prezzo_unitario != null).length)], ["Con prezzo di listino", String(r.filter((x) => x.prezzo_listino != null).length)], ["Da associare", String(r.filter((x) => x.stato === "da_associare").length)]]));
      out.append(el("p", { class: "muted" }, r.length > 300 ? "Mostro i primi 300 articoli: restringi con i filtri." : "Tutti gli articoli scelti."));
      out.append(tabellaGC([
        { t: "Articolo", forte: true, v: (x) => x.descrizione },
        { t: "Ultimo prezzo", n: true, v: (x) => (x.prezzo_unitario == null ? "—" : euro(x.prezzo_unitario) + (x.unita_prezzo ? " / " + x.unita_prezzo : "")) },
        { t: "Del", v: (x) => (x.data_prezzo ? data(x.data_prezzo) : "") },
        { t: "Listino", n: true, v: (x) => (x.prezzo_listino == null ? "" : euro(x.prezzo_listino) + (x.unita_listino ? " / " + x.unita_listino : "")) },
        { t: "Pagato vs listino", n: true, v: (x) => { const d = cgDiff(x); return d == null ? "" : etichettaGC((d > 0 ? "+" : "") + d.toLocaleString("it-IT", { maximumFractionDigits: 1 }) + " %", d > 2 ? "rosso" : d < -2 ? "fatto" : "neutro"); } },
        { t: "Nome nostro", v: (x) => (x.nome_nostro ? x.nome_nostro : x.stato === "escluso" ? etichettaGC("escluso", "neutro") : etichettaGC("da associare", "giallo")) },
        { t: "Acquistato", n: true, v: (x) => (x.righe ? x.righe + " volte" : "") },
      ], r.slice(0, 300), { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [x.fattura ? "Ultima fattura " + x.fattura : "", x.prima_data ? "primo acquisto " + data(x.prima_data) : "", x.ultima_data ? "ultimo " + data(x.ultima_data) : "", x.unita_misura ? "unità " + x.unita_misura : ""].filter(Boolean).join(" · ") || "Nessun altro dato."),
        x.prezzo_confronto != null ? el("p", {}, "Prezzo per confronto: " + euro(x.prezzo_confronto) + (x.unita_confronto ? " / " + x.unita_confronto : "") + (x.prezzo_listino_base != null ? " · listino " + euro(x.prezzo_listino_base) + (x.unita_listino_base ? " / " + x.unita_listino_base : "") + (x.data_listino ? " del " + data(x.data_listino) : "") : "") + ".") : "")); } })); };
    ss.addEventListener("change", vai); sp.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }

  /* ORDINI DEL LOCALE (19/11/2026): funzioni già nel database (ordine_crea, ordine_stato, ordine_pagamento) */
  const OL_VISTE = [["aperti", "Da fare"], ["pronto", "Pronti"], ["completato", "Completati"], ["annullato", "Annullati"]];
  const OL_METODI = [["contanti", "Contanti"], ["pos", "POS"], ["satispay", "Satispay"], ["paypal", "PayPal"], ["altro", "Altro"]];
  let olVista = "aperti", olGiorno = "", olOrdini = [], olRighe = new Map(), olProd = [], olSale = [], olForm = null;
  async function caricaOrdiniLocale() {
    avviso(""); if (!olGiorno) olGiorno = hrOggi(); $("ol-giorno").value = olGiorno;
    const [o, p, s] = await Promise.all([db.from("menu_ordini").select("*").eq("giorno", olGiorno).order("numero_giorno", { ascending: true }).limit(500), tutteLePagine(() => db.from("menu_vetrina").select("id,nome,categoria,prezzo_banco,prezzo_tavolo,visibilita").neq("visibilita", "nascosto").order("nome").order("id")), db.from("menu_sale").select("*").order("nome")]);
    const err = o.error || p.error || s.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    olOrdini = o.data || []; olProd = p.data || []; olSale = s.data || []; olRighe = new Map();
    if (olOrdini.length) { const r = await db.from("menu_ordini_righe").select("*,consumi:banco_consumi(esito,annullato_il)").in("ordine_id", olOrdini.map((x) => x.id)).order("id"); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } (r.data || []).forEach((x) => { if (!olRighe.has(x.ordine_id)) olRighe.set(x.ordine_id, []); olRighe.get(x.ordine_id).push(x); }); }
    disegnaOrdiniLocale();
  }
  $("ol-giorno").addEventListener("change", () => { olGiorno = $("ol-giorno").value || hrOggi(); caricaOrdiniLocale(); });
  const olSposta = (d) => { const x = new Date(olGiorno + "T12:00:00"); x.setDate(x.getDate() + d); olGiorno = x.getFullYear() + "-" + String(x.getMonth() + 1).padStart(2, "0") + "-" + String(x.getDate()).padStart(2, "0"); caricaOrdiniLocale(); };
  $("ol-prec").addEventListener("click", () => olSposta(-1)); $("ol-succ").addEventListener("click", () => olSposta(1));
  const olIn = (x, v) => (v === "aperti" ? x.stato === "nuovo" || x.stato === "in_corso" : x.stato === v);
  const olConsumi = (x) => (olRighe.get(x.id) || []).flatMap((r) => [].concat(r.consumi || []));
  function disegnaOrdiniLocale() {
    const t = $("ol-tabs"); t.replaceChildren();
    OL_VISTE.forEach(([k, n]) => { const c = olOrdini.filter((x) => olIn(x, k)).length; const b = el("button", { type: "button", class: k === olVista ? "on" : "" }, n + " (" + c + ")"); b.addEventListener("click", () => { olVista = k; disegnaOrdiniLocale(); }); t.append(b); });
    const box = $("ol-corpo"); box.replaceChildren();
    const nuovo = el("button", { type: "button" }, olForm ? "Chiudi il nuovo ordine" : "+ Nuovo ordine"); nuovo.addEventListener("click", () => { olForm = olForm ? null : { sala: "", tavolo: "", coperti: "", cliente: "", nota: "", righe: new Map(), pagato: false, metodo: "contanti", cerca: "", req: (window.crypto && crypto.randomUUID) ? crypto.randomUUID() : null }; disegnaOrdiniLocale(); });
    box.append(el("div", { class: "row" }, nuovo)); if (olForm) olFormDisegna(box);
    const aperti = olOrdini.filter((x) => x.stato === "nuovo" || x.stato === "in_corso"), incassato = olOrdini.filter((x) => x.pagato && x.stato !== "annullato").reduce((s, x) => s + Number(x.totale || 0), 0);
    box.append(cifreGC([["Ordini del giorno", String(olOrdini.length)], ["Da fare", String(aperti.length)], ["Incassato", euro(incassato)], ["Da incassare", euro(olOrdini.filter((x) => !x.pagato && x.stato !== "annullato").reduce((s, x) => s + Number(x.totale || 0), 0))]]));
    const r = olOrdini.filter((x) => olIn(x, olVista)); if (olVista !== "aperti") r.reverse();
    if (!r.length) { box.append(el("p", { class: "muted" }, olOrdini.length ? "Nessun ordine in questa vista." : "Nessun ordine in questo giorno.")); return; }
    box.append(tabellaGC([
      { t: "N.", forte: true, v: (x) => "#" + x.numero_giorno }, { t: "Ora", v: (x) => new Date(x.creato_il).toLocaleTimeString("it-IT", { hour: "2-digit", minute: "2-digit" }) },
      { t: "Dove", v: (x) => olDove(x) },
      { t: "Cosa", v: (x) => (olRighe.get(x.id) || []).map((y) => y.quantita + "× " + y.nome).join(", ") },
      { t: "Totale", n: true, v: (x) => euro(x.totale) },
      { t: "Pagamento", v: (x) => (x.stato === "annullato" ? "" : x.pagato ? etichettaGC("pagamento dichiarato · " + (x.metodo_pagamento || ""), "fatto") : etichettaGC("da pagare", "giallo")) },
      { t: "Stato", v: (x) => {
        const stato = etichettaGC(olNomeStato(x.stato), x.stato === "annullato" ? "rosso" : x.stato === "completato" ? "fatto" : x.stato === "pronto" ? "info" : "giallo");
        return olConsumi(x).some((c) => !c.annullato_il && c.esito === "da_collegare")
          ? el("div", {}, stato, el("div", { class: "muted" }, "Scorte da associare")) : stato;
      } },
      { t: "Azioni", az: true, v: (x) => olAzioni(x) },
    ], r, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, ...(olRighe.get(x.id) || []).map((y) => el("p", {}, y.quantita + " × " + y.nome + " · " + euro(y.prezzo) + (y.nota ? " · " + y.nota : "") +
        ([].concat(y.consumi || []).some((c) => !c.annullato_il && c.esito === "da_collegare") ? " · scorta da associare" : ""))), x.nota ? el("p", {}, "Nota: " + x.nota) : "", x.annullato_motivo ? el("p", {}, "Annullato: " + x.annullato_motivo) : "", el("p", { class: "muted" }, "Fonte: " + (x.fonte === "cliente" ? "cliente" : "cassa") + (x.coperti ? " · coperti " + x.coperti : "")))); } }));
  }
  const olNomeStato = (s) => ({ nuovo: "nuovo", in_corso: "in preparazione", pronto: "pronto", completato: "consegnato", annullato: "annullato" })[s] || s;
  const olDove = (x) => { const sala = olSale.find((s) => s.id === x.sala_id); return (sala ? sala.nome : "Banco") + (x.tavolo ? " · tavolo " + x.tavolo : "") + (x.cliente ? " · " + x.cliente : ""); };
  async function olCambia(o, stato, motivo) { const r = await db.rpc("ordine_stato", { p_id: o.id, p_stato: stato, p_motivo: motivo || null }); if (r.error) { avviso("Non cambiato: " + r.error.message); return; } await caricaOrdiniLocale(); }
  function olAzioni(o) {
    const w = el("div", { class: "row", style: "justify-content:flex-start" });
    if (o.pagato) w.append(pulsanteGC("Riscontro in Prima nota", () => apriIncassoOrigine(o.id, null), "btn small sec"));
    if (o.stato === "nuovo") w.append(pulsanteGC("Inizia", () => olCambia(o, "in_corso"), "btn small"));
    if (o.stato === "nuovo" || o.stato === "in_corso") w.append(pulsanteGC("Pronto", () => olCambia(o, "pronto"), "btn small"));
    if (o.stato === "pronto") w.append(pulsanteGC("Consegnato", () => olCambia(o, "completato"), "btn small"));
    if (o.stato !== "annullato" && !o.pagato) {
      const m = el("select", { "aria-label": "Come ha pagato", style: "min-height:40px" }, ...OL_METODI.map(([k, n]) => el("option", { value: k }, n)));
      w.append(m, pulsanteGC("Pagato", async () => { const r = await db.rpc("ordine_pagamento", { p_id: o.id, p_pagato: true, p_metodo: m.value }); if (r.error) { avviso("Non registrato: " + r.error.message); return; } await caricaOrdiniLocale(); }, "btn small"));
    }
    if (o.stato !== "annullato" && o.stato !== "completato") w.append(pulsanteGC("Annulla", () => { const motivo = window.prompt("Perché annulli l'ordine n. " + o.numero_giorno + "?"); if (!motivo || !motivo.trim()) return; olCambia(o, "annullato", motivo); }, "sec small"));
    if (o.stato === "completato" && olConsumi(o).length) {
      w.append(pulsanteGC("Storna consegna", () => {
        const conferma = o.pagato ? "\nL’incasso rimane registrato come da verificare per un eventuale rimborso." : "";
        if (!window.confirm("Storna solo se la consegna è stata segnata per errore e tutti i prodotti sono rimasti al banco." + conferma)) return;
        const motivo = window.prompt("Motivo dello storno della consegna n. " + o.numero_giorno);
        if (motivo?.trim()) olCambia(o, "storna_consegna", motivo.trim());
      }, "sec small"));
    }
    return w;
  }
  function olPrezzo(p, sala) { return sala ? p.prezzo_tavolo : p.prezzo_banco; }
  function olFormDisegna(box) {
    const f = olForm, sale = olSale.filter((s) => s.ordini_abilitati), salaSel = sale.find((s) => s.id === f.sala) || null;
    const sel = el("select", { "aria-label": "Dove" }, el("option", { value: "" }, "Banco"), ...sale.map((s) => el("option", { value: s.id }, s.nome))); sel.value = f.sala;
    const tav = el("input", { type: "text", value: f.tavolo, maxlength: "20", autocomplete: "off", "aria-label": "Tavolo" }), cop = el("input", { type: "text", inputmode: "numeric", value: f.coperti, autocomplete: "off", "aria-label": "Coperti" }), cli = el("input", { type: "text", value: f.cliente, maxlength: "60", autocomplete: "off", "aria-label": "Nome del cliente" }), nota = el("input", { type: "text", value: f.nota, maxlength: "200", autocomplete: "off", "aria-label": "Nota" });
    sel.addEventListener("change", () => { f.sala = sel.value; disegnaOrdiniLocale(); });
    [[tav, "tavolo"], [cop, "coperti"], [cli, "cliente"], [nota, "nota"]].forEach(([c, k]) => c.addEventListener("input", () => { f[k] = c.value; riepilogo(); }));
    const dove = el("div", { class: "fp-filtri" }, el("div", {}, el("label", {}, "Dove"), sel), ...(salaSel ? [el("div", {}, el("label", {}, "Tavolo"), tav), el("div", {}, el("label", {}, "Coperti"), cop)] : []), el("div", {}, el("label", {}, "Cliente (facoltativo)"), cli), el("div", {}, el("label", {}, "Nota (facoltativa)"), nota));
    const cer = el("input", { type: "search", placeholder: "Cerca un prodotto", value: f.cerca, autocomplete: "off", "aria-label": "Cerca un prodotto" });
    const rie = el("div", { class: "card" }), lista = el("div", {});
    const totale = () => { let t = 0; f.righe.forEach((q, id) => { const p = olProd.find((x) => x.id === id); const pr = p ? olPrezzo(p, salaSel) : null; if (pr != null) t += Number(pr) * q; }); if (salaSel && salaSel.coperto_attivo && Number(f.coperti) > 0 && Number(salaSel.coperto_importo) > 0) t += Number(salaSel.coperto_importo) * Number(f.coperti); return t; };
    function riepilogo() { rie.replaceChildren(); const righe = [...f.righe.entries()].filter(([, q]) => q > 0);
      rie.append(el("b", {}, righe.length ? "Nell'ordine: " + righe.length + " prodotti · totale " + euro(totale()) : "Nell'ordine: ancora niente"), ...righe.map(([id, q]) => { const p = olProd.find((x) => x.id === id); return el("p", { class: "muted", style: "margin:2px 0" }, q + " × " + (p ? p.nome : "prodotto") + " · " + euro(Number(olPrezzo(p || {}, salaSel) || 0) * q)); })); }
    function prodotti() { lista.replaceChildren(); const q = cer.value.trim().toLowerCase(); f.cerca = cer.value;
      const r = olProd.filter((p) => !q || (p.nome || "").toLowerCase().includes(q) || (p.categoria || "").toLowerCase().includes(q)).slice(0, 40);
      if (!r.length) { lista.append(el("p", { class: "muted" }, "Nessun prodotto trovato.")); return; }
      r.forEach((p) => { const pr = olPrezzo(p, salaSel), bloccato = p.visibilita === "esaurito" || pr == null, qta = f.righe.get(p.id) || 0;
        const val = el("b", { style: "min-width:28px;text-align:center" }, String(qta)), meno = el("button", { type: "button", class: "sec", "aria-label": "Una in meno", style: "min-height:44px;min-width:44px" }, "−"), piu = el("button", { type: "button", "aria-label": "Una in più", style: "min-height:44px;min-width:44px" }, "+");
        if (bloccato) { meno.disabled = true; piu.disabled = true; }
        meno.addEventListener("click", () => { const n = Math.max(0, (f.righe.get(p.id) || 0) - 1); if (n) f.righe.set(p.id, n); else f.righe.delete(p.id); val.textContent = String(n); riepilogo(); });
        piu.addEventListener("click", () => { const n = (f.righe.get(p.id) || 0) + 1; f.righe.set(p.id, n); val.textContent = String(n); riepilogo(); });
        lista.append(el("div", { class: "inv", style: "grid-template-columns:1fr auto;align-items:center" }, el("div", {}, el("b", {}, p.nome), el("div", { class: "muted" }, (p.categoria || "") + " · " + (pr == null ? "senza prezzo " + (salaSel ? "tavolo" : "banco") : euro(pr)) + (p.visibilita === "esaurito" ? " · esaurito" : ""))), el("div", { class: "row", style: "gap:6px;flex-wrap:nowrap" }, meno, val, piu))); }); }
    cer.addEventListener("input", prodotti);
    const pag = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:6px" }); pag.checked = f.pagato;
    const met = el("select", { "aria-label": "Come ha pagato" }, ...OL_METODI.map(([k, n]) => el("option", { value: k }, n))); met.value = f.metodo; met.disabled = !f.pagato;
    pag.addEventListener("change", () => { f.pagato = pag.checked; met.disabled = !pag.checked; }); met.addEventListener("change", () => { f.metodo = met.value; });
    const crea = el("button", { type: "button" }, "Crea l'ordine");
    crea.addEventListener("click", async () => {
      const righe = [...f.righe.entries()].filter(([, q]) => q > 0).map(([id, q]) => ({ prodotto_id: id, quantita: q })); if (!righe.length) { avviso("Aggiungi almeno un prodotto."); return; }
      if (!confirm("Creare l'ordine da " + euro(totale()) + (salaSel ? " per " + salaSel.nome + (f.tavolo ? ", tavolo " + f.tavolo : "") : " al banco") + (f.pagato ? ", già pagato" : "") + "?")) return;
      crea.disabled = true; const r = await db.rpc("ordine_crea", { p_righe: righe, p_sala: f.sala || null, p_tavolo: f.tavolo || null, p_cliente: f.cliente || null, p_nota: f.nota || null, p_coperti: Number(f.coperti) > 0 ? Number(f.coperti) : null, p_pagato: f.pagato, p_metodo: f.pagato ? f.metodo : null, p_request: f.req, p_fonte: "cassa" });
      if (r.error) { crea.disabled = false; avviso("Non creato: " + r.error.message); return; }
      olForm = null; olGiorno = hrOggi(); await caricaOrdiniLocale(); avviso("Ordine n. " + (r.data && r.data.numero_giorno ? r.data.numero_giorno : "") + " creato" + (r.data && r.data.gia_creato ? " (era già stato creato)" : "") + ".");
    });
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, "Nuovo ordine alla cassa"), dove, el("label", {}, "Prodotti"), cer, lista, rie, el("label", { style: "display:flex;align-items:center;margin:8px 0" }, pag, "Ha già pagato"), el("div", { class: "fp-filtri" }, el("div", {}, el("label", {}, "Come ha pagato"), met)), el("div", { class: "row", style: "margin-top:10px" }, crea)));
    prodotti(); riepilogo();
  }

  /* BILANCIO E PIANO DEI CONTI (19/11/2026): stampe «BILANCIO 4 SEZIONI» dello studio */
  const BL_VISTE = [["patrimoniale", "Stato patrimoniale"], ["economico", "Conto economico"], ["confronto", "Confronto tra anni"], ["depositati", "Bilanci depositati"]];
  const blLatoNome = (sez, lato) => (sez === "patrimoniale" ? (lato === "sx" ? "Attività" : "Passività") : (lato === "sx" ? "Costi" : "Ricavi"));
  const blPeriodo = (b) => "Esercizio " + b.esercizio + " · al " + data(b.periodo_al) + (b.periodo_al && !b.periodo_al.endsWith("-12-31") ? " (parziale)" : "") + " · stampa " + (b.data_stampa ? data(b.data_stampa) : "senza data");
  let blVista = "patrimoniale", blDocs = [], blDoc = "", blRighe = new Map(), blLiv = 1, blConf = null;
  async function caricaBilancio() {
    avviso(""); const r = await db.from("bilanci_4sezioni_elenco").select("*").order("periodo_al", { ascending: false }).order("data_stampa", { ascending: false }).limit(50);
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } blDocs = r.data || []; blConf = null;
    const ok = blDocs.filter((x) => x.quadra); if (!ok.find((x) => x.documento_id === blDoc)) blDoc = ok.length ? ok[0].documento_id : "";
    await caricaBilancioDoc();
  }
  async function caricaBilancioDoc() {
    if (blDoc && !blRighe.has(blDoc)) { const r = await tutteLePagine(() => db.from("bilancio_conti").select("*").eq("documento_id", blDoc).order("riga").order("lato")); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } blRighe.set(blDoc, r.data || []); }
    disegnaBilancio();
  }
  function disegnaBilancio() {
    const sc = $("bl-scelta"); sc.replaceChildren(); const ok = blDocs.filter((x) => x.quadra), no = blDocs.filter((x) => !x.quadra);
    if (blVista === "depositati") { skTabs("bl-tabs", BL_VISTE, blVista, (k) => { blVista = k; }, disegnaBilancio); const bx = $("bl-corpo"); bx.replaceChildren(); blDepositati(bx); return; }
    if (!ok.length) { sc.append(el("p", { class: "muted" }, "Nessuna stampa del bilancio è stata letta con sicurezza.")); $("bl-tabs").replaceChildren(); $("bl-corpo").replaceChildren(); return; }
    const sel = el("select", { "aria-label": "Quale stampa" }, ...ok.map((x) => el("option", { value: x.documento_id }, blPeriodo(x)))); sel.value = blDoc; sel.addEventListener("change", () => { blDoc = sel.value; caricaBilancioDoc(); });
    sc.append(skFiltro(["Stampa dello studio", sel]));
    skTabs("bl-tabs", BL_VISTE, blVista, (k) => { blVista = k; }, disegnaBilancio);
    const box = $("bl-corpo"); box.replaceChildren();
    const b = blDocs.find((x) => x.documento_id === blDoc); if (blVista === "confronto") blConfronto(box); else blSezione(box, b);
    if (no.length) { box.append(el("h3", {}, "Stampe non lette")); box.append(el("p", { class: "muted" }, "Queste stampe non quadrano con i loro totali: non ho salvato nessuna riga per non mostrare cifre sbagliate."));
      box.append(tabellaGC([{ t: "Stampa", forte: true, v: (x) => (x.esercizio ? "Esercizio " + x.esercizio : "Senza esercizio") + (x.periodo_al ? " · al " + data(x.periodo_al) : "") }, { t: "Stampata il", v: (x) => (x.data_stampa ? data(x.data_stampa) : "") }, { t: "Esito", v: (x) => etichettaGC("non letta", "giallo") }, { t: "Originale", az: true, v: (x) => skOriginale(x, "Apri la stampa") }], no)); }
  }
  function blSezione(box, b) {
    const eco = blVista === "economico", righe = (blRighe.get(blDoc) || []).filter((x) => x.sezione === blVista);
    const l1 = el("select", { "aria-label": "Quanto dettaglio" }, el("option", { value: "1" }, "Conti principali"), el("option", { value: "2" }, "Fino ai gruppi"), el("option", { value: "9" }, "Tutti i conti")); l1.value = String(blLiv); l1.addEventListener("change", () => { blLiv = Number(l1.value); disegnaBilancio(); });
    box.append(skFiltro(["Dettaglio", l1]));
    if (b.esercizio <= 2019) box.append(el("p", { class: "muted" }, "Questa stampa usa l'impianto dei conti precedente (fino al 2019): i codici non sono confrontabili con quelli dal 2021."));
    box.append(cifreGC(eco ? [["Totale costi", euro(b.tot_costi)], ["Totale ricavi", euro(b.tot_ricavi)], ["Utile del periodo", euro(b.utile)]] : [["Totale attività", euro(b.tot_attivita)], ["Totale passività", euro(b.tot_passivita)], ["Utile del periodo", euro(b.utile)]]));
    box.append(el("p", { class: "muted" }, "Quadra con i totali stampati nel documento" + (b.drive_id ? "." : ".") + " "), el("div", { class: "row" }, skOriginale(b, "Apri la stampa dello studio")));
    ["sx", "dx"].forEach((lato) => { const r = righe.filter((x) => x.lato === lato && x.livello <= blLiv); box.append(el("h3", {}, blLatoNome(blVista, lato) + " (" + r.length + " conti)"));
      box.append(tabellaGC([{ t: "Codice", v: (x) => x.codice }, { t: "Conto", forte: true, v: (x) => el("span", { style: "padding-left:" + (x.livello - 1) * 14 + "px" }, x.descrizione) }, { t: "Saldo", n: true, v: (x) => (x.livello === 1 ? el("b", {}, euro(x.saldo_finale)) : euro(x.saldo_finale)) }], r, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, "Saldo non rettificato " + euro(x.saldo_non_rettificato) + (x.rettifiche != null ? " · rettifiche " + euro(x.rettifiche) : "") + " · saldo finale " + euro(x.saldo_finale) + "."))); } })); });
  }
  async function blConfronto(box) {
    const out = el("div", {}); box.append(out);
    const anni = blDocs.filter((x) => x.quadra && x.esercizio >= 2021 && x.periodo_al && x.periodo_al.endsWith("-12-31")).sort((a, z) => (a.periodo_al < z.periodo_al ? -1 : 1));
    if (anni.length < 2) { out.append(el("p", { class: "muted" }, "Servono almeno due esercizi completi letti per il confronto.")); return; }
    if (!blConf) { out.append(el("p", { class: "muted" }, "Carico il confronto…")); const r = await tutteLePagine(() => db.from("bilancio_conti").select("documento_id,sezione,lato,codice,livello,descrizione,saldo_finale").in("documento_id", anni.map((x) => x.documento_id)).eq("livello", 1).order("sezione").order("lato").order("codice")); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } blConf = r.data || []; if (blVista !== "confronto") return; out.replaceChildren(); }
    const chiavi = new Map(); blConf.forEach((x) => { const k = x.sezione + "|" + x.lato + "|" + x.codice; if (!chiavi.has(k)) chiavi.set(k, { sezione: x.sezione, lato: x.lato, codice: x.codice, descrizione: x.descrizione, per: new Map() }); chiavi.get(k).per.set(x.documento_id, x.saldo_finale); });
    const righe = [...chiavi.values()].sort((a, z) => (a.sezione + a.lato + a.codice < z.sezione + z.lato + z.codice ? -1 : 1));
    out.append(el("p", { class: "muted" }, "Conti principali negli esercizi completi (al 31/12) dal 2021, con lo stesso impianto dei conti (le stampe 2017 e 2019 usano altri codici e non sono messe a confronto). Una cella vuota vuol dire che il conto non compare in quell'anno. Il codice può cambiare significato tra un anno e l'altro: controlla sempre il nome."));
    out.append(tabellaGC([{ t: "Dove", v: (x) => blLatoNome(x.sezione, x.lato) }, { t: "Conto", forte: true, v: (x) => x.codice + " " + x.descrizione }, ...anni.map((a) => ({ t: String(a.esercizio), n: true, v: (x) => (x.per.has(a.documento_id) ? euro(x.per.get(a.documento_id)) : "") }))], righe));
  }

  /* Bilanci depositati in Camera di Commercio (letti dai PDF e dai file XBRL), messi a confronto con le stampe dello studio */
  let blDep = null, blDepScelto = "", blDepVoci = new Map();
  async function blDepositati(box) {
    const out = el("div", {}); box.append(out);
    if (!blDep) { out.append(el("p", { class: "muted" }, "Carico i bilanci depositati…")); const r = await db.from("bilanci_depositati_elenco").select("*").order("data_chiusura", { ascending: false }).order("letto_il", { ascending: false }).limit(100); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } blDep = r.data || []; }
    out.replaceChildren();
    const ok = blDep.filter((x) => x.quadra), unici = new Map(); ok.forEach((x) => { if (!unici.has(x.data_chiusura)) unici.set(x.data_chiusura, x); });
    const doc = [...unici.values()]; if (!doc.length) { out.append(el("p", { class: "muted" }, "Nessun bilancio depositato è stato letto con sicurezza.")); return; }
    /* un valore per anno: vale quello del bilancio di quell'anno; se manca, quello dell'anno precedente stampato nel bilancio dell'anno dopo */
    const anni = new Map(); doc.forEach((x) => { anni.set(x.data_chiusura, { al: x.data_chiusura, attivo: x.tot_attivo, utile: x.utile, fonte: "bilancio dell'anno", x }); });
    doc.forEach((x) => { if (x.data_precedente && !anni.has(x.data_precedente)) anni.set(x.data_precedente, { al: x.data_precedente, attivo: x.tot_attivo_prec, utile: x.utile_prec, fonte: "colonna anno precedente di " + x.data_chiusura.slice(0, 4), x }); });
    const serie = [...anni.values()].sort((a, z) => (a.al < z.al ? 1 : -1));
    out.append(cifreGC([["Anni letti", String(serie.length)], ["Da", serie[serie.length - 1].al.slice(0, 4)], ["A", serie[0].al.slice(0, 4)]]));
    out.append(el("p", { class: "muted" }, "Sono i bilanci depositati al Registro Imprese. Importi in euro interi, come nel deposito. Ogni lettura è accettata solo se attivo e passivo coincidono e le sezioni A, B, C, D sommano al totale attivo. Se lo stesso anno è depositato più volte, mostro una sola copia."));
    out.append(el("h3", {}, "Anno per anno"));
    const studio = new Map(blDocs.filter((x) => x.quadra && x.periodo_al && x.periodo_al.endsWith("-12-31")).map((x) => [x.periodo_al, x]));
    out.append(tabellaGC([{ t: "Anno", forte: true, v: (x) => x.al.slice(0, 4) }, { t: "Totale attivo", n: true, v: (x) => (x.attivo == null ? "" : euro(x.attivo)) }, { t: "Utile", n: true, v: (x) => (x.utile == null ? "" : euro(x.utile)) },
      { t: "Utile nella stampa dello studio", n: true, v: (x) => (studio.has(x.al) ? euro(studio.get(x.al).utile) : "") },
      { t: "Differenza", n: true, v: (x) => { const st = studio.get(x.al); if (!st || x.utile == null || st.utile == null) return ""; const d = Number(x.utile) - Number(st.utile); return Math.abs(d) <= 1 ? etichettaGC("uguale", "fatto") : etichettaGC(euro(d), "giallo"); } },
      { t: "Dove l'ho letto", v: (x) => x.fonte }], serie));
    out.append(el("p", { class: "muted" }, "Il confronto con lo studio c'è solo per gli anni di cui ho letto la stampa completa (al 31/12). Una differenza non dice chi ha ragione: dice solo dove guardare."));
    const sel = el("select", { "aria-label": "Quale bilancio" }, ...doc.map((x) => el("option", { value: x.documento_id }, "Esercizio " + x.data_chiusura.slice(0, 4) + " · al " + data(x.data_chiusura)))); if (!doc.find((x) => x.documento_id === blDepScelto)) blDepScelto = doc[0].documento_id; sel.value = blDepScelto;
    const dett = el("div", {}); sel.addEventListener("change", () => { blDepScelto = sel.value; mostra(); });
    out.append(el("h3", {}, "Le voci di un bilancio"), skFiltro(["Bilancio depositato", sel]), dett);
    async function mostra() {
      dett.replaceChildren(); const d = doc.find((x) => x.documento_id === blDepScelto); if (!d) return;
      if (!blDepVoci.has(d.documento_id)) { dett.append(el("p", { class: "muted" }, "Carico le voci…")); const r = await tutteLePagine(() => db.from("bilancio_depositato_voci").select("*").eq("documento_id", d.documento_id).eq("attiva", true).order("sezione").order("riga")); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } blDepVoci.set(d.documento_id, r.data || []); dett.replaceChildren(); }
      const v = blDepVoci.get(d.documento_id), an1 = d.data_chiusura.slice(0, 4), an0 = d.data_precedente ? d.data_precedente.slice(0, 4) : "anno prima";
      dett.append(skOriginale(d, "Apri il bilancio depositato") || "");
      [["patrimoniale", "Stato patrimoniale"], ["economico", "Conto economico"]].forEach(([sez, nome]) => { const r = v.filter((x) => x.sezione === sez); dett.append(el("h3", {}, nome));
        if (!r.length) { dett.append(el("p", { class: "muted" }, "Nessuna voce salvata.")); return; }
        dett.append(tabellaGC([{ t: "Voce", forte: true, v: (x) => (x.titolo ? el("b", {}, x.etichetta) : x.etichetta) }, { t: an1, n: true, v: (x) => (x.importo == null ? "" : euro(x.importo)) }, { t: an0, n: true, v: (x) => (x.importo_prec == null ? "" : euro(x.importo_prec)) }], r)); });
      if (d.note && d.note.includes("XBRL")) dett.append(el("p", { class: "muted" }, "Questo bilancio è nel file ufficiale XBRL: mostro i totali e le voci principali, non ogni riga."));
    }
    mostra();
  }

  let pcRighe = [], pcSez = "", pcLiv = "2", pcCerca = "", pcImp = "attuale";
  async function caricaPianoConti() {
    avviso(""); const r = await tutteLePagine(() => db.from("piano_dei_conti_elenco").select("*").order("sezione", { ascending: false }).order("codice").order("lato"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } pcRighe = r.data || []; disegnaPianoConti();
  }
  function disegnaPianoConti() {
    const box = $("pc-corpo"); box.replaceChildren();
    const si = el("select", { "aria-label": "Impianto dei conti" }, el("option", { value: "attuale" }, "Impianto attuale (dal 2021)"), el("option", { value: "precedente" }, "Impianto precedente (2017–2019)")); si.value = pcImp;
    const ss = el("select", { "aria-label": "Quale parte" }, el("option", { value: "" }, "Stato patrimoniale e conto economico"), el("option", { value: "patrimoniale" }, "Solo stato patrimoniale"), el("option", { value: "economico" }, "Solo conto economico")), sl = el("select", { "aria-label": "Quanto dettaglio" }, el("option", { value: "1" }, "Conti principali"), el("option", { value: "2" }, "Fino ai gruppi"), el("option", { value: "9" }, "Tutti i conti")), ce = el("input", { type: "search", placeholder: "Codice o nome del conto", autocomplete: "off", "aria-label": "Cerca un conto" });
    ss.value = pcSez; sl.value = pcLiv; ce.value = pcCerca; box.append(skFiltro(["Impianto", si], ["Parte", ss], ["Dettaglio", sl], ["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { pcImp = si.value; pcSez = ss.value; pcLiv = sl.value; pcCerca = ce.value; out.replaceChildren(); const q = pcCerca.trim().toLowerCase(); const base = pcRighe.filter((x) => x.impianto === pcImp);
      const r = base.filter((x) => (!pcSez || x.sezione === pcSez) && x.livello <= Number(pcLiv) && (!q || (x.codice + " " + x.descrizione).toLowerCase().includes(q)));
      out.append(cifreGC([["Conti in elenco", String(base.length)], ["Conti principali", String(base.filter((x) => x.livello === 1).length)], ["Mostrati", String(r.length)]]));
      out.append(el("p", { class: "muted" }, pcImp === "attuale" ? "Impianto usato dallo studio dal 2021 (letto dalle stampe 2021, 2022, 2023, 2024 e 2025)." : "Impianto usato fino al 2019 (letto dalle stampe 2017 e 2019): i codici hanno un altro significato rispetto a quelli di oggi, per esempio 31 era «Disponibilità liquide»."));
      out.append(tabellaGC([
        { t: "Codice", v: (x) => x.codice }, { t: "Conto", forte: true, v: (x) => el("span", { style: "padding-left:" + (x.livello - 1) * 14 + "px" }, x.descrizione) },
        { t: "Dove", v: (x) => blLatoNome(x.sezione, x.lato) }, { t: "Ultimo saldo", n: true, v: (x) => euro(x.ultimo_saldo) },
        { t: "Al", v: (x) => (x.ultimo_periodo ? data(x.ultimo_periodo) : "") }, { t: "Anni", v: (x) => (x.anni || []).join(", ") },
      ], r.slice(0, 400)));
      if (r.length > 400) out.append(el("p", { class: "muted" }, "Mostro i primi 400 conti: restringi con la ricerca.")); };
    si.addEventListener("change", vai); ss.addEventListener("change", vai); sl.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }

  /* ARCHIVIO SALARI E CONTROLLI (19/11/2026): 13 schede del menu su un solo pannello */
  const HC_VISTE = [["pannello", "Pannello"], ["diagnostica", "Diagnostica"], ["impostazioni", "Impostazioni"], ["riepilogo", "Riepilogo salari"], ["controllare", "Da controllare"], ["documenti", "Documenti azienda"], ["estratti", "Estratti"], ["finanziari", "Rapporti finanziari"], ["consulente", "Consulente"], ["pagamenti", "Pagamenti"], ["prove", "Prove bancarie"], ["acquisizioni", "Acquisizioni"]];
  const HC_MAP = { "pannello-hr": "pannello", "diagnostica-hr": "diagnostica", "impostazioni-hr": "impostazioni", "riepilogo-salari": "riepilogo", "da-controllare": "controllare", "documenti-azienda": "documenti", "verifica-estratti": "estratti", "rapporti-finanziari": "finanziari", "consulente": "consulente", "riconciliazione-pagamenti": "pagamenti", "prove-bancarie": "prove", "acquisizioni-bancarie": "acquisizioni", "riconciliazione-estratti": "estratti" };
  let hcVista = "pannello", hcD = null, hcCerca = "", hcAnno = "";
  // Ogni scheda legge solo le sue fonti (tappa 2, 23/11/2026), una volta sola: prima erano 15 letture all'apertura, con cedolini e pagamenti interi.
  const HC_SERVE = { pannello: ["pers", "ced", "pag", "rich", "miss", "sedi", "docs"], diagnostica: ["pers", "ced", "pag", "rich", "sedi"], impostazioni: ["pers", "sedi", "turni", "codici"], riepilogo: ["ced", "pag"], controllare: ["ced", "pag"], documenti: ["docs"], estratti: ["conti", "pag"], finanziari: ["pers", "rec", "soci"], consulente: ["cons", "inv"], pagamenti: ["pag"], prove: ["pag"], acquisizioni: ["acq"] };
  const HC_LEGGI = {
    pers: () => db.from("anagrafica_collaboratori").select("*").order("nominativo").limit(500),
    ced: () => tutteLePagine(() => db.from("paghe_cedolini").select("dipendente,dipendente_id,anno,mese,dovuto,tipo_cedolino,drive_id").order("anno").order("mese").order("dipendente")),
    pag: () => tutteLePagine(() => db.from("paghe_pagamenti").select("*").order("data", { ascending: false }).order("partitario_id")),
    rich: () => db.from("richieste_assenza").select("id,dipendente_id,stato,creata_il").eq("stato", "in attesa").limit(500),
    miss: () => db.from("missioni").select("id,stato,dal").eq("stato", "programmata").limit(500),
    sedi: () => db.from("sedi").select("*").order("nome").limit(100),
    turni: () => db.from("turni_tipi").select("*").order("nome").limit(100),
    codici: () => db.from("presenze_codici").select("*").limit(100),
    docs: () => tutteLePagine(() => db.from("documenti_senza_persona").select("documento_id,categoria,anno_riferimento,drive_id,creato_il").order("categoria").order("documento_id")),
    soci: () => db.from("movimenti_soci").select("socio,categoria,data,importo,causale").in("categoria", ["prestito_personale", "rimborso_prestito"]).limit(500),
    rec: () => db.from("recuperi_acconto_cedolino").select("*").order("anno").order("mese").limit(500),
    inv: () => db.from("presenze_invii").select("*").order("mese", { ascending: false }).limit(100),
    cons: () => tutteLePagine(() => db.from("presenze_consulente_ultimo").select("dipendente_id,data,documento_id,drive_id").order("data")),
    conti: () => db.from("conti_riepilogo").select("*").limit(100),
    acq: () => tutteLePagine(() => db.from("bonifici_elenco").select("sottotipo,gruppo,data_operazione,importo,direzione,drive_id,documento_id").eq("gruppo", "Stipendi: distinte ed esiti").order("data_operazione", { ascending: false, nullsFirst: false })),
  };
  let hcCaricati = new Set();
  async function hcAssicura() {
    const mancano = (HC_SERVE[hcVista] || []).filter((k) => !hcCaricati.has(k));
    const r = await Promise.all(mancano.map((k) => HC_LEGGI[k]()));
    const err = r.find((x) => x.error); if (err) { avviso("Lettura non riuscita: " + err.error.message); return false; }
    mancano.forEach((k, n) => { hcD[k] = r[n].data || []; hcCaricati.add(k); }); return true;
  }
  const hcMostra = async () => { if (await hcAssicura()) disegnaHrControlli(); };
  async function caricaHrControlli() {
    avviso(""); hcVista = HC_MAP[ricorda("scheda_s22")] || "pannello"; hcCerca = ""; hcAnno = "";
    hcD = { pers: [], ced: [], pag: [], rich: [], miss: [], sedi: [], turni: [], codici: [], docs: [], soci: [], rec: [], inv: [], cons: [], conti: [], acq: [] }; hcCaricati = new Set();
    await hcMostra();
  }
  function disegnaHrControlli() { skTabs("hc-tabs", HC_VISTE, hcVista, (k) => { hcVista = k; hcCerca = ""; hcAnno = ""; }, hcMostra); const box = $("hc-corpo"); box.replaceChildren(); ({ pannello: hcPannello, diagnostica: hcDiagnostica, impostazioni: hcImpostazioni, riepilogo: hcRiepilogo, controllare: hcControllare, documenti: hcDocumenti, estratti: hcEstratti, finanziari: hcFinanziari, consulente: hcConsulente, pagamenti: hcPagamenti, prove: hcProve, acquisizioni: hcAcquisizioni })[hcVista](box); }
  const hcAttivi = () => hcD.pers.filter((x) => x.attivo), hcAttivi_ = hcAttivi;
  const hcPagAttivi = () => hcD.pag.filter((x) => !x.escluso), hcDaChiarire = () => hcPagAttivi().filter((x) => !x.movimento_id || x.certezza !== "certo");
  const hcDoppi = () => { const m = new Map(); hcD.ced.filter((x) => x.tipo_cedolino === "mensile").forEach((x) => { const k = (x.dipendente_id || x.dipendente) + "|" + x.anno + "|" + x.mese; if (!m.has(k)) m.set(k, []); m.get(k).push(x); }); return [...m.values()].filter((v) => v.length > 1); };
  const hcLink = (testo, h) => pulsanteGC(testo, () => vaiA(h), "sec small");
  function hcPannello(box) {
    const at = hcAttivi(), oggi = hrOggi(), dc = hcDaChiarire();
    box.append(cifreGC([["Collaboratori attivi", String(at.length)], ["Senza PIN per il portale", String(at.filter((x) => !x.pin_impostato).length)], ["Richieste di assenza in attesa", String(hcD.rich.length)], ["Missioni programmate", String(hcD.miss.length)]]));
    const voci = [
      ["Pagamenti degli stipendi da chiarire", dc.length, "s3/riconc-stipendi", dc.length ? "giallo" : "fatto"], ["Cedolini mensili doppi (stesso mese, stessa persona)", hcDoppi().length, "s12/fascicolo-paghe", hcDoppi().length ? "rosso" : "fatto"],
      ["Contratti scaduti", at.filter((x) => x.contratto_scaduto_il).length, "s11/contratti", at.some((x) => x.contratto_scaduto_il) ? "giallo" : "fatto"], ["Richieste di assenza da decidere", hcD.rich.length, "s11/ferie", hcD.rich.length ? "giallo" : "fatto"],
      ["Documenti del personale senza persona", hcD.docs.length, "s22/documenti-azienda", hcD.docs.length ? "giallo" : "fatto"], ["Sedi senza posizione (per le timbrature)", hcD.sedi.filter((x) => x.lat == null || x.lon == null).length + (hcD.sedi.length ? 0 : 1), "s11/timbrature", hcD.sedi.some((x) => x.lat != null && x.lon != null) ? "fatto" : "giallo"]];
    box.append(el("h3", {}, "Da guardare"));
    box.append(tabellaGC([{ t: "Cosa", forte: true, v: (x) => x[0] }, { t: "Quanti", n: true, v: (x) => etichettaGC(String(x[1]), x[3]) }, { t: "Azione", az: true, v: (x) => hcLink("Apri ›", x[2]) }], voci));
    box.append(el("p", { class: "muted" }, "Oggi è " + data(oggi) + ". Ultimo cedolino letto: " + (hcD.ced.length ? (() => { const u = hcD.ced[hcD.ced.length - 1]; return MESI[u.mese - 1] + " " + u.anno; })() : "nessuno") + "."));
  }
  function hcDiagnostica(box) {
    const at = hcAttivi(), orfani = [...new Set(hcD.ced.filter((x) => !x.dipendente_id).map((x) => x.dipendente))];
    const treMesi = new Date(); treMesi.setMonth(treMesi.getMonth() - 3); const lim = treMesi.toISOString().slice(0, 10);
    const sette = new Date(); sette.setDate(sette.getDate() - 7);
    const ctrl = [
      ["Attivi senza codice fiscale", at.filter((x) => !x.codice_fiscale).map((x) => x.nominativo)], ["Attivi senza PIN", at.filter((x) => !x.pin_impostato).map((x) => x.nominativo)],
      ["Attivi senza cedolino negli ultimi 3 mesi", at.filter((x) => !x.ultimo_cedolino || x.ultimo_cedolino < lim).map((x) => x.nominativo)], ["Contratti scaduti", at.filter((x) => x.contratto_scaduto_il).map((x) => x.nominativo + " (dal " + data(x.contratto_scaduto_il) + ")")],
      ["Nomi dei cedolini senza persona in Anagrafica", orfani], ["Cedolini mensili doppi", hcDoppi().map((v) => v[0].dipendente + " " + v[0].mese + "/" + v[0].anno)],
      ["Pagamenti senza bonifico e senza prova", hcPagAttivi().filter((x) => !x.movimento_id && !x.prova_drive_id).map((x) => x.dipendente + " " + data(x.data) + " " + euro(x.importo))],
      ["Richieste di assenza in attesa da più di 7 giorni", hcD.rich.filter((x) => new Date(x.creata_il) < sette).map((x) => "richiesta n. " + x.id)], ["Sedi senza posizione", hcD.sedi.filter((x) => x.lat == null).map((x) => x.nome)]];
    box.append(tabellaGC([{ t: "Controllo", forte: true, v: (x) => x[0] }, { t: "Problemi", n: true, v: (x) => etichettaGC(x[1].length ? String(x[1].length) : "nessuno", x[1].length ? "giallo" : "fatto") }],
      ctrl, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x[1].length ? x[1].slice(0, 40).join(" · ") + (x[1].length > 40 ? " …" : "") : "Tutto a posto."))); } }));
  }
  function hcImpostazioni(box) {
    const voceImp = (titolo, lista, tabella, vuoto, link) => { if (lista.length) box.append(el("h3", {}, titolo), tabella(), el("div", { class: "row" }, link)); else box.append(el("div", { class: "row", style: "align-items:center" }, el("b", {}, titolo), el("span", { class: "muted" }, vuoto), link)); };
    voceImp("Sedi per le timbrature", hcD.sedi, () => tabellaGC([{ t: "Sede", forte: true, v: (x) => x.nome }, { t: "Posizione", v: (x) => (x.lat != null ? x.lat + ", " + x.lon : etichettaGC("manca", "giallo")) }, { t: "Raggio", n: true, v: (x) => (x.raggio_m ? x.raggio_m + " m" : "") }, { t: "Stato", v: (x) => (x.attiva ? "attiva" : "non attiva") }], hcD.sedi), "Nessuna sede impostata.", hcLink("Imposta le sedi ›", "s11/timbrature"));
    voceImp("Tipi di turno", hcD.turni, () => tabellaGC([{ t: "Turno", forte: true, v: (x) => x.nome }, { t: "Orario", v: (x) => String(x.inizio).slice(0, 5) + "–" + String(x.fine).slice(0, 5) }, { t: "Stato", v: (x) => (x.attivo ? "attivo" : "non attivo") }], hcD.turni), "Nessun tipo di turno creato.", hcLink("Crea i turni ›", "s11/turni"));
    box.append(el("div", { class: "row", style: "align-items:center" }, el("b", {}, "Accesso al portale"), el("span", { class: "muted" }, hcAttivi().filter((x) => x.pin_impostato).length + " attivi su " + hcAttivi().length + " hanno il PIN."), hcLink("PIN in Anagrafica ›", "s11/anagrafica"), hcLink("Portale ›", "s13/portale-collaboratori")));
    box.append(el("h3", {}, "Codici delle presenze")); box.append(tabellaGC([{ t: "Codice", forte: true, v: (x) => x.codice }, { t: "Significato", v: (x) => x.voce || "" }, { t: "Certezza", v: (x) => (x.certo ? "certo" : etichettaGC("da confermare", "giallo")) }], hcD.codici));
    box.append(el("p", { class: "muted" }, "Come è impostato il personale. Qui si guarda soltanto: ogni voce si cambia nella sua pagina."));
  }
  function hcRiepilogo(box) {
    const per = new Map(); const dai = (x) => { const n = x.dipendente_id || x.dipendente; if (!per.has(n)) per.set(n, { n: x.dipendente, ced: 0, dovuto: 0, pag: 0, pagato: 0, ultimoC: null, ultimoP: null }); return per.get(n); };
    hcD.ced.forEach((x) => { const o = dai(x); o.ced++; o.dovuto += Number(x.dovuto || 0); const k = x.anno * 100 + x.mese; if (!o.ultimoC || k > o.ultimoC) o.ultimoC = k; });
    hcPagAttivi().forEach((x) => { const o = dai(x); o.pag++; o.pagato += Number(x.importo || 0); if (!o.ultimoP || x.data > o.ultimoP) o.ultimoP = x.data; });
    const r = [...per.values()].sort((a, b) => (a.n < b.n ? -1 : 1)); const tot = (f) => r.reduce((t, x) => t + x[f], 0);
    box.append(cifreGC([["Persone", String(r.length)], ["Cedolini letti", String(tot("ced"))], ["Dovuto (cedolini)", euro(tot("dovuto"))], ["Pagato", euro(tot("pagato"))]]));
    box.append(tabellaGC([{ t: "Persona", forte: true, v: (x) => x.n }, { t: "Cedolini", n: true, v: (x) => x.ced }, { t: "Dovuto", n: true, v: (x) => euro(x.dovuto) }, { t: "Pagamenti", n: true, v: (x) => x.pag }, { t: "Pagato", n: true, v: (x) => euro(x.pagato) },
      { t: "Ultimo cedolino", v: (x) => (x.ultimoC ? MESI[(x.ultimoC % 100) - 1] + " " + Math.floor(x.ultimoC / 100) : "") }, { t: "Ultimo pagamento", v: (x) => (x.ultimoP ? data(x.ultimoP) : "") }], r));
    box.append(el("p", { class: "muted" }, "Dovuto e pagato non si sottraggono: acconti, 13ª e 14ª, TFR e prestiti li spostano. Il saldo vero è nel Fascicolo paghe."), el("div", { class: "row" }, hcLink("Fascicolo paghe ›", "s12/fascicolo-paghe")));
  }
  function hcControllare(box) {
    const dc = hcDaChiarire(), dop = hcDoppi(), es = hcD.pag.filter((x) => x.escluso);
    box.append(cifreGC([["Pagamenti da chiarire", String(dc.length)], ["Cedolini doppi", String(dop.length)], ["Pagamenti esclusi", String(es.length)]]));
    box.append(el("h3", {}, "Pagamenti da chiarire")); box.append(dc.length ? hcTabPag(dc.slice(0, 200)) : el("p", { class: "muted" }, "Nessuno."));
    box.append(el("h3", {}, "Cedolini mensili doppi")); box.append(dop.length ? tabellaGC([{ t: "Persona", forte: true, v: (v) => v[0].dipendente }, { t: "Mese", v: (v) => MESI[v[0].mese - 1] + " " + v[0].anno }, { t: "Cedolini", n: true, v: (v) => v.length }, { t: "Importi", v: (v) => v.map((x) => euro(x.dovuto)).join(" · ") }, { t: "Originali", az: true, v: (v) => { const b = el("span", { class: "row" }); v.forEach((x, i) => { if (x.drive_id) b.append(fpLink(x.drive_id, "Apri " + (i + 1))); }); return b; } }], dop) : el("p", { class: "muted" }, "Nessun cedolino doppio."));
    box.append(el("h3", {}, "Pagamenti esclusi dal calcolo")); box.append(es.length ? hcTabPag(es) : el("p", { class: "muted" }, "Nessuno."));
  }
  function hcTabPag(righe) {
    return tabellaGC([{ t: "Data", v: (x) => data(x.data) }, { t: "Persona", forte: true, v: (x) => x.dipendente }, { t: "Importo", n: true, v: (x) => euro(x.importo) }, { t: "Causale", v: (x) => x.causale || "" },
      { t: "Prova", v: (x) => (x.movimento_id ? etichettaGC("bonifico in banca", "fatto") : x.prova_tipo ? etichettaGC(avNome(x.prova_tipo), "info") : etichettaGC("nessuna", "giallo")) }, { t: "Certezza", v: (x) => (x.certezza === "certo" ? "certo" : etichettaGC(x.certezza || "da confermare", "giallo")) },
      { t: "Originale", az: true, v: (x) => (x.prova_drive_id ? fpLink(x.prova_drive_id, "Apri prova") : "") }], righe, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [x.riferimento ? "Riferimento " + x.riferimento : "", x.mov_descrizione ? "movimento: " + x.mov_descrizione : "", x.fonti ? "fonti: " + x.fonti : ""].filter(Boolean).join(" · ") || "Nessun altro dato."), x.nota ? el("p", {}, x.nota) : "", x.motivo_esclusione ? el("p", {}, "Esclusa perché: " + x.motivo_esclusione) : "")); } });
  }
  function hcDocumenti(box) {
    const g = new Map(); hcD.docs.forEach((x) => { if (!g.has(x.categoria)) g.set(x.categoria, []); g.get(x.categoria).push(x); }); const r = [...g.entries()].sort((a, b) => b[1].length - a[1].length);
    box.append(cifreGC([["Documenti senza persona", String(hcD.docs.length)], ["Categorie", String(r.length)]]));
    box.append(el("p", { class: "muted" }, "Documenti del personale che riguardano la società e non una persona (prospetti, fogli presenze, elenchi): nel testo non c'è un codice fiscale di un solo collaboratore. Si riconoscono dal contenuto, non dal nome del file."));
    box.append(tabellaGC([{ t: "Categoria", forte: true, v: (x) => x[0] }, { t: "Documenti", n: true, v: (x) => x[1].length }, { t: "Anni", v: (x) => [...new Set(x[1].map((d) => d.anno_riferimento).filter(Boolean))].sort().join(", ") }],
      r, { dettaglio: (x, td) => { td.replaceChildren(); const w = el("div", { class: "fp-dett row", style: "flex-wrap:wrap;gap:6px" }); x[1].slice(0, 30).forEach((d, i) => { if (d.drive_id) w.append(fpLink(d.drive_id, "Apri " + (i + 1) + (d.anno_riferimento ? " (" + d.anno_riferimento + ")" : ""))); }); if (x[1].length > 30) w.append(el("span", { class: "muted" }, "… e altri " + (x[1].length - 30))); td.append(w); } }));
  }
  function hcEstratti(box) {
    const m = new Map(); hcPagAttivi().forEach((x) => { const k = x.data.slice(0, 7); if (!m.has(k)) m.set(k, { k, n: 0, banca: 0, importo: 0, bancaImp: 0 }); const o = m.get(k); o.n++; o.importo += Number(x.importo || 0); if (x.movimento_id) { o.banca++; o.bancaImp += Number(x.importo || 0); } });
    const r = [...m.values()].sort((a, b) => (a.k < b.k ? 1 : -1));
    box.append(cifreGC([["Pagamenti con bonifico trovato in banca", String(hcPagAttivi().filter((x) => x.movimento_id).length)], ["Senza movimento in banca", String(hcPagAttivi().filter((x) => !x.movimento_id).length)], ["Mesi con pagamenti", String(r.length)]]));
    box.append(el("h3", {}, "Mese per mese"));
    box.append(tabellaGC([{ t: "Mese", forte: true, v: (x) => nomeMese(x.k + "-01") }, { t: "Pagamenti", n: true, v: (x) => x.n }, { t: "In banca", n: true, v: (x) => x.banca }, { t: "Senza banca", n: true, v: (x) => (x.n - x.banca ? etichettaGC(String(x.n - x.banca), "giallo") : "0") }, { t: "Importo", n: true, v: (x) => euro(x.importo) }, { t: "Di cui trovato in banca", n: true, v: (x) => euro(x.bancaImp) }], r));
    box.append(el("h3", {}, "Estratti conto letti")); box.append(hcD.conti.length ? tabellaGC([{ t: "Banca", forte: true, v: (x) => x.banca }, { t: "Dal", v: (x) => (x.dal ? data(x.dal) : "") }, { t: "Al", v: (x) => (x.al ? data(x.al) : "") }, { t: "Movimenti", n: true, v: (x) => num(x.movimenti) }, { t: "Salti di saldo", n: true, v: (x) => (x.salti_di_saldo > 0 ? etichettaGC(String(x.salti_di_saldo), "giallo") : "0") }], hcD.conti) : el("p", { class: "muted" }, "Nessun conto."));
    box.append(el("p", { class: "muted" }, "Un mese con pagamenti «senza banca» di solito vuol dire che manca l'estratto conto di quel periodo o che il pagamento è stato fatto in altro modo (la prova è nella scheda Pagamenti)."));
  }
  function hcFinanziari(box) {
    const per = new Map(); hcD.soci.forEach((x) => { if (!per.has(x.socio)) per.set(x.socio, { s: x.socio, prest: 0, rimb: 0 }); const o = per.get(x.socio); if (x.categoria === "prestito_personale") o.prest += Number(x.importo || 0); else o.rimb += Number(x.importo || 0); });
    const r = [...per.values()];
    box.append(el("p", { class: "muted" }, "«Prestito» = somma anticipata dalla società a una persona. Il rimborso è quanto è tornato (bonifici, trattenute, compensazione con il TFR). Se il rimborsato supera il prestato, la differenza è negativa: può dipendere da rimborsi di più prestiti o da movimenti non ancora distinti (da controllare sui documenti)."));
    box.append(r.length ? tabellaGC([{ t: "Persona", forte: true, v: (x) => x.s }, { t: "Prestato", n: true, v: (x) => euro(x.prest) }, { t: "Rimborsato", n: true, v: (x) => euro(x.rimb) }, { t: "Prestato meno rimborsato", n: true, v: (x) => el("b", {}, euro(x.prest - x.rimb)) }], r) : el("p", { class: "muted" }, "Nessun prestito registrato."));
    box.append(el("h3", {}, "Recuperi di acconto sul cedolino"));
    const nomiRec = new Map(hcD.pers.map((x) => [String(x.id), x.nominativo])), rr = new Map(); hcD.rec.forEach((x) => { const k = x.dipendente_id ? String(x.dipendente_id) : "n:" + x.dipendente; if (!rr.has(k)) rr.set(k, { d: nomiRec.get(k) || x.dipendente, n: 0, tot: 0 }); const o = rr.get(k); o.n++; o.tot += Number(x.importo || 0); });
    box.append(rr.size ? tabellaGC([{ t: "Persona", forte: true, v: (x) => x.d }, { t: "Trattenute", n: true, v: (x) => x.n }, { t: "Totale recuperato", n: true, v: (x) => euro(x.tot) }], [...rr.values()].sort((a, b) => (a.d < b.d ? -1 : 1))) : el("p", { class: "muted" }, "Nessun recupero."));
    box.append(el("div", { class: "row" }, hcLink("Dividendi e finanziamenti dei soci ›", "s4/dividendi")));
  }
  function hcConsulente(box) {
    const m = new Map(); hcD.cons.forEach((x) => { const k = x.data.slice(0, 7); if (!m.has(k)) m.set(k, { k, righe: 0, pers: new Set(), docs: new Map() }); const o = m.get(k); o.righe++; o.pers.add(x.dipendente_id); if (x.documento_id && x.drive_id) o.docs.set(x.documento_id, x.drive_id); });
    const r = [...m.values()].sort((a, b) => (a.k < b.k ? 1 : -1));
    box.append(cifreGC([["Mesi con la stampa dello studio", String(r.length)], ["Invii registrati", String(hcD.inv.length)]]));
    box.append(el("p", { class: "muted" }, "Le stampe di controllo delle presenze che lo studio paghe manda ogni mese (una per persona). L'ultima lettura di ogni giorno è quella che vale."));
    box.append(tabellaGC([{ t: "Mese", forte: true, v: (x) => nomeMese(x.k + "-01") }, { t: "Persone", n: true, v: (x) => x.pers.size }, { t: "Giorni letti", n: true, v: (x) => x.righe }, { t: "Stampe", az: true, v: (x) => { const b = el("span", { class: "row" }); [...x.docs.values()].slice(0, 3).forEach((d, i) => b.append(fpLink(d, "Apri " + (i + 1)))); return b; } }], r.slice(0, 120)));
    box.append(el("h3", {}, "Invii allo studio")); box.append(hcD.inv.length ? tabellaGC([{ t: "Mese", v: (x) => nomeMese(x.mese) }, { t: "Inviato il", v: (x) => new Date(x.inviato_il).toLocaleDateString("it-IT") }, { t: "Come", v: (x) => x.canale || "" }, { t: "Nota", v: (x) => x.nota || "" }], hcD.inv) : el("p", { class: "muted" }, "Nessun invio registrato: i fogli presenze non sono ancora stati mandati dal gestionale."));
    box.append(el("div", { class: "row" }, hcLink("Foglio presenze e confronto ›", "s11/presenze")));
  }
  function hcPagamenti(box) {
    const anni = [...new Set(hcD.pag.map((x) => x.data.slice(0, 4)))].sort().reverse(), sa = el("select", { "aria-label": "Anno" }, ...skOpzioni(anni, "Tutti gli anni")), ce = el("input", { type: "search", placeholder: "Persona o causale", autocomplete: "off", "aria-label": "Cerca" }); sa.value = hcAnno; ce.value = hcCerca; box.append(skFiltro(["Anno", sa], ["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { hcAnno = sa.value; hcCerca = ce.value; out.replaceChildren(); const q = hcCerca.trim().toLowerCase(); const r = hcD.pag.filter((x) => (!hcAnno || x.data.startsWith(hcAnno)) && (!q || ((x.dipendente || "") + " " + (x.causale || "")).toLowerCase().includes(q)));
      out.append(cifreGC([["Pagamenti", String(r.length)], ["Importo", euro(r.filter((x) => !x.escluso).reduce((t, x) => t + Number(x.importo || 0), 0))]])); out.append(el("p", { class: "muted" }, r.length > 200 ? "Mostro i primi 200: restringi con i filtri." : "Tutti i pagamenti scelti.")); out.append(hcTabPag(r.slice(0, 200))); };
    sa.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }
  function hcProve(box) {
    const g = new Map(); hcPagAttivi().forEach((x) => { const k = x.movimento_id ? "bonifico in banca" : x.prova_tipo ? avNome(x.prova_tipo) : "nessuna prova"; if (!g.has(k)) g.set(k, { k, n: 0, imp: 0, con: 0 }); const o = g.get(k); o.n++; o.imp += Number(x.importo || 0); if (x.prova_drive_id) o.con++; });
    const r = [...g.values()].sort((a, b) => b.n - a.n);
    box.append(cifreGC([["Pagamenti", String(hcPagAttivi().length)], ["Con riferimento alla prova", String(hcPagAttivi().filter((x) => x.prova_drive_id).length)], ["Senza prova", String(hcPagAttivi().filter((x) => !x.movimento_id && !x.prova_drive_id).length)]]));
    box.append(tabellaGC([{ t: "Tipo di prova", forte: true, v: (x) => x.k }, { t: "Pagamenti", n: true, v: (x) => x.n }, { t: "Importo", n: true, v: (x) => euro(x.imp) }, { t: "Con file", n: true, v: (x) => x.con }], r));
    box.append(el("h3", {}, "Pagamenti senza prova")); const sp = hcPagAttivi().filter((x) => !x.movimento_id && !x.prova_drive_id); box.append(sp.length ? hcTabPag(sp.slice(0, 100)) : el("p", { class: "muted" }, "Tutti i pagamenti hanno una prova."));
  }
  function hcAcquisizioni(box) {
    const m = new Map(); hcD.acq.forEach((x) => { const k = (x.data_operazione || "senza data").slice(0, 7); if (!m.has(k)) m.set(k, { k, n: 0, tipi: new Set() }); const o = m.get(k); o.n++; o.tipi.add(avNome(x.sottotipo)); });
    const r = [...m.values()].sort((a, b) => (a.k < b.k ? 1 : -1));
    box.append(cifreGC([["Documenti della banca letti", String(hcD.acq.length)], ["Mesi coperti", String(r.length)], ["Ultimo letto", hcD.acq.length && hcD.acq[0].data_operazione ? data(hcD.acq[0].data_operazione) : "—"]]));
    box.append(el("p", { class: "muted" }, "Distinte e esiti dei pagamenti degli stipendi che la banca ha prodotto e che sono già stati letti dai PDF."));
    box.append(tabellaGC([{ t: "Mese", forte: true, v: (x) => (x.k === "senza data" ? x.k : nomeMese(x.k + "-01")) }, { t: "Documenti", n: true, v: (x) => x.n }, { t: "Tipi", v: (x) => [...x.tipi].join(", ") }], r));
    box.append(el("div", { class: "row" }, hcLink("Bonifici e distinte ›", "s3/distinta-bonifici")));
  }

  /* PAGOPA (19/11/2026): pagamenti letti dalle ricevute */
  let pgDati = [], pgAnno = "", pgCerca = "", pgSolo = "azienda";
  async function caricaPagopa() {
    avviso(""); const r = await tutteLePagine(() => db.from("pagopa_pagamenti_elenco").select("*").order("data_pagamento", { ascending: false, nullsFirst: false }));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } pgDati = r.data || [];
    const kp = chiavePratica("pagopa"); if (kp) pgPratica(kp); else disegnaPagopa();
  }
  // #/s5/pagopa/<codice>: codice avviso, numero del verbale o altro codice del pagamento. Solo lettura.
  function pgPratica(k) {
    const att = { chiave: k };
    if (!pgDati.some((x) => corrispondePratica(x, att))) { disegnaPagopa(); nessunaPratica(k); return; }
    pgAnno = ""; pgSolo = "tutti"; pgCerca = k;
    if (!conPratica(att, disegnaPagopa)) { pgCerca = ""; disegnaPagopa(); nessunaPratica(k); }
  }
  function disegnaPagopa() {
    const box = $("pp-corpo"); box.replaceChildren();
    const anni = [...new Set(pgDati.map((x) => (x.data_pagamento || "").slice(0, 4)).filter(Boolean))].sort().reverse();
    const sa = el("select", { "aria-label": "Anno" }, ...skOpzioni(anni, "Tutti gli anni")), ss = el("select", { "aria-label": "Di chi" }, el("option", { value: "azienda" }, "Solo azienda"), el("option", { value: "tutti" }, "Anche persone")), ce = el("input", { type: "search", placeholder: "Cerca verbale, targa, ente…", autocomplete: "off", "aria-label": "Cerca" });
    sa.value = pgAnno; ss.value = pgSolo; ce.value = pgCerca; box.append(skFiltro(["Anno", sa], ["Di chi", ss], ["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { pgAnno = sa.value; pgSolo = ss.value; pgCerca = ce.value; out.replaceChildren(); const q = pgCerca.trim().toLowerCase();
      const r = pgDati.filter((x) => (!pgAnno || (x.data_pagamento || "").startsWith(pgAnno)) && (pgSolo === "tutti" || !x.personale) && (!q || ((x.oggetto || "") + " " + (x.verbale || "") + " " + (x.targa || "") + " " + (x.ente || "") + " " + (x.codice_avviso || "")).toLowerCase().includes(q)));
      const eseguiti = r.filter((x) => !/non eseguito/i.test(x.esito || "")), tot = eseguiti.reduce((t, x) => t + Number(x.totale || 0), 0), comm = eseguiti.reduce((t, x) => t + Number(x.commissione || 0), 0), non = r.length - eseguiti.length;
      out.append(cifreGC([["Pagamenti", String(eseguiti.length)], ["Pagato in totale", euro(tot)], ["Commissioni", euro(comm)], ["Non eseguiti", String(non)]]));
      if (!r.length) { out.append(el("p", { class: "muted" }, "Nessun pagamento con questi filtri.")); return; }
      out.append(tabellaGC([
        { t: "Data", forte: true, v: (x) => (x.data_pagamento ? data(x.data_pagamento) : "senza data") },
        { t: "Cosa", v: (x) => (x.verbale ? "Multa " + x.verbale + (x.targa ? " · " + x.targa : "") : x.oggetto || x.ente || "") },
        { t: "Ente", v: (x) => x.ente || "" },
        { t: "Totale", n: true, v: (x) => (x.totale == null ? "" : euro(x.totale)) },
        { t: "Esito", v: (x) => (/non eseguito/i.test(x.esito || "") ? etichettaGC("non eseguito", "rosso") : x.personale ? etichettaGC("persona", "info") : x.esito ? etichettaGC("eseguito", "fatto") : "") },
        { t: "Originale", az: true, v: (x) => skOriginale(x, "Apri ricevuta") },
      ], r.slice(0, 300), { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.oggetto || "Oggetto non letto."),
        el("p", { class: "muted" }, ["Codice avviso " + (x.codice_avviso || "non letto"), x.importo != null ? "importo " + euro(x.importo) : "", x.commissione != null ? "commissione " + euro(x.commissione) : "", x.psp ? "gestore " + x.psp : "", x.metodo ? x.metodo : "", x.documenti > 1 ? x.documenti + " documenti dello stesso pagamento" : "", x.note || ""].filter(Boolean).join(" · ")))); } }));
      if (r.length > 300) out.append(el("p", { class: "muted" }, "Mostro i primi 300: restringi con l'anno o la ricerca.")); };
    sa.addEventListener("change", vai); ss.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }

  /* ARCHIVIO (19/11/2026): tutti i documenti, con ricerca nel nome o dentro il testo letto */
  const ARC_N = 50; let arcQ = "", arcTipo = "", arcAnno = "", arcModo = "nome", arcDati = [], arcTot = null, arcPag = 0, arcTipi = [], arcAnni = [], arcCarica = false;
  async function caricaArchivioDoc() {
    avviso(""); const [t, a] = await Promise.all([tutteLePagine(() => db.from("archivio_tipi").select("*").order("n", { ascending: false })), db.from("archivio_anni").select("*").order("anno", { ascending: false }).limit(100)]);
    const err = t.error || a.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; } arcTipi = t.data || []; arcAnni = a.data || [];
    const box = $("ad-corpo"); box.replaceChildren();
    const ce = el("input", { type: "search", placeholder: "Cerca…", autocomplete: "off", "aria-label": "Cerca" }), sm = el("select", { "aria-label": "Dove cercare" }, el("option", { value: "nome" }, "Nel nome del file"), el("option", { value: "testo" }, "Dentro il testo letto")),
      st = el("select", { "aria-label": "Tipo" }, el("option", { value: "" }, "Tutti i tipi"), ...arcTipi.map((x) => el("option", { value: x.tipo_documento }, x.tipo_documento + " (" + x.n + ")"))),
      sa = el("select", { "aria-label": "Anno" }, el("option", { value: "" }, "Tutti gli anni"), ...arcAnni.map((x) => el("option", { value: String(x.anno) }, x.anno + " (" + x.n + ")")));
    ce.value = arcQ; sm.value = arcModo; st.value = arcTipo; sa.value = arcAnno;
    const vai = () => { arcQ = ce.value; arcModo = sm.value; arcTipo = st.value; arcAnno = sa.value; cercaArchivio(true); };
    const bt = el("button", { type: "button" }, "Cerca"); bt.addEventListener("click", vai); ce.addEventListener("keydown", (e) => { if (e.key === "Enter") vai(); });
    [sm, st, sa].forEach((x) => x.addEventListener("change", vai));
    box.append(skFiltro(["Cerca", ce], ["Dove", sm], ["Tipo", st], ["Anno", sa]), el("div", { class: "azioni" }, bt), el("div", { id: "ad-risultati" })); await cercaArchivio(true);
  }
  async function cercaArchivio(reset) {
    if (arcCarica) return; arcCarica = true;
    try {
      if (reset) { arcPag = 0; arcDati = []; } const qt = arcQ.trim(); let ids = null;
      if (arcModo === "testo" && qt.length >= 4) { const r = await db.rpc("archivio_cerca_testo", { q: qt }); if (r.error) { avviso("Ricerca non riuscita: " + r.error.message); return; } ids = (r.data || []).map((x) => (typeof x === "string" ? x : Object.values(x)[0])); }
      let q = db.from("archivio_elenco").select("*", { count: "exact" });
      if (ids) q = q.in("documento_id", ids.length ? ids : ["00000000-0000-0000-0000-000000000000"]); else if (arcModo === "nome" && qt) q = q.ilike("nome_file", "%" + qt.replace(/[%_,()\\]/g, " ") + "%");
      if (arcTipo) q = q.eq("tipo_documento", arcTipo); if (arcAnno) q = q.eq("anno_riferimento", Number(arcAnno));
      const r = await q.order("creato_il", { ascending: false }).range(arcPag * ARC_N, arcPag * ARC_N + ARC_N - 1);
      if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } arcDati = arcDati.concat(r.data || []); arcTot = r.count == null ? null : r.count; disegnaArchivioRisultati((r.data || []).length === ARC_N);
    } finally { arcCarica = false; }
  }
  function disegnaArchivioRisultati(altri) {
    const box = $("ad-risultati"); if (!box) return; box.replaceChildren();
    if (arcModo === "testo" && arcQ.trim().length < 4) box.append(el("p", { class: "muted" }, "Per cercare dentro il testo scrivi almeno 4 lettere: sotto vedi gli ultimi documenti."));
    box.append(cifreGC([["Trovati", arcTot == null ? String(arcDati.length) : String(arcTot)], ["Mostrati", String(arcDati.length)]]));
    if (!arcDati.length) { box.append(el("p", { class: "muted" }, "Nessun documento con questi filtri.")); return; }
    box.append(tabellaGC([
      { t: "Documento", forte: true, v: (x) => x.nome_file }, { t: "Tipo letto", v: (x) => (x.tipo_documento || "") + (x.sottotipo ? " · " + x.sottotipo : "") },
      { t: "Anno", v: (x) => x.anno_riferimento || "" }, { t: "Lettura", v: (x) => x.esito_lettura || "" },
      { t: "Dimensione", n: true, v: (x) => (x.dimensione == null ? "" : x.dimensione > 1048576 ? (x.dimensione / 1048576).toFixed(1).replace(".", ",") + " MB" : Math.max(1, Math.round(x.dimensione / 1024)) + " KB") },
      { t: "Originale", az: true, v: (x) => skOriginale(x) },
    ], arcDati));
    if (altri) { const b = el("button", { type: "button", class: "sec" }, "Mostra altri " + ARC_N); b.addEventListener("click", () => { arcPag++; cercaArchivio(false); }); box.append(b); }
  }

  /* CONTROLLI E CONSULENTE (19/11/2026): verifiche di coerenza, documenti da chiedere, domande aperte */
  const CO_VISTE = [["controlli", "Controlli"], ["richieste", "Documenti da chiedere"], ["domande", "Domande per il titolare"]];
  let coVista = "controlli", coControlli = [], coRichieste = [], coDomande = [], coFam = "", coEsito = "";
  const schedaDi = (pannello) => { for (const z of SEZIONI) for (const sc of z.schede || []) if (sc.pannello === pannello) return "#/" + z.id + "/" + sc.id; return ""; };
  const CO_L = lettureLazy({ controlli: ["con"], richieste: ["ric"], domande: ["dom"] }, {
    con: () => db.from("controlli_coerenza").select("*").order("ordine").limit(100),
    ric: () => tutteLePagine(() => db.from("richieste_documenti").select("*").order("famiglia").order("periodo")),
    dom: () => db.from("promemoria_titolare").select("*").eq("stato", "aperto").order("id", { ascending: false }).limit(200),
  }, { con: (d) => { coControlli = d; }, ric: (d) => { coRichieste = d; }, dom: (d) => { coDomande = d; } });
  const coMostra = async () => { if (await CO_L.assicura(coVista)) disegnaControlli(); };
  async function caricaControlli() { avviso(""); CO_L.azzera(); coControlli = []; coRichieste = []; coDomande = []; await coMostra(); }
  function disegnaControlli() {
    skTabs("co-tabs", CO_VISTE, coVista, (k) => { coVista = k; }, coMostra); const box = $("co-corpo"); box.replaceChildren();
    if (coVista === "controlli") {
      const da = coControlli.filter((x) => Number(x.da_guardare) > 0).length;
      box.append(cifreGC([["Controlli", String(coControlli.length)], ["A posto", String(coControlli.length - da)], ["Da guardare", String(da)]]));
      if (!coControlli.length) { box.append(el("p", { class: "muted" }, "Nessun controllo disponibile.")); return; }
      box.append(tabellaGC([
        { t: "Area", forte: true, v: (x) => x.area }, { t: "Controllo", v: (x) => x.controllo },
        { t: "Da guardare", n: true, v: (x) => x.da_guardare + " su " + x.totale },
        { t: "Esito", v: (x) => (Number(x.da_guardare) > 0 ? etichettaGC("da guardare", "giallo") : etichettaGC("a posto", "fatto")) },
      ], coControlli, { dettaglio: (x, td) => { td.replaceChildren(); const h = x.pannello === "veicoli" ? schedaDi("veicoli") : x.codice === "promemoria_aperti" ? "" : schedaDi(x.pannello);
        const b = h ? el("a", { class: "btn small sec", href: h }, "Apri la pagina") : x.codice === "promemoria_aperti" ? (() => { const bb = el("button", { type: "button", class: "sec small" }, "Vedi le domande"); bb.addEventListener("click", () => { coVista = "domande"; disegnaControlli(); }); return bb; })() : "";
        td.append(el("div", { class: "fp-dett" }, el("p", {}, x.spiegazione || ""), b)); } }));
      return;
    }
    if (coVista === "richieste") {
      const fam = [...new Set(coRichieste.map((x) => x.famiglia).filter(Boolean))].sort();
      const sf = el("select", { "aria-label": "Famiglia" }, ...skOpzioni(fam, "Tutte le famiglie")), se = el("select", { "aria-label": "Esito" }, el("option", { value: "" }, "Tutti"), el("option", { value: "da_chiedere" }, "Da chiedere"), el("option", { value: "non_trovato" }, "Non trovato"));
      sf.value = coFam; se.value = coEsito; box.append(skFiltro(["Famiglia", sf], ["Esito", se])); const out = el("div", {}); box.append(out);
      const vai = () => { coFam = sf.value; coEsito = se.value; out.replaceChildren(); const r = coRichieste.filter((x) => (!coFam || x.famiglia === coFam) && (!coEsito || x.esito === coEsito));
        out.append(cifreGC([["Da chiedere", String(r.filter((x) => x.esito === "da_chiedere").length)], ["Non trovati", String(r.filter((x) => x.esito === "non_trovato").length)], ["Totale", String(r.length)]]));
        if (!r.length) { out.append(el("p", { class: "muted" }, "Nessun documento con questi filtri.")); return; }
        out.append(tabellaGC([{ t: "Famiglia", forte: true, v: (x) => x.famiglia || "" }, { t: "Periodo", v: (x) => x.periodo || "" }, { t: "Cosa manca", v: (x) => x.attesa || "" },
          { t: "Esito", v: (x) => (x.esito === "da_chiedere" ? etichettaGC("da chiedere", "giallo") : etichettaGC("non trovato", "neutro")) }, { t: "Candidati", n: true, v: (x) => x.n_candidati || 0 }], r.slice(0, 300),
          { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.note || "Nessuna nota."))); } }));
        if (r.length > 300) out.append(el("p", { class: "muted" }, "Mostrati i primi 300 di " + r.length + ".")); };
      sf.addEventListener("change", vai); se.addEventListener("change", vai); vai(); return;
    }
    box.append(cifreGC([["Domande aperte", String(coDomande.length)]]));
    if (!coDomande.length) { box.append(el("p", { class: "muted" }, "Nessuna domanda aperta.")); return; }
    box.append(tabellaGC([{ t: "Argomento", forte: true, v: (x) => x.argomento }, { t: "Da riproporre il", v: (x) => (x.da_riproporre_il ? data(x.da_riproporre_il) : "") }],
      coDomande, { dettaglio: (x, td) => {
        const numero = /^Trattenuta verbale ([A-Za-z0-9/-]+)$/.exec(x.argomento || "")?.[1];
        td.replaceChildren(el("div", { class: "fp-dett", style: "white-space:pre-wrap" }, x.dettaglio || "",
          numero ? el("p", {}, el("a", { href: vbLink(numero) }, "Apri fascicolo del verbale")) : ""));
      } }));
  }

  /* CARNET E ASSEGNI (19/11/2026): carnet, registro, prima nota provvisoria; ciclo di vita completo con storico */
  const AS_STATI = { disponibile: ["Disponibile", "neutro"], compilato: ["Compilato", "info"], documento_mancante: ["Documento mancante", "giallo"], emesso: ["Emesso", "info"], associato_a_fattura: ["Associato a fattura", "info"], parzialmente_assegnato: ["Parzialmente assegnato", "info"], provvisorio: ["Provvisorio", "info"], in_attesa_banca: ["Emesso — attesa banca", "giallo"], candidato_bancario: ["Candidato bancario", "giallo"], da_verificare: ["Da verificare", "rosso"], pagato_riconciliato: ["Pagato e riconciliato", "fatto"], annullato: ["Annullato", "neutro"], scaduto: ["Scaduto", "rosso"], respinto: ["Respinto", "rosso"], stornato: ["Stornato", "rosso"], sostituito: ["Sostituito", "neutro"], archiviato: ["Archiviato", "neutro"] };
  const asStato = (s) => { const x = AS_STATI[s] || [s, "neutro"]; return etichettaGC(x[0], x[1]); };
  const asNumero = (v) => (v === null || v === undefined ? "" : Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + " €");
  let asConti = [], asCarnet = [], asSerie = [], asSalti = [], asReg = [], asProv = [], asTab = "registro", asFiltro = { carnet: "", stato: "", testo: "", numero: "", esatto: "", min: "", max: "", fattura: "", anno: oggiRoma().slice(0, 4), senzaFoto: false, senzaFattura: false, attesa: false, verificare: false, annullati: false }, asVisibili = 150, asApertoId = "";
  let asMovimentiRegistro = new Map(), asConfermeRegistro = new Map();
  const AS_PROVA_BENEFICIARIO = "Recupera la copia dell’assegno o la matrice del carnet per identificare il beneficiario.";
  const asConfermaPendente = (x, conferme) => {
    const conferma = conferme.get(x.movimento_id);
    return conferma && !conferma.confermato_il ? conferma : null;
  };
  const asDaRiconciliare = (x, conferme) => Boolean(x && (x.stato !== "riconciliato" || asConfermaPendente(x, conferme)));
  const asBeneficiarioManca = (x) => ![x.beneficiario, x.fornitore, x.fornitore_fattura, x.fatture_fornitori].some((nome) => String(nome || "").trim());
  const asIstruzioneBeneficiario = (x) => x.foto_presente ? "Verifica il beneficiario sulla foto dell’assegno." : AS_PROVA_BENEFICIARIO;
  const asLeggiConferme = () => tutteLePagine(() => db.from("assegni_da_confermare").select("*").order("collegamento_id"));
  const asMappaConferme = (righe) => new Map(righe.map((x) => [x.movimento_id, x]));
  function asMovimentoRegistro(x) {
    const movimenti = asMovimentiRegistro.get(x.id) || [];
    return movimenti.find((m) => m.movimento_id === x.movimento_id)
      || movimenti.find((m) => asDaRiconciliare(m, asConfermeRegistro)) || movimenti[0];
  }
  const asRegistroDaRiconciliare = (x) => asDaRiconciliare(asMovimentoRegistro(x), asConfermeRegistro);
  const asDataRegistro = (x) => asMovimentoRegistro(x)?.data || x.data_addebito || x.data_emissione || x.data_compilazione || "";
  function asStatoRegistro(x) {
    const m = asMovimentoRegistro(x);
    if (!m) return asStato(x.stato_ciclo);
    if (asConfermaPendente(m, asConfermeRegistro)) return etichettaGC("Associazione da confermare", "giallo");
    if (asDaRiconciliare(m, asConfermeRegistro)) return etichettaGC("Da riconciliare", "giallo");
    return etichettaGC("Riconciliato in banca", "fatto");
  }
  async function asCaricaFoto(file, cartella) {
    const ext = ((file.name.split(".").pop() || "jpg") + "").toLowerCase().replace(/[^a-z0-9]/g, "").slice(0, 5) || "jpg", percorso = cartella + "/" + Date.now() + "." + ext;
    const r = await db.storage.from("assegni").upload(percorso, file, { upsert: false, contentType: file.type || undefined }); if (r.error) throw r.error; return percorso;
  }
  async function asApriFoto(percorso) { const r = await db.storage.from("assegni").createSignedUrl(percorso, 300); if (r.error) { avviso("Foto non aperta: " + r.error.message); return; } window.open(r.data.signedUrl, "_blank", "noopener"); }
  const asErrore = (e) => avviso("Non fatto: " + ((e && e.message) || e));
  const asPulsante = (testo, fn, classe = "sec small", titolo = "") => { const b = el("button", { type: "button", class: classe, title: titolo || testo }, testo); b.addEventListener("click", async () => { b.disabled = true; try { await fn(); } catch (e) { asErrore(e); } b.disabled = false; }); return b; };

  /* ---- Carnet ---- */
  async function caricaCarnet() {
    avviso(""); const [a, b, c, d] = await Promise.all([db.from("conti").select("id,banca,iban").limit(20), db.from("assegni_carnet_riepilogo").select("*").order("data_apertura", { ascending: false }).limit(200),
      db.from("assegni_serie_rilevate").select("*").order("al", { ascending: false }).limit(100), db.from("assegni_salti").select("*").limit(500)]);
    const err = a.error || b.error || c.error || d.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    asConti = a.data || []; asCarnet = b.data || []; asSerie = c.data || []; asSalti = d.data || []; disegnaCarnet();
  }
  const asContoNome = (id) => { const c = asConti.find((x) => x.id === id); return c ? (c.banca || "") + " …" + String(c.iban || "").slice(-6) : ""; };
  function disegnaCarnet() {
    const box = $("cn-corpo"); box.replaceChildren(); const somma = (k) => asCarnet.reduce((t, x) => t + Number(x[k] || 0), 0);
    box.append(cifreGC([["Carnet", String(asCarnet.length)], ["Moduli disponibili", String(somma("disponibili"))], ["Disposto (attesa banca)", asNumero(somma("disposto"))], ["Addebitato e riconciliato", asNumero(somma("addebitato"))], ["Aperto", String(somma("aperti")) + " · " + asNumero(somma("aperto_importo"))]]));
    const f = el("div", { class: "as-form" }), campo = (t, i, tutta) => el("div", tutta ? { class: "tutta" } : {}, el("label", {}, t), i);
    const sc = el("select", { id: "cn-conto", "aria-label": "Conto" }, ...asConti.map((c) => el("option", { value: c.id }, asContoNome(c.id)))); const q5462 = asConti.find((c) => String(c.iban || "").endsWith("005462")); if (q5462) sc.value = q5462.id;
    const inNome = el("input", { type: "text", id: "cn-nome", placeholder: "Nome o codice del carnet" }), inPre = el("input", { type: "text", id: "cn-prefisso", placeholder: "Prefisso o serie (facoltativo)" }), inPrimo = el("input", { type: "text", id: "cn-primo", inputmode: "numeric", placeholder: "Primo numero, con gli zeri" }),
      inQ = el("input", { type: "number", id: "cn-quanti", min: "1", max: "500", placeholder: "Quanti moduli" }), inUlt = el("input", { type: "text", id: "cn-ultimo", inputmode: "numeric", placeholder: "oppure ultimo numero" }), inData = el("input", { type: "date", id: "cn-data", value: hrOggi() }), inNota = el("input", { type: "text", id: "cn-nota", placeholder: "Nota (facoltativa)" });
    f.append(campo("Conto", sc), campo("Nome o codice", inNome), campo("Prefisso / serie", inPre), campo("Primo numero (con gli zeri)", inPrimo), campo("Quantità dei moduli", inQ), campo("oppure ultimo numero", inUlt), campo("Data di apertura", inData), campo("Nota", inNota));
    const crea = asPulsante("Crea il carnet e genera gli assegni", async () => {
      if (!inNome.value.trim() || !inPrimo.value.trim()) { avviso("Servono il nome e il primo numero."); return; }
      const r = await db.rpc("assegni_carnet_crea", { p_conto: sc.value, p_nome: inNome.value.trim(), p_prefisso: inPre.value.trim(), p_primo: inPrimo.value.trim(), p_quantita: inQ.value ? Number(inQ.value) : null, p_ultimo: inUlt.value.trim() || null, p_apertura: inData.value || null, p_nota: inNota.value.trim() || null });
      if (r.error) { asErrore(r.error); return; } avviso("Carnet creato."); await caricaCarnet();
    }, "small", "Genera in sequenza tutti i numeri, conservando prefisso e zeri iniziali");
    const nuovoCarnet = el("details", { class: "card modulo-compatto" }, el("summary", {}, "Nuovo carnet"), f, el("div", { class: "as-azioni" }, crea)); box.append(nuovoCarnet);
    box.append(el("h3", {}, "Carnet"));
    if (!asCarnet.length) box.append(el("p", { class: "muted" }, "Nessun carnet ancora. Crea il primo qui sopra oppure parti da una serie vista in banca (più sotto)."));
    else box.append(tabellaGC([
      { t: "Carnet", forte: true, v: (x) => x.nome }, { t: "Conto", v: (x) => asContoNome(x.conto_id) }, { t: "Numeri", v: (x) => x.primo_numero + " – " + x.ultimo_numero },
      { t: "Stato", v: (x) => etichettaGC(x.stato, x.stato === "attivo" ? "fatto" : x.stato === "sospeso" ? "giallo" : "neutro") },
      { t: "Disponibili", n: true, v: (x) => x.disponibili }, { t: "Emessi", n: true, v: (x) => x.emessi }, { t: "Riconciliati", n: true, v: (x) => x.riconciliati }, { t: "Annullati", n: true, v: (x) => x.annullati },
      { t: "Disposto", n: true, v: (x) => asNumero(x.disposto) }, { t: "Addebitato", n: true, v: (x) => asNumero(x.addebitato) },
    ], asCarnet, { dettaglio: (x, td) => {
      td.replaceChildren(); const dett = el("div", { class: "fp-dett" }), box2 = el("div", {});
      dett.append(cifreGC([["Moduli", x.moduli_presenti + " di " + x.quantita + (Number(x.moduli_mancanti) ? " (mancano " + x.moduli_mancanti + ")" : "")], ["Compilati", String(x.compilati) + " · " + asNumero(x.totale_compilato)], ["Disposto", asNumero(x.disposto)], ["Addebitato", asNumero(x.addebitato)], ["Annullato", asNumero(x.annullato)], ["Stornato / respinto", String(x.stornati_respinti) + " · " + asNumero(x.stornato)], ["Aperto", String(x.aperti) + " · " + asNumero(x.aperto_importo)], ["Residuo fatture collegate", asNumero(x.residuo_fatture_collegate)]]));
      dett.append(el("p", { class: "muted" }, "Disposto = emessi e non ancora trovati in banca. Addebitato = presenti nell'estratto conto. Stornato = addebiti poi riaccreditati o revocati. Aperto = richiedono ancora prova bancaria o associazione. Aperto il " + (x.data_apertura ? data(x.data_apertura) : "data non indicata") + "."));
      const az = el("div", { class: "as-azioni" });
      az.append(asPulsante("Vedi gli assegni", async () => { asFiltro.carnet = x.carnet_id; ricorda("scheda_s3", "registro-assegni"); sezione("s3"); }, "sec small", "Apre il registro filtrato su questo carnet"));
      if (x.stato === "attivo") az.append(asPulsante("Sospendi", async () => { const r = await db.rpc("assegni_carnet_stato", { p_carnet: x.carnet_id, p_stato: "sospeso" }); if (r.error) throw r.error; await caricaCarnet(); }, "sec small", "Impedisce nuove emissioni senza cancellare nulla"));
      if (x.stato === "sospeso") az.append(asPulsante("Riattiva", async () => { const r = await db.rpc("assegni_carnet_stato", { p_carnet: x.carnet_id, p_stato: "attivo" }); if (r.error) throw r.error; await caricaCarnet(); }));
      if (x.stato !== "archiviato") az.append(asPulsante("Archivia", async () => { const r = await db.rpc("assegni_carnet_stato", { p_carnet: x.carnet_id, p_stato: "archiviato" }); if (r.error) throw r.error; await caricaCarnet(); }, "sec small", "Lo tiene consultabile quando è esaurito"));
      az.append(asPulsante("Annulla il carnet", async () => { if (!confirm("Annullare il carnet? È ammesso solo se nessun assegno è stato emesso.")) return; const m = prompt("Motivo dell'annullamento:") || ""; if (!m.trim()) return; const r = await db.rpc("assegni_carnet_stato", { p_carnet: x.carnet_id, p_stato: "annullato", p_motivo: m }); if (r.error) throw r.error; await caricaCarnet(); }));
      az.append(asPulsante("Stampa registro", async () => { const r = await db.from("assegni_registro").select("numero,stato_ciclo,beneficiario,importo,data_emissione,fatture,fatture_banca").eq("carnet_id", x.carnet_id).order("numero").limit(600); if (r.error) throw r.error; asStampa("Registro del carnet " + x.nome, r.data || []); }));
      az.append(asPulsante("Trova numeri mancanti", async () => { const s = asSalti.filter((y) => y.carnet_id === x.carnet_id); box2.replaceChildren(s.length ? tabellaGC([{ t: "Numero", forte: true, v: (y) => y.numero }, { t: "Segnalazione", v: (y) => y.segnalazione }], s) : el("p", { class: "muted" }, "Nessun salto: la sequenza è regolare.")); }));
      const cop = el("label", { class: "btn small sec" }, "Foto della copertina", el("input", { type: "file", accept: "image/*,application/pdf", hidden: true }));
      cop.querySelector("input").addEventListener("change", async (e) => { const fl = e.target.files[0]; if (!fl) return; try { const pc = await asCaricaFoto(fl, "carnet/" + x.carnet_id); const r = await db.rpc("assegni_carnet_foto", { p_carnet: x.carnet_id, p_dove: "copertina", p_percorso: pc }); if (r.error) throw r.error; avviso("Foto salvata."); await caricaCarnet(); } catch (er) { asErrore(er); } });
      az.append(cop); if (x.foto_copertina) az.append(asPulsante("Apri la copertina", async () => asApriFoto(x.foto_copertina)));
      dett.append(az, box2); td.append(dett);
    } }));
    box.append(el("h3", {}, "Numeri visti in banca"), el("p", { class: "muted" }, "Ogni riga è una serie di assegni (da un numero all'altro) che la banca ha già pagato. Il carnet è il libretto di assegni: crearlo serve a sapere quali moduli sono ancora in bianco o mancano. «Compila il modulo» copia numeri e date nel modulo «Nuovo carnet» qui sopra: tu controlli e premi «Crea il carnet». Non crea nulla da solo e non cambia gli assegni già visti in banca."));
    if (!asSerie.length) box.append(el("p", { class: "muted" }, "Nessun numero visto solo in banca."));
    else box.append(tabellaGC([{ t: "Dal numero", forte: true, v: (x) => x.primo }, { t: "Al numero", v: (x) => x.ultimo }, { t: "In banca", n: true, v: (x) => x.assegni_in_banca }, { t: "Moduli nella serie", n: true, v: (x) => x.moduli_nella_serie }, { t: "Dal", v: (x) => (x.dal ? data(x.dal) : "") }, { t: "Al", v: (x) => (x.al ? data(x.al) : "") }, { t: "Totale", n: true, v: (x) => asNumero(x.totale) }, { t: "Carnet", v: (x) => (x.in_carnet ? etichettaGC("già in un carnet", "fatto") : etichettaGC("senza carnet", "giallo")) },
      { t: "", az: true, v: (x) => (x.in_carnet ? "" : asPulsante("Compila il modulo", async () => { nuovoCarnet.open = true; inNome.value = "Serie " + x.primo; inPrimo.value = x.primo; inUlt.value = x.ultimo; inQ.value = ""; inNome.scrollIntoView({ block: "center" }); avviso("Modulo compilato con questa serie: controlla i numeri e premi «Crea il carnet»."); }, "sec small", "Riempie il modulo del nuovo carnet con questa serie")) }], asSerie));
  }
  function asStampa(titolo, righe) {
    const w = window.open("", "_blank"); if (!w) { avviso("Il browser ha bloccato la finestra di stampa: consenti i popup."); return; }
    const esc = (v) => String(v ?? "").replace(/[&<>]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;" }[c]));
    w.document.write("<!doctype html><meta charset='utf-8'><title>" + esc(titolo) + "</title><body style='font:13px system-ui;margin:20px'><h2>" + esc(titolo) + "</h2><table border='1' cellspacing='0' cellpadding='4' style='border-collapse:collapse;width:100%'><tr><th>Numero</th><th>Stato</th><th>Beneficiario</th><th>Importo</th><th>Emissione</th><th>Fattura</th></tr>" + righe.map((r) => "<tr><td>" + esc(r.numero) + "</td><td>" + esc((AS_STATI[r.stato_ciclo] || [r.stato_ciclo])[0]) + "</td><td>" + esc(r.beneficiario || "") + "</td><td style='text-align:right'>" + esc(r.importo == null ? "" : Number(r.importo).toFixed(2)) + "</td><td>" + esc(r.data_emissione || "") + "</td><td>" + esc(r.fatture || r.fatture_banca || "") + "</td></tr>").join("") + "</table>");
    w.document.close(); w.focus(); w.print();
  }

  /* ---- Registro assegni ---- */
  async function caricaRegAssegni() {
    avviso(""); const [a, b, c, d, mov, conf] = await Promise.all([tutteLePagine(() => db.from("assegni_registro").select("*").order("numero", { ascending: false })), tutteLePagine(() => db.from("assegni_prima_nota_provvisoria").select("*").order("data_emissione", { ascending: false })),
      db.from("assegni_carnet_riepilogo").select("carnet_id,nome").limit(200), db.from("conti").select("id,banca,iban").limit(20),
      tutteLePagine(() => db.from("assegni_banca").select("assegno_id,movimento_id,stato,data").not("assegno_id", "is", null).order("data", { ascending: false }).order("movimento_id")),
      asLeggiConferme()]);
    const err = a.error || b.error || c.error || d.error || mov.error || conf.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    asMovimentiRegistro = new Map();
    for (const x of mov.data || []) {
      if (!asMovimentiRegistro.has(x.assegno_id)) asMovimentiRegistro.set(x.assegno_id, []);
      asMovimentiRegistro.get(x.assegno_id).push(x);
    }
    asConfermeRegistro = asMappaConferme(conf.data || []);
    asReg = a.data || []; asProv = b.data || []; asCarnet = c.data || []; asConti = d.data || []; asVisibili = 150;
    const apri = ricorda("apri_registro-assegni");
    if (apri) { ricorda("apri_registro-assegni", ""); asTab = "registro"; }
    disegnaRegAssegni();
    if (apri) await asApriScheda(apri);
  }
  function asFiltra(r) {
    const f = asFiltro, q = f.testo.trim().toLowerCase(), num = f.numero.replace(/\D/g, ""), fa = f.fattura.trim().toLowerCase(), imp = Number(r.importo);
    const anno = asDataRegistro(r);
    return (!f.carnet || (f.carnet === "senza" ? !r.carnet_id : r.carnet_id === f.carnet)) && (!f.stato || r.stato_ciclo === f.stato) && (!q || ((r.beneficiario || "") + " " + (r.fornitore || "")).toLowerCase().includes(q))
      && (num.length < 3 || r.numero.includes(num)) && (!f.esatto || (r.importo != null && Math.abs(imp - Number(String(f.esatto).replace(",", "."))) < 0.005)) && (!f.min || (r.importo != null && imp >= Number(String(f.min).replace(",", "."))))
      && (!f.max || (r.importo != null && imp <= Number(String(f.max).replace(",", ".")))) && (!fa || ((r.fatture || "") + " " + (r.fatture_banca || "")).toLowerCase().includes(fa))
      && (!f.anno || !anno || String(anno).startsWith(f.anno)) && (!f.senzaFoto || !r.foto_presente) && (!f.senzaFattura || !(r.fatture || r.fatture_banca))
      && (!f.attesa || r.stato_bancario === "in attesa banca") && (!f.verificare || (asMovimentoRegistro(r) ? asRegistroDaRiconciliare(r) : r.stato_ciclo === "da_verificare")) && (!f.annullati || ["annullato", "respinto", "stornato"].includes(r.stato_ciclo));
  }
  function disegnaRegAssegni() {
    skTabs("rg-tabs", [["registro", "Registro"], ["provvisoria", "Prima nota provvisoria"]], asTab, (k) => { asTab = k; }, disegnaRegAssegni); const box = $("rg-corpo"); box.replaceChildren();
    if (asTab === "provvisoria") {
      const tot = asProv.reduce((t, x) => t + Number(x.importo || 0), 0);
      box.append(cifreGC([["Assegni disposti", String(asProv.length)], ["Totale disposto", asNumero(tot)], ["Senza foto", String(asProv.filter((x) => !x.foto_presente).length)]]));
      box.append(el("p", { class: "muted" }, "Impegni già disposti e non ancora trovati in banca. Questa pagina non cambia il saldo reale della banca: la Prima nota banca nasce solo quando il prelievo è nell'estratto conto."));
      if (!asProv.length) { box.append(el("p", { class: "muted" }, "Nessun assegno disposto in attesa della banca.")); return; }
      box.append(tabellaGC([{ t: "Numero", forte: true, v: (x) => x.numero }, { t: "Emissione", v: (x) => (x.data_emissione ? data(x.data_emissione) : "") }, { t: "Beneficiario", v: (x) => x.beneficiario || "" }, { t: "Importo", n: true, v: (x) => asNumero(x.importo) }, { t: "Fattura / rata", v: (x) => x.fatture || "non associato" },
        { t: "Foto", v: (x) => (x.foto_presente ? etichettaGC("presente", "fatto") : etichettaGC("mancante", "giallo")) }, { t: "Stato", v: (x) => asStato(x.stato_ciclo) }, { t: "Giorni", n: true, v: (x) => x.giorni_da_emissione }, { t: "Prova bancaria", v: (x) => (x.prova_bancaria === "candidata" ? etichettaGC("candidata", "giallo") : etichettaGC("mancante", "neutro")) }], asProv, { clic: (x) => asApriScheda(x.id) })); return;
    }
    // Nuovo assegno emesso (0590): numero, beneficiario, importo e foto; si lega alla fattura da solo se l'importo è uguale; quando l'assegno è incassato lo ritrovi in Prima nota banca cliccando il numero.
    const nn = el("input", { type: "text", inputmode: "numeric", placeholder: "Numero dell'assegno (10 cifre)", "aria-label": "Numero dell'assegno", style: "width:100%" });
    const nb = el("input", { type: "text", placeholder: "Fornitore o beneficiario", "aria-label": "Beneficiario", style: "width:100%;margin-top:4px" });
    const ni = el("input", { type: "text", inputmode: "decimal", placeholder: "Importo", "aria-label": "Importo", style: "width:100%;margin-top:4px" });
    const nc = el("input", { type: "text", placeholder: "Causale (per esempio il numero della fattura)", "aria-label": "Causale", style: "width:100%;margin-top:4px" });
    const nf = el("input", { type: "file", accept: "image/*", capture: "environment", "aria-label": "Foto dell'assegno", style: "margin-top:4px" });
    const salva = pulsanteGC("Salva assegno emesso", async (bt) => {
      const num = nn.value.replace(/\D/g, ""), imp = Number(String(ni.value).replace(",", "."));
      if (num.length < 4) { avviso("Scrivi il numero dell'assegno."); return; } if (!nb.value.trim()) { avviso("Scrivi il beneficiario."); return; } if (!(imp > 0)) { avviso("Scrivi l'importo."); return; }
      bt.disabled = true;
      try {
        let g = await db.from("assegni").select("id").eq("numero", num).maybeSingle(); if (g.error) throw g.error;
        if (!g.data) { const r = await db.rpc("assegni_genera_carnet", { p_primo: num, p_quanti: 1 }); if (r.error) throw r.error; g = await db.from("assegni").select("id").eq("numero", num).maybeSingle(); if (g.error || !g.data) throw new Error("assegno non creato"); }
        const c = await db.rpc("assegno_compila", { p_numero: num, p_beneficiario: nb.value.trim(), p_importo: imp, p_causale: nc.value.trim() || null }); if (c.error) throw c.error;
        if (nf.files[0]) { const pc = await asCaricaFoto(nf.files[0], "assegni/" + g.data.id); const f = await db.rpc("assegno_foto", { p_id: g.data.id, p_lato: "fronte", p_percorso: pc }); if (f.error) throw f.error; }
        const e = await db.rpc("assegno_emetti", { p_id: g.data.id, p_data_compilazione: oggiRoma(), p_data_emissione: oggiRoma(), p_importo: imp, p_beneficiario: nb.value.trim(), p_causale: nc.value.trim() || null, p_soggetto: null, p_nota: null }); if (e.error) throw e.error;
        avviso(String(c.data || "Salvato.") + " Quando l'assegno arriva in banca, lo trovi in Prima nota banca cliccando il numero.", true); await caricaRegAssegni();
      } catch (err) { avviso("Non salvato: " + ((err && err.message) || err)); bt.disabled = false; }
    });
    box.append(el("details", { class: "card rg-emetti", style: "margin:6px 0" }, el("summary", {}, el("b", {}, "Emetti un assegno: foto e numero")), el("p", { class: "muted" }, "Scrivi il numero, il beneficiario e l'importo e scatta la foto. Resta come assegno disposto; quando la banca lo incassa si collega da solo e dalla Prima nota banca si legge il fornitore."), nn, nb, ni, nc, nf, el("div", { class: "row", style: "margin-top:6px" }, salva)));
    const idxFiltri = box.children.length;
    const f = asFiltro, inp = (id, ph, k) => { const i = el("input", { type: "search", id, placeholder: ph, "aria-label": ph, autocomplete: "off" }); i.value = f[k]; i.addEventListener("input", () => { f[k] = i.value; asVisibili = 150; aggiornaListaRegistro(); }); return i; };
    const sc = el("select", { "aria-label": "Carnet" }, el("option", { value: "" }, "Tutti i carnet"), el("option", { value: "senza" }, "Senza carnet (visti in banca)"), ...asCarnet.map((c) => el("option", { value: c.carnet_id }, c.nome))); sc.value = f.carnet; sc.addEventListener("change", () => { f.carnet = sc.value; asVisibili = 150; aggiornaListaRegistro(); });
    const ss = el("select", { "aria-label": "Stato" }, el("option", { value: "" }, "Tutti gli stati"), ...Object.keys(AS_STATI).map((k) => el("option", { value: k }, AS_STATI[k][0]))); ss.value = f.stato; ss.addEventListener("change", () => { f.stato = ss.value; asVisibili = 150; aggiornaListaRegistro(); });
    const anni = [...new Set([oggiRoma().slice(0, 4), ...asReg.map((r) => asDataRegistro(r).slice(0, 4)).filter(Boolean)])].sort().reverse(); const sa = el("select", { "aria-label": "Anno" }, el("option", { value: "" }, "Tutti gli anni"), ...anni.map((a) => el("option", { value: a }, a))); sa.value = f.anno; sa.addEventListener("change", () => { f.anno = sa.value; asVisibili = 150; aggiornaListaRegistro(); });
    const cb = (t, k) => { const i = el("input", { type: "checkbox" }); i.checked = f[k]; i.addEventListener("change", () => { f[k] = i.checked; asVisibili = 150; aggiornaListaRegistro(); }); return el("label", { style: "display:inline-flex;gap:4px;align-items:center;margin-right:10px" }, i, t); };
    // una sola riga: ricerca, cinque spunte rapide, «Azzera» e «Altri filtri» (chiuso); regola dello spazio, 22/11/2026
    const grid = el("div", { class: "fp-filtri" }, ...[["Carnet", sc], ["Stato", ss], ["Anno", sa], ["Numero (da 3 cifre)", inp("rg-num", "Numero assegno", "numero")], ["Fattura", inp("rg-fatt", "Numero fattura", "fattura")], ["Importo esatto", inp("rg-esatto", "Importo esatto", "esatto")], ["Minimo", inp("rg-min", "Importo minimo", "min")], ["Massimo", inp("rg-max", "Importo massimo", "max")]].map(([e, c]) => el("div", {}, el("label", {}, e), c)));
    const az = el("button", { type: "button", class: "sec small" }, "Azzera i filtri"); az.addEventListener("click", () => { Object.assign(asFiltro, { carnet: "", stato: "", testo: "", numero: "", esatto: "", min: "", max: "", fattura: "", anno: "", senzaFoto: false, senzaFattura: false, attesa: false, verificare: false, annullati: false }); disegnaRegAssegni(); });
    box.append(el("div", { class: "rg-rapidi" }, inp("rg-testo", "Beneficiario o fornitore", "testo"), cb("Senza foto", "senzaFoto"), cb("Senza fattura", "senzaFattura"), cb("In attesa banca", "attesa"), cb("Da verificare", "verificare"), cb("Annullati, respinti, stornati", "annullati"), az,
      el("details", { class: "rg-altri" }, el("summary", {}, "Altri filtri"), grid)));
    // telefono: i filtri stanno in un riquadro chiuso, per vedere subito l'elenco (regola spazio, 21/11/2026)
    if (window.innerWidth <= 900) { const det = el("details", { class: "card", style: "margin:6px 0" }, el("summary", { style: "font-weight:700;cursor:pointer" }, "Filtri")); [...box.children].slice(idxFiltri).forEach((k) => det.append(k)); box.append(det); }
    box.append(el("div", { id: "rg-lista" })); aggiornaListaRegistro();
  }
  function aggiornaListaRegistro() {
    const l = $("rg-lista"); if (!l) return; l.replaceChildren(); const r = asReg.filter(asFiltra);
    const aperti = [], altri = [];
    for (const x of r) (asRegistroDaRiconciliare(x) ? aperti : altri).push(x);
    const apertiVisibili = aperti.slice(0, asVisibili), altriVisibili = altri.slice(0, asVisibili - apertiVisibili.length);
    const tot = r.reduce((t, x) => t + Number(x.importo || 0), 0);
    l.append(cifreGC([["Assegni", String(r.length)], ["Totale", asNumero(tot)], ["Senza foto", String(r.filter((x) => !x.foto_presente).length)], ["In attesa banca", String(r.filter((x) => x.stato_bancario === "in attesa banca").length)], ["Da riconciliare", String(aperti.length)]]));
    if (!r.length) { l.append(el("p", { class: "muted" }, "Nessun assegno con questi filtri.")); return; }
    const due = (alto, basso) => el("div", {}, el("div", {}, alto), basso ? el("div", { class: "muted", style: "font-size:.85em" }, basso) : "");
    const colonne = [
      { t: "Numero", forte: true, v: (x) => due(x.numero, x.carnet ? "carnet " + x.carnet : "") },
      { t: "Emesso", v: (x) => due(x.data_emissione ? data(x.data_emissione) : x.data_compilazione ? "compilato " + data(x.data_compilazione) : "—", x.data_addebito ? "addebitato " + data(x.data_addebito) : "") },
      { t: "Beneficiario / fornitore", v: (x) => { const nome = x.beneficiario || x.fornitore; if (nome) return due(nome, x.fornitore && x.beneficiario && x.fornitore !== x.beneficiario ? x.fornitore : ""); if (x.fornitore_fattura) return due(x.fornitore_fattura, "dalla fattura collegata"); if (asRegistroDaRiconciliare(x) && asBeneficiarioManca(x) && !asConfermaPendente(asMovimentoRegistro(x), asConfermeRegistro)) return due("Beneficiario da identificare", asIstruzioneBeneficiario(x)); return due(x.origine === "banca" ? "non scritto" : "", x.origine === "banca" ? "l'estratto non riporta il beneficiario" : ""); } },
      { t: "Importo", n: true, v: (x) => asNumero(x.importo) },
      { t: "Fattura / causale", v: (x) => due(((x.fatture || x.fatture_banca || "") + (x.residuo_fattura != null ? " · residuo " + asNumero(x.residuo_fattura) : "")) || "non associata", x.causale || "") },
      { t: "Stato", v: (x) => el("div", {}, asStatoRegistro(x), " ", etichettaGC(x.foto_presente ? "foto" : "senza foto", x.foto_presente ? "fatto" : "giallo"), (x.sostituisce_numero || x.sostituito_da_numero) ? el("div", { class: "muted", style: "font-size:.85em" }, x.sostituisce_numero ? "sostituisce " + x.sostituisce_numero : "sostituito da " + x.sostituito_da_numero) : "", x.stato_bancario ? el("div", { class: "muted", style: "font-size:.85em" }, x.stato_bancario) : "") },
      { t: "", az: true, v: (x) => asPulsante("Apri", async () => asApriScheda(x.id), "small", "Compila, foto, fattura, annulla, storna, storico") },
    ];
    const clic = (x) => asApriScheda(x.id);
    if (apertiVisibili.length) l.append(el("section", { "aria-labelledby": "rg-da-riconciliare" },
      el("h3", { id: "rg-da-riconciliare" }, "Assegni da riconciliare"), tabellaGC(colonne, apertiVisibili, { clic, classe: () => "giallo" })));
    if (altriVisibili.length) l.append(el("section", { "aria-labelledby": "rg-altri-assegni" },
      el("h3", { id: "rg-altri-assegni" }, "Altri assegni"), tabellaGC(colonne, altriVisibili, { clic })));
    const restanti = r.length - apertiVisibili.length - altriVisibili.length;
    if (restanti) { const b = el("button", { type: "button", class: "sec" }, "Mostra altri (" + restanti + ")"); b.addEventListener("click", () => { asVisibili += 150; aggiornaListaRegistro(); }); l.append(b); }
  }
  async function asApriScheda(id) {
    const dlg = $("rg-dialog"); asApertoId = id; const rr = await db.from("assegni_registro").select("*").eq("id", id).maybeSingle(); if (rr.error || !rr.data) { avviso("Assegno non trovato."); return; } const x = rr.data;
    const [st, af, ca, rc] = await Promise.all([db.from("assegni_storico").select("*").eq("assegno_id", id).order("quando", { ascending: false }).limit(200), db.from("assegni_fatture").select("fattura_id,importo,fatture(numero,data,totale)").eq("assegno_id", id).limit(50),
      db.from("assegni_candidati_banca").select("*").eq("assegno_id", id).limit(20), db.from("assegni_riconciliazioni").select("*").eq("assegno_id", id).limit(20)]);
    dlg.replaceChildren(); const ricarica = async () => { await caricaRegAssegni(); await asApriScheda(id); };
    const chiudi = el("button", { type: "button", class: "sec small" }, "Chiudi"); chiudi.addEventListener("click", () => dlg.close());
    dlg.append(el("div", { class: "as-testa" }, el("div", {}, el("b", {}, "Assegno " + x.numero), " ", asStatoRegistro(x), el("div", { class: "muted" }, [x.carnet ? "carnet " + x.carnet : "senza carnet", x.conto ? "conto …" + x.conto : "", x.origine === "banca" ? "rilevato da banca" : ""].filter(Boolean).join(" · "))), chiudi));
    const corpo = el("div", { class: "as-corpo" }); dlg.append(corpo);
    if (x.stato_ciclo === "documento_mancante") corpo.append(el("div", { class: "as-avviso" }, "Documento mancante: manca la foto del fronte. L'assegno è salvato ma resta da completare."));
    const movimento = asMovimentoRegistro(x);
    if (asDaRiconciliare(movimento, asConfermeRegistro) && !asConfermaPendente(movimento, asConfermeRegistro) && asBeneficiarioManca(x)) {
      corpo.append(el("div", { class: "as-avviso" }, el("b", {}, "Beneficiario da identificare"), el("div", {}, asIstruzioneBeneficiario(x))));
    }
    corpo.append(cifreGC([["Importo", asNumero(x.importo)], ["Quota assegnata a fatture", asNumero(x.quota_assegnata)], ["Residuo fattura", x.residuo_fattura == null ? "—" : asNumero(x.residuo_fattura)], ["Giorni dall'emissione", x.giorni_da_emissione == null ? "—" : String(x.giorni_da_emissione)]]));
    const sb = el("section", {}, el("h3", {}, "Banca"));
    if (x.movimento_id) sb.append(el("p", {}, "Addebito del " + (x.data_addebito ? data(x.data_addebito) : "?") + ": " + (x.movimento_descrizione || "movimento " + x.movimento_id)));
    else sb.append(el("p", { class: "muted" }, "Nessun addebito in banca: l'assegno emesso resta «in attesa banca». La foto prova l'emissione, non il pagamento."));
    (ca.data || []).forEach((c) => { const riga = el("div", { class: "as-azioni" }, el("span", {}, "Candidato: " + data(c.data) + " · " + asNumero(c.importo) + " · " + c.descrizione)); riga.append(asPulsante("Conferma questa riga", async () => { if (!confirm("Confermare che questo prelievo è l'assegno " + x.numero + "?")) return; const r = await db.rpc("assegno_conferma_riconciliazione", { p_id: id, p_movimento: c.movimento_id }); if (r.error) throw r.error; await ricarica(); })); sb.append(riga); });
    (rc.data || []).filter((c) => c.esito === "ambiguo").forEach((c) => sb.append(el("p", { class: "muted" }, "Numero trovato in banca ma da verificare: " + (c.nota || ""))));
    corpo.append(sb);
    const modificabile = !["annullato", "stornato", "respinto", "sostituito", "archiviato", "scaduto"].includes(x.stato_ciclo); const sf = el("section", {}, el("h3", {}, x.importo == null ? "Compila ed emetti" : "Modifica"));
    if (modificabile) {
      const f = el("div", { class: "as-form" }), campo = (t, i, tutta) => el("div", tutta ? { class: "tutta" } : {}, el("label", {}, t), i), val = (v) => (v == null ? "" : v);
      const dC = el("input", { type: "date", value: val(x.data_compilazione) || hrOggi() }), dE = el("input", { type: "date", value: val(x.data_emissione) }), im = el("input", { type: "text", inputmode: "decimal", value: x.importo == null ? "" : String(x.importo).replace(".", ",") }), be = el("input", { type: "text", value: val(x.beneficiario) }), ce = el("input", { type: "text", value: val(x.causale) }), no = el("input", { type: "text", value: val(x.nota) });
      f.append(campo("Data di compilazione", dC), campo("Data di emissione", dE), campo("Importo esatto", im), campo("Beneficiario", be), campo("Causale", ce, true), campo("Note", no, true));
      const riconc = x.stato_ciclo === "pagato_riconciliato";
      sf.append(f); if (riconc) sf.append(el("p", { class: "muted" }, "Assegno già riconciliato: i dati originali non si sovrascrivono. Ogni correzione crea una rettifica con motivo; se cambia l'importo la riconciliazione torna «Da verificare»."));
      sf.append(el("div", { class: "as-azioni" }, asPulsante(riconc ? "Registra la rettifica" : "Salva", async () => {
        const imp = Number(String(im.value).replace(",", "."));
        if (riconc) {
          const m = prompt("Motivo della rettifica:") || ""; if (!m.trim()) return; const campi = [["importo", im.value.replace(",", "."), x.importo == null ? "" : String(x.importo)], ["beneficiario", be.value, x.beneficiario || ""], ["causale", ce.value, x.causale || ""], ["nota", no.value, x.nota || ""]];
          for (const [k, v, old] of campi) if (String(v) !== String(old) && String(v) !== "") { const r = await db.rpc("assegno_rettifica", { p_id: id, p_campo: k, p_valore: String(v), p_motivo: m }); if (r.error) throw r.error; }
        } else { const r = await db.rpc("assegno_emetti", { p_id: id, p_data_compilazione: dC.value || null, p_data_emissione: dE.value || null, p_importo: imp, p_beneficiario: be.value, p_causale: ce.value || null, p_soggetto: x.soggetto_id || null, p_nota: no.value || null }); if (r.error) throw r.error; }
        await ricarica();
      }, "small", "Importo al centesimo; senza data di emissione resta «compilato»")));
    } else sf.append(el("p", { class: "muted" }, "Assegno «" + (AS_STATI[x.stato_ciclo] || [x.stato_ciclo])[0] + "»: niente modifiche."));
    corpo.append(sf);
    const sfo = el("section", {}, el("h3", {}, "Foto (fronte e retro)")), az = el("div", { class: "as-azioni" });
    [["fronte", x.foto_fronte], ["retro", x.foto_retro]].forEach(([lato, pc]) => {
      const lb = el("label", { class: "btn small sec" }, pc ? "Sostituisci la foto del " + lato : "Carica la foto del " + lato, el("input", { type: "file", accept: "image/*,application/pdf", hidden: true }));
      lb.querySelector("input").addEventListener("change", async (e) => { const fl = e.target.files[0]; if (!fl) return; try { const p2 = await asCaricaFoto(fl, "assegni/" + id); const r = await db.rpc("assegno_foto", { p_id: id, p_lato: lato, p_percorso: p2 }); if (r.error) throw r.error; await ricarica(); } catch (er) { asErrore(er); } });
      az.append(lb); if (pc) az.append(asPulsante("Apri il " + lato, async () => asApriFoto(pc)));
    });
    sfo.append(az); corpo.append(sfo);
    const sfa = el("section", {}, el("h3", {}, "Fattura o rata")); const leg = af.data || [];
    leg.forEach((l) => { const riga = el("div", { class: "as-azioni" }, el("span", {}, "Fattura " + ((l.fatture || {}).numero || "") + " del " + (((l.fatture || {}).data) ? data(l.fatture.data) : "") + " · totale " + asNumero((l.fatture || {}).totale) + " · quota " + asNumero(l.importo)));
      if (x.stato_ciclo !== "pagato_riconciliato") riga.append(asPulsante("Togli", async () => { const m = prompt("Motivo:") || ""; if (!m.trim()) return; const r = await db.rpc("assegno_dissocia_fattura", { p_id: id, p_fattura: l.fattura_id, p_motivo: m }); if (r.error) throw r.error; await ricarica(); })); sfa.append(riga); });
    if (!leg.length) sfa.append(el("p", { class: "muted" }, x.fatture_banca ? "Fattura collegata dalla banca: " + x.fatture_banca : "Nessuna fattura associata."));
    if (x.soggetto_id && x.importo != null && modificabile) {
      const cand = el("div", {}); const b = asPulsante("Mostra le fatture del fornitore", async () => { const r = await db.from("fatture").select("id,numero,data,totale").eq("soggetto_id", x.soggetto_id).order("data", { ascending: false }).limit(40); if (r.error) throw r.error; cand.replaceChildren(tabellaGC([{ t: "Fattura", forte: true, v: (y) => y.numero }, { t: "Data", v: (y) => data(y.data) }, { t: "Totale", n: true, v: (y) => asNumero(y.totale) }, { t: "", az: true, v: (y) => asPulsante("Associa", async () => { const q = prompt("Quota di questo assegno per la fattura " + y.numero + " (vuoto = tutto il possibile):", ""); const rr2 = await db.rpc("assegno_associa_fattura", { p_id: id, p_fattura: y.id, p_quota: q ? Number(String(q).replace(",", ".")) : null }); if (rr2.error) throw rr2.error; await ricarica(); }) }], r.data || [])); });
      sfa.append(el("div", { class: "as-azioni" }, b), cand);
    } else if (modificabile) sfa.append(el("p", { class: "muted" }, "Per associare una fattura servono l'importo e il fornitore."));
    corpo.append(sfa);
    const sz = el("section", {}, el("h3", {}, "Azioni")), az2 = el("div", { class: "as-azioni" });
    if (!["pagato_riconciliato", "annullato", "stornato", "respinto"].includes(x.stato_ciclo) && !x.movimento_id) az2.append(asPulsante("Annulla l'assegno", async () => { const m = prompt("Motivo dell'annullamento (il numero resta consumato):") || ""; if (!m.trim()) return; const r = await db.rpc("assegno_annulla", { p_id: id, p_motivo: m }); if (r.error) throw r.error; await ricarica(); }));
    if (x.stato_ciclo === "pagato_riconciliato") { az2.append(asPulsante("Storna", async () => { const m = prompt("Motivo dello storno:") || ""; if (!m.trim()) return; const r = await db.rpc("assegno_storna", { p_id: id, p_motivo: m, p_movimento_storno: null, p_respinto: false }); if (r.error) throw r.error; await ricarica(); }), asPulsante("Segna respinto", async () => { const m = prompt("Motivo (assegno respinto):") || ""; if (!m.trim()) return; const r = await db.rpc("assegno_storna", { p_id: id, p_motivo: m, p_movimento_storno: null, p_respinto: true }); if (r.error) throw r.error; await ricarica(); })); }
    if (["annullato", "stornato", "respinto", "scaduto"].includes(x.stato_ciclo) && !x.sostituito_da_numero) az2.append(asPulsante("Crea sostitutivo", async () => { const l = await db.from("assegni").select("id,numero").eq("stato_ciclo", "disponibile").order("numero").limit(30); if (l.error) throw l.error; const lista = l.data || []; if (!lista.length) { avviso("Non ci sono moduli liberi: crea o apri un carnet."); return; } const n = prompt("Numero del modulo sostitutivo (liberi: " + lista.slice(0, 10).map((y) => y.numero).join(", ") + "…):", lista[0].numero) || ""; const t = lista.find((y) => y.numero === n.trim()); if (!t) { avviso("Numero non libero."); return; } const r = await db.rpc("assegno_sostituisci", { p_vecchio: id, p_nuovo: t.id }); if (r.error) throw r.error; await ricarica(); }));
    if (x.fatture || x.fatture_banca) az2.append(asPulsante("Vedi le fatture", async () => { dlg.close(); ricorda("scheda_s2", "fatture"); sezione("s2"); }, "sec small", "Apre l'elenco delle fatture"));
    sz.append(az2); corpo.append(sz);
    const ss2 = el("section", {}, el("h3", {}, "Storico")); const h = st.data || [];
    ss2.append(h.length ? tabellaGC([{ t: "Quando", v: (y) => new Date(y.quando).toLocaleString("it-IT", { dateStyle: "short", timeStyle: "short" }) }, { t: "Chi", v: (y) => y.utente }, { t: "Cosa", v: (y) => y.azione + (y.campo ? " · " + y.campo : "") }, { t: "Prima", v: (y) => y.prima || "" }, { t: "Dopo", v: (y) => y.dopo || "" }, { t: "Motivo", v: (y) => [y.motivo, y.effetto].filter(Boolean).join(" — ") }], h) : el("p", { class: "muted" }, "Nessuna modifica registrata."));
    corpo.append(ss2); if (!dlg.open) dlg.showModal();
  }

  /* COLLEGAMENTI e AUTO E CONDUCENTI (19/11/2026) */
  const CL_STATO = { ok: ["In regola", "fatto"], attenzione: ["Da guardare", "giallo"], fermo: ["Fermo", "rosso"] };
  async function caricaCollegamenti() {
    avviso(""); const box = $("cgm-corpo"); box.replaceChildren();
    const r = await db.rpc("collegamenti_stato");
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const righe = r.data || [];
    const aree = [...new Set(righe.map((x) => x.area))];
    box.append(cifreGC([["Voci controllate", String(righe.length)], ["Da guardare", String(righe.filter((x) => x.stato === "attenzione").length)], ["Ferme", String(righe.filter((x) => x.stato === "fermo").length)]]));
    aree.forEach((a) => {
      box.append(el("h3", { style: "margin:1rem 0 .4rem" }, a));
      box.append(tabellaGC([
        { t: "Voce", forte: true, v: (x) => x.voce },
        { t: "Valore", n: true, v: (x) => el("b", {}, x.valore) },
        { t: "Stato", v: (x) => etichettaGC((CL_STATO[x.stato] || [x.stato, "neutro"])[0], (CL_STATO[x.stato] || [x.stato, "neutro"])[1]) },
      ], righe.filter((x) => x.area === a), { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.nota || "Nessuna nota."), x.aggiornato ? el("p", { class: "muted" }, "Aggiornato: " + new Date(x.aggiornato).toLocaleString("it-IT", { timeZone: "Europe/Rome" })) : "")); } }));
    });
  }

  let cdRighe = [], cdCerca = "";
  async function caricaConducenti(targaAperta = "", esito = "") {
    avviso("");
    const r = await db.from("veicoli_conducenti_elenco").select("*").eq("veicolo_personale", false).order("verbali", { ascending: false, nullsFirst: false });
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    cdRighe = r.data || []; disegnaConducenti(targaAperta, esito);
  }
  function disegnaConducenti(targaAperta, esito) {
    const box = $("cd-corpo"); box.replaceChildren();
    const ce = el("input", { type: "search", placeholder: "Targa o intestatario", autocomplete: "off", "aria-label": "Cerca" }); ce.value = cdCerca; box.append(skFiltro(["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { cdCerca = ce.value; out.replaceChildren(); const q = cdCerca.trim().toLowerCase();
      const r = cdRighe.filter((x) => !q || ((x.targa || "") + " " + (x.intestatari || "")).toLowerCase().includes(q));
      out.append(cifreGC([["Targhe", String(r.length)], ["Verbali", String(r.reduce((t, x) => t + Number(x.verbali || 0), 0))], ["Verbali senza conducente indicato", String(r.reduce((t, x) => t + Number(x.verbali_senza_conducente || 0), 0))]]));
      out.append(tabellaGC([
        { t: "Targa", forte: true, v: (x) => x.targa },
        { t: "Intestato a", v: (x) => x.intestatari || "—" },
        { t: "Verbali", n: true, v: (x) => x.verbali || 0 },
        { t: "Conducente", v: (x) => vediConducente(x) },
        { t: "Senza conducente", n: true, v: (x) => x.verbali_senza_conducente || 0 },
      ], r, { aperta: (x) => x.targa === targaAperta, dettaglio: (x, td) => cdDettaglio(x, td, x.targa === targaAperta ? esito : "") })); };
    ce.addEventListener("input", () => { targaAperta = ""; esito = ""; vai(); }); vai();
  }
  function vediConducente(x) {
    if (x.conducente_attuale) return etichettaGC(x.conducente_attuale, "fatto");
    if (Number(x.assegnazioni) > 0) return etichettaGC("Vedi storico", "info");
    return etichettaGC("Da indicare", "giallo");
  }
  async function cdDettaglio(x, td, esito) {
    td.replaceChildren(el("p", { class: "muted" }, "Carico…"));
    const r = await db.from("veicoli_conducenti").select("*").eq("targa", x.targa).is("annullato_il", null).order("dal", { ascending: false });
    if (r.error) { td.replaceChildren(el("p", { class: "muted" }, "Lettura non riuscita: " + r.error.message)); return; }
    const lista = r.data || [], dov = el("div", { class: "fp-dett" });
    if (lista.length) dov.append(tabellaGC([
      { t: "Conducente", forte: true, v: (c) => c.conducente },
      { t: "Dal", v: (c) => data(c.dal) }, { t: "Al", v: (c) => (c.al ? data(c.al) : "in corso") },
      { t: "Fonte", v: (c) => c.fonte + (c.nota ? " · " + c.nota : "") },
      { t: "Azioni", az: true, v: (c) => { const w = el("span", {});
        if (!c.al) w.append(pulsanteGC("Chiudi", async () => { const d = prompt("Fino a che giorno guidava? (aaaa-mm-gg)", new Date().toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" })); if (!d) return; const e = await db.rpc("conducente_chiudi", { p_id: c.id, p_al: d }); if (e.error) { avviso("Non chiuso: " + e.error.message); return; } await caricaConducenti(x.targa, "Periodo chiuso."); }, "btn small"), " ");
        w.append(pulsanteGC("Annulla", async () => { const m = prompt("Perché annulli? (resta nello storico)"); if (!m) return; const e = await db.rpc("conducente_annulla", { p_id: c.id, p_motivo: m }); if (e.error) { avviso("Non annullato: " + e.error.message); return; } await caricaConducenti(x.targa, "Assegnazione annullata."); }, "btn small"));
        return w; } },
    ], lista));
    else dov.append(el("p", {}, "Nessun conducente scritto per questa targa."));
    const nome = el("input", { type: "text", placeholder: "Nome e cognome", "aria-label": "Conducente" }), dal = el("input", { type: "date", "aria-label": "Dal" }), al = el("input", { type: "date", "aria-label": "Al (vuoto = in corso)" }),
      fonte = el("input", { type: "text", placeholder: "Fonte: documento, messaggio, parola del titolare", "aria-label": "Fonte" }), nota = el("input", { type: "text", placeholder: "Nota (facoltativa)", "aria-label": "Nota" });
    const stato = el("p", { class: "msg", role: "status", "aria-atomic": "true" }, esito);
    stato.hidden = !esito;
    const mostraEsito = (testo) => { stato.hidden = false; stato.textContent = testo; };
    const salva = el("button", { class: "btn small", type: "submit" }, "Salva conducente");
    const modulo = el("form", {}, skFiltro(["Conducente", nome], ["Dal", dal], ["Al (vuoto = in corso)", al], ["Fonte (obbligatoria)", fonte], ["Nota", nota]), salva, stato);
    modulo.addEventListener("submit", async (evento) => {
      evento.preventDefault();
      if (salva.disabled) return;
      const mancanti = [[nome, "il nome del conducente"], [dal, "la data di inizio"], [fonte, "la fonte"]].filter(([campo]) => !campo.value.trim());
      if (mancanti.length) {
        mostraEsito("Compila " + mancanti.map(([, voce]) => voce).join(", ") + ".");
        mancanti[0][0].focus();
        return;
      }
      if (al.value && al.value < dal.value) {
        mostraEsito("La data di fine deve essere uguale o successiva alla data di inizio.");
        al.focus();
        return;
      }
      const sovrapposto = lista.find((c) => (!al.value || c.dal <= al.value) && (!c.al || c.al >= dal.value));
      if (sovrapposto) {
        mostraEsito("Periodo già assegnato a " + sovrapposto.conducente + " dal " + data(sovrapposto.dal) +
          (sovrapposto.al ? " al " + data(sovrapposto.al) + "." : " ed è ancora in corso."));
        return;
      }
      salva.disabled = true;
      mostraEsito("Salvataggio in corso…");
      try {
        const { error } = await db.rpc("conducente_assegna", {
          p_targa: x.targa, p_conducente: nome.value.trim(), p_dal: dal.value, p_al: al.value || null,
          p_fonte: fonte.value.trim(), p_nota: nota.value.trim() || null,
        });
        if (error) throw error;
      } catch (errore) {
        mostraEsito("Salvataggio non riuscito. " + (errore.message || "Riprova tra poco."));
        salva.disabled = false;
        return;
      }
      modulo.reset();
      mostraEsito("Conducente salvato.");
      salva.disabled = false;
      await caricaConducenti(x.targa, "Conducente salvato.");
    });
    dov.append(el("h4", { style: "margin:.6rem 0 .3rem" }, "Aggiungi chi guidava"), modulo);
    td.replaceChildren(dov);
  }

  /* IMPOSTAZIONI HACCP e HOME REPARTI (19/11/2026): conteggi veri dalla vista lotti_haccp_stato, nessun dato inventato */
  const LH_STATO = { ok: ["In regola", "fatto"], attenzione: ["Da fare", "giallo"] };
  async function caricaLottiHaccp(pagina, boxId) {
    avviso(""); const box = $(boxId); box.replaceChildren();
    const r = await db.from("lotti_haccp_stato").select("*").eq("pagina", pagina).order("ordine");
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return null; }
    return { box, righe: r.data || [] };
  }
  async function caricaImpHaccp() {
    const d = await caricaLottiHaccp("impostazioni", "ih-corpo"); if (!d) return;
    const { box, righe } = d;
    box.append(cifreGC([["Voci", String(righe.length)], ["Da fare", String(righe.filter((x) => x.stato === "attenzione").length)]]));
    [...new Set(righe.map((x) => x.area))].forEach((a) => {
      box.append(el("h3", { style: "margin:1rem 0 .4rem" }, a));
      box.append(tabellaGC([
        { t: "Voce", forte: true, v: (x) => x.voce },
        { t: "Quanti", n: true, v: (x) => el("b", {}, String(x.valore)) },
        { t: "Stato", v: (x) => etichettaGC((LH_STATO[x.stato] || [x.stato || "", ""])[0], (LH_STATO[x.stato] || [])[1] || "") },
        { t: "Pagina", az: true, v: (x) => hcLink("Apri ›", x.vai) },
      ], righe.filter((x) => x.area === a), { dettaglio: (x, td) => { td.replaceChildren(el("div", { class: "fp-dett" }, el("p", {}, x.nota || "Nessuna nota."))); } }));
    });
  }
  async function caricaHomeReparti() {
    const box = $("hr-corpo");
    const apri = (percorso) => () => vaiA(percorso);
    const gruppi = [
      ["Controlli del giorno", [
        ["Apertura", "Controlli prima del servizio", () => apriFaseHaccp("apertura")],
        ["Servizio", "Temperature e lavorazioni", () => apriFaseHaccp("servizio")],
        ["Chiusura", "Pulizie e controlli finali", () => apriFaseHaccp("chiusura")],
        ["Sanificazione", "Punti del piano di pulizia", () => apriFaseHaccp("sanificazione")],
        ["Abbattimento", "Registro dei controlli del freddo", () => apriFaseHaccp("abbattimento")],
        ["Non conformità", "Anomalie e azioni correttive", () => apriFaseHaccp("")],
      ]],
      ["Merci e produzioni", [
        ["Carico merci", "Fatture, partite e lotti da verificare", apri("s14/ricezione")],
        ["Fornitori", "Anagrafica e associazioni", apri("s14/associa")],
        ["Preparazioni", "Ricette e produzione", apri("s14/ricette")],
        ["Rintracciabilità", "Archivio dei lotti prodotti", apri("s15/archivio")],
        ["Libro allergeni", "Ingredienti, allergeni e tracce", apri("s15/allergeni")],
        ["Etichette", "Stampa dei lotti prodotti", apri("s15/etichette")],
      ]],
      ["Registri e documenti", [
        ["Archivio documentale", "Documenti aziendali", () => vaiAPannello("archiviodoc")],
        ["Lavagna magazzino", "Richieste da prelevare", apri("s14/lavagna")],
        ["Ordini", "Carrello e forniture", apri("s14/ordini")],
        ["Scorte minime", "Giacenze da controllare", apri("s14/scorte")],
        ["Smaltimenti", "Registro delle uscite", apri("s15/smaltimenti")],
      ]],
    ];
    const dati = el("div", { "aria-live": "polite" });
    box.replaceChildren(dati, ...gruppi.map(([titolo, voci]) =>
      el("section", { class: "lavoro-gruppo" }, el("h3", {}, titolo),
        el("div", { class: "lavoro-scorciatoie" }, voci.map(([nome, descrizione, azione]) => {
          const b = el("button", { type: "button", class: "lavoro-scorciatoia" },
            el("strong", {}, nome), el("small", {}, descrizione));
          b.addEventListener("click", azione);
          return b;
        })))));
    const r = await db.from("lotti_haccp_stato").select("voce,valore").eq("pagina", "home").order("ordine");
    if (r.error) { dati.textContent = "Conteggi non disponibili."; return; }
    if (r.data?.length) dati.append(cifreGC(r.data.map((x) => [x.voce, String(x.valore)])));
  }

  /* ARCHIVIO DOLCE (19/11/2026): ricettario sorgente immutabile (public/archivio_dolce.json, 217 ricette + 32 preparazioni base) */
  let adDati = null, adItems = [], adPerId = new Map(), adColl = [], adOper = [], adCostruito = false, adAperto = "";
  const ad = { q: "", scope: "recipe", fonte: "", tipo: "", ord: "number", visibili: 30, tema: "chiaro" };
  const adNorm = (v) => String(v ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLocaleLowerCase("it");
  const adTipo = (v) => String(v || "Non indicata").replace(/^[^\p{L}\p{N}]+/u, "").trim();
  const adConfronta = new Intl.Collator("it", { sensitivity: "base", numeric: true }).compare;
  // una parola della ricerca combacia se è contenuta nel testo oppure (da 5 lettere) se una parola del testo inizia con la sua radice: «lampone» trova «lamponi»
  const adToken = (testo, t) => { if (testo.includes(t)) return true; if (t.length < 5) return false; const radice = t.slice(0, -1); return testo.split(/[^\p{L}\p{N}]+/u).some((p) => p.startsWith(radice)); };
  async function caricaArchivioDolce() {
    avviso("");
    if (!adDati) {
      try { const r = await fetch("archivio_dolce.json", { cache: "no-cache" }); if (!r.ok) throw new Error("file non trovato (" + r.status + ")"); adDati = await r.json(); }
      catch (e) { avviso("L'archivio delle ricette non si legge: " + e.message); return; }
      adItems = [...adDati.recipes, ...adDati.components]; adPerId = new Map(adItems.map((x) => [x.id, x]));
      adItems.forEach((x) => { x._cerca = adNorm([x.name, x.source, x.type, x.components, x.parentRecipe, x.ingredients, x.notes, x.procedure].join(" ")); });
      ad.tema = ricorda("archivio_dolce_tema") === "scuro" ? "scuro" : "chiaro";
    }
    const [c, r] = await Promise.all([db.from("ricette_archivio_collegamenti").select("*").eq("attivo", true).limit(1000), db.from("ricette_elenco").select("id,nome,fonte,nascosta").limit(1000)]);
    adColl = c.error ? [] : c.data || []; adOper = r.error ? [] : r.data || [];
    disegnaArchivioDolce();
    const ap = ricorda("apri_archivio-dolce"); if (ap) { ricorda("apri_archivio-dolce", ""); apriSchedaDolce(ap); }
  }
  function adFiltrati() {
    const tok = adNorm(ad.q).split(/\s+/).filter(Boolean);
    const r = adItems.filter((x) => (ad.scope === "all" || x.kind === ad.scope) && (!ad.fonte || x.source === ad.fonte) && (!ad.tipo || adTipo(x.type) === ad.tipo) && tok.every((t) => adToken(x._cerca, t)));
    return r.sort((a, b) => ad.ord === "name" ? adConfronta(a.name, b.name) : ad.ord === "source" ? adConfronta(a.source, b.source) || adConfronta(a.name, b.name) : a.kind !== b.kind ? (a.kind === "recipe" ? -1 : 1) : a.number - b.number);
  }
  function disegnaArchivioDolce() {
    const box = $("ard-corpo"); const m = adDati.meta;
    if (!adCostruito) {
      adCostruito = true; box.replaceChildren();
      const radice = el("div", { class: "ard", id: "ard-radice" }); box.append(radice);
      const tema = el("button", { type: "button", class: "ard-btn", id: "ard-tema", "aria-label": "Cambia tema chiaro o scuro" }, "Tema"); tema.addEventListener("click", () => { ad.tema = ad.tema === "scuro" ? "chiaro" : "scuro"; ricorda("archivio_dolce_tema", ad.tema); radice.dataset.tema = ad.tema; const d = $("ard-dialog"); if (d) d.dataset.tema = ad.tema; });
      radice.append(el("div", { class: "ard-testa" }, el("div", {}, el("h2", { class: "ard-titolo" }, "Archivio ", el("em", {}, "Dolce")), el("p", { class: "muted", style: "margin:.3rem 0 0;color:var(--muted);font-family:system-ui,sans-serif;font-size:.88rem" }, "Le ricette del ricettario Ceraldi come sono scritte nel file originale: nulla è corretto né completato.")), el("div", { style: "display:flex;gap:10px;align-items:center" }, el("div", { class: "ard-num" }, String(m.recipeCount), el("small", {}, "ricette")), tema)));
      const cerca = el("input", { type: "search", id: "ard-cerca", placeholder: "Cerca per nome, ingrediente, fonte, nota…", autocomplete: "off", "aria-label": "Cerca nelle ricette" });
      const seg = el("div", { class: "ard-seg", role: "group", "aria-label": "Che cosa mostrare" });
      [["recipe", "Ricette (" + m.recipeCount + ")"], ["component", "Basi (" + m.componentCount + ")"], ["all", "Tutto (" + m.searchableItemCount + ")"]].forEach(([k, n]) => { const b = el("button", { type: "button", "data-scope": k, "aria-pressed": String(ad.scope === k) }, n); b.addEventListener("click", () => { ad.scope = k; ad.visibili = 30; aggiornaDolce(); }); seg.append(b); });
      const fonti = [...new Set(adItems.map((x) => x.source).filter(Boolean))].sort(adConfronta), tipi = [...new Set(adItems.map((x) => adTipo(x.type)).filter(Boolean))].sort(adConfronta);
      const sf = el("select", { id: "ard-fonte", "aria-label": "Fonte" }, el("option", { value: "" }, "Tutte le fonti"), ...fonti.map((v) => el("option", { value: v }, v)));
      const st = el("select", { id: "ard-tipo", "aria-label": "Tipologia" }, el("option", { value: "" }, "Tutte le tipologie"), ...tipi.map((v) => el("option", { value: v }, v)));
      const so = el("select", { id: "ard-ord", "aria-label": "Ordina per" }, el("option", { value: "number" }, "Ordine del file"), el("option", { value: "name" }, "Titolo"), el("option", { value: "source" }, "Fonte"));
      const az = el("button", { type: "button", class: "ard-btn", id: "ard-azzera" }, "Azzera");
      let t = 0; cerca.addEventListener("input", () => { clearTimeout(t); t = setTimeout(() => { ad.q = cerca.value.trim(); ad.visibili = 30; aggiornaDolce(); }, 120); });
      sf.addEventListener("change", () => { ad.fonte = sf.value; ad.visibili = 30; aggiornaDolce(); }); st.addEventListener("change", () => { ad.tipo = st.value; ad.visibili = 30; aggiornaDolce(); }); so.addEventListener("change", () => { ad.ord = so.value; aggiornaDolce(); });
      az.addEventListener("click", () => { Object.assign(ad, { q: "", scope: "recipe", fonte: "", tipo: "", ord: "number", visibili: 30 }); cerca.value = ""; sf.value = ""; st.value = ""; so.value = "number"; aggiornaDolce(); });
      radice.append(el("div", { class: "ard-barra" }, cerca, el("div", { class: "ard-riga" }, seg, sf, st, so, az)));
      radice.append(el("div", { class: "ard-conto", id: "ard-conto", "aria-live": "polite" }), el("div", { class: "ard-griglia", id: "ard-griglia" }), el("div", { id: "ard-altre" }));
      radice.append(el("p", { class: "ard-fonte" }, "File: " + m.sourceFile + " · SHA-256 " + m.sourceSha256));
      const dlg = el("dialog", { class: "ard-dialog", id: "ard-dialog", "aria-label": "Scheda della ricetta" }); radice.append(dlg);
      dlg.addEventListener("close", () => { adAperto = ""; });
    }
    $("ard-radice").dataset.tema = ad.tema; const d0 = $("ard-dialog"); if (d0) d0.dataset.tema = ad.tema;
    aggiornaDolce();
  }
  function aggiornaDolce() {
    const f = adFiltrati(), vis = f.slice(0, ad.visibili);
    document.querySelectorAll("#ard-radice [data-scope]").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.scope === ad.scope)));
    $("ard-conto").textContent = (ad.q ? "Risultati per «" + ad.q + "»: " : "") + f.length + (f.length === 1 ? " risultato" : " risultati");
    const g = $("ard-griglia"); g.replaceChildren();
    if (!vis.length) g.append(el("div", { class: "ard-vuoto" }, el("b", {}, "Nessuna ricetta trovata"), el("div", {}, "Cambia le parole cercate o premi «Azzera».")));
    vis.forEach((x) => {
      const anteprima = (x.ingredients || x.notes || x.procedure || "Informazione non indicata nel file.").replace(/\n/g, " · ");
      const pallini = el("span", { class: "pallini", title: "Ingredienti, procedimento, note" }, ...[x.ingredients, x.procedure, x.notes].map((v) => el("i", { class: v ? "ok" : "" })));
      const ap = el("button", { type: "button", class: "ard-btn", "data-apri": x.id, "aria-label": "Apri " + x.name }, "Apri"); ap.addEventListener("click", () => apriSchedaDolce(x.id));
      g.append(el("article", { class: "ard-card" }, el("div", { class: "k" }, el("span", {}, x.source || "Fonte non indicata"), el("span", {}, adTipo(x.type))), el("h3", {}, x.name), el("p", {}, anteprima), el("div", { class: "pie" }, pallini, ap)));
    });
    const altre = $("ard-altre"); altre.replaceChildren();
    if (vis.length < f.length) { const b = el("button", { type: "button", class: "ard-btn", style: "margin-top:10px" }, "Mostra altre (" + (f.length - vis.length) + ")"); b.addEventListener("click", () => { ad.visibili += 30; aggiornaDolce(); }); altre.append(b); }
  }
  const adRiquadroIngr = (testo) => {
    if (!testo) return el("div", { class: "manca" }, "Ingredienti non indicati nel file.");
    const ul = el("ul", { class: "ingr" });
    testo.split(/\r?\n/).filter((l) => l.trim()).forEach((l) => { const t = l.trim(); const tit = /:$/.test(t) || (/^[\p{Lu}\d\s'’À-ÖØ-Þ.\-/]+$/u.test(t) && t.length < 80 && !/\d\s*(g|gr|kg|ml|l|pz|n°)/i.test(t)); ul.append(el("li", { class: tit ? "tit" : "" }, t)); });
    return ul;
  };
  function adSchedaTesto(x) {
    const m = adDati.meta, p = x.provenance || {};
    return [x.name, (x.source || "Fonte non indicata") + " · " + adTipo(x.type) + (x.kind === "recipe" ? " · ricetta n. " + x.number : " · preparazione base"), "", "INGREDIENTI", x.ingredients || "Ingredienti non indicati nel file.", "", "PROCEDIMENTO", x.procedure || "Procedimento non indicato nel file.", "", "NOTE", x.notes || "Note o descrizione non indicate nel file.", "",
      "Provenienza: " + m.sourceFile + " · " + (p.sheet || "") + " riga " + (p.row ?? "?") + (p.sourceSheet ? " · foglio fonte " + p.sourceSheet + " riga " + p.sourceRow : ""), "SHA-256 " + m.sourceSha256].join("\n");
  }
  function adStampa(x) {
    const w = window.open("", "_blank"); if (!w) { avviso("Il browser ha bloccato la finestra di stampa: consenti i popup per questo sito."); return; }
    const esc = (v) => String(v).replace(/[&<>]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;" }[c]));
    w.document.write("<!doctype html><meta charset='utf-8'><title>" + esc(x.name) + "</title><body style=\"font:15px/1.5 Georgia,serif;margin:24px;max-width:760px\"><pre style=\"white-space:pre-wrap;font:inherit\">" + esc(adSchedaTesto(x)) + "</pre>");
    w.document.close(); w.focus(); w.print();
  }
  function apriSchedaDolce(id) {
    const x = adPerId.get(id); if (!x) return; adAperto = id;
    const dlg = $("ard-dialog"); dlg.replaceChildren(); dlg.dataset.tema = ad.tema;
    const m = adDati.meta, p = x.provenance || {};
    const cp = adItems.filter((c) => c.kind === "component" && x.kind === "recipe" && c.parentRecipe === x.name && c.source === x.source);
    const madre = x.kind === "component" ? adDati.recipes.find((r) => r.name === x.parentRecipe && r.source === x.source) : null;
    const meta = [adTipo(x.type), x.kind === "component" ? "Preparazione base" : "Ricetta n. " + x.number]; if (x.ingredientCount) meta.push(x.ingredientCount + " ingredienti (dato dell'indice)"); if (x.photo) meta.push("Foto: indicatore nel file");
    const chiudi = el("button", { type: "button", "aria-label": "Chiudi la scheda" }, "Chiudi"); chiudi.addEventListener("click", () => dlg.close());
    const stampa = el("button", { type: "button" }, "Stampa"); stampa.addEventListener("click", () => adStampa(x));
    const copia = el("button", { type: "button" }, "Copia il link"); copia.addEventListener("click", async () => { const h = schedaDi("archiviodolce"); const url = location.origin + location.pathname + h + "/" + x.id; try { await navigator.clipboard.writeText(url); copia.textContent = "Link copiato"; } catch { prompt("Copia il link:", url); } });
    dlg.append(el("div", { class: "d-testa" }, el("div", {}, el("div", { class: "d-fonte" }, x.source || "Fonte non indicata"), el("h2", {}, x.name), el("div", { class: "d-meta" }, ...meta.map((v) => el("span", {}, v)))), el("div", { class: "d-az" }, copia, stampa, chiudi)));
    const sx = el("div", {}), dx = el("div", {});
    sx.append(el("section", {}, el("h3", { class: "etich" }, "Ingredienti"), adRiquadroIngr(x.ingredients)));
    if (cp.length) { const c = el("div", { class: "coll" }); cp.forEach((k) => { const b = el("button", { type: "button", "data-apri": k.id }, k.name); b.addEventListener("click", () => apriSchedaDolce(k.id)); c.append(b); }); sx.append(el("section", {}, el("h3", { class: "etich" }, "Preparazioni collegate"), c)); }
    if (madre) { const b = el("button", { type: "button", "data-apri": madre.id }, madre.name); b.addEventListener("click", () => apriSchedaDolce(madre.id)); sx.append(el("section", {}, el("h3", { class: "etich" }, "Ricetta di appartenenza"), el("div", { class: "coll" }, b))); }
    sx.append(operativeDolce(x));
    dx.append(el("section", {}, el("h3", { class: "etich" }, "Procedimento"), x.procedure ? el("div", { class: "proc" }, x.procedure) : el("div", { class: "manca" }, "Procedimento non indicato nel file.")));
    dx.append(el("section", {}, el("h3", { class: "etich" }, "Note e descrizione"), x.notes ? el("div", { class: "nota" }, x.notes) : el("div", { class: "manca" }, "Note o descrizione non indicate nel file.")));
    const diff = x.sourceDifferences && x.sourceDifferences.ingredients;
    if (diff) dx.append(el("section", {}, el("h3", { class: "etich" }, "Differenza interna al file"), el("div", { class: "avviso-diff" }, el("strong", {}, "Il foglio unificato e il foglio fonte riportano ingredienti diversi."), el("div", {}, "Sopra c'è la versione del foglio «" + (p.sheet || "") + "» (riga " + (p.row ?? "?") + "). La versione del foglio «" + (p.sourceSheet || "fonte") + "» (riga " + (p.sourceRow ?? "?") + ") è:"), el("pre", {}, diff.sourceSheet), el("div", { class: "prov", style: "margin-top:6px" }, "Entrambe le versioni restano come nel file: nessuna è stata scelta o corretta."))));
    dx.append(el("section", {}, el("h3", { class: "etich" }, "Provenienza verificabile"), el("div", { class: "prov" }, "File: " + m.sourceFile, el("br"), "Foglio principale: " + (p.sheet || "") + " · riga " + (p.row ?? "?"), p.indexSheet ? el("br") : "", p.indexSheet ? "Indice: " + p.indexSheet + " · riga " + p.indexRow : "", p.sourceSheet ? el("br") : "", p.sourceSheet ? "Foglio fonte: " + p.sourceSheet + " · riga " + p.sourceRow : "", el("br"), "SHA-256: " + m.sourceSha256)));
    dlg.append(el("div", { class: "d-corpo" }, sx, dx));
    if (!dlg.open) dlg.showModal(); dlg.scrollTop = 0;
  }
  // Ricette operative collegate (relazione esplicita per fonte + id) e candidate per nome, mai collegate da sole
  function operativeDolce(x) {
    const box = el("section", {}, el("h3", { class: "etich" }, "Ricetta operativa"));
    const sha = adDati.meta.sourceSha256, nome = (id) => (adOper.find((o) => o.id === id) || {}).nome || "ricetta operativa";
    const legami = adColl.filter((c) => c.source_sha256 === sha && c.kind === x.kind && c.archivio_id === x.id);
    legami.forEach((c) => {
      const op = el("div", { class: "op" }, el("b", {}, nome(c.ricetta_id)), el("div", { class: "prov" }, "Collegata il " + String(c.creato_il).slice(0, 10) + " da " + c.creato_da));
      const ap = el("button", { type: "button" }, "Apri la ricetta operativa"); ap.addEventListener("click", () => { $("ard-dialog").close(); apriRicettaDaId(c.ricetta_id); });
      const sc = el("button", { type: "button" }, "Togli il collegamento"); sc.addEventListener("click", async () => { if (!confirm("Togliere il collegamento? La ricetta operativa e la scheda sorgente non cambiano.")) return; const r = await db.rpc("ricetta_archivio_scollega", { p_id: c.id }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } adColl = adColl.filter((k) => k.id !== c.id); apriSchedaDolce(x.id); });
      op.append(ap, sc); box.append(op);
    });
    const gia = new Set(legami.map((c) => c.ricetta_id));
    const senzaSigla = (v) => adNorm(String(v).replace(/\s*\((base|comune)\)\s*$/i, "")); // «pasta choux (base)» è la ricetta operativa «pasta choux»; le «variante di …» restano fuori
    const cand = adOper.filter((o) => !gia.has(o.id) && senzaSigla(o.nome) === senzaSigla(x.name));
    if (!legami.length && !cand.length) box.append(el("div", { class: "manca" }, "Nessuna ricetta operativa collegata. Se ne esiste una con questo nome, comparirà qui come candidata da confermare."));
    if (cand.length) box.append(el("div", { class: "prov" }, cand.length > 1 ? "Più ricette operative hanno questo nome: scegli quella giusta, nessuna è collegata da sola." : "Una ricetta operativa ha lo stesso nome: è solo una candidata, va confermata."));
    cand.forEach((o) => {
      const op = el("div", { class: "op" }, el("b", {}, o.nome), el("div", { class: "prov" }, "Candidata per nome" + (o.fonte ? " · fonte " + o.fonte : "")));
      const b = el("button", { type: "button" }, "Collega a questa scheda"); b.addEventListener("click", async () => {
        if (!confirm("Collegare «" + o.nome + "» alla scheda sorgente «" + x.name + "» (" + (x.source || "fonte non indicata") + ")?\nIl collegamento non copia dosi, non calcola costi e non cambia nessuna ricetta.")) return;
        b.disabled = true; const r = await db.rpc("ricetta_archivio_collega", { p_ricetta: o.id, p_kind: x.kind, p_id: x.id, p_sha: sha, p_nome: x.name, p_fonte: x.source || null });
        if (r.error) { avviso("Non salvato: " + r.error.message); b.disabled = false; return; }
        const c = await db.from("ricette_archivio_collegamenti").select("*").eq("attivo", true).limit(1000); adColl = c.data || adColl; apriSchedaDolce(x.id);
      });
      op.append(b); box.append(op);
    });
    return box;
  }

  /* UTENTI E ACCESSI (19/11/2026): chi può entrare, PIN dei collaboratori (mai il valore), tentativi sbagliati */
  const UA_VISTE = [["ammessi", "Chi può entrare"], ["pin", "PIN dei collaboratori"], ["errori", "PIN sbagliati"]];
  let uaVista = "ammessi", uaAmmessi = [], uaPin = [], uaErr = [], uaSolo = "attivi";
  const UA_L = lettureLazy({ ammessi: ["amm"], pin: ["pin"], errori: ["err"] }, {
    amm: () => db.from("utenti_ammessi_elenco").select("email,aggiunto_il").order("aggiunto_il").limit(100),
    pin: () => tutteLePagine(() => db.from("accessi_pin_collaboratori").select("*").order("nominativo")),
    err: () => db.from("accessi_pin_errori_giorno").select("*").order("giorno", { ascending: false }).limit(200),
  }, { amm: (d) => { uaAmmessi = d; }, pin: (d) => { uaPin = d; }, err: (d) => { uaErr = d; } });
  const uaMostra = async () => { if (await UA_L.assicura(uaVista)) disegnaUtentiAcc(); };
  async function caricaUtentiAcc() { avviso(""); UA_L.azzera(); uaAmmessi = []; uaPin = []; uaErr = []; await uaMostra(); }
  function disegnaUtentiAcc() {
    skTabs("ua-tabs", UA_VISTE, uaVista, (k) => { uaVista = k; }, uaMostra); const box = $("ua-corpo"); box.replaceChildren();
    if (uaVista === "ammessi") {
      box.append(cifreGC([["Persone ammesse", String(uaAmmessi.length)]]));
      box.append(el("p", { class: "muted" }, "Nel database c'è solo l'elenco di chi può entrare: non ci sono ruoli diversi. Chi è in elenco accede con la sua email."));
      if (!uaAmmessi.length) { box.append(el("p", { class: "muted" }, "Nessun utente letto.")); return; }
      box.append(tabellaGC([{ t: "Email", forte: true, v: (x) => x.email }, { t: "Aggiunto il", v: (x) => (x.aggiunto_il ? data(String(x.aggiunto_il).slice(0, 10)) : "") }], uaAmmessi)); return;
    }
    if (uaVista === "pin") {
      const ss = el("select", { "aria-label": "Chi mostrare" }, el("option", { value: "attivi" }, "Solo chi è in servizio"), el("option", { value: "senza" }, "In servizio senza PIN"), el("option", { value: "tutti" }, "Tutti"));
      ss.value = uaSolo; box.append(skFiltro(["Mostra", ss])); const out = el("div", {}); box.append(out);
      const vai = () => { uaSolo = ss.value; out.replaceChildren(); const att = uaPin.filter((x) => x.attivo), r = uaSolo === "tutti" ? uaPin : uaSolo === "senza" ? att.filter((x) => !x.pin_impostato) : att;
        out.append(cifreGC([["In servizio", String(att.length)], ["Con PIN", String(att.filter((x) => x.pin_impostato).length)], ["Senza PIN", String(att.filter((x) => !x.pin_impostato).length)]]));
        if (!r.length) { out.append(el("p", { class: "muted" }, "Nessuna persona con questo filtro.")); return; }
        out.append(tabellaGC([{ t: "Persona", forte: true, v: (x) => x.nominativo }, { t: "Ruolo", v: (x) => x.ruolo || "" }, { t: "In servizio", v: (x) => (x.attivo ? "sì" : "no") },
          { t: "PIN", v: (x) => (x.pin_impostato ? etichettaGC("impostato", "fatto") : etichettaGC("mancante", x.attivo ? "giallo" : "neutro")) }, { t: "Impostato il", v: (x) => (x.pin_impostato_il ? data(String(x.pin_impostato_il).slice(0, 10)) : "") }], r));
        out.append(el("p", { class: "muted" }, "Il PIN si genera dalla pagina «Portale collaboratori» (area Collaboratori).")); };
      ss.addEventListener("change", vai); vai(); return;
    }
    const tot = uaErr.reduce((t, x) => t + Number(x.n || 0), 0), ieri = new Date(Date.now() - 30 * 864e5).toISOString().slice(0, 10), ultimi = uaErr.filter((x) => x.giorno >= ieri).reduce((t, x) => t + Number(x.n || 0), 0);
    box.append(cifreGC([["Tentativi sbagliati in tutto", String(tot)], ["Negli ultimi 30 giorni", String(ultimi)]]));
    if (!uaErr.length) { box.append(el("p", { class: "muted" }, "Nessun tentativo di PIN sbagliato registrato.")); return; }
    box.append(tabellaGC([{ t: "Giorno", forte: true, v: (x) => data(x.giorno) }, { t: "Dove", v: (x) => x.fonte }, { t: "Tentativi", n: true, v: (x) => x.n }], uaErr));
  }

  /* MUTUI (19/11/2026): finanziamenti, rata per rata, rendiconti e documenti, letti dai PDF della banca */
  const MU_VISTE = [["fin", "Finanziamenti"], ["rate", "Rata per rata"], ["rend", "Rendiconti annuali"], ["doc", "Documenti"]];
  let muVista = "fin", muFin = [], muRate = [], muRend = [], muDoc = [], muAdd = [], muSel = "";
  const MU_L = lettureLazy({ fin: ["fin", "doc"], rate: ["fin", "rate", "add", "doc"], rend: ["fin", "rend", "doc"], doc: ["fin", "doc"] }, {
    fin: () => db.from("mutui_elenco").select("*").order("data_stipula", { ascending: false, nullsFirst: false }).limit(50),
    rate: () => tutteLePagine(() => db.from("mutui_rate_elenco").select("*").order("chiave").order("fase").order("rata_n")),
    rend: () => db.from("mutui_rendiconti").select("*").order("data_rendiconto").limit(200),
    doc: () => tutteLePagine(() => db.from("mutui_documenti_elenco").select("*").order("nome_file")),
    add: () => tutteLePagine(() => db.from("mutui_addebiti_banca").select("*").order("scadenza")),
  }, { fin: (d) => { muFin = d; }, rate: (d) => { muRate = d; }, rend: (d) => { muRend = d; }, doc: (d) => { muDoc = d; }, add: (d) => { muAdd = d; } });
  const muMostra = async () => { if (await MU_L.assicura(muVista)) disegnaMutui(); };
  async function caricaMutui() { avviso(""); MU_L.azzera(); muFin = []; muRate = []; muRend = []; muDoc = []; muAdd = []; await muMostra(); }
  function disegnaMutui() {
    skTabs("mu-tabs", MU_VISTE, muVista, (k) => { muVista = k; }, muMostra); const box = $("mu-corpo"); box.replaceChildren();
    if (!muFin.length) { box.append(el("p", { class: "muted" }, "Nessun mutuo letto nei documenti.")); return; }
    const nome = (c) => { const f = muFin.find((y) => y.chiave === c); return f ? (f.numero || c) + (f.tipo ? " · " + f.tipo : "") : c; };
    const oggi = new Date().toISOString().slice(0, 10), dr = (id) => muDoc.find((y) => y.documento_id === id) || {};
    if (muVista === "fin") {
      const somma = (k) => muFin.reduce((t, x) => t + Number(x[k] || 0), 0);
      box.append(cifreGC([["Finanziamenti", String(muFin.length)], ["Rate addebitate in banca", String(somma("n_addebiti_banca"))], ["Addebitato in banca", euro(somma("totale_addebiti_banca"))], ["Interessi (quietanze)", euro(somma("interessi_pagati"))]]));
      box.append(tabellaGC([
        { t: "Finanziamento", forte: true, v: (x) => x.numero || x.chiave }, { t: "Tipo", v: (x) => x.tipo || "" },
        { t: "Importo", n: true, v: (x) => (x.importo_accordato == null ? "" : euro(x.importo_accordato)) }, { t: "Tasso", n: true, v: (x) => (x.tasso == null ? "" : String(Number(x.tasso)).replace(".", ",") + " %") },
        { t: "Dal", v: (x) => (x.data_stipula ? data(x.data_stipula) : "") }, { t: "Fino al", v: (x) => (x.data_scadenza ? data(x.data_scadenza) : "") },
        { t: "Addebitato in banca", n: true, v: (x) => (x.totale_addebiti_banca == null ? "" : euro(x.totale_addebiti_banca) + " (" + x.n_addebiti_banca + " rate)") },
        { t: "Debito residuo (ultima quietanza)", n: true, v: (x) => (x.debito_residuo == null ? "" : euro(x.debito_residuo) + " al " + data(x.ultimo_addebito)) },
        { t: "Stato", v: (x) => (x.estinto_il ? etichettaGC("estinto il " + data(x.estinto_il), "neutro") : !x.rate_nel_piano ? etichettaGC(x.n_addebiti_banca ? "piano non letto, rate solo in banca" : "piano non letto", "giallo") : x.rate_scadute_senza_addebito > 0 ? etichettaGC(x.rate_scadute_senza_addebito + " rate senza addebito", "rosso") : etichettaGC("rate scadute tutte addebitate", "fatto")) },
      ], muFin, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.nota || "Nessuna nota."),
        el("p", { class: "muted" }, [x.garanzia ? "garanzia: " + x.garanzia : "", x.capitale_pagato != null ? "capitale delle quietanze " + euro(x.capitale_pagato) : "", x.interessi_pagati != null ? "interessi delle quietanze " + euro(x.interessi_pagati) : "", x.spese_pagate != null ? "spese incasso rata " + euro(x.spese_pagate) : "", x.n_quietanze ? x.n_quietanze + " quietanze lette per " + euro(x.totale_pagato) : "", x.rate_nel_piano ? x.rate_nel_piano + " rate nel piano" : "", x.rate_scadute_senza_quietanza ? x.rate_scadute_senza_quietanza + " rate scadute senza quietanza nell'archivio (" + (x.rate_scadute_senza_addebito || 0) + " anche senza addebito in banca)" : "", x.n_rendiconti ? x.n_rendiconti + " rendiconti annuali" : ""].filter(Boolean).join(" · ") || "Nessun dettaglio letto."))); } }));
      return;
    }
    if (muVista === "rate") {
      const combos = [...new Set(muRate.map((x) => x.chiave + "|" + x.fase)), ...muFin.filter((f) => !muRate.some((x) => x.chiave === f.chiave) && muAdd.some((q) => q.chiave === f.chiave)).map((f) => f.chiave + "|addebiti")];
      if (!combos.length) { box.append(el("p", { class: "muted" }, "Nessuna rata letta.")); return; }
      if (!combos.includes(muSel)) muSel = combos[0];
      const sel = el("select", { "aria-label": "Finanziamento" }, ...combos.map((c) => { const [k, f] = c.split("|"); return el("option", { value: c }, nome(k) + " · " + f); }));
      sel.value = muSel; box.append(skFiltro(["Finanziamento", sel])); const out = el("div", {}); box.append(out);
      const vai = () => { muSel = sel.value; out.replaceChildren(); const [k, f] = muSel.split("|");
        if (f === "addebiti") {
          const q = muAdd.filter((y) => y.chiave === k);
          out.append(el("p", { class: "muted" }, "Per questo finanziamento non c'è un piano letto: sono elencati gli addebiti trovati nell'estratto conto («MUTUO N.1788 … RATA …»). Capitale, interessi e debito residuo ci sono solo dove esiste la quietanza."));
          out.append(cifreGC([["Addebiti in banca", String(q.length)], ["Totale addebitato", euro(q.reduce((t, y) => t + Number(y.banca_importo || 0), 0))], ["Con quietanza", String(q.filter((y) => y.quietanza_id).length)]]));
          out.append(tabellaGC([{ t: "Scadenza", forte: true, v: (y) => (y.scadenza ? data(y.scadenza) : "") }, { t: "Addebitato", n: true, v: (y) => euro(y.banca_importo) + " il " + data(y.banca_data) }, { t: "Rata", n: true, v: (y) => (y.rata_n == null ? "" : y.rata_n) }, { t: "Capitale", n: true, v: (y) => (y.capitale == null ? "" : euro(y.capitale)) }, { t: "Interessi", n: true, v: (y) => (y.interessi == null ? "" : euro(y.interessi)) }, { t: "Debito residuo", n: true, v: (y) => (y.debito_residuo == null ? "" : euro(y.debito_residuo)) }, { t: "Quietanza", v: (y) => (y.quietanza_id ? etichettaGC("letta", "fatto") : etichettaGC("manca", "giallo")) }, { t: "Originale", az: true, v: (y) => skOriginale(y, "Apri quietanza") }], q));
          return; }
        const r = muRate.filter((y) => y.chiave === k && y.fase === f), pagate = r.filter((y) => y.quietanza_id || y.banca_id).length, scadute = r.filter((y) => y.scadenza <= oggi), senza = scadute.filter((y) => !y.quietanza_id && !y.banca_id).length;
        out.append(cifreGC([["Rate nel piano", String(r.length)], ["Scadute", String(scadute.length)], ["Con addebito o quietanza", String(pagate)], ["Scadute senza nulla", String(senza)]]));
        out.append(tabellaGC([
          { t: "N.", forte: true, v: (y) => y.rata_n }, { t: "Scadenza", v: (y) => (y.scadenza ? data(y.scadenza) : "") }, { t: "Rata", n: true, v: (y) => euro(y.importo) },
          { t: "Capitale", n: true, v: (y) => (y.capitale == null ? "" : euro(y.capitale)) }, { t: "Interessi", n: true, v: (y) => (y.interessi == null ? "" : euro(y.interessi)) },
          { t: "In banca", n: true, v: (y) => (y.banca_id ? euro(y.banca_importo) + " il " + data(y.banca_data) : "") },
          { t: "Esito", v: (y) => (y.quietanza_id && y.banca_id ? etichettaGC("addebitata", "fatto") : y.banca_id ? etichettaGC("solo in banca", "info") : y.quietanza_id ? etichettaGC("solo quietanza", "giallo") : y.scadenza > oggi ? etichettaGC("da pagare", "neutro") : etichettaGC("nessun addebito trovato", "rosso")) },
          { t: "Originale", az: true, v: (y) => (y.drive_id ? skOriginale(y, "Apri quietanza") : "") },
        ], r)); };
      sel.addEventListener("change", vai); vai(); return;
    }
    if (muVista === "rend") {
      if (!muRend.length) { box.append(el("p", { class: "muted" }, "Nessun rendiconto letto.")); return; }
      box.append(el("p", { class: "muted" }, "Il rendiconto di fine anno è il documento che la banca dà per dedurre gli interessi: capitale all'inizio e alla fine dell'anno, interessi dell'anno, tasso applicato."));
      box.append(tabellaGC([
        { t: "Finanziamento", forte: true, v: (x) => nome(x.chiave) }, { t: "Al", v: (x) => (x.data_rendiconto ? data(x.data_rendiconto) : "") },
        { t: "Capitale iniziale", n: true, v: (x) => (x.capitale_iniziale == null ? "" : euro(x.capitale_iniziale)) }, { t: "Capitale finale", n: true, v: (x) => (x.capitale_finale == null ? "" : euro(x.capitale_finale)) },
        { t: "Interessi dell'anno", n: true, v: (x) => (x.interessi == null ? "non scritti" : euro(x.interessi)) }, { t: "Tasso", n: true, v: (x) => (x.tasso == null ? "" : String(Number(x.tasso)).replace(".", ",") + " %") },
        { t: "Originale", az: true, v: (x) => skOriginale(dr(x.documento_id), "Apri rendiconto") },
      ], muRend.slice().reverse()));
      return;
    }
    box.append(tabellaGC([{ t: "Documento", forte: true, v: (x) => x.nome_file }, { t: "Tipo letto", v: (x) => x.sottotipo || "" }, { t: "Anno", v: (x) => x.anno_riferimento || "" }, { t: "Originale", az: true, v: (x) => skOriginale(x) }], muDoc.slice(0, 400)));
    if (muDoc.length > 400) box.append(el("p", { class: "muted" }, "Mostrati i primi 400 documenti di " + muDoc.length + "."));
  }

  /* VEICOLI E NOLEGGI (19/11/2026): fascicolo per targa e multe per veicolo */
  const VV_VISTE = [["fascicoli", "Fascicoli"], ["contratti", "Contratti e offerte"], ["costi", "Multe per veicolo"]], VV_MAP = { "fascicoli-noleggio": "fascicoli", "costi-dei-noleggi": "costi" };
  let vvVista = "fascicoli", vvVeicoli = [], vvDocs = [], vvContratti = [], vvOfferte = [], vvRic = [], vvFat = [], vvPag = [];
  async function caricaVeicoli() {
    avviso(""); vvVista = VV_MAP[ricorda("scheda_s8")] || "fascicoli";
    const [a, b, c, o, r, f, pg, personali] = await Promise.all([db.from("noleggi_veicoli_elenco").select("*").order("verbali", { ascending: false }).limit(200), tutteLePagine(() => db.from("noleggi_veicoli_documenti_elenco").select("*").order("targa").order("nome_file")), db.from("noleggi_contratti").select("*").order("targa").limit(200), db.from("noleggi_offerte").select("*").order("offerta").limit(100), db.from("noleggi_riconciliazione_targa").select("*").limit(50), db.from("noleggi_fatture_targa").select("*").order("data").limit(500), db.from("noleggi_pagamenti").select("*").order("data_pagamento").limit(200), esclusioniNoleggi()]);
    const err = a.error || b.error || c.error || o.error || r.error || f.error || pg.error || personali.errore;
    if (err) { $("vv-corpo").replaceChildren(); avviso("Lettura non riuscita: " + err.message); return; }
    const aziendale = (x) => !personali.targhe.has(chiaveNoleggio(x.targa));
    vvVeicoli = (a.data || []).filter(aziendale);
    vvDocs = (b.data || []).filter(aziendale);
    vvContratti = (c.data || []).filter(aziendale);
    vvOfferte = o.data || [];
    vvRic = (r.data || []).filter(aziendale);
    vvFat = (f.data || []).filter(aziendale);
    vvPag = (pg.data || []).filter(aziendale);
    disegnaVeicoli();
  }
  // Pagamenti Leasys e fatture di una targa (riconciliazione): cifre dalla vista, righe dalle tabelle.
  function riconciliazioneVeicolo(targa) {
    const r = vvRic.find((y) => y.targa === targa), fat = vvFat.filter((y) => y.targa === targa), pag = vvPag.filter((y) => y.targa === targa);
    if (!r || (!fat.length && !pag.length)) return el("span");
    const citata = (n) => pag.some((y) => (y.fatture_citate || []).includes(n)), n2 = (v) => (v == null ? "" : euro(v));
    const w = el("div", {}, el("h4", {}, "Pagamenti e fatture della targa"));
    if (r.diffida_data) w.append(el("p", {}, "Diffida del " + data(r.diffida_data) + " per " + n2(r.diffida_importo) + ". Pagato dopo la diffida (bonifici): " + n2(r.pagato_dopo_diffida) + (Number(r.differenza_su_diffida) ? " (" + (Number(r.differenza_su_diffida) > 0 ? "+" : "") + euro(r.differenza_su_diffida) + " rispetto alla diffida)" : "") + "."));
    w.append(cifreGC([["Fatture della targa", n2(r.totale_fatture) + " (" + r.n_fatture + ")"], ["Bonifici fatti", n2(r.totale_bonifici)], ["Pagato per la targa", n2(r.pagato_della_targa)], ["Fatture senza pagamento", n2(r.fatture_non_pagate)]]));
    w.append(el("p", { class: "muted" }, "Dei bonifici, " + n2(r.pagato_altre_fatture) + " pagano fatture di altre targhe o di prima. Sulle fatture citate nelle causali mancano " + n2(r.mancano_sulle_fatture_citate) + ". Addebiti automatici non attribuiti: " + n2(r.pagato_non_attribuito) + "."));
    w.append(el("h4", {}, "Pagamenti"));
    w.append(tabellaGC([{ t: "Data", v: (y) => data(y.data_pagamento) }, { t: "Tipo", v: (y) => y.tipo }, { t: "Importo", n: true, v: (y) => euro(y.importo) }, { t: "Per la targa", n: true, v: (y) => (y.quota_targa == null ? "non attribuito" : euro(y.quota_targa)) }, { t: "Causale / nota", v: (y) => [y.causale, y.nota].filter(Boolean).join(" — ") }], pag));
    w.append(el("h4", {}, "Fatture"));
    w.append(tabellaGC([{ t: "Data", v: (y) => data(y.data) }, { t: "Numero", forte: true, v: (y) => y.numero }, { t: "Tipo", v: (y) => y.tipo }, { t: "Importo targa", n: true, v: (y) => euro(y.importo_targa) }, { t: "Pagamento", v: (y) => (citata(y.numero) ? etichettaGC("citata in un bonifico", "fatto") : etichettaGC("senza pagamento", "giallo")) }, { t: "Fonte", v: (y) => y.fonte + (y.nota ? " — " + y.nota : "") }], fat));
    return w;
  }
  function disegnaVeicoli() {
    skTabs("vv-tabs", VV_VISTE, vvVista, (k) => { vvVista = k; }, disegnaVeicoli); const box = $("vv-corpo"); box.replaceChildren();
    const periodo = (x) => (x.primo_verbale ? data(x.primo_verbale) + (x.ultimo_verbale && x.ultimo_verbale !== x.primo_verbale ? " – " + data(x.ultimo_verbale) : "") : "");
    if (!vvVeicoli.length && !vvContratti.length) { box.append(el("p", { class: "muted" }, "Nessun veicolo trovato nei verbali letti.")); return; }
    if (vvVista === "contratti") {
      box.append(cifreGC([["Contratti letti", String(vvContratti.length)], ["Con canone letto", String(vvContratti.filter((x) => x.canone_mensile_imponibile != null).length)], ["Offerte", String(vvOfferte.length)]]));
      box.append(el("p", { class: "muted" }, "Ogni riga è letta dai documenti indicati: tocca per vedere cosa dicono. Una cella vuota vuol dire che il documento non lo scrive."));
      box.append(tabellaGC([
        { t: "Targa", forte: true, v: (x) => x.targa }, { t: "Noleggiatore", v: (x) => x.noleggiatore || "non scritto" }, { t: "Veicolo", v: (x) => x.marca_modello || "" },
        { t: "Stato", v: (x) => x.stato || "" }, { t: "Canone al mese (IVA esclusa)", n: true, v: (x) => (x.canone_mensile_imponibile == null ? "" : euro(x.canone_mensile_imponibile)) },
      ], vvContratti, { dettaglio: (x, td) => { td.replaceChildren(); const d = vvDocs.filter((y) => (x.fonti || []).includes(y.documento_id));
        td.append(el("div", { class: "fp-dett" }, el("p", {}, x.note || "Nessuna nota."), el("p", { class: "muted" }, [x.numero_contratto ? "contratto " + x.numero_contratto : "", x.codice_cliente ? "codice cliente " + x.codice_cliente : "", x.durata_mesi ? x.durata_mesi + " mesi" : "", x.km_contrattuali ? x.km_contrattuali + " km" : "", x.data_inizio ? "dal " + data(x.data_inizio) : "", x.data_fine ? "al " + data(x.data_fine) : "", x.km_restituzione ? x.km_restituzione + " km alla restituzione" : ""].filter(Boolean).join(" · ") || "Nessun numero di contratto letto."),
          riconciliazioneVeicolo(x.targa),
          d.length ? tabellaGC([{ t: "Documento", forte: true, v: (y) => y.nome_file }, { t: "Originale", az: true, v: (y) => skOriginale(y) }], d) : el("p", { class: "muted" }, (x.fonti || []).length + " documenti di origine (apri il fascicolo del veicolo per vederli).")));
      } }));
      if (vvOfferte.length) { box.append(el("h3", {}, "Offerte di noleggio ricevute"));
        box.append(tabellaGC([{ t: "Offerta", forte: true, v: (x) => x.offerta }, { t: "Veicolo", v: (x) => x.veicolo || "" }, { t: "Canone al mese", n: true, v: (x) => euro(x.canone_mensile) }, { t: "Durata", n: true, v: (x) => x.durata_mesi + " mesi" }, { t: "Km totali", n: true, v: (x) => x.km_totali }, { t: "Esito", v: (x) => (x.accettata ? etichettaGC("accettata", "fatto") : etichettaGC("proposta", "neutro")) }], vvOfferte, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.note || ""), el("p", { class: "muted" }, ["listino " + (x.listino == null ? "non letto" : euro(x.listino)), x.anticipo != null ? "anticipo " + euro(x.anticipo) + " + IVA" : "", x.valida_fino ? "valida fino al " + data(x.valida_fino) : ""].filter(Boolean).join(" · ")))); } })); }
      return;
    }
    if (vvVista === "fascicoli") {
      box.append(cifreGC([["Veicoli aziendali", String(vvVeicoli.length)], ["Documenti collegati", String(vvDocs.length)]]));
      box.append(tabellaGC([
        { t: "Targa", forte: true, v: (x) => x.targa }, { t: "Intestatario", v: (x) => x.intestatari || "" },
        { t: "Noleggiatore", v: (x) => { const c = vvContratti.find((y) => y.targa === x.targa); return c ? (c.noleggiatore || "non scritto") + (c.marca_modello ? " · " + c.marca_modello : "") : ""; } },
        { t: "Verbali", n: true, v: (x) => x.verbali }, { t: "Periodo dei verbali", v: periodo }, { t: "Documenti del noleggio", n: true, v: (x) => x.documenti_noleggio },
      ], vvVeicoli, { dettaglio: (x, td) => { td.replaceChildren(); const d = vvDocs.filter((y) => y.targa === x.targa);
        td.append(el("div", { class: "fp-dett" }, el("p", { class: "muted" }, x.documenti_totali + " documenti citano la targa " + x.targa + (x.documenti_totali > d.length ? " (qui i " + d.length + " di noleggio, assicurazioni, PEC, cartelle, verbali e PagoPA)" : "") + "."),
          d.length ? tabellaGC([{ t: "Documento", forte: true, v: (y) => y.nome_file }, { t: "Tipo", v: (y) => y.categoria }, { t: "Originale", az: true, v: (y) => skOriginale(y) }], d.slice(0, 80)) : el("p", { class: "muted" }, "Nessun documento collegato.")));
      } }));
    } else {
      const pag = vvVeicoli.reduce((t, x) => t + Number(x.pagato_verbali || 0), 0);
      box.append(cifreGC([["Multe (verbali)", String(vvVeicoli.reduce((t, x) => t + Number(x.verbali || 0), 0))], ["Con un pagamento trovato", String(vvVeicoli.reduce((t, x) => t + Number(x.verbali_con_pagamento || 0), 0))], ["Pagato (multe)", euro(pag)]]));
      box.append(el("p", { class: "muted" }, "Qui trovi le multe per veicolo. I costi storici sono riportati sotto con le fatture disponibili e il riscontro dei pagamenti."));
      box.append(tabellaGC([
        { t: "Targa", forte: true, v: (x) => x.targa }, { t: "Multe", n: true, v: (x) => x.verbali }, { t: "Con pagamento", n: true, v: (x) => x.verbali_con_pagamento },
        { t: "Pagato", n: true, v: (x) => euro(x.pagato_verbali) }, { t: "Periodo", v: periodo }, { t: "Intestatario", v: (x) => x.intestatari || "" },
      ], vvVeicoli));
      const cc = el("div", {}); box.append(cc);
      db.from("noleggi_costi_verificati").select("*").order("targa").order("data_fattura").then((r) => {
        if (r.error) { cc.append(el("p", { class: "msg" }, "Lettura dei costi non riuscita: " + r.error.message)); return; }
        const rr = r.data || [];
        cc.append(el("h3", { style: "margin:1rem 0 .4rem" }, "Costi di noleggio dal gestionale precedente"));
        if (!rr.length) { cc.append(el("p", { class: "muted" }, "Nessun costo da mostrare.")); return; }
        const esitoConfronto = (x) => {
          if (!String(x.pagamento_da_noi || "").startsWith("pagata")) {
            return x.pagata_nel_file ? "File: pagata · da riscontrare" : "Da riscontrare";
          }
          return x.pagata_nel_file === true ? "Concorda" : x.pagata_nel_file === false ? "File: indicata non pagata" : "Esito assente nel file";
        };
        const fatturaCosto = (x) => {
          const numero = x.fattura + " · " + data(x.data_fattura);
          let collegamento = numero;
          if (x.fattura_id) {
            collegamento = pulsanteGC(numero, async () => {
              const { data: fattura, error } = await db.from("fatture_elenco").select("*").eq("id", x.fattura_id).maybeSingle();
              if (error || !fattura) { avviso("Fattura non disponibile."); return; }
              await apri(fattura);
            }, "small sec");
          } else if (x.fattura_documento_id && x.fonte_drive_id) {
            collegamento = fpLink(x.fonte_drive_id, numero + " · XML");
          }
          return el("div", {},
            collegamento,
            el("div", { class: "muted" }, x.fornitore_verificato || x.fornitore || "Fornitore da verificare"),
            x.fattura_id ? "" : el("div", { class: "muted" }, x.fattura_da_noi || ""),
            !x.fattura_documento_id && x.fonte_drive_id ? fpLink(x.fonte_drive_id, "Apri scheda contabile") : "");
        };
        const nFatture = rr.filter((x) => x.fattura_documento_id).length;
        cc.append(cifreGC([["Righe", String(rr.length)], ["Con fattura", String(nFatture)], ["Fattura da trovare o verificare", String(rr.length - nFatture)], ["Totale righe", euro(rr.reduce((t, x) => t + Number(x.totale || 0), 0))]]));
        cc.append(tabellaGC([
          { t: "Targa", forte: true, v: (x) => x.targa }, { t: "Tipo", v: (x) => x.categoria }, { t: "Fattura e fornitore", az: true, v: fatturaCosto },
          { t: "Totale", n: true, v: (x) => euro(x.totale) }, { t: "Riscontro pagamento", v: (x) => x.pagamento_da_noi },
          { t: "Confronto col file", v: (x) => etichettaGC(esitoConfronto(x), esitoConfronto(x) === "Concorda" ? "fatto" : "giallo") },
        ], rr));
      });
    }
  }

  /* PORTALE COLLABORATORI (HR passo 7b): indirizzo, chi può entrare, richieste e timbrature arrivate dal portale */
  async function caricaHrPortale() {
    avviso("");
    const [pe, ri, ti, se] = await Promise.all([
      db.from("anagrafica_collaboratori").select("id,nominativo,attivo,pin_impostato,pin_impostato_il").order("nominativo").limit(500),
      db.from("richieste_assenza").select("*").eq("origine", "portale").order("creata_il", { ascending: false }).limit(30),
      db.from("timbrature").select("*").eq("fonte", "portale").eq("annullata", false).order("momento", { ascending: false }).limit(30),
      db.from("sedi").select("id,attiva,lat,lon").limit(50)]);
    const err = pe.error || ri.error || ti.error || se.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    const pers = pe.data || [], nome = (id) => (pers.find((x) => x.id === id) || {}).nominativo || "—", box = $("po-corpo"); box.replaceChildren();
    const indirizzo = location.origin + "/portale.html";
    const copia = el("button", { type: "button" }, "Copia l'indirizzo");
    copia.addEventListener("click", async () => { try { await navigator.clipboard.writeText(indirizzo); avviso("Indirizzo copiato."); } catch (e) { avviso("Non riesco a copiare: " + indirizzo); } });
    box.append(el("div", { class: "row", style: "align-items:center" }, el("b", {}, "Indirizzo del portale"), el("a", { href: indirizzo, target: "_blank", rel: "noopener" }, indirizzo), copia, pulsanteGC("Apri il portale", () => window.open(indirizzo, "_blank"), "sec")));
    box.append(el("details", { class: "card" }, el("summary", { style: "cursor:pointer" }, "Come si usa il portale"), el("p", { class: "muted" }, "Il collaboratore lo apre dal telefono e può aggiungerlo alla schermata iniziale. Il PIN si genera nell'Anagrafica; chi lo dimentica ne riceve uno nuovo. Dopo 10 PIN sbagliati in 15 minuti l'accesso si ferma per un quarto d'ora.")));
    const sedi = (se.data || []).filter((x) => x.attiva && x.lat !== null && x.lon !== null);
    if (!sedi.length) box.append(el("div", { class: "msg" }, "Nessuna sede con posizione: le timbrature del portale si registrano ma senza la distanza dalla sede. Imposta la sede in ", el("a", { href: "#/s11/timbrature" }, "Timbrature"), "."));
    const attivi = pers.filter((x) => x.attivo), senza = attivi.filter((x) => !x.pin_impostato);
    box.append(el("h3", {}, "Chi può entrare (" + (attivi.length - senza.length) + " su " + attivi.length + ")"));
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.nominativo },
      { t: "Accesso", v: (x) => hrEt(x.pin_impostato ? "PIN impostato" : "Senza PIN", x.pin_impostato ? "ok" : "gi") },
      { t: "PIN dal", v: (x) => x.pin_impostato_il ? data(String(x.pin_impostato_il).slice(0, 10)) : "" },
      { t: "Azione", az: true, v: () => pulsanteGC("Anagrafica ›", () => vaiA("s11/anagrafica"), "sec small") }], attivi));
    const inAttesa = (ri.data || []).filter((x) => x.stato === "in attesa").length;
    box.append(el("h3", {}, "Richieste arrivate dal portale" + (inAttesa ? " (" + inAttesa + " da decidere)" : "")));
    if (!(ri.data || []).length) box.append(el("p", { class: "muted" }, "Nessuna richiesta dal portale finora."));
    else box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => nome(x.dipendente_id) },
      { t: "Cosa", v: (x) => x.tipo },
      { t: "Quando", v: (x) => x.dal === x.al ? data(x.dal) : data(x.dal) + " → " + data(x.al) },
      { t: "Stato", v: (x) => hrEt(x.stato, x.stato === "approvata" ? "ok" : x.stato === "in attesa" ? "gi" : "ne") },
      { t: "Arrivata il", v: (x) => data(String(x.creata_il).slice(0, 10)) },
      { t: "Azione", az: true, v: () => pulsanteGC("Decidi ›", () => vaiA("s11/ferie"), "sec small") }], ri.data));
    box.append(el("h3", {}, "Ultime timbrature fatte dal portale"));
    if (!(ti.data || []).length) box.append(el("p", { class: "muted" }, "Nessuna timbratura dal portale finora."));
    else box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => nome(x.dipendente_id) },
      { t: "Quando", v: (x) => new Date(x.momento).toLocaleString("it-IT", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" }) },
      { t: "Tipo", v: (x) => x.tipo },
      { t: "Posizione", v: (x) => x.fuori_raggio ? hrEt("lontano dalla sede (" + x.distanza_m + " m)", "ne") : x.distanza_m !== null ? hrEt(x.distanza_m + " m dalla sede", "ok") : hrEt(x.nota || "senza posizione", "gi") }], ti.data));
  }
  async function caricaHrContr() {
    avviso("");
    const [ra, an, mo] = await Promise.all([db.from("rapporti_dettaglio").select("*").order("nominativo").limit(500), db.from("anagrafica_collaboratori").select("*").order("nominativo").limit(500), db.from("contratti_modelli").select("*").order("tipo")]);
    const err = ra.error || an.error || mo.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    ctRap = ra.data || []; ctAna = new Map((an.data || []).map((x) => [x.id, x])); ctModelli = mo.data || []; disegnaHrContr();
  }
  function disegnaHrContr() {
    const t = $("ct-tabs"); t.replaceChildren();
    CT_VISTE.forEach(([k, n]) => { const b = el("button", { type: "button", class: k === ctVista ? "on" : "" }, n); b.addEventListener("click", () => { ctVista = k; disegnaHrContr(); }); t.append(b); });
    const box = $("ct-corpo"); box.replaceChildren();
    ({ rapporti: ctRapporti, genera: ctGenera, modelli: ctModelliVista })[ctVista](box);
  }
  const ctDataIt = (d) => (d ? hrData(String(d).slice(0, 10)) : "");
  function ctRapporti(box) {
    const tutte = ctRap.map((r) => ({ r, a: ctAna.get(r.dipendente_id) || {} })).sort((x, y) => String(x.r.nominativo || "").localeCompare(String(y.r.nominativo || ""), "it"));
    const gruppi = { attivi: tutte.filter((x) => x.a.attivo === true), archivio: tutte.filter((x) => x.a.attivo !== true) };
    const righe = gruppi[ctStato];
    const filtri = el("div", { class: "tabs", role: "group", "aria-label": "Stato dei rapporti" });
    for (const [k, nome] of [["attivi", "In forza"], ["archivio", "Archiviati e da verificare"]]) {
      const b = pulsanteGC(nome + " (" + gruppi[k].length + ")", () => { ctStato = k; disegnaHrContr(); }, k === ctStato ? "on" : "");
      b.setAttribute("aria-pressed", String(k === ctStato));
      filtri.append(b);
    }
    box.append(filtri);
    if (!righe.length) { box.append(el("p", { class: "registro-nota" }, "Nessun rapporto in questa vista.")); return; }
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.r.nominativo + (x.a.attivo === false ? " (cessato)" : x.a.attivo === true ? "" : " (stato da verificare)") },
      { t: "Contratto", v: (x) => [x.a.contratto, x.a.orario].filter(Boolean).join(" · ") || "—" },
      { t: "Mansione", v: (x) => x.r.contratto_mansione || x.r.mansione_cedolino || "—" },
      { t: "Livello", v: (x) => x.r.livello_cedolino || (x.r.contratto_livello ? "livello " + x.r.contratto_livello + (x.r.contratto_qualifica ? " qualifica " + x.r.contratto_qualifica : "") : "—") },
      { t: "CCNL", v: (x) => x.r.contratto_ccnl || (x.r.cnel ? "codice CNEL " + x.r.cnel : "—") },
      { t: "Paga oraria", n: true, v: (x) => (x.r.paga_oraria_cedolino ? Number(x.r.paga_oraria_cedolino).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 5 }) + " €" : x.r.contratto_paga_ora ? euro(x.r.contratto_paga_ora) : "—") },
      { t: "Dal / al", v: (x) => (x.a.assunzione ? ctDataIt(x.a.assunzione) : "—") + (x.a.cessazione ? " - " + ctDataIt(x.a.cessazione) : "") },
      { t: "Originali", az: true, v: (x) => { const w = el("span", {}); if (x.r.drive_contratto) w.append(fpLink(x.r.drive_contratto, "Contratto"), " "); if (x.r.drive_cedolino) w.append(fpLink(x.r.drive_cedolino, "Ultimo cedolino")); return w; } },
    ], righe, { classe: (x) => (x.a.attivo ? "" : "giallo"), dettaglio: (x, td) => { td.replaceChildren(); const d = el("div", { class: "fp-dett" }), r = x.r;
      d.append(el("p", {}, el("b", {}, "Dal cedolino di " + (r.cedolino_mese ? String(r.cedolino_mese).padStart(2, "0") + "/" + r.cedolino_anno : "—") + ": "), "livello " + (r.livello_cedolino || "—") + " · mansione " + (r.mansione_cedolino || "—") + " · codice CNEL " + (r.cnel || "—") + " · paga oraria " + (r.paga_oraria_cedolino ? r.paga_oraria_cedolino + " €" : "—")));
      d.append(el("p", {}, el("b", {}, "Dal contratto archiviato: "), [r.contratto_tipo, r.contratto_mansione && "mansione " + r.contratto_mansione, r.contratto_livello && "livello " + r.contratto_livello, r.contratto_qualifica && "qualifica " + r.contratto_qualifica, r.contratto_ccnl && "CCNL " + r.contratto_ccnl, r.contratto_dal && "dal " + ctDataIt(r.contratto_dal), r.contratto_al && "al " + ctDataIt(r.contratto_al), r.contratto_ore && r.contratto_ore + " ore settimanali", r.contratto_paga_ora && "paga " + euro(r.contratto_paga_ora) + " l'ora"].filter(Boolean).join(" · ") || "nessun contratto letto"));
      d.append(el("p", { class: "muted" }, "Il contratto archiviato è l'ultimo letto per la persona, così come è scritto (anche con i campi lasciati in bianco o con errori). Se cedolino e contratto non coincidono vale il cedolino, che è più recente."));
      td.append(d); } }));
  }
  const CT_TITOLI = ["Datore di lavoro:", "Lavoratore:", "CONVENGONO", "OGGETTO, MANSIONI, INQUADRAMENTO", "PATTO DI PROVA", "PATTO DI STABILITÀ\\*", "LUOGO E ORARIO DI LAVORO", "TRATTAMENTO ECONOMICO", "[0-9]{1,2}\\. [A-ZÀ-Ü]", "SICUREZZA", "Napoli [0-9{][0-9/A-Z_{}]* Datore", "ALLEGATI"];
  const ctParagrafi = (testo) => testo.replace(new RegExp("([.;:)a-zA-ZÀ-ü0-9»”*]) (" + CT_TITOLI.join("|") + ")", "g"), "$1\n\n$2").split("\n\n");
  function ctGenera(box) {
    if (!ctModelli.length) { box.append(el("p", { class: "muted" }, "Non ci sono modelli di contratto.")); return; }
    const f = ctForm, vuoto = "………………";
    const campo = (id, etichetta, tipo = "text", extra = {}) => { const i = el("input", Object.assign({ type: tipo, "aria-label": etichetta, autocomplete: "off", value: f[id] || "" }, extra)); i.addEventListener("input", () => { f[id] = i.value; }); return el("div", {}, el("label", {}, etichetta), i); };
    const pers = el("select", { "aria-label": "Persona" }, el("option", { value: "" }, "Scrivi i dati a mano"), ...ctRap.map((r) => el("option", { value: r.dipendente_id }, r.nominativo))); pers.value = f.persona || "";
    pers.addEventListener("change", () => { f.persona = pers.value; const r = ctRap.find((x) => x.dipendente_id === pers.value), a = r ? ctAna.get(r.dipendente_id) : null;
      if (r) { f.nome = r.nominativo.toLowerCase().replace(/(^|[\s'])(\S)/g, (m, s, c) => s + c.toUpperCase()); f.cf = (a && a.codice_fiscale) || ""; f.mansione = r.contratto_mansione || ""; f.livello = r.contratto_livello || ""; f.qualifica = r.contratto_qualifica || ""; f.ccnl = r.contratto_ccnl || "PUBBLICI ESERCIZI"; f.ore = r.contratto_ore || ""; f.paga = r.contratto_paga_ora ? String(r.contratto_paga_ora).replace(".", ",") : ""; f.dal = a && a.assunzione || ""; }
      disegnaHrContr(); });
    const mod = el("select", { "aria-label": "Modello" }, ...ctModelli.map((m) => el("option", { value: m.id }, m.nome))); mod.value = f.modello || ctModelli[0].id; f.modello = mod.value; mod.addEventListener("change", () => { f.modello = mod.value; disegnaHrContr(); });
    const gen = el("select", { "aria-label": "Maschile o femminile" }, el("option", { value: "m" }, "Lavoratore (maschile)"), el("option", { value: "f" }, "Lavoratrice (femminile)")); gen.value = f.genere || "m"; gen.addEventListener("change", () => { f.genere = gen.value; });
    const m = ctModelli.find((x) => x.id === f.modello) || ctModelli[0], det = m.tipo === "determinato";
    if (!f.rapp) f.rapp = "Sig. Vincenzo Ceraldi nato a Napoli il 15/07/1974"; if (!f.ccnl) f.ccnl = "PUBBLICI ESERCIZI"; if (!f.firma) f.firma = hrOggi();
    const form = el("div", { class: "hp-forma card" }, el("b", {}, "Dati del contratto"), el("label", {}, "Persona"), pers, el("label", {}, "Modello"), mod, el("label", {}, "Lavoratore o lavoratrice"), gen,
      campo("nome", "Cognome e nome (come nel contratto)"), el("div", { class: "hp-barra" }, campo("natoA", "Nato/a a"), campo("natoIl", "Nato/a il", "date")), campo("residenza", "Residente in (via e città)"), campo("cf", "Codice fiscale", "text", { maxlength: "16" }),
      campo("mansione", "Mansioni"), el("div", { class: "hp-barra" }, campo("livello", "Livello"), campo("qualifica", "Qualifica")), campo("ccnl", "CCNL"),
      el("div", { class: "hp-barra" }, campo("dal", "Assunzione dal", "date"), det ? campo("al", "Fino al", "date") : null), el("div", { class: "hp-barra" }, campo("ore", "Ore settimanali del contratto", "text", { inputmode: "numeric" }), campo("oreOrario", "Ore nella clausola dell'orario", "text", { inputmode: "numeric", placeholder: "come le ore del contratto" })),
      campo("paga", "Paga oraria (euro, per esempio 8,28)", "text", { inputmode: "decimal" }), campo("firma", "Data di firma", "date"), campo("rapp", "Legale rappresentante"));
    if (m.tipo === "indeterminato") form.append(el("label", {}, "Retribuzione del CCNL (tabella)"), (() => { const t = el("textarea", { "aria-label": "Retribuzione del CCNL", style: "width:100%;min-height:80px;font:inherit;padding:10px;border:1.5px solid var(--field);border-radius:10px" }); t.value = f.retr || ""; t.addEventListener("input", () => { f.retr = t.value; }); return t; })());
    const crea = el("button", { type: "button" }, "Crea la bozza"); crea.addEventListener("click", () => { f.pronta = true; disegnaHrContr(); }); form.append(el("div", { class: "row", style: "margin-top:10px" }, crea));
    box.append(form);
    if (!f.pronta) return;
    const v = (x) => (String(x || "").trim() || vuoto), d = (x) => (x ? hrData(x) : vuoto), fem = f.genere === "f";
    const lavoratore = v(f.nome) + ", " + (fem ? "nata" : "nato") + " a " + v(f.natoA) + " il " + d(f.natoIl) + ", residente in " + v(f.residenza) + " con C.F. " + v(f.cf).toUpperCase();
    const oggetto = (fem ? "La Signora " : "Il Signor ") + v(f.nome) + (fem ? " è assunta" : " è assunto") + " da CERALDI GROUP SRL con assegnazione delle seguenti mansioni di " + v(f.mansione) + (fem ? " inquadrata" : " inquadrato") + " nel livello " + v(f.livello) + " e con qualifica " + v(f.qualifica) + " del Ccnl " + v(f.ccnl) + " L’assunzione decorre dal " + d(f.dal) + (det ? " al " + d(f.al) + " di " + v(f.ore) + " ore settimanali" : "");
    let testo = m.testo.replace("{{RAPPRESENTANTE}}", v(f.rapp)).replace("{{LAVORATORE}}", lavoratore).replace("{{OGGETTO}}", oggetto).replace("{{ORE_ORARIO}}", v(f.oreOrario || f.ore)).replace("{{PAGA}}", v(f.paga)).replace("{{DATA_FIRMA}}", d(f.firma)).replace("{{RETRIBUZIONE_CCNL}}", (f.retr || "").trim() || "[DA COMPLETARE: tabella retributiva del CCNL in vigore]");
    const out = el("div", { class: "card", id: "ct-stampa" }, el("div", { class: "msg" }, "BOZZA da far controllare al consulente del lavoro prima della firma. I campi senza dato sono lasciati con ………………."));
    ctParagrafi(testo).forEach((p, i) => out.append(el("p", { style: i === 0 ? "font-weight:800;font-size:1.1rem" : "margin:8px 0" }, p.trim())));
    const stampa = el("button", { type: "button" }, "Stampa o salva in PDF"), copia = el("button", { type: "button", class: "sec" }, "Copia il testo");
    stampa.addEventListener("click", () => { const w = window.open("", "_blank"); if (!w) { avviso("Il telefono ha bloccato la finestra di stampa: consenti i pop-up e riprova."); return; }
      const esc = (x) => x.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
      w.document.write("<!doctype html><meta charset=utf-8><title>Contratto di lavoro</title><body style=\"font:14px/1.5 Georgia,serif;margin:2cm\"><p style=\"font-weight:bold;color:#a00\">BOZZA da far controllare al consulente del lavoro prima della firma</p>" + ctParagrafi(testo).map((p, i) => "<p" + (i === 0 ? " style=\"font-weight:bold;font-size:16px\"" : "") + ">" + esc(p.trim()) + "</p>").join("") + "</body>"); w.document.close(); w.focus(); setTimeout(() => w.print(), 300); }); copia.addEventListener("click", async () => { try { await navigator.clipboard.writeText(ctParagrafi(testo).join("\n\n")); copia.textContent = "Copiato"; } catch { avviso("Copia non riuscita: seleziona il testo e copialo a mano."); } });
    box.append(el("div", { class: "row", style: "margin:8px 0" }, stampa, copia), out);
  }
  function ctModelliVista(box) {
    box.append(el("p", { class: "muted" }, "I modelli sono ricavati dal testo dei contratti già archiviati dal titolare: sono cambiati solo i dati della persona e le cifre, che nel testo sono segnaposto. Nel modello a tempo indeterminato la tabella retributiva del CCNL è quella del 2018 e non si ripropone: si completa a mano."));
    box.append(tabellaGC([{ t: "Modello", forte: true, v: (m) => m.nome }, { t: "Tipo", v: (m) => m.tipo }, { t: "Lunghezza", n: true, v: (m) => String(m.testo.length).replace(/\B(?=(\d{3})+$)/g, ".") + " caratteri" }], ctModelli, { dettaglio: (m, td) => { td.replaceChildren(); const d = el("div", { class: "fp-dett" }); ctParagrafi(m.testo).forEach((p) => d.append(el("p", {}, p.trim()))); td.append(d); } }));
  }
  let scFornitori = [], scArticoli = [];
  async function caricaScorte() {
    avviso("");
    const [sc, nn, fo] = await Promise.all([db.from("scorte_minime").select("*").limit(1000), tutteLePagine(() => db.from("nomi_nostri").select("id,nome").order("nome").order("id")), tutteLePagine(() => db.from("fornitori_scheda").select("soggetto_id,denominazione,lotti_stato,escluso_magazzino,cessato").order("denominazione").order("soggetto_id"))]);
    const errore = sc.error || nn.error || fo.error; if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    nomiNostri = nn.data || []; scFornitori = (fo.data || []).filter((x) => !x.escluso_magazzino && !x.cessato);
    const sn = $("sc-nome"); sn.replaceChildren(el("option", { value: "" }, "Scegli il prodotto…")); nomiNostri.forEach((n) => sn.append(el("option", { value: n.id }, n.nome)));
    const sf = $("sc-forn"); sf.replaceChildren(el("option", { value: "" }, "Scegli il fornitore…")); scFornitori.forEach((x) => sf.append(el("option", { value: x.soggetto_id }, x.denominazione)));
    aggiornaUnitaScorta(); $("sc-art").replaceChildren();
    const l = $("sc-lista"); l.replaceChildren();
    const nomeScorta = (x) => (nomiNostri.find((y) => y.id === x.nome_nostro_id) || { nome: "?" }).nome;
    const umScorta = (x) => x.famiglia === "massa" ? "g" : x.famiglia === "volume" ? "ml" : "pz";
    if ((sc.data || []).length) l.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => nomeScorta(x) },
      { t: "Scorta minima", n: true, v: (x) => prNum(x.minima) + " " + umScorta(x) },
      { t: "Sotto soglia ordina", v: (x) => prNum(x.ordine_quantita) + " " + (x.ordine_unita || "") + " da " + (scFornitori.find((y) => y.soggetto_id === x.soggetto_id) || { denominazione: "fornitore non attivo" }).denominazione },
      { t: "Stato", v: (x) => x.attiva ? etichettaGC("Attiva", "fatto") : etichettaGC("Disattivata", "giallo") },
      { t: "Azione", az: true, v: (x) => pulsanteGC(x.attiva ? "Disattiva" : "Riattiva", async () => { await db.rpc("scorta_salva", { p_nome: x.nome_nostro_id, p_famiglia: x.famiglia, p_minima: x.minima, p_quantita: x.ordine_quantita, p_unita: x.ordine_unita, p_soggetto: x.soggetto_id, p_chiave: x.articolo_chiave, p_attiva: !x.attiva }); await caricaScorte(); }, "small sec") },
    ], sc.data, { classe: (x) => x.attiva ? "" : "giallo" }));
    if (!(sc.data || []).length) l.append(el("p", { class: "muted" }, "Nessuna scorta minima impostata."));
  }
  function aggiornaUnitaScorta() { const u = $("sc-u"); u.replaceChildren(); UM[$("sc-fam").value].forEach(([n]) => u.append(el("option", { value: n }, n))); }
  $("sc-fam").addEventListener("change", aggiornaUnitaScorta);
  $("sc-forn").addEventListener("change", async () => {
    const id = $("sc-forn").value, a = $("sc-art"); a.replaceChildren(); if (!id) return;
    const r = await db.from("ordini_prezzi_ultimi").select("chiave,descrizione,unita,data_fattura").eq("soggetto_id", id).order("data_fattura", { ascending: false }).limit(400); scArticoli = r.data || [];
    a.append(el("option", { value: "" }, "Scegli l'articolo…")); scArticoli.forEach((x) => a.append(el("option", { value: x.chiave }, x.descrizione + " (" + (x.unita || "—") + ", " + data(x.data_fattura) + ")")));
  });
  $("sc-art").addEventListener("change", () => { const x = scArticoli.find((y) => y.chiave === $("sc-art").value); if (x && x.unita) $("sc-qu").value = x.unita; });
  $("sc-salva").addEventListener("click", async () => {
    const mi = Number($("sc-min").value.replace(",", ".")), q = Number($("sc-q").value.replace(",", "."));
    if (!$("sc-nome").value || !$("sc-forn").value || !$("sc-art").value) { avviso("Scegli prodotto, fornitore e articolo."); return; }
    if (!(mi >= 0) || $("sc-min").value.trim() === "" || !(q > 0)) { avviso("Scrivi la scorta minima e la quantità da ordinare."); return; }
    const um = UM[$("sc-fam").value].find(([n]) => n === $("sc-u").value)[1];
    const { error } = await db.rpc("scorta_salva", { p_nome: $("sc-nome").value, p_famiglia: $("sc-fam").value, p_minima: mi * um, p_quantita: q, p_unita: $("sc-qu").value.trim() || null, p_soggetto: $("sc-forn").value, p_chiave: $("sc-art").value, p_attiva: true });
    if (error) { avviso(error.message); return; } avviso("Scorta minima salvata.", true); await caricaScorte();
  });
