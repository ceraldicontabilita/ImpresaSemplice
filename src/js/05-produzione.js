  // ── Produzione: anteprima (dosi, scarichi FIFO, scadenza), registrazione con lotto P…, storico e annullamento con storno ──
  const ESITO_PR = { scaricato: ["Si scarica dal magazzino", ""], insufficiente: ["Giacenza insufficiente: segnalato, scarico a mano", "giallo"], senza_nome: ["Senza nome nostro: scarico a mano", "giallo"],
    senza_quantita: ["Senza quantità nella ricetta", "giallo"], nessuna_unita: ["Senza unità nella ricetta", "giallo"], non_convertibile: ["Unità non convertibile: scarico a mano", "giallo"], saltato: ["Non conta (acqua, ghiaccio)", ""] };
  let prRicette = [], prRichiesta = null, prAnte = null;
  const prNum = (n) => new Intl.NumberFormat("it-IT", { maximumFractionDigits: 3 }).format(Number(n));
  async function caricaProduzione() {
    avviso("");
    const [ri, st] = await Promise.all([
      tutteLePagine(() => db.from("ricette").select("id,nome,semilavorato,nascosta").eq("nascosta", false).order("nome").order("id")),
      db.from("produzioni").select("id,lotto_codice,quantita,unita,destinazione,modalita,data_produzione,scadenza,scadenza_stato,stato,annullata_motivo,ricetta:ricette(nome),ingredienti:produzioni_ingredienti(testo,esito,scaricato_quantita,scaricato_unita)").order("id", { ascending: false }).limit(50),
    ]);
    const errore = ri.error || st.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    prRicette = ri.data || [];
    const sel = $("pr-ricetta"); const corrente = sel.value; sel.replaceChildren();
    if (!prRicette.length) sel.append(el("option", { value: "" }, "Nessuna ricetta: inseriscile in Lotti › Ricette"));
    prRicette.forEach((x) => sel.append(el("option", { value: x.id }, x.nome + (x.semilavorato ? " (preparazione interna)" : ""))));
    if (corrente) sel.value = corrente;
    if (!$("pr-data").value) $("pr-data").value = new Date().toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
    disegnaStoricoProduzione(st.data || []);
  }
  function disegnaStoricoProduzione(righe) {
    const l = $("pr-storico"); l.replaceChildren();
    if (righe.length) l.append(tabellaGC([
      { t: "Lotto", forte: true, v: (x) => { const t = el("span", {}, x.lotto_codice + " · " + ((x.ricetta && x.ricetta.nome) || "ricetta")); if (x.stato === "annullata") t.append(etichettaGC("Annullata", "rosso")); return t; } },
      { t: "Data", v: (x) => data(x.data_produzione) },
      { t: "Dove e come", v: (x) => x.destinazione + " · " + x.modalita },
      { t: "Scadenza", v: (x) => x.scadenza ? data(x.scadenza) : "da definire" },
      { t: "Ingredienti", v: (x) => { const ing = lista(x.ingredienti), seg = ing.filter((i) => !["scaricato", "saltato"].includes(i.esito));
        if (x.stato === "annullata") return "Motivo: " + x.annullata_motivo;
        return ing.length ? (ing.length - seg.length) + " a posto" + (seg.length ? " · da vedere a mano: " + seg.map((i) => i.testo).join(", ") : "") : "Nessun ingrediente in ricetta"; } },
      { t: "Quantità", n: true, v: (x) => el("b", {}, prNum(x.quantita) + " " + (x.unita === "kg" ? "kg" : "pz")) },
      { t: "Azione", az: true, v: (x) => x.stato === "annullata" ? "" : pulsanteGC("Annulla produzione", async (b) => {
        const motivo = window.prompt("Perché annulli la produzione " + x.lotto_codice + "?");
        if (!motivo || !motivo.trim()) return;
        b.disabled = true;
        const { error } = await db.rpc("produzione_annulla", { p_id: x.id, p_motivo: motivo.trim() });
        if (error) { b.disabled = false; avviso("Non annullata: " + error.message); return; }
        await caricaProduzione();
      }, "small sec") },
    ], righe, { classe: (x) => x.stato === "annullata" ? "rosso" : "" }));
    if (!righe.length) l.append(el("p", { class: "muted" }, "Nessuna produzione registrata."));
  }
  async function anteprimaProduzione() {
    avviso("");
    const ricetta = $("pr-ricetta").value, q = Number($("pr-q").value.replace(",", "."));
    if (!ricetta) { avviso("Scegli una ricetta."); return; }
    if (!(q > 0)) { avviso("Scrivi la quantità."); return; }
    if ($("pr-u").value === "pz" && !Number.isInteger(q)) { avviso("I pezzi sono numeri interi."); return; }
    const arg = { p_ricetta: ricetta, p_quantita: q, p_unita: $("pr-u").value, p_modalita: $("pr-mod").value, p_data: $("pr-data").value || null };
    const { data: ris, error } = await db.rpc("produzione_anteprima", arg);
    if (error) { avviso(error.message); $("pr-anteprima").replaceChildren(); prAnte = null; return; }
    if (!prAnte || JSON.stringify(prAnte.arg) !== JSON.stringify(arg)) prRichiesta = (window.crypto && crypto.randomUUID) ? crypto.randomUUID() : null;
    prAnte = { arg, ris };
    disegnaAnteprimaProduzione();
  }
  function disegnaAnteprimaProduzione() {
    const box = $("pr-anteprima"); box.replaceChildren();
    if (!prAnte) return;
    const { arg, ris } = prAnte;
    const c = el("div", { class: "card" });
    c.append(el("h3", { style: "margin:0 0 6px" }, "Anteprima: " + prNum(ris.dosi) + " dosi"));
    (ris.ingredienti || []).forEach((i) => {
      const [testo, colore] = ESITO_PR[i.esito] || [i.esito, ""];
      const r = el("div", { class: "inv" + (colore === "giallo" ? " giallo" : "") });
      const t = el("span", { class: "f" }, i.testo);
      t.append(el("span", { class: "tag " + (colore || "info") }, testo));
      const um = i.famiglia === "massa" ? "g" : i.famiglia === "volume" ? "ml" : "pz";
      r.append(t, el("span", { class: "a" }, i.richiesto_base === null ? "–" : prNum(i.richiesto_base) + " " + um));
      r.append(el("span", { class: "m", style: "grid-column:1/-1" }, (i.nome_nostro ? "Nome nostro: " + i.nome_nostro : "Nessun nome nostro") + (i.disponibile_base !== null && i.disponibile_base !== undefined ? " · in magazzino " + prNum(i.disponibile_base) + " " + um : "") + (i.esito !== "saltato" ? " · conservazione " + (i.giorni ? i.giorni + " giorni" : "non scritta") : "")));
      if (i.nome_nostro_id && i.esito !== "saltato" && !i.giorni) {
        const riga = el("div", { class: "row", style: "grid-column:1/-1" });
        const inp = el("input", { type: "number", inputmode: "numeric", min: "1", max: "90", placeholder: "Giorni di conservazione (" + arg.p_modalita + ")", "aria-label": "Giorni di conservazione" });
        const b = el("button", { class: "btn small sec", type: "button" }, "Salva durata");
        b.addEventListener("click", async () => {
          const g = Number(inp.value);
          if (!Number.isInteger(g) || g < 1 || g > 90) { avviso("La durata va da 1 a 90 giorni."); return; }
          const { error } = await db.rpc("conservazione_salva", { p_nome: i.nome_nostro_id, p_modalita: arg.p_modalita, p_giorni: g });
          if (error) { avviso("Non salvata: " + error.message); return; }
          await anteprimaProduzione();
        });
        riga.append(inp, b); r.append(riga);
      }
      c.append(r);
    });
    const sc = ris.scadenza || {};
    c.append(el("p", { class: sc.stato === "calcolata" ? "msg ok" : "msg" }, sc.stato === "calcolata" ? "Scadenza: " + data(sc.scadenza) : "Scadenza da definire: manca la durata di conservazione di almeno un ingrediente (scrivila sopra) o la ricetta non ha ingredienti."));
    const reg = el("button", { type: "button", style: "display:flex;margin:10px auto" }, "Registra produzione");
    reg.addEventListener("click", async () => {
      if (!prRichiesta) { avviso("Il browser non può creare l'identificativo del comando."); return; }
      reg.disabled = true;
      const { data: out, error } = await db.rpc("produzione_registra", { p_request: prRichiesta, p_ricetta: arg.p_ricetta, p_quantita: arg.p_quantita, p_unita: arg.p_unita, p_destinazione: $("pr-dest").value, p_modalita: arg.p_modalita, p_data: arg.p_data });
      if (error) { reg.disabled = false; avviso("Non registrata: " + error.message); return; }
      prAnte = null; prRichiesta = null; $("pr-anteprima").replaceChildren(); $("pr-q").value = "";
      avviso(out.esito === "gia_registrata" ? "Produzione già registrata: lotto " + out.lotto : "Produzione registrata: lotto " + out.lotto, true);
      await caricaProduzione();
    });
    c.append(reg);
    box.append(c);
  }
  $("pr-calcola").addEventListener("click", anteprimaProduzione);
  ["pr-ricetta", "pr-q", "pr-u", "pr-mod", "pr-data"].forEach((id) => $(id).addEventListener("change", () => { prAnte = null; prRichiesta = null; $("pr-anteprima").replaceChildren(); }));

