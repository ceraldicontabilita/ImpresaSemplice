  // ── HR: Anagrafica dei collaboratori ──
  // Dati: vista anagrafica_collaboratori (letti da cedolini e comunicazioni obbligatorie; a mano solo dove scritto). Dato mancante = «—».
  const CONTRATTI_HR = ["tempo indeterminato", "tempo determinato", "apprendistato professionalizzante"];
  let hrDati = [], hrCed = new Map(), hrFiltro = "forza", hrAperta = null, hrNuovoAperto = false;
  const hrData = (d) => (d ? new Date(d + "T12:00:00").toLocaleDateString("it-IT") : "");
  const hrOggi = () => { const n = new Date(); return n.getFullYear() + "-" + String(n.getMonth() + 1).padStart(2, "0") + "-" + String(n.getDate()).padStart(2, "0"); };
  const hrEt = (testo, k) => el("span", { class: "hr-et " + k }, testo);
  async function caricaDipendenti() {
    avviso("");
    const [r, c] = await Promise.all([
      db.from("anagrafica_collaboratori").select("*").order("nominativo").limit(500),
      tutteLePagine(() => db.from("cedolini_elenco").select("dipendente_id,anno,mese,tipo").order("id")),
    ]);
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    hrDati = r.data || [];
    hrCed = new Map();
    (c.data || []).forEach((x) => {
      const k = String(x.dipendente_id || ""), o = hrCed.get(k) || { n: 0, ultimo: 0 };
      o.n++; if (x.tipo !== "tredicesima") o.ultimo = Math.max(o.ultimo, Number(x.anno) * 100 + Number(x.mese)); hrCed.set(k, o);
    });
    const dl = $("hr-ruoli"); dl.replaceChildren();
    [...new Set(hrDati.map((x) => x.ruolo).filter(Boolean))].sort().forEach((v) => dl.append(el("option", { value: v })));
    disegnaAnagrafica();
  }
  function disegnaAnagrafica() {
    const forza = hrDati.filter((x) => x.attivo).length, cess = hrDati.length - forza;
    const f = $("hr-filtro"); f.replaceChildren();
    [["forza", "In forza " + forza], ["cessati", "Cessati " + cess], ["tutti", "Tutti " + hrDati.length]].forEach(([k, t]) => {
      const b = el("button", { type: "button", class: k === hrFiltro ? "on" : "", "aria-pressed": k === hrFiltro ? "true" : "false" }, t);
      b.addEventListener("click", () => { hrFiltro = k; disegnaAnagrafica(); }); f.append(b);
    });
    const q = $("hr-cerca").value.trim().toLowerCase();
    const righe = hrDati.filter((x) => (hrFiltro === "tutti" || (hrFiltro === "forza") === !!x.attivo) && (!q || String(x.nominativo).toLowerCase().includes(q)));
    const senzaPin = hrDati.filter((x) => x.attivo && !x.pin_impostato).length;
    $("hr-tot").textContent = righe.length + (righe.length === 1 ? " persona" : " persone") + (hrFiltro !== "cessati" && senzaPin ? " · " + senzaPin + (senzaPin === 1 ? " in forza senza PIN" : " in forza senza PIN") : "");
    disegnaFormNuovo();
    const l = $("dp-lista"); l.replaceChildren();
    if (!hrDati.length) { l.append(el("p", { class: "muted" }, "Nessuna persona: l'anagrafica nasce dai cedolini.")); return; }
    if (!righe.length) { l.append(el("p", { class: "muted" }, "Nessuna persona con questi filtri.")); return; }
    righe.forEach((d) => l.append(schedaPersona(d)));
  }
  // Scelta a tocco tra valori (contratto): ritorna { nodo, valore() }
  function hrScelte(valori, iniziale) {
    let v = iniziale || ""; const w = el("div", { class: "hr-scelte", role: "group" });
    const tutte = ["", ...valori, ...(v && !valori.includes(v) ? [v] : [])];
    const bs = tutte.map((x) => { const b = el("button", { type: "button", "aria-pressed": "false" }, x || "Come nei documenti");
      b.addEventListener("click", () => { v = x; bs.forEach((y, i) => { const on = tutte[i] === v; y.classList.toggle("on", on); y.setAttribute("aria-pressed", on ? "true" : "false"); }); }); return b; });
    bs.forEach((b, i) => { if (tutte[i] === v) { b.classList.add("on"); b.setAttribute("aria-pressed", "true"); } w.append(b); });
    return { nodo: w, valore: () => v };
  }
  const hrCampo = (etichetta, input) => el("div", {}, el("label", {}, etichetta), input);
  function hrControllaCf(v) { const x = v.trim().toUpperCase(); if (x && !/^[A-Z0-9]{16}$/.test(x)) return "Il codice fiscale ha 16 caratteri (lettere e numeri)."; return ""; }
  function disegnaFormNuovo() {
    const box = $("hr-form-nuovo"); box.replaceChildren();
    if (!hrNuovoAperto) return;
    const nome = el("input", { type: "text", placeholder: "Cognome e nome", autocomplete: "off", "aria-label": "Cognome e nome" });
    const cf = el("input", { type: "text", placeholder: "Facoltativo", autocomplete: "off", maxlength: "16", "aria-label": "Codice fiscale" });
    const ruolo = el("input", { type: "text", placeholder: "Facoltativo", list: "hr-ruoli", autocomplete: "off", "aria-label": "Ruolo" });
    const ass = el("input", { type: "date", "aria-label": "Data di assunzione" });
    const sc = hrScelte(CONTRATTI_HR, "");
    const salva = el("button", { type: "button" }, "Salva e genera PIN"), annulla = el("button", { type: "button", class: "sec" }, "Annulla");
    annulla.addEventListener("click", () => { hrNuovoAperto = false; disegnaFormNuovo(); });
    salva.addEventListener("click", async () => {
      const n = nome.value.trim(); if (!n) { avviso("Scrivi cognome e nome."); return; }
      const e = hrControllaCf(cf.value); if (e) { avviso(e); return; }
      salva.disabled = true;
      const c = await db.rpc("dipendente_nuovo", { p_nominativo: n, p_codice_fiscale: cf.value, p_ruolo: ruolo.value, p_contratto: sc.valore(), p_assunzione: ass.value || null });
      if (c.error) { salva.disabled = false; avviso("Non salvata: " + c.error.message); return; }
      hrNuovoAperto = false;
      const g = await db.rpc("dipendente_pin_genera", { p_id: c.data });
      await caricaDipendenti();
      if (g.error) { avviso("Persona salvata, ma il PIN non è stato creato: " + g.error.message); return; }
      mostraPin(n.toUpperCase(), g.data);
    });
    box.append(el("div", { class: "hr-card hr-form" }, el("div", { class: "hr-nome" }, "Nuovo collaboratore"),
      hrCampo("Cognome e nome", nome), hrCampo("Codice fiscale", cf), hrCampo("Ruolo", ruolo), hrCampo("Contratto", sc.nodo), hrCampo("Data di assunzione", ass),
      el("div", { class: "hr-az" }, salva, annulla)));
  }
  function schedaPersona(d) {
    const c = el("div", { class: "hr-card" + (d.attivo ? "" : " cess") });
    c.append(el("div", { class: "hr-nome" }, d.nominativo));
    const periodo = [d.assunzione ? "dal " + hrData(d.assunzione) : "", !d.attivo && d.cessazione ? "al " + hrData(d.cessazione) : ""].filter(Boolean).join(" ");
    c.append(el("div", { class: "hr-sub" }, "Ruolo: ", el("span", { class: d.ruolo ? "" : "hr-vuoto" }, d.ruolo || "—"), periodo ? " · " + periodo : ""));
    const t = el("div", { class: "hr-tags" });
    t.append(d.contratto ? hrEt(d.contratto + (d.orario ? " · " + d.orario : ""), "in") : hrEt("Contratto: da leggere", "vu"));
    t.append(hrEt(d.attivo ? "In forza" : "Cessato", d.attivo ? "ok" : "gi"));
    t.append(hrEt(d.pin_impostato ? "PIN impostato" : "Senza PIN", d.pin_impostato ? "ok" : "gi"));
    if (d.contratto_scaduto_il) t.append(hrEt("Contratto scaduto il " + hrData(d.contratto_scaduto_il) + ": da verificare", "ne"));
    if (Number(d.unilav_da_vedere) > 0) t.append(hrEt("UNILAV nuova: guarda il fascicolo", "ne"));
    c.append(t);
    const apri = (modo) => { hrAperta = hrAperta && hrAperta.id === d.id && hrAperta.modo === modo ? null : { id: d.id, modo }; disegnaAnagrafica(); };
    const az = el("div", { class: "hr-az" });
    az.append(
      pulsanteGC("Apri fascicolo", () => apri("fascicolo"), ""),
      pulsanteGC("Modifica", () => apri("modifica"), "sec"),
      pulsanteGC(d.pin_impostato ? "Nuovo PIN" : "Genera PIN", async () => {
        if (d.pin_impostato && !confirm("Generare un nuovo PIN per " + d.nominativo + "? Il vecchio non funzionerà più.")) return;
        const { data: pin, error } = await db.rpc("dipendente_pin_genera", { p_id: d.id }); if (error) { avviso(error.message); return; }
        await caricaDipendenti(); mostraPin(d.nominativo, pin);
      }, "sec"),
      d.attivo ? pulsanteGC("Cessazione", () => apri("cessa"), "sec")
        : pulsanteGC("Riattiva", async () => {
          if (!confirm("Rimettere " + d.nominativo + " tra le persone in forza?")) return;
          const { error } = await db.rpc("dipendente_riattiva", { p_id: d.id }); if (error) { avviso(error.message); return; }
          hrFiltro = "forza"; await caricaDipendenti();
        }, "sec"));
    c.append(az);
    if (hrAperta && hrAperta.id === d.id) c.append(anPannello(d, hrAperta.modo));
    return c;
  }
  // Rapporto di lavoro (0573): comunicazioni UNILAV lette dal contenuto + periodi documentati (es. tirocinio). Si aggiorna da solo quando arriva una nuova comunicazione.
  function anRapporto(d) {
    const box = el("div", { class: "hr-rapporto" }, el("h4", { style: "margin:.6rem 0 .2rem" }, "Rapporto di lavoro (comunicazioni UNILAV)"), el("p", { class: "muted" }, "Carico…"));
    db.rpc("dipendente_rapporto", { p_id: d.id }).then(({ data: ev, error }) => {
      box.replaceChildren(box.firstChild);
      if (error) { box.append(el("p", { class: "muted" }, "Non letto: " + error.message)); return; }
      if (!(ev || []).length) { box.append(el("p", { class: "muted" }, "Nessuna comunicazione UNILAV letta per questa persona.")); return; }
      const dt = (x) => (x ? hrData(String(x).slice(0, 10)) : "—"), qual = (x) => String(x || "").replace(/^[0-9.]+\s*-\s*/, "");
      const tipi = { assunzione: "Assunzione", proroga: "Proroga", trasformazione: "Trasformazione", cessazione: "Cessazione", tirocinio: "Tirocinio", "dimissioni (PEC)": "Dimissioni (PEC)" };
      let nuove = false;
      box.append(tabellaGC([
        { t: "Tipo", forte: true, v: (x) => (tipi[x.tipo] || x.tipo) + (x.nuova ? " · NUOVA" : "") },
        { t: "Dal", v: (x) => dt(x.dal) }, { t: "Al", v: (x) => (x.tipo === "cessazione" || x.tipo === "trasformazione" ? "il " + dt(x.data_evento) : dt(x.al)) },
        { t: "Contratto", v: (x) => (x.tipologia || "") + (x.orario ? " · " + x.orario : "") },
        { t: "Mansione", v: (x) => qual(x.qualifica) + (x.promotore ? " (promotore " + x.promotore + ")" : "") },
        { t: "Fonte", v: (x) => (x.fonte === "UNILAV" ? "UNILAV del " + dt(x.inviata_il) : "periodo documentato") },
      ], ev.map((x) => { if (x.nuova) nuove = true; return x; })));
      if (nuove) box.append(el("div", { class: "hr-az" }, pulsanteGC("Segna come vista", async () => { const r = await db.rpc("dipendente_unilav_visto", { p_id: d.id }); if (r.error) { avviso(r.error.message); return; } hrAperta = null; await caricaDipendenti(); }, "sec")));
      box.append(el("p", { class: "muted" }, "Questa scheda e il portale del dipendente (scheda «Il mio lavoro») mostrano lo stesso storico. Il contratto sopra segue l'ultima comunicazione arrivata."));
    });
    return box;
  }
  function anPannello(d, modo) {
    const box = el("div", { class: "hr-det hr-form" });
    const chiudi = () => { hrAperta = null; disegnaAnagrafica(); };
    const vuoto = () => el("span", { class: "hr-vuoto" }, "—");
    if (modo === "fascicolo") {
      const ced = hrCed.get(String(d.id));
      const dl = el("dl");
      const riga = (a, b) => dl.append(el("dt", {}, a), el("dd", {}, b || vuoto()));
      riga("Codice fiscale", d.codice_fiscale);
      riga("Assunzione", hrData(d.assunzione));
      if (!d.attivo) riga("Cessazione", hrData(d.cessazione));
      riga("Contratto", d.contratto ? d.contratto + (d.contratto_fonte ? " (" + d.contratto_fonte + ")" : "") : "");
      riga("Orario", d.orario);
      riga("Cedolini letti", ced ? ced.n + (ced.ultimo ? ", ultimo mensile " + String(ced.ultimo % 100).padStart(2, "0") + "/" + Math.floor(ced.ultimo / 100) : "") : "");
      box.append(dl, anRapporto(d), el("div", { class: "hr-az" },
        pulsanteGC("Cedolini e netti", () => vaiA("s12/cedolini"), ""), pulsanteGC("Documenti personali", () => { dcScelta = d.id; vaiA("s11/documenti-personali"); }, "sec"), pulsanteGC("Chiudi", chiudi, "sec")));
    } else if (modo === "modifica") {
      const ruolo = el("input", { type: "text", list: "hr-ruoli", autocomplete: "off", value: d.ruolo || "", "aria-label": "Ruolo" });
      const cf = el("input", { type: "text", autocomplete: "off", maxlength: "16", value: d.codice_fiscale || "", "aria-label": "Codice fiscale" });
      const ass = el("input", { type: "date", value: d.assunzione || "", "aria-label": "Data di assunzione" });
      const manuale = d.contratto && d.contratto_fonte && !d.contratto_fonte.startsWith("comunicazione");
      const sc = hrScelte(CONTRATTI_HR, manuale ? d.contratto : "");
      const salva = el("button", { type: "button" }, "Salva"), annulla = el("button", { type: "button", class: "sec" }, "Annulla");
      annulla.addEventListener("click", chiudi);
      salva.addEventListener("click", async () => {
        const e = hrControllaCf(cf.value); if (e) { avviso(e); return; }
        salva.disabled = true;
        const { error } = await db.rpc("dipendente_anagrafica_salva", { p_id: d.id, p_ruolo: ruolo.value, p_contratto: sc.valore(), p_assunzione: ass.value || null, p_codice_fiscale: cf.value });
        if (error) { salva.disabled = false; avviso("Non salvata: " + error.message); return; }
        hrAperta = null; await caricaDipendenti();
      });
      box.append(hrCampo("Ruolo", ruolo), hrCampo("Contratto", sc.nodo), hrCampo("Data di assunzione", ass), hrCampo("Codice fiscale", cf), el("div", { class: "hr-az" }, salva, annulla));
    } else if (modo === "cessa") {
      const giorno = el("input", { type: "date", value: hrOggi(), "aria-label": "Ultimo giorno di rapporto" });
      const conf = el("button", { type: "button" }, "Conferma cessazione"), annulla = el("button", { type: "button", class: "sec" }, "Annulla");
      annulla.addEventListener("click", chiudi);
      conf.addEventListener("click", async () => {
        if (!giorno.value) { avviso("Scrivi l'ultimo giorno di rapporto."); return; }
        conf.disabled = true;
        const { error } = await db.rpc("dipendente_cessa", { p_id: d.id, p_data: giorno.value });
        if (error) { conf.disabled = false; avviso("Non salvata: " + error.message); return; }
        hrAperta = null; await caricaDipendenti();
      });
      box.append(hrCampo("Ultimo giorno di rapporto", giorno), el("div", { class: "hr-az" }, conf, annulla));
    }
    return box;
  }
  $("hr-cerca").addEventListener("input", disegnaAnagrafica);
  $("hr-nuovo").addEventListener("click", () => { hrNuovoAperto = !hrNuovoAperto; disegnaFormNuovo(); if (hrNuovoAperto) $("hr-form-nuovo").scrollIntoView({ block: "nearest" }); });
