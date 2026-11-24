  // ── B&B · impostazioni del servizio ──
  const BB_IMPOST = [
    { k: "bb_offerte", t: "Menu colazione (euro)", aiuto: "Gli importi dei menu che l'albergatore può scegliere, separati da virgola. Solo euro interi.", modo: "decimal" },
    { k: "bb_ricarica_tagli", t: "Importi rapidi di ricarica (euro)", aiuto: "I pulsanti di ricarica che vede l'albergatore, separati da virgola. Solo euro interi.", modo: "decimal" },
    { k: "bb_tavolo_supplemento", t: "Servizio al tavolo: supplemento a persona (euro)", aiuto: "L'albergatore sceglie, quando crea i QR, se far consumare al banco o al tavolo. Al tavolo si aggiunge questo importo per ogni persona e lo paga l'albergatore dal suo credito. Metti 0 per spegnere il servizio al tavolo.", modo: "decimal" },
    { k: "bb_ricarica_min", t: "Ricarica minima (euro)", aiuto: "", modo: "decimal" },
    { k: "bb_ricarica_max", t: "Ricarica massima (euro)", aiuto: "", modo: "decimal" },
    { k: "bb_asporto_ordine_entro", t: "Asporto: si ordina entro le (giorno prima)", aiuto: "L'albergatore può ordinare l'asporto fino a quest'ora del giorno prima del ritiro; dopo, il primo giorno disponibile è quello dopo.", tipo: "time" },
    { k: "bb_asporto_ritiro_entro", t: "Ritiro dell'asporto entro le", aiuto: "Oltre quest'ora l'ordine non ritirato si addebita, perché il prodotto è stato preparato.", tipo: "time" },
    { k: "bb_asporto_annullo_ore", t: "Annullo dell'asporto: ore prima del ritiro", aiuto: "L'albergatore può annullare fino a queste ore prima. Poi si addebita quanto ritirato.", modo: "numeric" },
    { k: "bb_recensioni_link", t: "Link per le recensioni", aiuto: "Compare nella pagina dell'ospite dopo la colazione. Lascia vuoto per non mostrare niente.", tipo: "url" },
  ];
  async function caricaBbImpost() {
    avviso("");
    const { data: d, error } = await db.from("impostazioni_leggibili").select("chiave,valore").like("chiave", "bb\\_%");
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    const v = {}; (d || []).forEach((x) => { v[x.chiave] = x.valore; });
    const l = $("lista-bm"); l.replaceChildren();
    BB_IMPOST.forEach((o) => {
      const c = el("div", { class: "inv" });
      c.append(el("span", { class: "f" }, o.t));
      const a = { type: o.tipo || "text", value: v[o.k] || "", "aria-label": o.t, style: "grid-column:1/-1" };
      if (o.modo) a.inputmode = o.modo;
      if (o.tipo === "url") a.placeholder = "https://…";
      const inp = el("input", a);
      const b = el("button", { class: "btn small", type: "button" }, "Salva");
      b.addEventListener("click", async () => {
        b.disabled = true;
        const { error: e } = await db.rpc("bb_impostazione_salva", { p_chiave: o.k, p_valore: inp.value });
        if (e) avviso("Non salvato: " + e.message); else avviso("Salvato: " + o.t + ".", true);
        b.disabled = false; if (!e) await caricaBbImpost();
      });
      c.append(inp);
      if (o.aiuto) c.append(el("span", { class: "m", style: "grid-column:1/-1" }, o.aiuto));
      c.append(b); l.append(c);
    });
  }

