  // ── HACCP: quattordici registri, punti di controllo, misure firmate, rettifiche, anomalie ──
  let hcReg = [], hcPunti = [], hcRegs = [], hcAnom = [], hcAperto = new Set();
  const registriPerFase = {
    apertura: ["checklist", "pulizie", "infestanti", "temperature", "sanificazione"],
    servizio: ["temperature", "cottura", "mantenimento_caldo", "scongelamento", "olio", "ricezione", "abbattimento", "reclami"],
    chiusura: ["checklist", "pulizie", "sanificazione", "manutenzioni", "smaltimenti"],
    sanificazione: ["sanificazione", "pulizie"],
    abbattimento: ["abbattimento"],
  };
  function apriFaseHaccp(fase) {
    $("hc-fase").value = fase;
    vaiA("s15/haccp");
  }
  $("hc-fase").addEventListener("change", disegnaHaccp);
  const ESITO_HC = { conforme: ["Conforme", "info"], non_conforme: ["Non conforme", "rosso"], non_valutabile: ["Non valutabile", "giallo"] };
  async function caricaHaccp() {
    avviso("");
    const [rg, pt, rs, an] = await Promise.all([
      db.from("haccp_registri").select("*").order("ordine"),
      db.from("haccp_punti").select("*").eq("attivo", true).order("nome"),
      db.from("haccp_registrazioni").select("*").order("misurata_il", { ascending: false }).limit(600),
      db.from("haccp_anomalie").select("*,reg:haccp_registrazioni(id,registro,misurata_il,valore_num,valore_testo,punto:haccp_punti(nome,sede))").is("chiusa_il", null).order("creato_il", { ascending: false }).limit(200),
    ]);
    const errore = rg.error || pt.error || rs.error || an.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    hcReg = rg.data || []; hcPunti = pt.data || []; hcRegs = rs.data || []; hcAnom = an.data || [];
    disegnaHaccp();
  }
  const misuraPunto = (pt) => pt.misura || (hcReg.find((r) => r.codice === pt.registro) || {}).misura;
  const unitaPunto = (pt) => pt.unita || (hcReg.find((r) => r.codice === pt.registro) || {}).unita || "";
  function valoreHc(x, pt) { return x.valore_num !== null && x.valore_num !== undefined ? prNum(x.valore_num) + " " + (pt ? unitaPunto(pt) : "") : (x.valore_testo === "si" ? "Sì" : x.valore_testo === "no" ? "No" : (x.valore_testo || "–")); }
  function disegnaHaccp() {
    const oggi = oggiRoma(); const trenta = new Date(Date.now() - 30 * 86400000).toISOString();
    const vivi = hcRegs.filter((x) => !x.archiviata_il);
    $("hc-dc").textContent = hcReg.filter((r) => !hcPunti.some((p) => p.registro === r.codice)).length;
    $("hc-oggi").textContent = vivi.filter((x) => new Date(x.misurata_il).toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" }) === oggi).length;
    $("hc-an").textContent = hcAnom.length; $("hc-nv").textContent = vivi.filter((x) => x.esito === "non_valutabile" && x.misurata_il >= trenta).length;
    const A = $("hc-anomalie"); A.replaceChildren();
    if (hcAnom.length) {
      const box = el("div", { class: "card" }); box.append(el("h3", { style: "margin:0 0 6px" }, "Anomalie aperte"));
      hcAnom.forEach((a) => {
        const r = el("div", { class: "inv rosso" });
        r.append(el("span", { class: "f" }, a.descrizione), el("span", { class: "a" }, a.reg ? valoreHc(a.reg, null) : ""));
        r.append(el("span", { class: "m", style: "grid-column:1/-1" }, (a.reg ? new Date(a.reg.misurata_il).toLocaleString("it-IT") : "") + (a.azione_correttiva ? " · azione: " + a.azione_correttiva + " · verifica: " + (a.verifica_esito || "") : " · azione correttiva da scrivere")));
        const az = el("input", { type: "text", placeholder: "Azione correttiva", value: a.azione_correttiva || "", "aria-label": "Azione correttiva", style: "grid-column:1/-1" });
        const ve = el("select", { "aria-label": "Esito della verifica", style: "grid-column:1/-1" });
        [["", "Esito della verifica…"], ["positivo", "Verifica positiva: chiude l'anomalia"], ["negativo", "Verifica negativa: resta aperta"], ["sconosciuto", "Esito sconosciuto: resta aperta"]].forEach(([v, n]) => ve.append(el("option", { value: v }, n)));
        const sv = el("button", { type: "button", class: "btn small", style: "grid-column:1/-1" }, "Salva azione e verifica");
        sv.addEventListener("click", async () => {
          if (!ve.value) { avviso("Scegli l'esito della verifica."); return; }
          sv.disabled = true; const { error } = await db.rpc("haccp_anomalia_azione", { p_id: a.id, p_azione: az.value, p_verifica: ve.value });
          if (error) { sv.disabled = false; avviso(error.message); return; } await caricaHaccp();
        });
        r.append(az, ve, sv); box.append(r);
      });
      A.append(box);
    }
    const L = $("hc-lista"); L.replaceChildren();
    const codici = registriPerFase[$("hc-fase").value];
    hcReg.filter((rg) => !codici || codici.includes(rg.codice)).forEach((rg) => {
      const punti = hcPunti.filter((p) => p.registro === rg.codice);
      const ult = hcRegs.find((x) => x.registro === rg.codice && !x.archiviata_il);
      const d = el("details", { class: "inv" + (punti.length ? "" : " giallo"), style: "display:block" }); d.open = hcAperto.has(rg.codice);
      d.addEventListener("toggle", () => { d.open ? hcAperto.add(rg.codice) : hcAperto.delete(rg.codice); });
      const t = el("summary", {}, rg.ordine + ". " + rg.nome + " ");
      t.append(el("span", { class: "tag " + (punti.length ? "info" : "giallo") }, punti.length ? punti.length + (punti.length === 1 ? " punto" : " punti") : "Da configurare"));
      if (ult) t.append(el("span", { class: "m" }, " · ultima " + new Date(ult.misurata_il).toLocaleDateString("it-IT")));
      d.append(t, el("div", { class: "m" }, rg.descrizione || ""));
      punti.forEach((pt) => d.append(bloccoPunto(rg, pt)));
      if (!punti.length) d.append(el("div", { class: "msg" }, "Nessun punto di controllo: aggiungine uno (nome, sede, frequenza e, se la conosci con la sua fonte, la soglia)."));
      const nd = el("details", { style: "margin-top:8px" }); nd.append(el("summary", { style: "font-weight:700;cursor:pointer;min-height:40px;display:flex;align-items:center" }, "+ Aggiungi un punto di controllo"), formPunto(rg, null)); d.append(nd);
      L.append(d);
    });
  }
  function formPunto(rg, pt) {
    const campi = {}; const f = el("div", { style: "margin:6px 0" });
    const add = (k, et, v, tipo) => { const i = el("input", { type: tipo || "text", value: v === null || v === undefined ? "" : String(v), autocomplete: "off", "aria-label": et }); if (/^Soglia/.test(et)) i.setAttribute("inputmode", "decimal"); campi[k] = i; f.append(el("label", { style: "margin:6px 0 2px" }, et), i); };
    add("nome", "Nome del punto (es. Frigo 1)", pt && pt.nome); add("sede", "Sede o area", pt && pt.sede); add("frequenza", "Frequenza (es. ogni giorno, ogni consegna)", pt && pt.frequenza);
    const m = misuraPunto(pt || { registro: rg.codice });
    if (m === "temperatura") { add("soglia_min", "Soglia minima (°C), se documentata", pt && pt.soglia_min, "text"); add("soglia_max", "Soglia massima (°C), se documentata", pt && pt.soglia_max, "text"); add("soglia_fonte", "Fonte della soglia (obbligatoria per avere un esito)", pt && pt.soglia_fonte); }
    const sv = el("button", { type: "button", class: "btn small", style: "margin-top:8px" }, pt ? "Salva il punto" : "Aggiungi il punto"); const es = el("span", { class: "m" });
    sv.addEventListener("click", async () => {
      const c = {}; Object.keys(campi).forEach((k) => { c[k] = campi[k].value.trim().replace(",", "."); if (k === "nome" || k === "sede" || k === "frequenza" || k === "soglia_fonte") c[k] = campi[k].value.trim(); });
      if (!c.nome) { es.textContent = "Scrivi il nome del punto."; return; }
      if ((c.soglia_min || c.soglia_max) && !c.soglia_fonte) { es.textContent = "Una soglia senza la sua fonte non dà un esito: scrivi la fonte o lascia vuote le soglie."; return; }
      sv.disabled = true; c.registro = rg.codice;
      const { error } = await db.rpc("haccp_punto_salva", { p_id: pt ? pt.id : null, p_campi: c });
      if (error) { sv.disabled = false; es.textContent = "Non salvato: " + error.message; return; } hcAperto.add(rg.codice); await caricaHaccp();
    });
    f.append(sv, es); return f;
  }
  function bloccoPunto(rg, pt) {
    const m = misuraPunto(pt); const u = unitaPunto(pt);
    const c = el("div", { class: "card", style: "margin:8px 0" });
    c.append(el("div", { style: "font-weight:700" }, pt.nome + (pt.sede ? " · " + pt.sede : "")));
    const sogl = (pt.soglia_min !== null || pt.soglia_max !== null) && pt.soglia_fonte ? "Soglia " + (pt.soglia_min !== null ? "da " + prNum(pt.soglia_min) : "") + (pt.soglia_max !== null ? " a " + prNum(pt.soglia_max) : "") + " " + u + " · fonte: " + pt.soglia_fonte : (m === "temperatura" ? "Soglia non documentata: la misura si registra ma l'esito resta «non valutabile»." : "");
    c.append(el("div", { class: "m" }, (pt.frequenza ? "Frequenza: " + pt.frequenza + (sogl ? " · " : "") : "") + sogl));
    const f = el("div", { style: "display:grid;grid-template-columns:1fr;gap:6px;margin-top:6px" }); let inp, sino;
    if (m === "temperatura" || m === "quantita") inp = el("input", { type: "text", inputmode: "decimal", placeholder: "Misura" + (u ? " (" + u + ")" : ""), "aria-label": "Misura di " + pt.nome, autocomplete: "off" });
    else if (m === "si_no") { sino = el("select", { "aria-label": "Esito del controllo" }); [["", "Scegli…"], ["si", "Sì, a posto"], ["no", "No, non a posto"]].forEach(([v, n]) => sino.append(el("option", { value: v }, n))); }
    else inp = el("input", { type: "text", placeholder: "Cosa hai rilevato", "aria-label": "Rilevazione di " + pt.nome, autocomplete: "off" });
    const nota = el("input", { type: "text", placeholder: "Nota (facoltativa)", "aria-label": "Nota", autocomplete: "off" });
    const go = el("button", { type: "button", class: "btn small" }, "Registra la misura"); const es = el("span", { class: "m" }); let req = null;
    go.addEventListener("click", async () => {
      let num = null, testo = null;
      if (m === "temperatura" || m === "quantita") { const v = inp.value.trim().replace(",", "."); if (v === "" || !Number.isFinite(Number(v))) { es.textContent = "Scrivi la misura (zero compreso): il campo vuoto non vale zero."; return; } num = Number(v); }
      else if (m === "si_no") { if (!sino.value) { es.textContent = "Scegli sì o no."; return; } testo = sino.value; }
      else { if (!inp.value.trim()) { es.textContent = "Scrivi cosa hai rilevato."; return; } testo = inp.value.trim(); }
      if (!req) req = crypto.randomUUID(); go.disabled = true; es.textContent = "Registro…";
      const { data: r, error } = await db.rpc("haccp_registra", { p_request: req, p_punto: pt.id, p_num: num, p_testo: testo, p_nota: nota.value.trim() || null, p_quando: null });
      go.disabled = false; if (error) { es.textContent = "Non registrata: " + error.message; return; }
      req = null; hcAperto.add(rg.codice); await caricaHaccp();
      avviso("Misura registrata: " + (ESITO_HC[r.esito_controllo] || ["", ""])[0] + (r.esito_controllo === "non_conforme" ? ". Si è aperta un'anomalia: scrivi l'azione correttiva." : r.esito_controllo === "non_valutabile" ? ". Manca una soglia documentata per valutarla." : "."), r.esito_controllo !== "non_conforme");
    });
    f.append(inp || sino, nota, go, es); c.append(f);
    const recenti = hcRegs.filter((x) => x.punto_id === pt.id).slice(0, 6);
    recenti.forEach((x) => {
      const r = el("div", { class: "m", style: "padding:4px 0;border-top:1px solid var(--line)" + (x.archiviata_il ? ";text-decoration:line-through;opacity:.7" : "") });
      r.append(new Date(x.misurata_il).toLocaleString("it-IT") + " · " + valoreHc(x, pt) + " · ", el("span", { class: "tag " + ESITO_HC[x.esito][1] }, ESITO_HC[x.esito][0]), " · " + x.operatore + (x.versione > 1 ? " · rettificata (v" + x.versione + ")" : "") + (x.nota ? " · " + x.nota : "") + (x.archiviata_il ? " · archiviata: " + x.archiviata_motivo : ""));
      if (!x.archiviata_il) {
        const rt = el("button", { type: "button", class: "small sec", style: "margin-left:6px;min-height:32px;padding:2px 8px" }, "Rettifica");
        rt.addEventListener("click", async () => {
          let num = null, testo = null;
          if (m === "temperatura" || m === "quantita") { const v = (window.prompt("Valore corretto" + (u ? " (" + u + ")" : "") + " — era " + valoreHc(x, pt)) || "").trim().replace(",", "."); if (v === "" || !Number.isFinite(Number(v))) return; num = Number(v); }
          else if (m === "si_no") { const v = (window.prompt("Risposta corretta (si o no)") || "").trim().toLowerCase().replace("sì", "si"); if (!["si", "no"].includes(v)) return; testo = v; }
          else { testo = (window.prompt("Testo corretto") || "").trim(); if (!testo) return; }
          const motivo = (window.prompt("Motivo della rettifica (obbligatorio)") || "").trim(); if (!motivo) return;
          const { error } = await db.rpc("haccp_rettifica", { p_id: x.id, p_versione: x.versione, p_num: num, p_testo: testo, p_motivo: motivo });
          if (error) { avviso(error.message); return; } hcAperto.add(rg.codice); await caricaHaccp();
        });
        const ar = el("button", { type: "button", class: "small sec", style: "margin-left:4px;min-height:32px;padding:2px 8px" }, "Archivia");
        ar.addEventListener("click", async () => {
          const motivo = (window.prompt("Motivo dell'archiviazione (obbligatorio). La registrazione resta nello storico.") || "").trim(); if (!motivo) return;
          const { error } = await db.rpc("haccp_archivia", { p_id: x.id, p_versione: x.versione, p_motivo: motivo });
          if (error) { avviso(error.message); return; } hcAperto.add(rg.codice); await caricaHaccp();
        });
        r.append(rt, ar);
      }
      c.append(r);
    });
    const md = el("details", { style: "margin-top:6px" }); md.append(el("summary", { style: "cursor:pointer;min-height:36px;display:flex;align-items:center" }, "Modifica il punto"), formPunto(rg, pt)); c.append(md);
    return c;
  }

