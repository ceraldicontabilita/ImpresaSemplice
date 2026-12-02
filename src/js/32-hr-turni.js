  // ── HR: Turni ──
  // Turni decisi dal titolare (tabelle turni_tipi e turni): una cella per persona e giorno, con l'eventuale sostituzione.
  const HT_VISTE = [["settimana", "Settimana"], ["tipi", "Turni configurati"]];
  let htVista = "settimana", htPers = [], htTipi = [], htTurni = new Map(), htPres = new Map(), htSel = null;
  const htIso = (d) => d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
  const htLunedi = (iso) => { const d = new Date(iso + "T12:00:00"); d.setDate(d.getDate() - ((d.getDay() + 6) % 7)); return htIso(d); };
  const htPiu = (iso, n) => { const d = new Date(iso + "T12:00:00"); d.setDate(d.getDate() + n); return htIso(d); };
  const htOra = (o) => (o ? String(o).slice(0, 5) : "");
  async function caricaHrTurni() {
    avviso("");
    if (!$("ht-sett").value) $("ht-sett").value = htLunedi(hrOggi());
    const l = htLunedi($("ht-sett").value), f = htPiu(l, 6); $("ht-sett").value = l;
    const [pe, ti, tu, pr] = await Promise.all([
      db.from("anagrafica_collaboratori").select("id,nominativo,attivo").order("nominativo").limit(500),
      db.from("turni_tipi").select("*").order("inizio", { nullsFirst: false }).order("nome"),
      tutteLePagine(() => db.from("turni").select("*").gte("data", l).lte("data", f).order("data").order("id")),
      tutteLePagine(() => db.from("presenze").select("dipendente_id,data,voce").gte("data", l).lte("data", f).order("data").order("id")),
    ]);
    const err = pe.error || ti.error || tu.error || pr.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    const conTurno = new Set((tu.data || []).map((x) => x.dipendente_id));
    htPers = (pe.data || []).filter((x) => x.attivo || conTurno.has(x.id)); htTipi = ti.data || [];
    htTurni = new Map((tu.data || []).map((x) => [x.dipendente_id + "|" + x.data, x]));
    htPres = new Map((pr.data || []).filter((x) => x.voce && x.voce !== "presente").map((x) => [x.dipendente_id + "|" + x.data, x.voce]));
    disegnaHrTurni();
  }
  function disegnaHrTurni() {
    const t = $("ht-tabs"); t.replaceChildren();
    HT_VISTE.forEach(([k, n]) => { const b = el("button", { type: "button", class: k === htVista ? "on" : "" }, n); b.addEventListener("click", () => { htVista = k; htSel = null; disegnaHrTurni(); }); t.append(b); });
    $("ht-ed").replaceChildren(); const box = $("ht-corpo"); box.replaceChildren();
    if (htVista === "tipi") htTipiVista(box); else htSettimana(box);
  }
  const htNome = (id) => { const x = htPers.find((p) => p.id === id); return x ? x.nominativo : ""; };
  function htSettimana(box) {
    const l = $("ht-sett").value, giorni = Array.from({ length: 7 }, (_, i) => htPiu(l, i));
    const tipi = new Map(htTipi.map((x) => [x.id, x]));
    if (!htTipi.some((x) => x.attivo)) {
      box.append(el("div", { class: "msg" },
        el("strong", {}, "Nessun tipo di turno attivo."),
        el("p", {}, "Configura il primo turno con nome e orario. Poi potrai assegnarlo alle persone nel calendario."),
        pulsanteGC("Configura un turno", () => { htVista = "tipi"; htSel = null; disegnaHrTurni(); })));
    } else if (!htTurni.size) {
      box.append(el("p", { class: "msg" }, "Nessun turno assegnato in questa settimana. Scegli il giorno nella riga della persona, oppure copia una settimana già compilata."));
    }
    // «Genera settimana»
    const da = el("input", { type: "date", value: htPiu(l, -7), "aria-label": "Copia i turni dalla settimana che inizia il" }), gen = el("button", { type: "button" }, "Genera settimana");
    gen.addEventListener("click", async () => {
      const dal = htLunedi(da.value || htPiu(l, -7)); gen.disabled = true;
      const an = await db.rpc("turni_genera_settimana", { p_da: dal, p_a: l, p_anteprima: true }); gen.disabled = false;
      if (an.error) { avviso("Non riuscito: " + an.error.message); return; }
      if (!an.data) { avviso("Nella settimana del " + hrData(dal) + " non c'è nessun turno da copiare (o i giorni sono già compilati)."); return; }
      if (!confirm("Copio " + an.data + " turni dalla settimana del " + hrData(dal) + " in quella del " + hrData(l) + "? I giorni già compilati non cambiano.")) return;
      const r = await db.rpc("turni_genera_settimana", { p_da: dal, p_a: l, p_anteprima: false }); if (r.error) { avviso("Non riuscito: " + r.error.message); return; }
      await caricaHrTurni();
    });
    box.append(el("details", { class: "card modulo-compatto" }, el("summary", {}, "Copia i turni di una settimana"), el("div", { class: "hp-barra" }, el("div", {}, el("label", {}, "Copia i turni dalla settimana del"), da), gen)));
    if (!htPers.length) { box.append(el("p", { class: "muted" }, "Nessuna persona in forza.")); return; }
    const w = el("div", { class: "hp-gw" }), tb = el("table", { class: "hp-grid" }), h = el("tr", {}, el("th", { class: "hp-n" }, "Persona"));
    giorni.forEach((g, i) => h.append(el("th", { style: "min-width:96px" }, ["Lun", "Mar", "Mer", "Gio", "Ven", "Sab", "Dom"][i], el("br"), hrData(g).slice(0, 5))));
    tb.append(el("thead", {}, h)); const body = el("tbody", {});
    htPers.forEach((p) => { const r = el("tr", {}, el("td", { class: "hp-n" }, p.nominativo));
      giorni.forEach((g) => { const x = htTurni.get(p.id + "|" + g), ti = x && x.tipo_id ? tipi.get(x.tipo_id) : null, ass = htPres.get(p.id + "|" + g);
        const b = el("button", { type: "button", class: "hp-c" + (ti ? " hp-v3" : "") + (htSel && htSel.dip === p.id && htSel.data === g ? " sel" : ""), style: "font-size:.85rem;line-height:1.15", "aria-label": p.nominativo + " " + g },
          ti ? ti.nome : "", ti && ti.inizio ? el("br") : null, ti && ti.inizio ? htOra(ti.inizio) + "-" + htOra(ti.fine) : null, x && x.sostituisce_id ? el("br") : null, x && x.sostituisce_id ? "per " + htNome(x.sostituisce_id).split(" ")[0] : null, ass ? el("br") : null, ass ? "(" + ass + ")" : null);
        b.addEventListener("click", () => { htSel = { dip: p.id, data: g, nome: p.nominativo }; disegnaHrTurni(); htEditor(); }); r.append(el("td", {}, b)); });
      body.append(r); });
    tb.append(body); w.append(tb); box.insertBefore(w, box.querySelector(".modulo-compatto"));
    if (htSel) htEditor();
  }
  function htEditor() {
    const box = $("ht-ed"); box.replaceChildren(); if (!htSel) return;
    const x = htTurni.get(htSel.dip + "|" + htSel.data); let tipo = x && x.tipo_id ? x.tipo_id : "";
    const sost = el("select", { "aria-label": "Sostituisce" }, el("option", { value: "" }, "Nessuno"), ...htPers.filter((p) => p.id !== htSel.dip).map((p) => el("option", { value: p.id }, p.nominativo))); sost.value = x && x.sostituisce_id ? x.sostituisce_id : "";
    const vv = el("div", { class: "hp-vv" }), bt = [], agg = () => bt.forEach((b) => b.classList.toggle("on", b.dataset.v === tipo));
    htTipi.filter((t) => t.attivo || t.id === tipo).forEach((t) => { const b = el("button", { type: "button", "data-v": t.id }, t.nome + (t.inizio ? " " + htOra(t.inizio) + "-" + htOra(t.fine) : "")); b.addEventListener("click", () => { tipo = t.id; agg(); }); bt.push(b); vv.append(b); });
    const nessuno = el("button", { type: "button", "data-v": "", class: "sec" }, "Nessun turno"); nessuno.addEventListener("click", () => { tipo = ""; agg(); }); bt.push(nessuno); vv.append(nessuno); agg();
    const salva = el("button", { type: "button" }, "Salva"), annulla = el("button", { type: "button", class: "sec" }, "Annulla");
    annulla.addEventListener("click", () => { htSel = null; disegnaHrTurni(); });
    salva.addEventListener("click", async () => {
      salva.disabled = true; const r = await db.rpc("turno_imposta", { p_dip: htSel.dip, p_data: htSel.data, p_tipo: tipo || null, p_sostituisce: tipo ? (sost.value || null) : null, p_nota: null });
      if (r.error) { salva.disabled = false; avviso("Non salvato: " + r.error.message); return; } htSel = null; await caricaHrTurni();
    });
    box.append(el("div", { class: "hp-ed" }, el("b", {}, htSel.nome + " · " + hrData(htSel.data)), vv, el("div", { class: "hp-forma" }, el("label", {}, "Sostituisce (facoltativo)"), sost), el("div", { class: "row", style: "margin-top:10px" }, salva, annulla)));
    box.scrollIntoView({ block: "nearest" });
  }
  function htTipiVista(box) {
    const nome = el("input", { type: "text", placeholder: "Per esempio Mattina", autocomplete: "off", "aria-label": "Nome del turno" }), ini = el("input", { type: "time", "aria-label": "Inizio" }), fin = el("input", { type: "time", "aria-label": "Fine" });
    const nuovo = el("button", { type: "button" }, "Aggiungi turno");
    nuovo.addEventListener("click", async () => { const r = await db.rpc("turno_tipo_salva", { p_id: null, p_nome: nome.value, p_inizio: ini.value || null, p_fine: fin.value || null, p_attivo: true }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrTurni(); });
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, "Nuovo turno"), el("label", {}, "Nome"), nome, el("div", { class: "hp-barra" }, el("div", {}, el("label", {}, "Inizio"), ini), el("div", {}, el("label", {}, "Fine"), fin)), el("div", { class: "row", style: "margin-top:8px" }, nuovo)));
    if (!htTipi.length) { box.append(el("p", { class: "muted" }, "Nessun turno ancora: scrivi il primo qui sopra.")); return; }
    box.append(tabellaGC([
      { t: "Turno", forte: true, v: (t) => t.nome }, { t: "Orario", v: (t) => (t.inizio ? htOra(t.inizio) + " - " + htOra(t.fine) : "—") },
      { t: "Stato", v: (t) => etichettaGC(t.attivo ? "In uso" : "Non in uso", t.attivo ? "fatto" : "giallo") },
      { t: "Azione", az: true, v: (t) => pulsanteGC(t.attivo ? "Metti non in uso" : "Rimetti in uso", async () => { const r = await db.rpc("turno_tipo_salva", { p_id: t.id, p_nome: t.nome, p_inizio: t.inizio, p_fine: t.fine, p_attivo: !t.attivo }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrTurni(); }, "small sec") },
    ], htTipi));
  }
  $("ht-sett").addEventListener("change", () => { htSel = null; caricaHrTurni(); });
  const htSposta = (n) => { $("ht-sett").value = htPiu(htLunedi($("ht-sett").value || hrOggi()), n); htSel = null; caricaHrTurni(); };
  $("ht-prec").addEventListener("click", () => htSposta(-7)); $("ht-succ").addEventListener("click", () => htSposta(7));
