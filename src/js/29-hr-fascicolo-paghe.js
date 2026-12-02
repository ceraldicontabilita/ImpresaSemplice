  // ── HR: Fascicolo paghe ──
  // Il saldo legge il registro per data contabile. Gli abbinamenti descrivono le quote attribuite a ciascun cedolino.
  const FP_VISTE = [["saldi", "Saldi dipendenti"], ["partitario", "Partitario mensile"], ["cedolini", "Cedolini"], ["pagamenti", "Pagamenti effettuati"], ["cercare", "Documenti da cercare"], ["chiarire", "Bonifici da chiarire"]];
  let fpCed = [], fpPag = [], fpVista = "saldi", fpEsclusi = false, fpLimite = 150;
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
  const fpNotaPrima = (box, prima) => { if (prima.length) box.append(el("p", { class: "registro-nota" }, "La scheda Cedolini mostra anche " + prima.length + (prima.length === 1 ? " cedolino precedente" : " cedolini precedenti") + " al registro dei bonifici (" + euro(fpSomma(prima, "dovuto")) + "). Il saldo parte dal 2018.")); };
  const fpCedF = (f) => fpCed.filter((x) => (!f.dip || fpKey(x) === f.dip) && (!f.peri || x.nel_perimetro !== false) && fpDentro(fpYm(x), f));
  const fpPagF = (f, quali) => fpPag.filter((x) => (!f.dip || fpKey(x) === f.dip) && (!f.peri || x.nel_perimetro !== false) && fpDentro(String(x.data).slice(0, 7), f) && (quali === "tutti" || (quali === "esclusi") === !!x.escluso));
  let fpNat = new Map(), fpDaAss = [], fpAnag = [], fpEventi = [], fpLegami = [];
  const FP_NATURE = [["stipendio", "Stipendio"], ["acconto", "Acconto"], ["saldo", "Saldo"], ["TFR", "TFR"], ["tredicesima", "Tredicesima"], ["rimborso", "Rimborso"], ["altro", "Altro"]];
  const fpNaturaEt = (x) => { const n = fpNat.get(x.partitario_id); const nat = n ? n.natura : null; const t = nat && nat !== "da confermare" ? (FP_NATURE.find((q) => q[0] === nat) || [0, nat])[1] : "Da confermare";
    if (!nat || nat === "da confermare") return el("span", { class: "hr-vuoto" }, "—");
    const e = etichettaGC(t, nat === "acconto" ? "info" : "fatto"); if (n && n.fonte) e.title = "Natura: " + n.fonte; return e; };
  // Il titolare dichiara la natura di un bonifico (acconto, saldo, TFR…): si salva sul partitario, non si inventa.
  // Ogni scheda legge solo ciò che le serve (tappa 2, 23/11/2026). Sempre: cedolini e pagamenti (due viste). A richiesta, una volta sola:
  // natura dei bonifici (schede Pagamenti e Bonifici da chiarire), bonifici da associare e persone (Bonifici da chiarire), persone e rapporto di lavoro (Partitario di una persona).
  let fpExtra = {}, fpLetture = new Map(), fpLettura = 0, fpErroreLegami = "";
  const FP_METODI = { esatto: "Importo esatto", somma: "Somma di bonifici", finestra: "Abbinamento per periodo" };
  function fpAbbinamenti() {
    const cedolini = new Map(fpCed.map((x) => [String(x.partitario_id), x]));
    const pagamenti = new Map(fpPag.filter((x) => !x.escluso).map((x) => [String(x.partitario_id), x]));
    const perCedolino = new Map(), perPagamento = new Map();
    for (const x of fpLegami) {
      const cedolino = cedolini.get(String(x.cedolino_id)), pagamento = pagamenti.get(String(x.pagamento_id));
      if (!cedolino || !pagamento || fpKey(cedolino) !== fpKey(pagamento)) continue;
      const legame = { ...x, cedolino, pagamento };
      for (const [indice, id] of [[perCedolino, cedolino.partitario_id], [perPagamento, pagamento.partitario_id]]) {
        if (!indice.has(id)) indice.set(id, []);
        indice.get(id).push(legame);
      }
    }
    return { perCedolino, perPagamento };
  }
  function fpStatoLegami(box) {
    if (fpExtra.abbinamenti) return;
    box.append(el("p", { class: "msg", role: "status" }, fpErroreLegami ? "Abbinamenti ai cedolini non disponibili. " + fpErroreLegami : "Caricamento degli abbinamenti ai cedolini…"));
  }
  const FP_LETTURE = {
    abbinamenti: () => tutteLePagine(() => db.from("cedolini_abbinamenti").select("id,cedolino_id,pagamento_id,importo,metodo,lontano").eq("valido", true).order("id")),
    natura: () => tutteLePagine(() => db.from("partitario_pagamenti_natura").select("*").order("partitario_id")),
    daass: () => db.from("bonifici_dipendenti_da_associare").select("*").order("data", { ascending: false }).limit(300),
    persone: () => db.from("anagrafica_collaboratori").select("id,nominativo,codice_fiscale").order("nominativo").limit(500),
    eventi: () => tutteLePagine(() => db.from("rapporto_eventi").select("*").order("documento_id")),
  };
  async function fpAssicura() {
    const f = fpFiltri(), serve = [];
    if (["pagamenti", "cedolini"].includes(fpVista) || (fpVista === "partitario" && f.dip)) serve.push("abbinamenti");
    if (["pagamenti", "chiarire"].includes(fpVista)) serve.push("natura");
    if (fpVista === "chiarire") serve.push("daass", "persone");
    if (fpVista === "partitario" && f.dip) serve.push("persone", "eventi");
    const letture = fpLetture;
    await Promise.all(serve.map((k) => {
      if (fpExtra[k]) return;
      if (letture.has(k)) return letture.get(k);
      const richiesta = (async () => {
        const r = await FP_LETTURE[k]();
        if (letture !== fpLetture) return;
        const righe = r.error ? [] : (r.data || []);
        if (k === "abbinamenti") {
          fpErroreLegami = r.error?.message || "";
          fpLegami = righe;
        } else if (k === "natura") fpNat = new Map(righe.map((x) => [x.partitario_id, x]));
        else if (k === "daass") fpDaAss = righe;
        else if (k === "persone") fpAnag = righe.map((x) => ({ id: String(x.id), nominativo: x.nominativo, cf: x.codice_fiscale }));
        else if (k === "eventi") fpEventi = righe;
        if (!r.error) fpExtra[k] = true;
      })().finally(() => letture.delete(k));
      letture.set(k, richiesta);
      return richiesta;
    }));
  }
  // Ridisegna dopo aver caricato (se serve) i dati della scheda scelta.
  const fpMostra = async () => {
    const lettura = fpLettura;
    await fpAssicura();
    if (lettura === fpLettura) disegnaFascPaghe();
  };
  async function caricaFascPaghe() {
    avviso("");
    const lettura = ++fpLettura;
    fpExtra = {}; fpLetture = new Map(); fpLegami = []; fpErroreLegami = "";
    $("fp-cifre").replaceChildren();
    $("fp-corpo").replaceChildren(el("p", { class: "muted", role: "status" }, "Caricamento del fascicolo paghe…"));
    const [a, b] = await Promise.all([
      tutteLePagine(() => db.from("paghe_cedolini").select("*").order("anno").order("mese").order("partitario_id")),
      tutteLePagine(() => db.from("paghe_pagamenti").select("*").order("data").order("partitario_id")),
    ]);
    if (lettura !== fpLettura) return;
    if (a.error || b.error) {
      $("fp-corpo").replaceChildren(el("p", { class: "msg", role: "status" }, "Fascicolo paghe non disponibile."));
      avviso("Lettura non riuscita: " + (a.error || b.error).message); return;
    }
    fpCed = a.data; fpPag = b.data;
    const sel = $("fp-dip"), prima = sel.value; sel.replaceChildren(el("option", { value: "" }, "Tutte le persone"));
    fpNomi = new Map(); [...fpCed, ...fpPag].forEach((x) => { if (!fpNomi.has(fpKey(x))) fpNomi.set(fpKey(x), x.dipendente); });
    [...fpNomi.entries()].sort((a, b) => (a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : 0)).forEach(([k, n]) => sel.append(el("option", { value: k }, n)));
    if (prima && [...sel.options].some((o) => o.value === prima)) sel.value = prima;
    await fpMostra();
  }
  function disegnaFascPaghe() {
    const t = $("fp-tabs"); t.replaceChildren();
    FP_VISTE.forEach(([k, nome]) => { const b = el("button", { type: "button", class: k === fpVista ? "on" : "" }, nome); b.addEventListener("click", () => { fpVista = k; fpLimite = 150; fpMostra(); }); t.append(b); });
    const f = fpFiltri(), box = $("fp-corpo"); box.replaceChildren(); $("fp-cifre").replaceChildren();
    ({ saldi: fpSaldi, partitario: fpPartitario, cedolini: fpCedolini, pagamenti: fpPagamenti, cercare: fpCercare, chiarire: fpChiarire })[fpVista](f, box);
  }
  const fpApri = (chiave, vista) => { $("fp-dip").value = chiave; fpVista = vista; fpLimite = 150; fpMostra(); window.scrollTo({ top: 0 }); };
  // tabella con «Mostra altri» quando le righe sono tante
  function fpTabella(colonne, righe, opz = {}) {
    const w = el("div", {}); const mostra = righe.slice(0, fpLimite);
    w.append(tabellaGC(colonne, mostra, opz));
    if (righe.length > mostra.length) { const b = el("button", { type: "button", class: "sec fp-b" }, "Mostra altri (" + (righe.length - mostra.length) + ")"); b.addEventListener("click", () => { fpLimite += 150; disegnaFascPaghe(); }); w.append(b); }
    return w;
  }
  // Il saldo non si scrive mai con il segno meno: «Da pagare X» se resta da dare, «Pagato in più X» se si è dato troppo, «Pareggio» se torna (titolare 23/11/2026).
  const fpTestoSaldo = (r) => (r > 0 ? "Residuo " + euro(r) : r < 0 ? "Eccedenza " + euro(-r) : "Pareggio");
  const fpEtichettaResiduo = (r) => etichettaGC(fpTestoSaldo(r), r > 0 ? "giallo" : r < 0 ? "info" : "fatto");

  function fpSaldi(f, box) {
    const tutti = fpCedF(f), ced = tutti.filter((x) => fpYm(x) >= FP_REGISTRO), pag = fpPagF(f, "stipendi"), esc = fpPagF(f, "esclusi");
    fpNotaPrima(box, tutti.filter((x) => fpYm(x) < FP_REGISTRO));
    box.append(el("p", { class: "registro-nota" }, "Il saldo di registro comprende i bonifici da confermare segnalati in tabella. Apri il partitario per vedere i collegamenti ai cedolini e le date bancarie."));
    const chiavi = [...new Set([...ced.map(fpKey), ...pag.map(fpKey)])].sort((a, b) => ((fpNomi.get(a) || "") < (fpNomi.get(b) || "") ? -1 : 1));
    const righe = chiavi.map((k) => { const c = ced.filter((x) => fpKey(x) === k), p = pag.filter((x) => fpKey(x) === k); const dov = fpSomma(c, "dovuto"), pg = fpSomma(p, "importo");
      return { k, n: fpNomi.get(k) || "", nc: c.length, dov, pg, res: fpTondo(dov - pg), conf: p.filter((x) => x.certezza === "da confermare").length, esc: esc.filter((x) => fpKey(x) === k).length }; });
    $("fp-cifre").append(cifreGC([["Dovuto", euro(fpSomma(righe, "dov"))], ["Bonifici a registro", euro(fpSomma(righe, "pg"))], ["Saldo di registro", fpTestoSaldo(fpSomma(righe, "res"))]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Niente nel periodo scelto.")); return; }
    box.append(fpTabella([
      { t: "Persona", forte: true, v: (x) => x.n },
      { t: "Cedolini", n: true, v: (x) => x.nc },
      { t: "Dovuto", n: true, v: (x) => euro(x.dov) },
      { t: "Bonifici a registro", n: true, v: (x) => euro(x.pg) },
      { t: "Saldo di registro", v: (x) => fpEtichettaResiduo(x.res) },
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
    const { perCedolino, perPagamento } = fpAbbinamenti();
    fpNotaPrima(box, tutti.filter((x) => fpYm(x) < FP_REGISTRO));
    box.append(el("p", { class: "registro-nota" }, "Gli abbinamenti seguono il mese del cedolino. I bonifici registrati e il saldo progressivo seguono la data bancaria."));
    fpStatoLegami(box);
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
    ord.forEach((m) => { m.dov = fpSomma(m.c, "dovuto"); m.pg = fpSomma(m.p, "importo"); m.legami = m.c.flatMap((x) => perCedolino.get(x.partitario_id) || []); cum = fpTondo(cum + m.dov - m.pg); m.cum = cum; });
    $("fp-cifre").append(cifreGC([["Dovuto", euro(fpSomma(ord, "dov"))], ["Bonifici a registro", euro(fpSomma(ord, "pg"))], ["Saldo di registro", fpTestoSaldo(cum)]]));
    if (!ord.length) { box.append(el("p", { class: "muted" }, "Niente nel periodo scelto.")); return; }
    box.append(fpTabella([
      { t: "Mese", forte: true, v: (m) => nomeMese(m.ym + "-01") },
      { t: "Cedolino (dovuto)", n: true, v: (m) => (m.c.length ? euro(m.dov) : m.manca ? etichettaGC("manca", "giallo") : m.fuori ? etichettaGC("non in forza", "neutro") : "—") },
      { t: "Abbinato ai cedolini", n: true, v: (m) => m.legami.length ? euro(fpSomma(m.legami, "importo")) : m.c.length && fpExtra.abbinamenti ? "Nessun abbinamento" : "—" },
      { t: "Bonifici per data banca", n: true, v: (m) => (m.p.length ? euro(m.pg) : "—") },
      { t: "Saldo progressivo", v: (m) => fpEtichettaResiduo(m.cum) },
      { t: "Dettaglio", az: true, v: (m, apri) => {
        const bottone = pulsanteGC("Apri mese", apri, "small sec");
        bottone.setAttribute("data-gc-dettaglio", "");
        bottone.setAttribute("aria-expanded", "false");
        bottone.setAttribute("aria-label", "Apri " + nomeMese(m.ym + "-01"));
        return bottone;
      } },
    ], ord.slice().reverse(), { dettaglio: (m, td) => {
      td.replaceChildren(); const d = el("div", { class: "fp-dett" });
      m.c.forEach((x) => {
        d.append(el("p", {}, "Cedolino " + fpTipo(x) + ": netto " + euro(x.netto) + (Number(x.recupero_acconto) ? " + acconto trattenuto " + euro(x.recupero_acconto) : "") + " = dovuto " + euro(x.dovuto) + " ", x.drive_id ? fpLink(x.drive_id, "Apri cedolino") : etichettaGC("PDF non trovato", "giallo")));
        const legami = perCedolino.get(x.partitario_id) || [];
        if (!legami.length && fpExtra.abbinamenti) d.append(el("p", { class: "registro-nota" }, "Nessun bonifico abbinato a questo cedolino."));
        legami.forEach((a) => d.append(el("p", {}, "Bonifico del " + data(a.pagamento.data) + " · quota abbinata " + euro(a.importo) + " · " + (FP_METODI[a.metodo] || a.metodo || "Metodo non indicato") + (a.lontano ? " · Data distante" : "") + (a.pagamento.certezza === "da confermare" ? " · Da confermare" : "") + " ", fpProva(a.pagamento))));
      });
      if (m.p.length) d.append(el("h3", {}, "Bonifici registrati in questo mese"));
      m.p.forEach((x) => d.append(el("p", {}, data(x.data) + " · " + euro(x.importo) + " · " + fpEstremi(x) + " ", fpProva(x),
        fpExtra.abbinamenti ? el("span", { class: "registro-nota" }, " " + fpCompetenza(perPagamento.get(x.partitario_id))) : null)));
      if (!m.c.length) d.append(el("p", { class: "muted" }, m.manca ? "In forza in questo mese: il cedolino è da richiedere." : m.fuori ? "Non in forza in questo mese: nessun cedolino dovuto." : "Nessun cedolino in questo mese."));
      td.append(d); } }));
  }

  function fpCedolini(f, box) {
    const ced = fpCedF(f).slice().sort((a, b) => (fpYm(a) < fpYm(b) ? 1 : fpYm(a) > fpYm(b) ? -1 : a.dipendente < b.dipendente ? -1 : 1));
    const { perCedolino } = fpAbbinamenti();
    fpStatoLegami(box);
    $("fp-cifre").append(cifreGC([["Cedolini", String(ced.length)], ["Dovuto", euro(fpSomma(ced, "dovuto"))]]));
    if (!ced.length) { box.append(el("p", { class: "muted" }, "Nessun cedolino nel periodo scelto.")); return; }
    box.append(fpTabella([
      { t: "Competenza", forte: true, v: (x) => nomeMese(fpYm(x) + "-01") + (fpTipo(x) === "mensile" ? "" : " · " + fpTipo(x)) },
      ...(f.dip ? [] : [{ t: "Persona", v: (x) => x.dipendente }]),
      { t: "Netto", n: true, v: (x) => euro(x.netto) },
      { t: "Acconto trattenuto", n: true, v: (x) => (Number(x.recupero_acconto) ? euro(x.recupero_acconto) : "—") },
      { t: "Dovuto", n: true, v: (x) => euro(x.dovuto) },
      { t: "Bonifici abbinati", n: true, v: (x) => perCedolino.has(x.partitario_id) ? euro(fpSomma(perCedolino.get(x.partitario_id), "importo")) : fpYm(x) < FP_REGISTRO ? "Prima del registro" : fpExtra.abbinamenti ? "Nessun abbinamento" : "—" },
      { t: "Originale", az: true, v: (x) => (x.drive_id ? fpLink(x.drive_id, "Apri cedolino") : etichettaGC("PDF non trovato", "giallo")) },
    ], ced));
  }

  const fpEstremi = (x) => [x.riferimento, x.causale, x.mov_descrizione ? String(x.mov_descrizione).slice(0, 90) : null, !x.riferimento && !x.causale && !x.mov_descrizione ? x.fonti : null].filter(Boolean).join(" · ") || "—";
  const fpCompetenza = (legami) => (legami?.length ? legami.map((a) => nomeMese(fpYm(a.cedolino) + "-01") + (fpTipo(a.cedolino) === "mensile" ? "" : " " + fpTipo(a.cedolino)) + " (" + euro(a.importo) + ")").join(" · ") : "Da abbinare a un cedolino");
  function fpProva(x) {
    if (x.prova_drive_id) return fpLink(x.prova_drive_id, x.prova_tipo === "ricevuta del bonifico" ? "Apri ricevuta" : "Apri estratto");
    if (x.movimento_id) return etichettaGC("Addebito in banca", "info");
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
    const { perPagamento } = fpAbbinamenti();
    const senzaCedolino = stip.filter((x) => !perPagamento.has(x.partitario_id)).length;
    $("fp-cifre").append(cifreGC([["Bonifici stipendio", String(stip.length)], ["Importo", euro(fpSomma(stip, "importo"))], ...(fpExtra.abbinamenti ? [["Senza cedolino abbinato", String(senzaCedolino)]] : [])]));
    fpStatoLegami(box);
    const lab = el("label", { style: "display:flex;align-items:center;gap:8px;margin:6px 0;font-size:1rem" }), cb = el("input", { type: "checkbox", style: "width:auto;min-height:0" });
    cb.checked = fpEsclusi; cb.addEventListener("change", () => { fpEsclusi = cb.checked; fpLimite = 150; disegnaFascPaghe(); });
    lab.append(cb, "Mostra anche i non stipendi (prestiti, utili, conciliazioni)"); box.append(lab);
    if (!lista.length) { box.append(el("p", { class: "muted" }, "Nessun pagamento nel periodo scelto.")); return; }
    const colonne = fpColonnePag(!f.dip);
    colonne.splice(-1, 0, { t: "Cedolini collegati", v: (x) => x.escluso || !fpExtra.abbinamenti ? "—" : fpCompetenza(perPagamento.get(x.partitario_id)) });
    box.append(fpTabella(colonne, lista, { classe: (x) => (x.escluso ? "giallo" : "") }));
  }

  function fpCercare(f, box) {
    const senza = fpPagF(f, "stipendi").filter((x) => !x.movimento_id && !x.prova_drive_id && !x.fonti).sort((a, b) => (a.data < b.data ? 1 : -1));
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
        { t: "Associa a", az: true, v: (x) => {
          const pers = el("select", { "aria-label": "Persona" }, el("option", { value: "" }, "Scegli la persona"), ...fpAnag.map((n) => el("option", { value: n.id }, n.nominativo)));
          const bottone = pulsanteGC("Associa", async (b) => {
            const id = pers.value;
            if (!id) return;
            b.disabled = true;
            pers.disabled = true;
            const r = await db.rpc("partitario_associa_bonifico", { p_movimento: x.movimento_id, p_dipendente_id: id, p_natura: null });
            if (r.error) { avviso("Non associato: " + r.error.message); b.disabled = false; pers.disabled = false; return; }
            await caricaFascPaghe();
            avviso("Bonifico associato a " + pers.selectedOptions[0].textContent + ".", true);
          }, "small");
          bottone.disabled = true;
          pers.addEventListener("change", () => { bottone.disabled = !pers.value; });
          return el("div", { class: "row" }, x.n_candidati > 1 ? el("span", { class: "registro-nota" }, x.n_candidati + " persone con questo cognome") : null, pers, bottone);
        } },
      ], fpDaAss));
      box.append(el("h3", { style: "margin:.8rem 0 .4rem" }, "Pagamenti da chiarire (di quale persona sono)"));
    }
    if (!lista.length) { box.append(el("p", { class: "muted" }, "Nessun bonifico da chiarire nel periodo scelto.")); return; }
    box.append(fpTabella([...fpColonnePag(!f.dip).filter((c) => c.t !== "Cedolino collegato")], lista, { classe: (x) => (x.escluso ? "giallo" : "") }));
  }
  $("fp-dip").addEventListener("change", () => { fpLimite = 150; fpMostra(); });
  $("fp-peri").addEventListener("change", () => { fpLimite = 150; disegnaFascPaghe(); });
  $("fp-dal").addEventListener("change", () => { fpLimite = 150; disegnaFascPaghe(); }); $("fp-al").addEventListener("change", () => { fpLimite = 150; disegnaFascPaghe(); });
  $("fp-azzera").addEventListener("click", () => { $("fp-dal").value = ""; $("fp-al").value = ""; $("fp-dip").value = ""; $("fp-peri").checked = false; fpLimite = 150; disegnaFascPaghe(); });
