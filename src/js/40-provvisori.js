  // ── Provvisori (0595, voce 6): fatture senza prova di pagamento. Conferma in cassa (data e motivo), attendi la banca, da decidere, dubbio ──
  const GRUPPI_PROV = { saldo_gruppo: ["Saldo documentato per il gruppo · riparto aperto", "info"], storico: ["Storico indica pagata · prova da verificare", "giallo"], da_decidere: ["Da decidere", "giallo"], attesa_banca: ["In attesa della banca", "info"], cassa: ["Cassa: da confermare", "giallo"], parziale: ["Pagata in parte", "rosso"], dubbio: ["Dubbio", "rosso"] };
  const DECISIONE_PROV = { da_decidere: "da decidere", attesa_banca: "attendi la banca", dubbio: "dubbio" };
  let provFiltro = "", provCerca = "";
  const numIt = (v) => Number(String(v).trim().replace(/\./g, "").replace(",", "."));
  async function disegnaProvvisori() {
    const box = $("lista-pn"); box.replaceChildren(el("p", { class: "muted" }, "Leggo i provvisori…"));
    const [r, c, h] = await Promise.all([
      db.from("fatture_provvisori").select("*").order("data", { ascending: true }).limit(1000),
      db.from("prima_nota").select("id,registro,data,importo,categoria,nota,fonte,creato_il,fattura:fatture(numero,soggetto:soggetti(denominazione))").in("fonte", ["conferma dal Provvisori (titolare)", "inserimento manuale del titolare"]).is("annullato_il", null).order("creato_il", { ascending: false }).limit(300),
      db.from("prima_nota_storico").select("prima_nota_id,campo,vecchio,nuovo,motivo,utente,creato_il").order("id", { ascending: false }).limit(1000),
    ]);
    const errore = r.error || c.error || h.error; if (errore) { box.replaceChildren(el("p", { class: "msg" }, "Lettura non riuscita: " + errore.message)); return; }
    const righe = r.data || [], tutte = () => disegnaProvvisori();
    box.replaceChildren();
    const somma = (g) => righe.filter((x) => x.gruppo === g).reduce((t, x) => t + Number(x.resta || 0), 0), conta = (g) => righe.filter((x) => x.gruppo === g).length;
    box.append(cifreGC(["da_decidere", "attesa_banca", "cassa", "parziale", "saldo_gruppo", "storico"].map((g) => [GRUPPI_PROV[g][0], conta(g) + " · " + euro(somma(g))])));
    const sel = el("select", { "aria-label": "Gruppo" }, el("option", { value: "" }, "Tutti i gruppi"), ...Object.keys(GRUPPI_PROV).map((g) => el("option", { value: g }, GRUPPI_PROV[g][0] + " (" + conta(g) + ")")));
    sel.value = provFiltro; const cerca = el("input", { type: "search", placeholder: "Cerca fornitore o numero", "aria-label": "Cerca" }); cerca.value = provCerca;
    const lista = el("div"), barra = el("div", { class: "row", hidden: "" }); const provSel = new Set();
    const filtra = () => { const q = norm2(cerca.value || ""); return righe.filter((x) => (!sel.value || x.gruppo === sel.value) && (!q || norm2((x.denominazione || "") + " " + (x.numero || "")).includes(q))); };
    const chiSel = () => righe.filter((x) => provSel.has(x.fattura_id));
    const nomeDi = (id) => { const x = righe.find((y) => y.fattura_id === id); return x ? x.denominazione + " " + x.numero : String(id).slice(0, 8); };
    // selezione multipla (0597): più fatture insieme, ognuna per conto suo
    const info = el("b", {});
    const dataSel = el("select", { "aria-label": "Data del pagamento" }, el("option", { value: "fattura" }, "Alla data di ogni fattura"), el("option", { value: "oggi" }, "Oggi"), el("option", { value: "altra" }, "Altra data…"));
    const dataTxt = el("input", { type: "text", inputmode: "numeric", placeholder: "gg/mm/aaaa", "aria-label": "Altra data", hidden: "", style: "max-width:130px" });
    const motivo = el("input", { type: "text", placeholder: "Motivo (se la data non è oggi)", "aria-label": "Motivo", style: "flex:2 1 220px" });
    const aggBarra = () => { const l = chiSel(); barra.hidden = !l.length; info.textContent = l.length + (l.length === 1 ? " selezionata · " : " selezionate · ") + euro(l.reduce((t, x) => t + Number(x.resta || 0), 0)); dataTxt.hidden = dataSel.value !== "altra"; };
    dataSel.addEventListener("change", aggBarra);
    const esito = (r) => {
      if (r.error) { avviso("Non registrato: " + r.error.message); return false; }
      const ok = (r.data.confermate || r.data.registrate); const nOk = Array.isArray(ok) ? ok.length : ok, ko = r.data.scartate || [];
      avviso((r.data.confermate ? "Scritte in Prima nota cassa: " : "Decisioni registrate: ") + nOk + (ko.length ? ". Non passate " + ko.length + ": " + ko.map((k) => nomeDi(k.fattura) + " (" + k.motivo + ")").join("; ") : "."), !ko.length);
      provSel.clear(); tutte(); return true;
    };
    const eseguiCassa = async (b) => {
      const ids = [...provSel]; let pdata = null; const oggi = oggiRoma();
      if (dataSel.value === "oggi") pdata = oggi; else if (dataSel.value === "altra") { pdata = dataIso(dataTxt.value.trim()); if (!pdata) { avviso("Data non valida: scrivila come gg/mm/aaaa."); return; } }
      if (pdata !== oggi && motivo.value.trim().length < 5) { avviso("La data non è oggi: scrivi il motivo."); return; }
      const l = chiSel(); if (!confirm("Scrivere " + l.length + " pagamenti in contanti in Prima nota cassa, per " + euro(l.reduce((t, x) => t + Number(x.resta || 0), 0)) + "?")) return;
      b.disabled = true; esito(await db.rpc("provvisorio_conferma_cassa_multipla", { p_fatture: ids, p_data: pdata, p_motivo: motivo.value.trim() || null })); b.disabled = false;
    };
    const eseguiDecidi = async (b, cosa) => { b.disabled = true; esito(await db.rpc("provvisorio_decidi_multipla", { p_fatture: [...provSel], p_esito: cosa, p_nota: motivo.value.trim() || null })); b.disabled = false; };
    barra.append(info, dataSel, dataTxt, motivo, pulsanteGC("Pagate in cassa", eseguiCassa), pulsanteGC("Attendi la banca", (b) => eseguiDecidi(b, "attesa_banca"), "small sec"), pulsanteGC("Da decidere", (b) => eseguiDecidi(b, "da_decidere"), "small sec"), pulsanteGC("Nessuna", () => { provSel.clear(); mostra(); }, "small sec"));
    const tutteBtn = pulsanteGC("Seleziona le visibili", () => { filtra().filter((x) => !["parziale", "storico", "saldo_gruppo"].includes(x.gruppo)).forEach((x) => provSel.add(x.fattura_id)); mostra(); }, "small sec");
    box.append(el("div", { class: "row" }, sel, cerca, tutteBtn), barra, lista);
    const mostra = () => {
      lista.replaceChildren(); const vis = filtra(); aggBarra();
      if (!vis.length) { lista.append(el("p", { class: "muted" }, "Nessuna fattura con questi filtri.")); return; }
      lista.append(tabellaGC([
        { t: "", az: true, v: (x) => { if (["parziale", "storico", "saldo_gruppo"].includes(x.gruppo)) return ""; const c = el("input", { type: "checkbox", "aria-label": "Scegli " + x.denominazione + " " + x.numero }); c.checked = provSel.has(x.fattura_id); c.addEventListener("change", () => { if (c.checked) provSel.add(x.fattura_id); else provSel.delete(x.fattura_id); aggBarra(); }); return c; } },
        { t: "Data", v: (x) => data(x.data) }, { t: "Fornitore", forte: true, v: (x) => x.denominazione }, { t: "Fattura", v: (x) => x.numero },
        { t: "Resta", n: true, v: (x) => euro(x.resta) }, { t: "Metodo del fornitore", v: (x) => x.metodo || "non scritto" },
        { t: "Gruppo", v: (x) => etichettaGC(GRUPPI_PROV[x.gruppo][0], GRUPPI_PROV[x.gruppo][1]) },
      ], vis, { classe: (x) => (x.gruppo === "dubbio" || x.gruppo === "parziale" ? "rosso" : x.gruppo === "attesa_banca" ? "" : "giallo"), dettaglio: (x, d) => schedaProvvisorio(x, d, tutte) }));
    };
    sel.addEventListener("change", () => { provFiltro = sel.value; mostra(); }); cerca.addEventListener("input", () => { provCerca = cerca.value; mostra(); });
    mostra();
    // registrazioni a mano e conferme: modifica con motivo (resta lo storico) e annullo
    box.append(el("h3", { style: "margin:1rem 0 .4rem" }, "Conferme in cassa e registrazioni a mano"));
    const storico = new Map(); (h.data || []).forEach((x) => { if (!storico.has(x.prima_nota_id)) storico.set(x.prima_nota_id, []); storico.get(x.prima_nota_id).push(x); });
    if (!(c.data || []).length) box.append(el("p", { class: "muted" }, "Nessuna conferma o registrazione a mano."));
    else box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) }, { t: "Registro", v: (x) => x.registro }, { t: "Fornitore", v: (x) => x.fattura?.soggetto?.denominazione || "–" },
      { t: "Importo", n: true, v: (x) => el("b", { class: Number(x.importo) < 0 ? "neg" : "" }, euro(x.importo)) },
      { t: "Che cosa", forte: true, v: (x) => (x.fattura ? "Fattura " + (x.fattura.numero || "–") + " · " : "") + (x.categoria ? x.categoria + " · " : "") + (x.nota || "") },
      { t: "Modifiche", v: (x) => (storico.get(x.id) || []).length ? etichettaGC((storico.get(x.id) || []).length + " nello storico", "info") : "" },
    ], c.data, { dettaglio: (x, d) => schedaModificaPN(x, d, storico.get(x.id) || [], tutte) }));
  }
  function schedaProvvisorio(x, d, ricarica) {
    d.replaceChildren(el("p", {}, x.perche));
    if (["storico", "saldo_gruppo"].includes(x.gruppo)) return;
    if (x.decisione) d.append(el("p", {}, etichettaGC("Decisione: " + (DECISIONE_PROV[x.decisione] || x.decisione), "info"), " " + (x.decisione_nota ? x.decisione_nota + " · " : "") + (x.decisione_utente || "") + " · " + (x.decisione_il ? data(x.decisione_il.slice(0, 10)) : "")));
    const dt = el("input", { type: "text", inputmode: "numeric", placeholder: "gg/mm/aaaa", "aria-label": "Data del pagamento" }); dt.value = oggiIt();
    const im = el("input", { type: "text", inputmode: "decimal", placeholder: "Importo", "aria-label": "Importo pagato" }); im.value = String(x.resta).replace(".", ",");
    const mo = el("input", { type: "text", placeholder: "Motivo (obbligatorio se la data non è oggi) o nota del dubbio", "aria-label": "Motivo o nota", style: "flex:2 1 260px" });
    const fai = async (b, cosa) => {
      b.disabled = true; let r;
      if (cosa === "cassa") {
        const iso = dataIso(dt.value.trim()); if (!iso) { avviso("Data non valida: scrivila come gg/mm/aaaa."); b.disabled = false; return; }
        const imp = numIt(im.value); if (!(imp > 0)) { avviso("Importo non valido."); b.disabled = false; return; }
        r = await db.rpc("provvisorio_conferma_cassa", { p_fattura: x.fattura_id, p_data: iso, p_importo: imp, p_motivo: mo.value.trim() || null });
      } else if (cosa === "divisione") {
        const iso = dataIso(dt.value.trim()); if (!iso) { avviso("Data non valida: scrivila come gg/mm/aaaa."); b.disabled = false; return; }
        const parte = numIt(pc.value); if (!(parte > 0)) { avviso("Scrivi quanto hai pagato in cassa."); b.disabled = false; return; }
        r = await db.rpc("provvisorio_conferma_divisione", { p_fattura: x.fattura_id, p_data: iso, p_importo_cassa: parte, p_motivo: mo.value.trim() || null });
      } else r = await db.rpc("provvisorio_decidi", { p_fattura: x.fattura_id, p_esito: cosa, p_nota: mo.value.trim() || null });
      if (r.error) { avviso("Non registrato: " + r.error.message); b.disabled = false; return; }
      avviso(cosa === "cassa" ? "Scritto in Prima nota cassa (numero " + r.data + "): pagata in contanti." : cosa === "divisione" ? "Parte in cassa scritta (numero " + r.data + "). Il resto resta in attesa della banca." : "Decisione registrata.", true); ricarica();
    };
    const pc = el("input", { type: "text", inputmode: "decimal", placeholder: "Parte pagata in cassa", "aria-label": "Parte pagata in cassa", style: "max-width:200px" });
    d.append(el("p", { class: "muted", style: "margin:.4rem 0 .2rem" }, "Pagata in contanti? La riga va in Prima nota cassa alla data che scrivi."),
      el("div", { class: "row" }, dt, im, mo, pulsanteGC("Pagata in cassa", (b) => fai(b, "cassa"))),
      el("div", { class: "row" }, pc, pulsanteGC("Dividi: parte in cassa, resto in banca", (b) => fai(b, "divisione"), "small sec"), el("span", { class: "muted" }, "Usa la data e il motivo di sopra; il resto resta in attesa della banca.")),
      el("div", { class: "row" }, pulsanteGC("Attendi la banca", (b) => fai(b, "attesa_banca"), "small sec"), pulsanteGC("Da decidere", (b) => fai(b, "da_decidere"), "small sec"), pulsanteGC("Segnala dubbio", (b) => fai(b, "dubbio"), "small sec"), ...(x.decisione ? [pulsanteGC("Togli la decisione", (b) => fai(b, "nessuna"), "small sec")] : [])));
    const boxAss = el("div"); d.append(boxAss); assegniProposti(x, boxAss, ricarica);
  }
  // Associa assegno dai Provvisori (0599): assegni dello stesso fornitore o dello stesso importo; l'assegno non è una prova, lo è l'addebito in banca
  async function assegniProposti(x, box, ricarica) {
    if (x.assegni_associati) box.append(el("p", {}, etichettaGC("Assegno associato: " + x.assegni_associati, "info"), " Attende l'addebito in banca: la prova è la banca."));
    const r = await db.from("fatture_assegni_proposti").select("*").eq("fattura_id", x.fattura_id).order("data_emissione", { ascending: false, nullsFirst: false }).limit(20);
    if (r.error || !(r.data || []).length) return;
    box.append(el("p", { class: "muted", style: "margin:.4rem 0 .2rem" }, "Assegni che potrebbero averla pagata. Controlla il beneficiario: lo stesso importo da solo non basta."),
      tabellaGC([
        { t: "Assegno", forte: true, v: (a) => a.assegno_numero }, { t: "Emesso", v: (a) => (a.data_emissione ? data(a.data_emissione) : "–") }, { t: "Beneficiario", v: (a) => a.beneficiario || "non scritto" },
        { t: "Importo", n: true, v: (a) => euro(a.importo) }, { t: "Libero", n: true, v: (a) => euro(a.libero) }, { t: "Perché", v: (a) => etichettaGC(a.perche, a.perche === "stesso importo" ? "giallo" : "fatto") },
        { t: "Foto", v: (a) => (a.foto_presente ? "sì" : "no") },
        { t: "", az: true, v: (a) => pulsanteGC("Associa " + euro(a.quota_proposta), async (b) => {
          if (!confirm("Associare l'assegno " + a.assegno_numero + " a questa fattura per " + euro(a.quota_proposta) + "? Non crea nessun movimento: la fattura resta in attesa della banca.")) return;
          b.disabled = true; const q = await db.rpc("assegno_associa_fattura", { p_id: a.assegno_id, p_fattura: x.fattura_id, p_quota: a.quota_proposta });
          if (q.error) { avviso("Non associato: " + q.error.message); b.disabled = false; return; }
          avviso("Assegno " + a.assegno_numero + " associato. La fattura resta in attesa dell'addebito in banca.", true); ricarica();
        }, "small sec") },
      ], r.data));
  }
  function schedaModificaPN(x, d, storico, ricarica) {
    d.replaceChildren(el("p", { class: "muted" }, "Per cambiare data o importo serve il motivo: la riga resta e il cambio va nello storico."));
    const dt = el("input", { type: "text", inputmode: "numeric", "aria-label": "Data" }); dt.value = data(x.data);
    const im = el("input", { type: "text", inputmode: "decimal", "aria-label": "Importo" }); im.value = String(Math.abs(Number(x.importo))).replace(".", ",");
    const mo = el("input", { type: "text", placeholder: "Motivo della modifica o dell'annullo", "aria-label": "Motivo", style: "flex:2 1 260px" });
    const salva = pulsanteGC("Salva la modifica", async (b) => {
      const iso = dataIso(dt.value.trim()); if (!iso) { avviso("Data non valida: scrivila come gg/mm/aaaa."); return; }
      const imp = numIt(im.value); if (!(imp > 0)) { avviso("Importo non valido."); return; }
      b.disabled = true; const r = await db.rpc("prima_nota_modifica", { p_id: x.id, p_data: iso, p_importo: imp, p_motivo: mo.value.trim() });
      if (r.error) { avviso("Non modificata: " + r.error.message); b.disabled = false; return; }
      avviso(r.data === "modificata" ? "Modificata. Il cambio è nello storico." : "Nessun cambiamento.", r.data === "modificata"); ricarica();
    });
    const annulla = pulsanteGC("Annulla la riga", async (b) => {
      if (!mo.value.trim()) { avviso("Scrivi il motivo dell'annullo."); return; } if (!confirm("Annullare questa riga? Resta nell'elenco come annullata.")) return;
      b.disabled = true; const manuale = x.fonte === "inserimento manuale del titolare";
      const r = manuale ? await db.rpc("prima_nota_annulla_manuale", { p_id: x.id, p_motivo: mo.value.trim() }) : await db.rpc("provvisorio_annulla_conferma", { p_id: x.id, p_motivo: mo.value.trim() });
      if (r.error) { avviso("Non annullata: " + r.error.message); b.disabled = false; return; }
      avviso(r.data === "annullata" ? "Riga annullata." : "Questa riga non si può annullare da qui.", r.data === "annullata"); ricarica();
    }, "small sec");
    d.append(el("div", { class: "row" }, dt, im, mo, salva, annulla));
    if (storico.length) d.append(el("p", { class: "muted", style: "margin:.4rem 0 0" }, "Storico: " + storico.map((s) => s.campo + " " + s.vecchio + " → " + s.nuovo + " (" + s.motivo + ", " + (s.utente || "") + ", " + data(String(s.creato_il).slice(0, 10)) + ")").join(" · ")));
  }
  async function disegnaPrimaNota() {
    const reg = $("pn-registro").value, vista = LIBRI_PN[reg], sel = $("pn-mese"), corrente = sel.value, mia = ++pnSequenza;
    $("pn-nota").textContent = NOTA_REGISTRO[reg];
    const prov = reg === "provvisori", circuito = { pos_numia: "NUMIA", pos_sumup: "SUMUP" }[reg]; $("pn-n").closest(".tot").hidden = prov || !!circuito; sel.hidden = prov;
    scartiPrimaNota();
    if (reg === "incassi") { sel.hidden=true; $("pn-n").closest(".tot").hidden=true; await disegnaIncassiOperativi(); return; }
    if (prov) { pnRegPrec = reg; await disegnaProvvisori(); return; }
    if (circuito) {
      const box = $("lista-pn");
      box.textContent = "Carico il registro POS…";
      $("pn-nota").textContent = circuito === "NUMIA" ? "Importi documentati dagli estratti bancari per data di vendita in causale. Le righe contano gli accrediti per circuito, anche American Express. Le commissioni mensili hanno registrazione distinta." : "Vendite e rimborsi POS dalle API SumUp per data italiana. Gli accrediti si verificano nel conto SumUp. I giroconti verso Banco BPM compaiono in banca alla data dell’estratto.";
      const r = await tutteLePagine(() => db.from("pos_registri_giorni").select("*").eq("circuito", circuito).order("data", { ascending: false }));
      if (mia !== pnSequenza) return;
      if (r.error) { box.textContent = "Lettura non riuscita: " + r.error.message; return; }
      const mesi = [...new Set(r.data.map((x) => x.data.slice(0, 7)))];
      sel.replaceChildren(el("option", { value: "" }, "Tutti i mesi"), ...mesi.map((m) => el("option", { value: m }, nomeMese(m))));
      sel.value = reg === pnRegPrec && (corrente === "" || mesi.includes(corrente)) ? corrente : (mesi[0] || "");
      pnRegPrec = reg;
      const giorni = r.data.filter((x) => x.data.startsWith(sel.value));
      box.replaceChildren(tabellaGC([
        { t: "Giorno vendita", v: (x) => data(x.data) },
        { t: circuito === "NUMIA" ? "Importi positivi da estratto" : "Vendite POS lorde", n: true, v: (x) => euro(x.lordo) },
        { t: circuito === "NUMIA" ? "Rettifiche" : "Rimborsi", n: true, v: (x) => euro(x.rettifiche) },
        { t: "Importo del giorno", n: true, v: (x) => euro(x.importo) },
        { t: "Righe fonte", n: true, v: (x) => x.righe },
      ], giorni));
      return;
    }
    if (vista) {
      const mesi = mesiLibro(reg); sel.replaceChildren(el("option", { value: "" }, "Ultime operazioni"));
      mesi.forEach((m) => sel.append(el("option", { value: m }, m.slice(5) + "/" + m.slice(0, 4))));
      sel.value = reg !== pnRegPrec ? mesi[0] : (corrente === "" || mesi.includes(corrente) ? corrente : mesi[0]); pnRegPrec = reg;
      let q = db.from(vista).select("*"); const mese = sel.value;
      if (mese) { const a = Number(mese.slice(0, 4)), m = Number(mese.slice(5, 7)); const fine = (m === 12 ? (a + 1) + "-01" : a + "-" + String(m + 1).padStart(2, "0")) + "-01"; q = q.gte("data", mese + "-01").lt("data", fine); }
      const r = await q.order("seq", { ascending: false }).limit(mese ? 2000 : 300);
      if (mia !== pnSequenza) return;
      if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
      disegnaLibro(reg, r.data || []); return;
    }
    pnRegPrec = reg;
    const dellReg = primaNota.filter((x) => x.registro === reg);
    const mesi = [...new Set(dellReg.map((x) => (x.data || "").slice(0, 7)))].sort().reverse();
    sel.replaceChildren(el("option", { value: "" }, "Tutti i mesi"));
    mesi.forEach((m) => sel.append(el("option", { value: m }, m === "" ? "Senza data" : m.slice(5) + "/" + m.slice(0, 4))));
    sel.value = mesi.includes(corrente) ? corrente : "";
    const righe = dellReg.filter((x) => sel.value === "" || (x.data || "").slice(0, 7) === sel.value);
    const usc = righe.filter((x) => Number(x.importo) < 0).reduce((s, x) => s - Number(x.importo), 0);
    const ent = righe.filter((x) => Number(x.importo) > 0).reduce((s, x) => s + Number(x.importo), 0);
    $("pn-n").textContent = righe.length; $("pn-usc").textContent = euro(usc); $("pn-ent").textContent = euro(ent);
    $("pn-ver-l").textContent = "Da verificare"; $("pn-ver").textContent = righe.filter((x) => x.esito === "da_verificare").length;
    const l = $("lista-pn"); l.replaceChildren();
    if (righe.length) l.append(tabellaGC([
      { t: "Data", forte: true, v: (x) => x.data ? data(x.data) : "Senza data" },
      { t: "Fornitore", v: (x) => x.fattura?.soggetto?.denominazione || "–" },
      { t: "Fattura", v: (x) => "Fattura " + (x.fattura?.numero || "–") + (x.metodo ? " · " + x.metodo : "") },
      { t: "Importo", n: true, v: (x) => el("b", { class: Number(x.importo) < 0 ? "neg" : "" }, euro(x.importo)) },
    ], righe, { classe: (x) => (x.esito === "da_verificare" ? "giallo" : ""), dettaglio: (x, d) => { const [testo] = ESITO_PN[x.esito] || [x.esito]; d.replaceChildren(el("p", {}, testo + (x.riferimento ? " · rif. " + x.riferimento : "") + (x.nota ? " · " + x.nota : ""))); } }));
    else l.append(el("p", { class: "muted" }, "Nessuna riga in questo registro."));
  }
  // Assegno incassato in Prima nota banca (0590): il numero in evidenza si clicca e si legge il fornitore; se manca si completa da qui (beneficiario, causale, foto).
  const pnMarca = (t) => el("mark", { style: "background:#ffe08a;font-weight:700;padding:0 4px;border-radius:3px" }, t);
  function schedaAssegnoRapida(x) {
    const sopra = el("div", { style: "position:fixed;inset:0;z-index:60;background:rgba(0,0,0,.4);display:flex;align-items:flex-start;justify-content:center;overflow:auto;padding:16px" });
    const card = el("div", { class: "card", style: "background:#fff;max-width:480px;width:100%;margin-top:8vh" }); sopra.append(card);
    const chiudi = () => sopra.remove();
    const noto = x.fornitore || x.assegno_beneficiario;
    card.append(el("h3", { style: "margin:.1rem 0" }, "Assegno n. ", pnMarca(x.assegno_numero)),
      el("p", {}, "Addebitato il " + data(x.data) + " · ", el("b", {}, euro(x.uscita))),
      el("p", {}, "Fornitore: ", noto ? el("b", {}, noto) : etichettaGC("non registrato", "giallo")),
      el("p", {}, "Fatture: " + (x.fatture || x.assegno_fatture || "nessuna collegata")),
      el("p", { class: "muted" }, "Stato: " + (x.assegno_stato || "–") + ". La banca è l'unica prova dell'addebito; foto e beneficiario li hai tu."));
    const az = el("div", { class: "row" });
    if (x.assegno_foto) az.append(pulsanteGC("Vedi la foto", () => asApriFoto(x.assegno_foto), "small sec"));
    az.append(pulsanteGC("Apri nel registro", () => { chiudi(); asFiltro.numero = x.assegno_numero; ricorda("scheda_s3", "registro-assegni"); sezione("s3"); }, "small sec"), pulsanteGC("Chiudi", chiudi, "small sec"));
    card.append(az);
    if (!noto || !x.assegno_foto) {
      card.append(el("h4", { style: "margin:.6rem 0 .2rem" }, noto ? "Aggiungi la foto" : "Scrivi di chi è"));
      const ben = el("input", { type: "text", placeholder: "Fornitore o beneficiario", "aria-label": "Beneficiario", style: "width:100%" }); if (noto) ben.value = noto;
      const cau = el("input", { type: "text", placeholder: "Causale (per esempio il numero della fattura)", "aria-label": "Causale", style: "width:100%;margin-top:4px" });
      const fo = el("input", { type: "file", accept: "image/*", capture: "environment", "aria-label": "Foto dell'assegno", style: "margin-top:4px" });
      card.append(ben, cau, fo, el("div", { class: "row", style: "margin-top:6px" }, pulsanteGC("Salva", async (b) => {
        if (!ben.value.trim()) { avviso("Scrivi il fornitore o il beneficiario."); return; } b.disabled = true;
        try {
          const c = await db.rpc("assegno_compila", { p_numero: x.assegno_numero, p_beneficiario: ben.value.trim(), p_importo: Number(x.uscita), p_causale: cau.value.trim() || null }); if (c.error) throw c.error;
          if (fo.files[0] && x.assegno_id) { const pc = await asCaricaFoto(fo.files[0], "assegni/" + x.assegno_id); const f = await db.rpc("assegno_foto", { p_id: x.assegno_id, p_lato: "fronte", p_percorso: pc }); if (f.error) throw f.error; }
          const e = await db.rpc("assegno_emetti", { p_id: x.assegno_id, p_data_compilazione: oggiRoma(), p_data_emissione: null, p_importo: Number(x.uscita), p_beneficiario: ben.value.trim(), p_causale: cau.value.trim() || null, p_soggetto: null, p_nota: null }); if (e.error) throw e.error;
          avviso(String(c.data || "Salvato."), true); chiudi(); disegnaPrimaNota();
        } catch (err) { avviso("Non salvato: " + ((err && err.message) || err)); b.disabled = false; }
      }, "small")));
    }
    sopra.addEventListener("click", (e) => { if (e.target === sopra) chiudi(); }); document.body.append(sopra);
  }
  function disegnaLibro(reg, righe) {
    const ent = righe.reduce((s, x) => s + Number(x.entrata), 0), usc = righe.reduce((s, x) => s + Number(x.uscita), 0);
    $("pn-n").textContent = righe.length; $("pn-ent").textContent = euro(ent); $("pn-usc").textContent = euro(usc);
    $("pn-ver-l").textContent = "Saldo a fine periodo"; $("pn-ver").textContent = righe.length ? cassaEuro(righe[0].saldo) : "–";
    const descr = reg === "cassa" ? (x) => x.fornitore || (x.tipo === "corrispettivi" ? "Corrispettivi" : "Banca")
      : reg === "banca" ? (x) => x.fornitore || x.assegno_beneficiario || x.descrizione : (x) => x.descrizione;
    const dettBancaBase = (x) => { const t = x.fatture ? "Fattura " + x.fatture : (x.fornitore ? x.descrizione : "");
      if (!x.assegno_numero) return t; const b = el("button", { type: "button", class: "btn small sec", title: "Di chi è questo assegno?" }, "Assegno ", pnMarca(x.assegno_numero)); b.addEventListener("click", (e) => { e.stopPropagation(); schedaAssegnoRapida(x); });
      return el("span", { style: "display:flex;gap:6px;align-items:center;flex-wrap:wrap" }, b, t ? el("span", {}, t) : ""); };
    const dettBanca = (x) => { const base = dettBancaBase(x); if (!addebitoCarta(x)) return base;
      return el("span", { style: "display:flex;gap:6px;align-items:center;flex-wrap:wrap" }, bottoneAddebitoCarta(x), base || ""); };
    const dett = reg === "cassa" ? (x) => x.dettaglio : reg === "banca" ? dettBanca : (x) => x.dettaglio || "";
    const l = $("lista-pn"); l.replaceChildren();
    if (!righe.length) { l.append(el("p", { class: "muted" }, "Nessuna operazione in questo periodo.")); return; }
    l.append(tabellaGC([
      { t: "Data", forte: true, v: (x) => data(x.data) },
      { t: reg === "banca" ? "Fornitore / movimento" : "Fornitore", v: descr },
      { t: "Dettaglio", v: dett },
      { t: "Entrate", n: true, v: (x) => (Number(x.entrata) ? el("b", { class: "pos" }, euro(x.entrata)) : "–") },
      { t: "Uscite", n: true, v: (x) => (Number(x.uscita) ? el("b", { class: "neg" }, euro(x.uscita)) : "–") },
      { t: "Saldo", n: true, v: (x) => cassaEuro(x.saldo) },
    ], righe, {
      gruppo: (x) => x.data,
      titoloGruppo: (g, items) => { const net = items.reduce((s, y) => s + Number(y.entrata) - Number(y.uscita), 0); return data(g) + " · " + items.length + (items.length === 1 ? " operazione" : " operazioni") + " · " + segnoEuro(net); },
      classe: (x) => (x.esito === "da_verificare" ? "giallo" : ""),
      dettaglio: (x, d) => d.replaceChildren(el("p", {}, x.nota || x.descrizione || "Nessun altro dettaglio."), ...(reg === "banca" && addebitoCarta(x) ? [bottoneAddebitoCarta(x)] : [])),
    }));
  }
  $("pn-registro").addEventListener("change", () => { $("pn-mese").value = ""; pnRegPrec = null; disegnaPrimaNota(); });
  $("pn-mese").addEventListener("change", disegnaPrimaNota);

