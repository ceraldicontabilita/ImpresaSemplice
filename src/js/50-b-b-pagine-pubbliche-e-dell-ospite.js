  // ── B&B · pagine pubbliche e dell'ospite ──
  async function caricaBbOspite() {
    avviso("");
    const [im, vo] = await Promise.all([
      db.from("impostazioni_leggibili").select("valore").eq("chiave", "bb_recensioni_link").maybeSingle(),
      db.from("bb_voucher").select("codice,camera,stato,scelta,servizio,creato_il,struttura:bb_strutture(nome)").order("creato_il", { ascending: false }).limit(30),
    ]);
    if (im.error || vo.error) { avviso("Lettura non riuscita: " + (im.error || vo.error).message); return; }
    const pagine = [
      ["Pagina dell'ospite", "ospite.html?c=<codice del buono>", "Il QR da mostrare al banco, la scelta e gli allergeni. Il link di ogni buono lo dà l'albergatore."],
      ["Area dell'albergatore", "albergatore.html", "Si entra dal link personale di ogni struttura, con il PIN."],
      ["Banco da tablet", "banco.html", "Lettura dei QR con il PIN del banco."],
      ["Carta dei clienti", "carta.html", "La carta pubblica del Menu."],
    ];
    const lk = $("lista-bg-link"); lk.replaceChildren();
    pagine.forEach(([nome, file, desc]) => {
      const c = el("div", { class: "inv" });
      c.append(el("span", { class: "f" }, nome), el("span", { class: "m", style: "grid-column:1/-1" }, desc));
      if (!file.includes("<")) {
        const url = location.origin + "/" + file;
        const az = el("div", { style: "grid-column:1/-1;display:flex;flex-wrap:wrap;gap:8px" });
        const cp = el("button", { class: "btn small", type: "button" }, "Copia il link"); cp.addEventListener("click", () => bbCopia(url, cp));
        az.append(el("a", { class: "btn small", href: file, target: "_blank", rel: "noopener" }, "Apri"), cp); c.append(az);
      } else c.append(el("span", { class: "m", style: "grid-column:1/-1" }, location.origin + "/" + file));
      lk.append(c);
    });
    const rec = $("bg-recensioni"); rec.replaceChildren();
    const link = (im.data && im.data.valore) || "";
    const cr = el("div", { class: "inv" });
    cr.append(el("span", { class: "f" }, link ? "Link impostato" : "Link non impostato"));
    cr.append(el("span", { class: "m", style: "grid-column:1/-1" }, link || "Finché è vuoto, dopo la colazione l'ospite vede solo il ringraziamento. Incolla qui il link «Scrivi una recensione» della tua scheda Google."));
    const inp = el("input", { type: "url", placeholder: "https://…", "aria-label": "Link per le recensioni", value: link, style: "grid-column:1/-1" });
    const sv = el("button", { class: "btn small", type: "button" }, "Salva il link");
    sv.addEventListener("click", async () => {
      const { error } = await db.rpc("bb_impostazione_salva", { p_chiave: "bb_recensioni_link", p_valore: inp.value });
      if (error) { avviso("Link non salvato: " + error.message); return; }
      avviso("Link salvato.", true); await caricaBbOspite();
    });
    cr.append(inp, sv); rec.append(cr);
    const lq = $("lista-bg-qr"); lq.replaceChildren();
    const ST = { valido: ["Da usare", "giallo"], usato: ["Consumato", "fatto"], annullato: ["Annullato", ""] };
    (vo.data || []).forEach((v) => {
      const [testo, colore] = ST[v.stato] || [v.stato, ""];
      const url = location.origin + "/ospite.html?c=" + encodeURIComponent(v.codice);
      const c = el("div", { class: "inv" });
      const t = el("span", { class: "f" }, ((v.struttura && v.struttura.nome) || "–") + " · camera " + v.camera + (v.servizio === "tavolo" ? " · al tavolo" : "")); t.append(el("span", { class: "tag " + colore }, testo));
      c.append(t, el("span", { class: "a" }, data(v.creato_il.slice(0, 10))));
      c.append(el("span", { class: "m", style: "grid-column:1/-1" }, v.scelta || "Menu a importo"));
      const az = el("div", { style: "grid-column:1/-1;display:flex;flex-wrap:wrap;gap:8px" });
      const cp = el("button", { class: "btn small", type: "button" }, "Copia il link"); cp.addEventListener("click", () => bbCopia(url, cp));
      az.append(el("a", { class: "btn small", href: url, target: "_blank", rel: "noopener" }, "Apri la pagina"), cp); c.append(az);
      lq.append(c);
    });
    if (!(vo.data || []).length) lq.append(el("p", { class: "muted" }, "Nessun buono ancora: appena un albergatore crea i QR compaiono qui."));
  }

