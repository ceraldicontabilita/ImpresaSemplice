  // ── HR: Fascicolo paghe ──
  // Un solo calcolo: tutte le viste leggono le stesse due liste (vista paghe_cedolini e vista paghe_pagamenti) con gli stessi filtri.
  const FP_VISTE = [["saldi", "Saldi dipendenti"], ["partitario", "Partitario mensile"], ["cedolini", "Cedolini"], ["pagamenti", "Pagamenti effettuati"], ["cercare", "Documenti da cercare"], ["chiarire", "Bonifici da chiarire"]];
  let fpCed = [], fpPag = [], fpAbbC = [], fpAbbP = [], fpAbbStato = "tutti", fpVista = "saldi", fpEsclusi = false, fpLimite = 150;
  const fpYm = (x) => x.anno + "-" + String(x.mese).padStart(2, "0");
  const fpTipo = (x) => (x.tipo_cedolino === "tredicesima" ? "13ª" : x.tipo_cedolino === "quattordicesima" ? "14ª" : "mensile");
  const fpTondo = (v) => Math.round(v * 100) / 100;
  const fpSomma = (arr, k) => fpTondo(arr.reduce((t, x) => t + Number(x[k] || 0), 0));
  const fpLink = (id, testo) => el("a", { class: "btn small sec", target: "_blank", rel: "noopener", href: "https://drive.google.com/file/d/" + encodeURIComponent(id) + "/view" }, testo);
  // La persona si sceglie e si confronta per id (dipendente_id, albero delle relazioni); il nome serve solo per scriverlo. Se l'id manca (nome non ancora legato) si usa il nome come ripiego.
  const fpKey = (x) => (x.dipendente_id ? String(x.dipendente_id) : "n:" + x.dipendente);
  let fpNomi = new Map();
  const fpFiltri = () => ({ dip: $("fp-dip").value, dal: $("fp-dal").value, al: $("fp-al").value, peri: $("fp-peri").checked });
  const fpDentro = (ym, f) => (!f.dal || ym >= f.dal) && (!f.al || ym <= f.al);
  const FP_REGISTRO = "2018-01"; // i bonifici sono registrati dal 2018: prima non si può dire se un cedolino è stato pagato
  const fpNotaPrima = (box, prima) => { if (prima.length) box.append(el("p", { class: "muted" }, prima.length + (prima.length === 1 ? " cedolino prima del 2018 (" : " cedolini prima del 2018 (") + euro(fpSomma(prima, "dovuto")) + ") non hanno bonifici registrati: non entrano nel residuo. Si vedono in «Cedolini» e in «Cedolini e bonifici».")); };
  const fpCedF = (f) => fpCed.filter((x) => (!f.dip || fpKey(x) === f.dip) && (!f.peri || x.nel_perimetro !== false) && fpDentro(fpYm(x), f));
  const fpPagF = (f, quali) => fpPag.filter((x) => (!f.dip || fpKey(x) === f.dip) && (!f.peri || x.nel_perimetro !== false) && fpDentro(String(x.data).slice(0, 7), f) && (quali === "tutti" || (quali === "esclusi") === !!x.escluso));
  let fpNat = new Map(), fpDaAss = [], fpAnag = [], fpEventi = [];
  const FP_NATURE = [["stipendio", "Stipendio"], ["acconto", "Acconto"], ["saldo", "Saldo"], ["TFR", "TFR"], ["tredicesima", "Tredicesima"], ["rimborso", "Rimborso"], ["altro", "Altro"]];
  const fpNaturaEt = (x) => { const n = fpNat.get(x.partitario_id); const nat = n ? n.natura : null; const t = nat && nat !== "da confermare" ? (FP_NATURE.find((q) => q[0] === nat) || [0, nat])[1] : "Da confermare";
    if (!nat || nat === "da confermare") return el("span", { class: "hr-vuoto" }, "—");
    const e = etichettaGC(t, nat === "acconto" ? "info" : "fatto"); if (n && n.fonte) e.title = "Natura: " + n.fonte; return e; };
  // Il titolare dichiara la natura di un bonifico (acconto, saldo, TFR…): si salva sul partitario, non si inventa.
  const fpNaturaScelta = (x) => { const sel = el("select", { "aria-label": "Natura" }, el("option", { value: "" }, "Che cos'è?"), ...FP_NATURE.map(([k, t]) => el("option", { value: k }, t)));
    return el("span", { style: "display:flex;gap:6px;align-items:center;flex-wrap:wrap" }, sel, pulsanteGC("Conferma", async (b) => { if (!sel.value) return; b.disabled = true;
      const r = await db.rpc("partitario_natura_imposta", { p_id: x.partitario_id, p_natura: sel.value }); if (r.error) { avviso("Non salvata: " + r.error.message); b.disabled = false; return; }
      avviso("Natura salvata.", true); await caricaFascPaghe(); }, "small sec")); };
  async function caricaFascPaghe() {
    avviso("");
    const [a, b, c, d, e, f, g, h] = await Promise.all([
      tutteLePagine(() => db.from("paghe_cedolini").select("*").order("anno").order("mese").order("partitario_id")),
      tutteLePagine(() => db.from("paghe_pagamenti").select("*").order("data").order("partitario_id")),
      tutteLePagine(() => db.from("cedolini_pagamento_stato").select("*").order("data").order("cedolino_id")),
      tutteLePagine(() => db.from("pagamenti_cedolino_stato").select("*").order("data").order("pagamento_id")),
      tutteLePagine(() => db.from("partitario_pagamenti_natura").select("*").order("partitario_id")),
      db.from("bonifici_dipendenti_da_associare").select("*").order("data", { ascending: false }).limit(300),
      db.from("anagrafica_collaboratori").select("id,nominativo,attivo,codice_fiscale").order("nominativo").limit(500),
      tutteLePagine(() => db.from("rapporto_eventi").select("*").order("documento_id")),
    ]);
    if (a.error || b.error || c.error || d.error) { avviso("Lettura non riuscita: " + (a.error || b.error || c.error || d.error).message); return; }
    fpCed = a.data; fpPag = b.data; fpAbbC = c.data; fpAbbP = d.data;
    // Natura di ogni bonifico (0578): dichiarata dal titolare, letta dalla causale del documento, o ricavata dall'abbinamento al cedolino; altrimenti «da confermare».
    fpNat = new Map(((e.data) || []).map((x) => [x.partitario_id, x])); fpDaAss = (f.data || []); fpAnag = (g.data || []).map((x) => ({ id: String(x.id), nominativo: x.nominativo, cf: x.codice_fiscale })); fpEventi = h.error ? [] : (h.data || []);
    const sel = $("fp-dip"), prima = sel.value; sel.replaceChildren(el("option", { value: "" }, "Tutte le persone"));
    fpNomi = new Map(); [...fpCed, ...fpPag].forEach((x) => { if (!fpNomi.has(fpKey(x))) fpNomi.set(fpKey(x), x.dipendente); });
    [...fpNomi.entries()].sort((a, b) => (a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : 0)).forEach(([k, n]) => sel.append(el("option", { value: k }, n)));
    if (prima && [...sel.options].some((o) => o.value === prima)) sel.value = prima;
    disegnaFascPaghe();
  }
  function disegnaFascPaghe() {
    const t = $("fp-tabs"); t.replaceChildren();
    FP_VISTE.forEach(([k, nome]) => { const b = el("button", { type: "button", class: k === fpVista ? "on" : "" }, nome); b.addEventListener("click", () => { fpVista = k; fpLimite = 150; disegnaFascPaghe(); }); t.append(b); });
    const f = fpFiltri(), box = $("fp-corpo"); box.replaceChildren(); $("fp-cifre").replaceChildren();
    ({ saldi: fpSaldi, partitario: fpPartitario, cedolini: fpCedolini, pagamenti: fpPagamenti, abbinamenti: fpAbbinamenti, cercare: fpCercare, chiarire: fpChiarire })[fpVista](f, box);
  }
  const fpApri = (chiave, vista) => { $("fp-dip").value = chiave; fpVista = vista; fpLimite = 150; disegnaFascPaghe(); window.scrollTo({ top: 0 }); };
  // tabella con «Mostra altri» quando le righe sono tante
  function fpTabella(colonne, righe, opz = {}) {
    const w = el("div", {}); const mostra = righe.slice(0, fpLimite);
    w.append(tabellaGC(colonne, mostra, opz));
    if (righe.length > mostra.length) { const b = el("button", { type: "button", class: "sec fp-b" }, "Mostra altri (" + (righe.length - mostra.length) + ")"); b.addEventListener("click", () => { fpLimite += 150; disegnaFascPaghe(); }); w.append(b); }
    return w;
  }
  // Il saldo non si scrive mai con il segno meno: «Da pagare X» se resta da dare, «Pagato in più X» se si è dato troppo, «Pareggio» se torna (titolare 23/11/2026).
  const fpTestoSaldo = (r) => (r > 0.5 ? "Da pagare " + euro(r) : r < -0.5 ? "Pagato in più " + euro(-r) : "Pareggio");
  const fpEtichettaResiduo = (r) => (r > 0.5 ? etichettaGC("Da pagare " + euro(r), "giallo") : r < -0.5 ? etichettaGC("Pagato in più " + euro(-r), "info") : etichettaGC("Pareggio", "fatto"));

  function fpSaldi(f, box) {
    const tutti = fpCedF(f), ced = tutti.filter((x) => fpYm(x) >= FP_REGISTRO), pag = fpPagF(f, "stipendi"), esc = fpPagF(f, "esclusi");
    fpNotaPrima(box, tutti.filter((x) => fpYm(x) < FP_REGISTRO));
    box.append(el("p", { class: "muted" }, "Il saldo è per persona, su tutta la posizione: cedolini (con le quote di 13ª e 14ª già dentro) meno tutti i bonifici associati dal cognome o dal riferimento bancario. Un bonifico non deve essere uguale a un cedolino: può essere un acconto di qualunque importo."));
    const chiavi = [...new Set([...ced.map(fpKey), ...pag.map(fpKey)])].sort((a, b) => ((fpNomi.get(a) || "") < (fpNomi.get(b) || "") ? -1 : 1));
    const righe = chiavi.map((k) => { const c = ced.filter((x) => fpKey(x) === k), p = pag.filter((x) => fpKey(x) === k); const dov = fpSomma(c, "dovuto"), pg = fpSomma(p, "importo");
      return { k, n: fpNomi.get(k) || "", nc: c.length, dov, pg, res: fpTondo(dov - pg), conf: p.filter((x) => x.certezza === "da confermare").length, esc: esc.filter((x) => fpKey(x) === k).length }; });
    $("fp-cifre").append(cifreGC([["Dovuto", euro(fpSomma(righe, "dov"))], ["Pagato", euro(fpSomma(righe, "pg"))], ["Saldo", fpTestoSaldo(fpSomma(righe, "res"))]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Niente nel periodo scelto.")); return; }
    box.append(fpTabella([
      { t: "Persona", forte: true, v: (x) => x.n },
      { t: "Cedolini", n: true, v: (x) => x.nc },
      { t: "Dovuto", n: true, v: (x) => euro(x.dov) },
      { t: "Pagato", n: true, v: (x) => euro(x.pg) },
      { t: "Residuo", v: (x) => fpEtichettaResiduo(x.res) },
      { t: "Da verificare", v: (x) => { const w = el("span", {}); if (x.conf) w.append(etichettaGC(x.conf + (x.conf === 1 ? " bonifico da confermare" : " bonifici da confermare"), "giallo")); if (x.esc) w.append(etichettaGC(x.esc + (x.esc === 1 ? " non stipendio escluso" : " non stipendi esclusi"), "neutro")); return w.childNodes.length ? w : "—"; } },
      { t: "Scheda", az: true, v: (x) => pulsanteGC("Partitario", () => fpApri(x.k, "partitario"), "small sec") },
    ], righe, { clic: (x) => fpApri(x.k, "partitario") }));
  }

  function fpPartitario(f, box) {
    if (!f.dip) {
      box.append(el("p", { class: "muted" }, "Scegli una persona per vedere la scheda mese per mese."));
      const chiavi = [...new Set(fpCedF(f).map(fpKey))].sort((a, b) => ((fpNomi.get(a) || "") < (fpNomi.get(b) || "") ? -1 : 1)); const w = el("div", { class: "row" });
      chiavi.forEach((k) => w.append(pulsanteGC(fpNomi.get(k) || "", () => fpApri(k, "partitario"), "sec")));
      box.append(w); return;
    }
    const tutti = fpCedF(f), ced = tutti.filter((x) => fpYm(x) >= FP_REGISTRO), pag = fpPagF(f, "stipendi"), mesi = new Map();
    fpNotaPrima(box, tutti.filter((x) => fpYm(x) < FP_REGISTRO));
    const get = (ym) => { if (!mesi.has(ym)) mesi.set(ym, { ym, c: [], p: [] }); return mesi.get(ym); };
    ced.forEach((x) => get(fpYm(x)).c.push(x)); pag.forEach((x) => get(String(x.data).slice(0, 7)).p.push(x));
    // Rapporto di lavoro (rapporto_eventi: UNILAV, dimissioni, risoluzioni): i mesi in forza senza cedolino sono «manca», quelli fuori rapporto «non in forza». Non si chiede al titolare: lo dicono i documenti.
    const persona = fpAnag.find((x) => x.id === f.dip), periodi = persona && persona.cf ? periodiRapporto(persona.cf, fpEventi, fpCed.filter((x) => fpKey(x) === f.dip).map((x) => Number(x.anno) * 12 + Number(x.mese))) : [];
    const dentroRapporto = (ym) => { const [a, m] = ym.split("-").map(Number), ini = ym + "-01", fin = ym + "-" + String(new Date(a, m, 0).getDate()).padStart(2, "0"); return periodi.some((q) => q.inizio <= fin && (!q.fine || q.fine >= ini)); };
    if (periodi.length && mesi.size) {
      const yms = [...mesi.keys()].sort(); let [ya, ma] = yms[0].split("-").map(Number); const [yz, mz] = yms[yms.length - 1].split("-").map(Number);
      while (ya * 12 + ma <= yz * 12 + mz) { const ym = ya + "-" + String(ma).padStart(2, "0"); if (dentroRapporto(ym) && cedolinoDovuto(ya, ma) && !(mesi.has(ym) && mesi.get(ym).c.length)) get(ym).manca = true; ma++; if (ma > 12) { ma = 1; ya++; } }
      mesi.forEach((m) => { if (!m.c.length && !m.manca && !dentroRapporto(m.ym)) m.fuori = true; });
    }
    if (periodi.length) box.append(el("p", { class: "muted" }, "In forza: " + periodi.map((q) => "dal " + data(q.inizio) + (q.fine ? " al " + data(q.fine) + (q.tipoFine && FINE_TIPO[q.tipoFine] ? " (" + FINE_TIPO[q.tipoFine].toLowerCase() + ")" : "") : " (in corso)")).join(" · ")));
    const ord = [...mesi.values()].sort((a, b) => (a.ym < b.ym ? -1 : 1)); let cum = 0;
    ord.forEach((m) => { m.dov = fpSomma(m.c, "dovuto"); m.pg = fpSomma(m.p, "importo"); cum = fpTondo(cum + m.dov - m.pg); m.cum = cum; });
    $("fp-cifre").append(cifreGC([["Dovuto", euro(fpSomma(ord, "dov"))], ["Pagato", euro(fpSomma(ord, "pg"))], ["Saldo", fpTestoSaldo(cum)]]));
    if (!ord.length) { box.append(el("p", { class: "muted" }, "Niente nel periodo scelto.")); return; }
    box.append(fpTabella([
      { t: "Mese", forte: true, v: (m) => nomeMese(m.ym + "-01") },
      { t: "Cedolino (dovuto)", n: true, v: (m) => (m.c.length ? euro(m.dov) : m.manca ? etichettaGC("manca", "giallo") : m.fuori ? etichettaGC("non in forza", "neutro") : "—") },
      { t: "Pagato", n: true, v: (m) => (m.p.length ? euro(m.pg) : "—") },
      { t: "Residuo da pagare", v: (m) => fpEtichettaResiduo(m.cum) },
    ], ord.slice().reverse(), { dettaglio: (m, td) => {
      td.replaceChildren(); const d = el("div", { class: "fp-dett" });
      m.c.forEach((x) => d.append(el("p", {}, "Cedolino " + fpTipo(x) + ": netto " + euro(x.netto) + (Number(x.recupero_acconto) ? " + acconto trattenuto " + euro(x.recupero_acconto) : "") + " = dovuto " + euro(x.dovuto) + " ", x.drive_id ? fpLink(x.drive_id, "Apri cedolino") : etichettaGC("PDF non trovato", "giallo"))));
      m.p.forEach((x) => d.append(el("p", {}, data(String(x.data).slice(0, 10)) + ": bonifico " + euro(x.importo) + " — " + fpEstremi(x) + " ", fpProva(x))));
      if (!m.c.length) d.append(el("p", { class: "muted" }, m.manca ? "In forza in questo mese: il cedolino è da richiedere." : m.fuori ? "Non in forza in questo mese: nessun cedolino dovuto." : "Nessun cedolino in questo mese."));
      td.append(d); } }));
  }

  function fpCedolini(f, box) {
    const ced = fpCedF(f).slice().sort((a, b) => (fpYm(a) < fpYm(b) ? 1 : fpYm(a) > fpYm(b) ? -1 : a.dipendente < b.dipendente ? -1 : 1));
    $("fp-cifre").append(cifreGC([["Cedolini", String(ced.length)], ["Dovuto", euro(fpSomma(ced, "dovuto"))]]));
    if (!ced.length) { box.append(el("p", { class: "muted" }, "Nessun cedolino nel periodo scelto.")); return; }
    box.append(fpTabella([
      { t: "Competenza", forte: true, v: (x) => nomeMese(fpYm(x) + "-01") + (fpTipo(x) === "mensile" ? "" : " · " + fpTipo(x)) },
      ...(f.dip ? [] : [{ t: "Persona", v: (x) => x.dipendente }]),
      { t: "Netto", n: true, v: (x) => euro(x.netto) },
      { t: "Acconto trattenuto", n: true, v: (x) => (Number(x.recupero_acconto) ? euro(x.recupero_acconto) : "—") },
      { t: "Dovuto", n: true, v: (x) => euro(x.dovuto) },
      { t: "Originale", az: true, v: (x) => (x.drive_id ? fpLink(x.drive_id, "Apri cedolino") : etichettaGC("PDF non trovato", "giallo")) },
    ], ced));
  }

  const fpEstremi = (x) => [x.riferimento, x.causale, x.mov_descrizione ? String(x.mov_descrizione).slice(0, 90) : null, !x.riferimento && !x.causale && !x.mov_descrizione ? x.fonti : null].filter(Boolean).join(" · ") || "—";
  function fpProva(x) {
    if (x.prova_drive_id) return fpLink(x.prova_drive_id, x.prova_tipo === "ricevuta del bonifico" ? "Apri ricevuta" : "Apri estratto");
    if (x.fonti) return etichettaGC("Fonte: " + String(x.fonti).slice(0, 60), "info");
    return etichettaGC("Prova mancante", "giallo");
  }
  async function fpScrivi(fn, args) {
    const { error } = await db.rpc(fn, args); if (error) { avviso("Non salvato: " + error.message); return; }
    await caricaFascPaghe();
  }
  function fpAzioni(x) {
    const w = el("span", {});
    if (x.certezza === "da confermare" && !x.escluso) w.append(pulsanteGC("È giusto", () => { if (confirm("Confermi che questo bonifico di " + euro(x.importo) + " è lo stipendio di " + x.dipendente + "?")) fpScrivi("pagamento_stipendio_conferma", { p_id: x.partitario_id }); }, "small"), " ");
    if (x.escluso) w.append(pulsanteGC("Rimetti negli stipendi", () => { if (confirm("Rimettere questo pagamento di " + euro(x.importo) + " tra gli stipendi di " + x.dipendente + "?")) fpScrivi("pagamento_stipendio_stato", { p_id: x.partitario_id, p_escluso: false, p_motivo: null }); }, "small sec"));
    else w.append(pulsanteGC("Non è stipendio", () => { const m = prompt("Perché non è stipendio? (per esempio: prestito, utili)", "prestito"); if (m === null) return; fpScrivi("pagamento_stipendio_stato", { p_id: x.partitario_id, p_escluso: true, p_motivo: m }); }, "small sec"));
    return w;
  }
  const fpColonnePag = (conPersona) => [
    { t: "Data", forte: true, v: (x) => data(String(x.data).slice(0, 10)) },
    ...(conPersona ? [{ t: "Persona", v: (x) => x.dipendente }] : []),
    { t: "Importo", n: true, v: (x) => euro(x.importo) },
    { t: "Estremi", v: (x) => fpEstremi(x) },
    { t: "Prova del pagamento", v: (x) => fpProva(x) },
    { t: "Natura", v: (x) => (x.escluso ? etichettaGC("Non stipendio: " + String(x.motivo_esclusione || "").slice(0, 70), "rosso") : fpNaturaEt(x)) },
    { t: "Azioni", az: true, v: (x) => fpAzioni(x) },
  ];
  function fpPagamenti(f, box) {
    const lista = fpPagF(f, fpEsclusi ? "tutti" : "stipendi").slice().sort((a, b) => (a.data < b.data ? 1 : a.data > b.data ? -1 : 0));
    const stip = lista.filter((x) => !x.escluso);
    $("fp-cifre").append(cifreGC([["Bonifici stipendio", String(stip.length)], ["Importo", euro(fpSomma(stip, "importo"))]]));
    const lab = el("label", { style: "display:flex;align-items:center;gap:8px;margin:6px 0;font-size:1rem" }), cb = el("input", { type: "checkbox", style: "width:auto;min-height:0" });
    cb.checked = fpEsclusi; cb.addEventListener("change", () => { fpEsclusi = cb.checked; fpLimite = 150; disegnaFascPaghe(); });
    lab.append(cb, "Mostra anche i non stipendi (prestiti, utili, conciliazioni)"); box.append(lab);
    if (!lista.length) { box.append(el("p", { class: "muted" }, "Nessun pagamento nel periodo scelto.")); return; }
    box.append(fpTabella(fpColonnePag(!f.dip), lista, { classe: (x) => (x.escluso ? "giallo" : "") }));
  }

  // Cedolini e bonifici: ogni cedolino con i bonifici che lo pagano (tabella cedolini_abbinamenti, funzione abbina_cedolini_pagamenti, migrazione 0487).
  const FP_ABB = [["tutti", "Tutti"], ["pagato", "Pagati"], ["pagato in parte", "Pagati in parte"], ["senza pagamento", "Senza pagamento"], ["bonifici", "Bonifici senza cedolino"]];
  const fpEtStato = (st) => etichettaGC(st === "pagato" ? "Pagato" : st === "pagato in parte" ? "Pagato in parte" : st === "senza pagamento" ? "Senza pagamento" : st === "prima del registro dei bonifici" ? "Prima del 2018: bonifici non registrati" : "Netto zero", st === "pagato" ? "fatto" : st === "senza pagamento" ? "giallo" : st === "pagato in parte" ? "giallo" : "neutro");
  function fpAbbinamenti(f, box) {
    const dentro = (x) => (!f.dip || fpKey(x) === f.dip) && (!f.peri || x.nel_perimetro !== false) && fpDentro(String(x.data).slice(0, 7), f);
    const ced = fpAbbC.filter(dentro), pag = fpAbbP.filter(dentro);
    const conta = (st) => ced.filter((x) => x.stato === st);
    const sp = pag.filter((x) => x.non_abbinato > 0.005);
    $("fp-cifre").append(cifreGC([["Pagati", String(conta("pagato").length)], ["In parte", String(conta("pagato in parte").length)], ["Senza pagamento", String(conta("senza pagamento").length)], ["Da pagare", euro(fpSomma(ced.filter((x) => x.stato === "pagato in parte" || x.stato === "senza pagamento"), "residuo"))], ["Bonifici senza cedolino", euro(fpSomma(sp, "non_abbinato"))]]));
    const agg = pulsanteGC("Aggiorna i collegamenti", async () => { const { error } = await db.rpc("abbina_cedolini_pagamenti"); if (error) { avviso("Non aggiornato: " + error.message); return; } await caricaFascPaghe(); }, "small sec");
    box.append(el("p", { class: "muted" }, "Ogni cedolino è agganciato ai bonifici che lo pagano: prima il bonifico uguale al netto, poi due bonifici che sommati fanno il netto, poi i bonifici restanti in ordine di data (fino a 45 giorni prima e 120 dopo), infine quelli arrivati più tardi, segnati «in ritardo». Se arrivano nuovi cedolini o bonifici, premi «Aggiorna i collegamenti». "), agg);
    const tabs = el("div", { class: "tabs", role: "group", "aria-label": "Quali mostrare" });
    FP_ABB.forEach(([k, nome]) => { const b = el("button", { type: "button", class: k === fpAbbStato ? "on" : "" }, nome); b.addEventListener("click", () => { fpAbbStato = k; fpLimite = 150; disegnaFascPaghe(); }); tabs.append(b); });
    box.append(tabs);
    if (fpAbbStato === "bonifici") {
      if (!sp.length) { box.append(el("p", { class: "muted" }, "Tutti i bonifici del periodo sono agganciati a un cedolino.")); return; }
      box.append(fpTabella([
        { t: "Data", forte: true, v: (x) => data(String(x.data).slice(0, 10)) },
        ...(f.dip ? [] : [{ t: "Persona", v: (x) => x.dipendente }]),
        { t: "Bonifico", n: true, v: (x) => euro(x.importo) },
        { t: "Non agganciato", n: true, v: (x) => euro(x.non_abbinato) },
        { t: "Stato", v: (x) => etichettaGC(x.stato === "abbinato in parte" ? "Agganciato in parte" : "Senza cedolino", "giallo") },
      ], sp.slice().sort((a, b) => (a.data < b.data ? 1 : a.data > b.data ? -1 : 0))));
      return;
    }
    const lista = ced.filter((x) => fpAbbStato === "tutti" || x.stato === fpAbbStato).slice().sort((a, b) => (a.data < b.data ? 1 : a.data > b.data ? -1 : a.dipendente < b.dipendente ? -1 : 1));
    if (!lista.length) { box.append(el("p", { class: "muted" }, "Nessun cedolino con questo stato nel periodo scelto.")); return; }
    box.append(fpTabella([
      { t: "Cedolino", forte: true, v: (x) => x.riferimento },
      ...(f.dip ? [] : [{ t: "Persona", v: (x) => x.dipendente }]),
      { t: "Netto", n: true, v: (x) => euro(x.netto) },
      { t: "Pagato", n: true, v: (x) => euro(x.pagato) },
      { t: "Residuo", n: true, v: (x) => (Number(x.residuo) > 0.005 ? euro(x.residuo) : "—") },
      { t: "Stato", v: (x) => fpEtStato(x.stato) },
      { t: "Bonifici", v: (x) => (x.n_pagamenti ? x.n_pagamenti + (x.n_pagamenti === 1 ? " bonifico del " : " bonifici dal ") + data(String(x.prima_data).slice(0, 10)) + (x.n_pagamenti > 1 && x.ultima_data !== x.prima_data ? " al " + data(String(x.ultima_data).slice(0, 10)) : "") + (Number(x.n_lontani) ? " (in ritardo di oltre 120 giorni)" : "") : "—") },
    ], lista));
  }

  function fpCercare(f, box) {
    const senza = fpPagF(f, "stipendi").filter((x) => !x.prova_drive_id && !x.fonti).sort((a, b) => (a.data < b.data ? 1 : -1));
    const soloFonte = fpPagF(f, "stipendi").filter((x) => !x.prova_drive_id && x.fonti).length;
    const senzaPdf = fpCedF(f).filter((x) => !x.drive_id);
    $("fp-cifre").append(cifreGC([["Prove di pagamento mancanti", String(senza.length)], ["Cedolini senza PDF", String(senzaPdf.length)]]));
    if (soloFonte) box.append(el("p", { class: "muted" }, soloFonte + (soloFonte === 1 ? " pagamento ha" : " pagamenti hanno") + " una fonte scritta (per esempio il resoconto SumUp) ma non un file su Drive: non " + (soloFonte === 1 ? "è contato" : "sono contati") + " qui."));
    if (!senza.length && !senzaPdf.length) { box.append(el("p", { class: "muted" }, "Niente da cercare nel periodo scelto.")); return; }
    const righe = [...senzaPdf.map((x) => ({ p: x.dipendente, cosa: "PDF del cedolino " + fpTipo(x) + " di " + nomeMese(fpYm(x) + "-01"), dett: "Netto " + euro(x.netto), ord: fpYm(x) + "-31" })),
      ...senza.map((x) => ({ p: x.dipendente, cosa: "Prova del bonifico (ricevuta o estratto conto)", dett: data(String(x.data).slice(0, 10)) + " · " + euro(x.importo), ord: String(x.data).slice(0, 10) }))].sort((a, b) => (a.ord < b.ord ? 1 : -1));
    box.append(fpTabella([{ t: "Persona", forte: true, v: (x) => x.p }, { t: "Cosa manca", v: (x) => x.cosa }, { t: "Dettaglio", v: (x) => x.dett }], righe));
  }

  function fpChiarire(f, box) {
    const dubbi = fpPagF(f, "stipendi").filter((x) => x.certezza === "da confermare");
    const grandi = fpPagF(f, "esclusi").filter((x) => /da confermare/i.test(x.motivo_esclusione || ""));
    const lista = [...new Set([...dubbi, ...grandi])].sort((a, b) => (a.data < b.data ? 1 : a.data > b.data ? -1 : 0));
    $("fp-cifre").append(cifreGC([["Da chiarire", String(lista.length)], ["Importo", euro(fpSomma(lista, "importo"))], ["Bonifici da associare", String(fpDaAss.length)]]));
    // Bonifici in uscita che nominano una persona ma non sono nel partitario: si associano alla persona, con la natura (0578). Niente si scrive da solo.
    if (fpDaAss.length) {
      box.append(el("h3", { style: "margin:.4rem 0" }, "Bonifici a persone non ancora nel partitario"),
        el("p", { class: "muted" }, "Come si lega una fattura a un bonifico, qui si lega un bonifico a una persona: scegli la persona (il cognome è sempre nella causale). Il bonifico entra come pagamento sulla posizione della persona, senza abbinarlo a un cedolino."));
      box.append(tabellaGC([
        { t: "Data", forte: true, v: (x) => data(String(x.data).slice(0, 10)) }, { t: "Importo", n: true, v: (x) => euro(x.importo) }, { t: "Dalla banca", v: (x) => x.descrizione },
        { t: "Associa a", az: true, v: (x) => { const pers = el("select", { "aria-label": "Persona" }, ...fpAnag.map((n) => el("option", { value: n.id }, n.nominativo))); const cand = fpAnag.find((n) => String(n.nominativo).toUpperCase() === String(x.candidato || "").toUpperCase()); if (cand) pers.value = cand.id; return el("span", { style: "display:flex;gap:6px;align-items:center;flex-wrap:wrap" }, el("span", { class: "muted" }, x.n_candidati > 1 ? x.n_candidati + " persone con questo cognome" : ""), pers,
            pulsanteGC("Associa", async (b) => { b.disabled = true; const r = await db.rpc("partitario_associa_bonifico", { p_movimento: x.movimento_id, p_dipendente_id: pers.value, p_natura: null });
              if (r.error) { avviso("Non associato: " + r.error.message); b.disabled = false; return; } avviso("Bonifico associato a " + (fpNomi.get(pers.value) || pers.selectedOptions[0].textContent) + ".", true); await caricaFascPaghe(); }, "small")); } },
      ], fpDaAss));
      box.append(el("h3", { style: "margin:.8rem 0 .4rem" }, "Pagamenti da chiarire (di quale persona sono)"));
    }
    if (!lista.length) { box.append(el("p", { class: "muted" }, "Nessun bonifico da chiarire nel periodo scelto.")); return; }
    box.append(fpTabella([...fpColonnePag(!f.dip).filter((c) => c.t !== "Cedolino collegato")], lista, { classe: (x) => (x.escluso ? "giallo" : "") }));
  }
  $("fp-dip").addEventListener("change", () => { fpLimite = 150; disegnaFascPaghe(); });
  $("fp-peri").addEventListener("change", () => { fpLimite = 150; disegnaFascPaghe(); });
  $("fp-dal").addEventListener("change", () => { fpLimite = 150; disegnaFascPaghe(); }); $("fp-al").addEventListener("change", () => { fpLimite = 150; disegnaFascPaghe(); });
  $("fp-azzera").addEventListener("click", () => { $("fp-dal").value = ""; $("fp-al").value = ""; $("fp-dip").value = ""; $("fp-peri").checked = false; fpLimite = 150; disegnaFascPaghe(); });
