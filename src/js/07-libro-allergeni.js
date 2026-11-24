  // ── Libro allergeni: consultazione di ingredienti, allergeni e tracce (sola lettura; si conferma in Menu › Prodotti) ──
  let alProd = [], alAll = [], alIngr = new Map();
  async function caricaAllergeni() {
    avviso("");
    const [pr, al, ing] = await Promise.all([
      tutteLePagine(() => db.from("menu_prodotti_elenco").select("id,codice,nome,categoria,origine,ricetta_id,ricetta_nome,allergeni,allergeni_confermati,allergeni_fonte,tracce,allergeni_proposti").order("nome").order("id")),
      db.from("allergeni").select("codice,nome,ordine").order("ordine"),
      tutteLePagine(() => db.from("ricette_ingredienti").select("ricetta_id,testo,quantita,unita,ordine").order("ordine").order("id")),
    ]);
    const errore = pr.error || al.error || ing.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    alProd = pr.data || []; alAll = al.data || []; alIngr = new Map();
    (ing.data || []).forEach((x) => alIngr.set(x.ricetta_id, [...(alIngr.get(x.ricetta_id) || []), x]));
    const sel = $("al-con"); const prima = sel.value; sel.replaceChildren(el("option", { value: "" }, "Qualsiasi allergene"));
    alAll.forEach((a) => sel.append(el("option", { value: a.codice }, "Contiene: " + a.nome))); sel.value = prima;
    disegnaAllergeni();
  }
  const statoAllergeni = (x) => x.allergeni_confermati && x.allergeni !== null ? "confermati" : ((x.allergeni_proposti || []).length ? "proposti" : "mancanti");
  function disegnaAllergeni() {
    const q = norm2(ricercaPulita($("al-cerca"))), st = $("al-stato").value, con = $("al-con").value, vista = $("al-vista").value;
    const nome = (c) => (alAll.find((a) => a.codice === c) || { nome: c }).nome;
    const cont = { confermati: 0, proposti: 0, mancanti: 0 }; alProd.forEach((x) => cont[statoAllergeni(x)]++);
    $("al-n").textContent = alProd.length; $("al-ok").textContent = cont.confermati; $("al-pr").textContent = cont.proposti; $("al-ma").textContent = cont.mancanti;
    const vis = alProd.filter((x) => {
      const s = statoAllergeni(x);
      if (st !== "tutti" && st !== s) return false;
      if (con && !((x.allergeni || []).includes(con) || (s === "proposti" && lista(x.allergeni_proposti).includes(con)))) return false;
      if (!q) return true;
      return norm2(x.nome).includes(q) || (alIngr.get(x.ricetta_id) || []).some((i) => norm2(i.testo).includes(q));
    });
    const l = $("al-lista"); l.replaceChildren();
    if (!vis.length) { l.append(el("p", { class: "muted" }, alProd.length ? "Nessun prodotto con questa scelta." : "Nessun prodotto nel Menu: si creano in Menu › Prodotti.")); return; }
    if (vista === "tabella") {
      const w = el("div", { class: "tw ced-tw" }); const t = el("table", { class: "al" });
      const h = el("tr"); h.append(el("th", {}, "Prodotto")); alAll.forEach((a) => h.append(el("th", { title: a.nome }, a.nome.replace("Cereali con ", "").replace("Frutta a ", "").slice(0, 10)))); h.append(el("th", {}, "Stato")); t.append(h);
      vis.forEach((x) => {
        const s = statoAllergeni(x); const r = el("tr"); r.append(el("td", {}, x.nome));
        alAll.forEach((a) => {
          const pres = lista(x.allergeni).includes(a.codice), prop = s === "proposti" && lista(x.allergeni_proposti).includes(a.codice), tr = lista(x.tracce).includes(a.codice);
          r.append(el("td", { title: a.nome }, s === "confermati" ? (pres ? "●" : tr ? "○" : "–") : prop ? "◐" : "?"));
        });
        r.append(el("td", {}, { confermati: "Confermato", proposti: "Da confermare", mancanti: "Mancante" }[s])); t.append(r);
      });
      w.append(t); l.append(w, el("p", { class: "muted" }, "● presente (confermato) · ○ possibili tracce (confermate) · – assente (confermato) · ◐ proposto dagli ingredienti, da confermare · ? dato mancante")); return;
    }
    vis.forEach((x) => {
      const s = statoAllergeni(x);
      const d = el("details", { class: "inv" + (s === "mancanti" ? " giallo" : ""), style: "display:block" });
      const t = el("summary", {}, x.nome + (x.categoria ? " · " + x.categoria : "") + " ");
      t.append(el("span", { class: "tag " + (s === "confermati" ? "info" : "giallo") }, { confermati: "Confermato", proposti: "Da confermare", mancanti: "Dato mancante" }[s])); d.append(t);
      const box = el("div", { style: "padding:6px 0" });
      if (s === "confermati") {
        if (lista(x.allergeni).length) lista(x.allergeni).forEach((c) => box.append(el("span", { class: "al-chip" }, nome(c)))); else box.append(el("span", { class: "m" }, "Nessun allergene (confermato)."));
      } else if (s === "proposti") { (x.allergeni_proposti || []).forEach((c) => box.append(el("span", { class: "al-chip prop" }, nome(c)))); box.append(el("div", { class: "m" }, "Proposti dagli ingredienti: non ancora confermati dal titolare.")); }
      else box.append(el("div", { class: "m" }, "Allergeni non compilati: un dato mancante non vuol dire «nessun allergene»."));
      if (x.tracce === null || x.tracce === undefined) box.append(el("div", { class: "m" }, "Tracce: non dichiarate."));
      else if (!lista(x.tracce).length) box.append(el("div", { class: "m" }, "Tracce: nessuna dichiarata."));
      else { box.append(el("span", { class: "m" }, "Possibili tracce: ")); lista(x.tracce).forEach((c) => box.append(el("span", { class: "al-chip trac" }, nome(c)))); }
      d.append(box);
      const ing = alIngr.get(x.ricetta_id) || [];
      d.append(el("div", { class: "m", style: "padding:2px 0" }, ing.length ? "Ingredienti: " + ing.map((i) => i.testo).join(", ") + "." : (x.origine === "ricetta" ? "Ricetta senza ingredienti scritti." : "Prodotto non prodotto da noi: ingredienti dalla scheda del fornitore (non ancora collegata).")));
      if (x.allergeni_fonte) d.append(el("div", { class: "m" }, "Fonte: " + x.allergeni_fonte));
      const b = el("button", { type: "button", class: "btn small sec", style: "margin-top:6px" }, "Apri in Prodotti per confermare");
      b.addEventListener("click", () => { location.hash = "#/s18/prodotti"; }); d.append(b);
      l.append(d);
    });
  }
  ["al-cerca"].forEach((id) => $(id).addEventListener("input", disegnaAllergeni)); ["al-stato", "al-con", "al-vista"].forEach((id) => $(id).addEventListener("change", disegnaAllergeni));
  $("al-stampa").addEventListener("click", () => {
    const aperti = [...document.querySelectorAll("#al-lista details")]; aperti.forEach((d) => { d.dataset.era = d.open ? "1" : ""; d.open = true; });
    document.body.classList.add("stampa-libro");
    const fine = () => { document.body.classList.remove("stampa-libro"); aperti.forEach((d) => { d.open = d.dataset.era === "1"; }); window.removeEventListener("afterprint", fine); };
    window.addEventListener("afterprint", fine); window.print();
  });

