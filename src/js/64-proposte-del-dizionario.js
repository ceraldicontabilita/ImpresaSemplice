  // ── Proposte del dizionario (vista dizionario_proposte): conferma a gruppi, mai in automatico per i casi dubbi ──
  let proposte = [];
  async function caricaProposte() {
    const { data: d, error } = await tutteLePagine(() => db.from("dizionario_proposte").select("*").order("articolo_id"));
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    proposte = d || []; disegnaProposte();
  }
  function disegnaProposte() {
    const q = norm2(ricercaPulita($("as-cerca-pr")) || ""); const l = $("as-lista-pr"); l.replaceChildren();
    const gruppi = new Map();
    proposte.filter((x) => !q || norm2(x.nome_proposto + " " + x.descrizione).includes(q)).forEach((x) => { if (!gruppi.has(x.nome_proposto)) gruppi.set(x.nome_proposto, []); gruppi.get(x.nome_proposto).push(x); });
    if (!gruppi.size) { l.append(el("p", { class: "muted" }, proposte.length ? "Nessuna proposta con questa ricerca." : "Nessuna proposta: tutto ciò che si poteva proporre è già associato.")); return; }
    l.append(el("p", { class: "muted" }, proposte.length + " articoli in " + gruppi.size + " nomi."));
    [...gruppi.entries()].sort((a, b) => b[1].length - a[1].length).slice(0, 60).forEach(([nome, righe]) => {
      const box = el("details", { class: "card", style: "margin:.4rem 0" }); box.append(el("summary", {}, el("b", {}, nome), righe.some((x) => x.derivata) ? el("span", { class: "tag info" }, "nome composto") : "", " · " + righe.length + (righe.length === 1 ? " articolo" : " articoli")));
      const caselle = righe.map((x) => { const c = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:8px" }); c.dataset.id = x.articolo_id; box.append(el("label", { style: "display:flex;align-items:flex-start;padding:4px 0" }, c, el("span", {}, x.descrizione, el("span", { class: "muted" }, " · " + (x.righe || 0) + " righe" + (x.ultima_data ? " · ultimo " + data(x.ultima_data) : ""))))); return [c, x]; });
      const inizia = el("button", { type: "button", class: "small sec" }, "Seleziona quelli che iniziano col nome");
      inizia.addEventListener("click", () => { const k = norm2(nome).slice(0, 5); caselle.forEach(([c, x]) => { c.checked = norm2(x.descrizione).startsWith(k); }); });
      const tutti = el("button", { type: "button", class: "small sec" }, "Togli tutte"); tutti.addEventListener("click", () => caselle.forEach(([c]) => { c.checked = false; }));
      const ok = el("button", { type: "button", class: "small" }, "Conferma i selezionati come «" + nome + "»");
      ok.addEventListener("click", async () => {
        const ids = caselle.filter(([c]) => c.checked).map(([, x]) => x.articolo_id); if (!ids.length) { avviso("Spunta almeno un articolo."); return; }
        const no = caselle.filter(([c]) => !c.checked).map(([, x]) => x.articolo_id);
        ok.disabled = true; const { data: n, error: er } = await db.rpc("dizionario_conferma", { p_nome: nome, p_articoli: ids, p_rifiutati: no }); ok.disabled = false;
        if (er) { avviso(er.message); return; } avviso(n + " articoli associati a «" + nome + "»" + (no.length ? "; " + no.length + " tolti dalla spunta ti vengono riproposti con un altro nome." : "."), true); await Promise.all([caricaProposte(), contaProdottiDaDecidere()]);
      });
      box.append(el("div", { class: "row", style: "margin-top:6px" }, inizia, tutti, ok)); l.append(box);
    });
    if (gruppi.size > 60) l.append(el("p", { class: "muted" }, "Mostrati i 60 nomi con più articoli: restringi la ricerca per vedere gli altri."));
  }
  $("as-cerca-pr").addEventListener("input", () => { clearTimeout(prTimer); prTimer = setTimeout(disegnaProposte, 300); });
  let prTimer = null;
