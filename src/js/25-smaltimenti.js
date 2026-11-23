  // ── Smaltimenti (spreco) con motivo ──
  const MOTIVI_SPRECO = { scadenza: "Scaduto", errore: "Errore di lavorazione", danno: "Danneggiato o rotto", qualita: "Qualità non buona", avanzo: "Avanzo non riutilizzabile", altro: "Altro (scrivi la nota)" };
  let smTimer = null;
  async function caricaSmaltimenti() {
    avviso(""); await cercaLottiSmaltimento(); await listaSmaltimenti();
  }
  async function cercaLottiSmaltimento() {
    const q = ricercaPulita($("sm-cerca")); const l = $("sm-lotti"); l.replaceChildren();
    if (q.length < 3) { l.append(el("p", { class: "muted" }, "Scrivi almeno 3 lettere per cercare nei lotti in magazzino.")); return; }
    const r = await db.from("magazzino_lotti").select("riga_id,descrizione,fornitore,numero,data_fattura,unita,giacenza").gt("giacenza", 0).ilike("descrizione", "%" + q.replace(/[%_]/g, "") + "%").order("data_fattura").limit(30);
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    if (!(r.data || []).length) { l.append(el("p", { class: "muted" }, "Nessun lotto con giacenza per questa ricerca. Il magazzino parte dalle fatture di settembre 2026.")); return; }
    l.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => x.descrizione },
      { t: "Fornitore", v: (x) => x.fornitore },
      { t: "Fattura", v: (x) => x.numero + " del " + data(x.data_fattura) },
      { t: "Giacenza", n: true, v: (x) => el("b", {}, prNum(x.giacenza) + " " + (x.unita || "")) },
      { t: "Azione", az: true, v: (x, apri) => pulsanteGC("Smaltisci", apri) },
    ], r.data, { dettaglio: (x, det) => {
      det.replaceChildren();
      const qn = el("input", { type: "text", inputmode: "decimal", value: prNum(x.giacenza), "aria-label": "Quantità da smaltire", style: "width:110px" });
      const mo = el("select", { "aria-label": "Motivo" }); mo.append(el("option", { value: "" }, "Motivo…")); Object.entries(MOTIVI_SPRECO).forEach(([k, v]) => mo.append(el("option", { value: k }, v)));
      const nota = el("input", { type: "text", placeholder: "Nota (obbligatoria con «Altro»)", autocomplete: "off", "aria-label": "Nota" });
      const ok = el("button", { type: "button", class: "small" }, "Registra lo smaltimento");
      ok.addEventListener("click", async () => {
        const n = Number(qn.value.replace(",", ".")); if (!(n > 0)) { avviso("Scrivi la quantità."); return; } if (!mo.value) { avviso("Scegli il motivo."); return; }
        ok.disabled = true; const { data: j, error } = await db.rpc("smaltimento_registra", { p_riga: x.riga_id, p_quantita: n, p_motivo: mo.value, p_nota: nota.value || null, p_chiave: crypto.randomUUID() }); ok.disabled = false;
        if (error) { avviso(error.message); return; }
        if (j.esito === "giacenza_insufficiente") { avviso("In magazzino ci sono solo " + prNum(j.disponibile) + " " + (j.unita || "") + " di questo lotto."); return; }
        avviso("Smaltimento registrato" + (j.valore !== null && j.valore !== undefined ? ": valore perso " + euro(j.valore) : "") + ".", true); await caricaSmaltimenti();
      });
            det.append(el("div", { class: "row", style: "align-items:center;margin-top:6px" }, qn, el("span", { class: "m" }, x.unita || "")), mo, nota, ok);
    } }));
  }
  async function listaSmaltimenti() {
    const r = await db.from("smaltimenti").select("*").order("id", { ascending: false }).limit(40); const l = $("sm-lista"); l.replaceChildren();
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    if (!(r.data || []).length) { l.append(el("p", { class: "muted" }, "Nessuno smaltimento registrato.")); return; }
    l.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => { const t = el("span", {}, x.descrizione); if (x.annullato_il) t.append(etichettaGC("Annullato", "giallo")); return t; } },
      { t: "Quantità", n: true, v: (x) => prNum(x.quantita) + " " + (x.unita || "") },
      { t: "Motivo", v: (x) => (MOTIVI_SPRECO[x.motivo] || x.motivo) + (x.nota ? " · " + x.nota : "") + (x.annullato_il ? " · ANNULLATO: " + x.annullato_motivo : "") },
      { t: "Quando e chi", v: (x) => new Date(x.creato_il).toLocaleString("it-IT") + " · " + (x.operatore || "") },
      { t: "Valore perso", n: true, v: (x) => x.valore === null ? "–" : el("b", {}, euro(x.valore)) },
      { t: "Azione", az: true, v: (x) => x.annullato_il ? "" : pulsanteGC("Annulla (torna in magazzino)", async () => { const m = window.prompt("Perché annulli lo smaltimento?"); if (!m || !m.trim()) return; const { error } = await db.rpc("smaltimento_annulla", { p_id: x.id, p_motivo: m }); if (error) { avviso(error.message); return; } await caricaSmaltimenti(); }, "small sec") },
    ], r.data, { classe: (x) => x.annullato_il ? "giallo" : "" }));
  }
  $("sm-cerca").addEventListener("input", () => { clearTimeout(smTimer); smTimer = setTimeout(cercaLottiSmaltimento, 350); });

