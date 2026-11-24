  // ── B&B · offerte colazione collegate al Menu ──
  async function caricaBbOfferte() {
    avviso("");
    const [im, pr, of] = await Promise.all([
      db.from("impostazioni_leggibili").select("valore").eq("chiave", "bb_offerte").maybeSingle(),
      tutteLePagine(() => db.from("menu_prodotti_elenco").select("id,nome,prezzo_banco,bb,categoria").order("nome").order("id")),
      tutteLePagine(() => db.from("bb_offerte_prodotti").select("offerta,prodotto_id,ruolo,attivo").order("offerta").order("prodotto_id")),
    ]);
    const errore = im.error || pr.error || of.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    const importi = String((im.data && im.data.valore) || "4,5,6,7,12").split(",").map(Number).filter(Boolean);
    const prodotti = pr.data || [], assegn = of.data || [];
    const l = $("lista-bo"); l.replaceChildren();
    const usabili = prodotti.filter((x) => x.bb && x.prezzo_banco !== null);
    importi.forEach((imp) => {
      const mie = assegn.filter((a) => Number(a.offerta) === imp && a.attivo);
      const princ = mie.filter((a) => a.ruolo === "principale").map((a) => prodotti.find((x) => x.id === a.prodotto_id)).filter(Boolean);
      const bev = mie.filter((a) => a.ruolo === "bevanda").map((a) => prodotti.find((x) => x.id === a.prodotto_id)).filter(Boolean);
      let valide = 0, fuori = 0;
      princ.forEach((a) => bev.forEach((b) => { if (Number(a.prezzo_banco) + Number(b.prezzo_banco) <= imp + 1e-9) valide++; else fuori++; }));
      const d = el("details", { class: "inv", style: "display:block" });
      d.append(el("summary", {}, "Menu da " + euro(imp) + " · " + princ.length + " prodotti, " + bev.length + " bevande · " + valide + " combinazioni valide" + (fuori ? " (" + fuori + " oltre l'importo, non proposte)" : "")));
      if (!usabili.length) d.append(el("p", { class: "muted" }, "Nessun prodotto disponibile: nella scheda Menu › Prodotti segna i prodotti «per i B&B» e decidi il prezzo banco."));
      usabili.forEach((x) => {
        const att = assegn.find((a) => Number(a.offerta) === imp && a.prodotto_id === x.id);
        const r = el("div", { class: "inv", style: "grid-template-columns:1fr auto" });
        r.append(el("span", { class: "f" }, x.nome + " · " + euro(x.prezzo_banco)));
        const sel = el("select", { "aria-label": "Ruolo di " + x.nome },
          el("option", { value: "" }, "Non in questo menu"), el("option", { value: "principale" }, "Prodotto"), el("option", { value: "bevanda" }, "Bevanda"));
        sel.value = att && att.attivo ? att.ruolo : "";
        sel.addEventListener("change", async () => {
          const ruolo = sel.value || (att ? att.ruolo : "principale");
          const { error } = await db.rpc("bb_offerta_imposta", { p_offerta: imp, p_prodotto: x.id, p_ruolo: ruolo, p_attivo: !!sel.value });
          if (error) { avviso("Non salvato: " + error.message); return; }
          await caricaBbOfferte();
        });
        r.append(sel); d.append(r);
      });
      const senzaPrezzo = prodotti.filter((x) => x.bb && x.prezzo_banco === null).length;
      if (senzaPrezzo) { const lp = el("button", { type: "button", class: "btn small" }, "Imposta i prezzi"); lp.addEventListener("click", () => apriPrezzi("")); d.append(el("p", { class: "muted" }, senzaPrezzo + " prodotti per i B&B non compaiono perché senza prezzo banco: un prezzo non deciso non si inventa. "), lp); }
      l.append(d);
    });
  }

