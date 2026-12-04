  // ── Cedolini ──────────────────────────────────────────────────────────────
  // I periodi di rapporto si ricavano dagli eventi letti dai documenti (vista rapporto_eventi): assunzione (con data fine se a termine),
  // proroga (sposta la fine, stessa data di inizio), dimissioni/risoluzione (fine = giorno prima della decorrenza), cessazione (ultimo giorno).
  let cedTutti = [], cedEventi = [];
  async function caricaCedolini() {
    const copia = await listaCopia({ nome: "cedolini", lista: "cedolini", tabella: "cedolini_elenco", colData: "anno", colChiave: "id" });
    if (copia.error) { avviso("Lettura non riuscita: " + copia.error.message); return; }
    cedTutti = copia.data;
    const ev = await tutteLePagine(() => db.from("rapporto_eventi").select("*").order("documento_id"));
    cedEventi = ev.error ? [] : (ev.data || []);
    const anni = [...new Set(cedTutti.map((x) => x.anno))].sort((a, b) => b - a);
    const sel = $("ced-anno"); const prima = sel.value; sel.replaceChildren();
    anni.forEach((a) => sel.append(el("option", { value: a }, String(a))));
    if (prima && anni.map(String).includes(prima)) sel.value = prima;
    disegnaCedolini();
  }
  const FINE_TIPO = { dimissioni: "Dimissioni", risoluzione: "Risoluzione consensuale", cessazione: "Cessazione", assunzione: "Fine contratto a termine", proroga: "Fine contratto (dopo proroga)" };
  function periodiRapporto(cf, eventiIn, mesiIn) {
    const ev = (eventiIn || cedEventi).filter((e) => e.cf === cf);
    const per = new Map();
    const get = (inizio) => { if (!per.has(inizio)) per.set(inizio, { inizio, fine: null, docFine: null, tipoFine: null, docInizio: null }); return per.get(inizio); };
    ev.filter((e) => e.evento === "assunzione" && e.data_inizio).forEach((e) => { const p = get(e.data_inizio); p.docInizio = p.docInizio || e; if (e.data_fine && !p.docFine) { p.fine = e.data_fine; p.docFine = e; p.tipoFine = "assunzione"; } });
    ev.filter((e) => e.evento === "proroga" && e.data_inizio && e.data_fine).forEach((e) => { const p = get(e.data_inizio); if (!p.fine || e.data_fine > p.fine || p.tipoFine === "assunzione") { p.fine = e.data_fine; p.docFine = e; p.tipoFine = "proroga"; } });
    ev.filter((e) => ["dimissioni", "risoluzione", "cessazione"].includes(e.evento) && e.data_inizio && e.data_fine).forEach((e) => { const p = get(e.data_inizio); p.fine = e.data_fine; p.docFine = e; p.tipoFine = e.evento; });
    // Se dopo la fine documentata arrivano almeno tre cedolini di mesi interi, il rapporto è proseguito (per esempio contratto a termine
    // diventato a tempo indeterminato senza il documento di trasformazione): la fine non vale più. Un solo cedolino dopo la fine (saldo, TFR) non basta.
    const mesiCed = mesiIn || cedTutti.filter((x) => x.codice_fiscale === cf && x.mese <= 12).map((x) => x.anno * 12 + x.mese);
    per.forEach((p) => {
      if (!p.fine) return;
      const f = Number(p.fine.slice(0, 4)) * 12 + Number(p.fine.slice(5, 7));
      if (mesiCed.filter((v) => v > f + 1).length >= 3 && !["dimissioni", "risoluzione", "cessazione"].includes(p.tipoFine)) { p.fine = null; p.docFine = null; p.tipoFine = null; p.esteso = true; }
    });
    return [...per.values()].sort((x, y) => x.inizio.localeCompare(y.inizio));
  }
  const linkDoc = (e) => e && (e.documento_id || e.drive_id) ? originaleArchivioDocumentoUrl(e.documento_id, e.drive_id) : null;
  // Il cedolino di un mese è atteso dal decimo giorno del mese dopo: prima non si dice «manca» (richiesta del titolare, 19/11/2026).
  const cedolinoDovuto = (a, m) => Date.now() >= new Date(a, m, 10).getTime();
  function cellaCedolino(cf, a, m, c, periodi, primo, ultimo) {
    const td = el("td");
    if (c) {
      const testo = c.netto === null ? "letto" : num(c.netto, 2);
      const cl = "ced-chip" + (Number(c.netto) === 0 ? " zero" : "");
      td.append((c.documento_id || c.drive_id) ? el("a", { class: cl, href: originaleArchivioDocumentoUrl(c.documento_id, c.drive_id), target: "_blank", rel: "noopener" }, testo) : el("span", { class: cl }, testo));
      return td;
    }
    if (m > 12) return td;
    const mIni = a + "-" + String(m).padStart(2, "0") + "-01";
    const mFin = a + "-" + String(m).padStart(2, "0") + "-" + String(new Date(a, m, 0).getDate()).padStart(2, "0");
    if (periodi.length) {
      const dentro = periodi.find((p) => p.inizio <= mFin && (!p.fine || p.fine >= mIni));
      if (dentro) {
        const finisceQui = dentro.fine && dentro.fine >= mIni && dentro.fine <= mFin;
        if (finisceQui && dentro.docFine) {
          const u = linkDoc(dentro.docFine);
          const t = FINE_TIPO[dentro.tipoFine] + " il " + data(dentro.fine);
          td.append(u ? el("a", { class: "ced-chip fine", href: u, target: "_blank", rel: "noopener", title: t + " · " + dentro.docFine.nome_file }, "fine " + data(dentro.fine).slice(0, 5)) : el("span", { class: "ced-chip fine", title: t }, "fine " + data(dentro.fine).slice(0, 5)));
        } else if (cedolinoDovuto(a, m)) td.append(el("span", { class: "ced-chip manca", title: "In forza dal " + data(dentro.inizio) + (dentro.fine ? " al " + data(dentro.fine) : "") + ": cedolino da richiedere" }, "manca"));
        return td;
      }
      const prec = [...periodi].reverse().find((p) => p.fine && p.fine < mIni);
      const titolo = prec ? "Non in forza dopo il " + data(prec.fine) + " (" + FINE_TIPO[prec.tipoFine].toLowerCase() + ")" : "Non in forza: nessun rapporto documentato in questo mese";
      td.append(el("span", { class: "ced-chip nonf", title: titolo }, "fuori"));
      return td;
    }
    if (m > primo && m < ultimo) td.append(el("span", { class: "ced-chip manca", title: "Tra il primo e l'ultimo cedolino dell'anno, nessun documento di rapporto" }, "manca"));
    return td;
  }
  function disegnaCedolini() {
    const a = Number($("ced-anno").value);
    const q = $("ced-cerca").value.trim().toLowerCase();
    const anno = cedTutti.filter((x) => x.anno === a);
    const persone = {};
    cedTutti.forEach((x) => { if (x.nominativo) persone[x.codice_fiscale] = x.nominativo; });
    const perCf = {};
    anno.forEach((x) => { (perCf[x.codice_fiscale] = perCf[x.codice_fiscale] || {})[x.mese] = x; });
    const t = $("ced-tab"); t.replaceChildren();
    const mesi = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14];
    const th = el("thead"); const tr = el("tr"); tr.append(el("th", {}, "Dipendente")); mesi.forEach((m) => tr.append(el("th", {}, m <= 12 ? MESI[m - 1].slice(0, 3) : (m === 13 ? "13ª" : "14ª")))); th.append(tr); t.append(th);
    const tb = el("tbody"); const somme = new Array(15).fill(0); let righe = 0;
    Object.keys(perCf).sort((x, y) => (persone[x] || x).localeCompare(persone[y] || y)).forEach((cf) => {
      if (q && !(persone[cf] || cf).toLowerCase().includes(q)) return;
      const presenti = Object.keys(perCf[cf]).map(Number).filter((m) => m <= 12);
      const primo = Math.min(...presenti), ultimo = Math.max(...presenti);
      const periodi = periodiRapporto(cf);
      const celle = mesi.map((m) => cellaCedolino(cf, a, m, perCf[cf][m], periodi, primo, ultimo));
      if ($("ced-filtro").value === "da_vedere" && !celle.some((td) => td.querySelector(".ced-chip.manca"))) return;
      const r = el("tr"); r.append(el("td", {}, persone[cf] || cf));
      celle.forEach((td, i) => { r.append(td); const c = perCf[cf][mesi[i]]; if (c && c.netto !== null) somme[mesi[i]] += Number(c.netto); });
      tb.append(r); righe++;
    });
    t.append(tb);
    if (righe) {
      const rt = el("tr", { class: "ced-tot" }); rt.append(el("td", {}, "Totale netto"));
      mesi.forEach((m) => rt.append(el("td", {}, somme[m] ? num(somme[m], 0) : "")));
      const tf = el("tfoot"); tf.append(rt); t.append(tf);
    } else t.append(el("caption", { class: "muted" }, "Nessun cedolino per questa scelta."));
  }
  $("ced-cerca").addEventListener("input", disegnaCedolini);
  $("ced-filtro").addEventListener("change", disegnaCedolini);

