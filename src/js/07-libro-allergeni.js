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
  async function preparaStampaLibro(pubblico) {
    const [menu, comp, qromo] = await Promise.all([
      tutteLePagine(() => db.from("menu_prodotti_elenco").select("*").order("nome").order("id")),
      tutteLePagine(() => db.from("prodotti").select("id,ingredienti_libro,aggiornato_il").order("id")),
      leggiImportatiQromo()
    ]);
    if (menu.error || comp.error) throw Error((menu.error || comp.error).message);
    const testi = new Map(comp.data.map(x => [x.id,x]));
    const inclusi = menu.data.filter(x => x.visibilita !== "nascosto" && nelCatalogoMenu(x,qromo));
    if (!inclusi.length || !alAll.length) throw Error("Assortimento o legenda allergeni non disponibili.");
    const schede = inclusi.map(x => {
      const c = testi.get(x.id), manca = [];
      if (!c || c.aggiornato_il !== x.aggiornato_il) throw Error("Una scheda è cambiata. Ripeti il controllo.");
      if (!c.ingredienti_libro?.trim()) manca.push("composizione per il pubblico");
      if (!x.allergeni_confermati || !Array.isArray(x.allergeni)) manca.push("conferma allergeni");
      if (!x.allergeni_fonte?.trim()) manca.push("fonte");
      if (!Array.isArray(x.tracce)) manca.push("dichiarazione delle tracce");
      return {x, ingredienti:c.ingredienti_libro, manca};
    });
    const listaLibro = $("al-lista"), incomplete = schede.filter(s => s.manca.length);
    listaLibro.replaceChildren();
    if (pubblico && incomplete.length) {
      listaLibro.append(el("h3", {}, "Libro da esporre · "+incomplete.length+" schede da completare"));
      for (const {x,manca} of incomplete) {
        const apri = el("button",{type:"button",class:"small sec"},"Apri scheda");
        apri.onclick=async()=>{try{await caricaCategorie();importatiQromo=qromo;apriProdotto(x);}catch(e){avviso(e.message);}};
        listaLibro.append(el("div",{class:"card"},el("strong",{},x.nome),el("p",{},manca.join(", ")),apri));
      }
      return;
    }
    const nomi = codici => codici.map(c => alAll.find(a=>a.codice===c)?.nome || c).join(", ");
    listaLibro.append(el("h2",{},pubblico?"Ceraldi Caffè · Libro ingredienti e allergeni":"Bozza interna · Ingredienti e allergeni"));
    for (const {x,ingredienti,manca} of schede) {
      const voce=el("section",{class:"card"},el("h3",{},x.nome));
      if (manca.length) voce.append(el("p",{},"Da completare: "+manca.join(", ")));
      if (ingredienti) voce.append(el("p",{},"Ingredienti: "+ingredienti));
      if (x.allergeni_confermati && Array.isArray(x.allergeni)) voce.append(el("p",{},"Allergeni: "+(nomi(x.allergeni)||"nessuno dichiarato")));
      if (Array.isArray(x.tracce)) voce.append(el("p",{},"Possibili tracce: "+(nomi(x.tracce)||"nessuna dichiarata")));
      listaLibro.append(voce);
    }
    document.body.classList.add("stampa-libro");
    window.addEventListener("afterprint",()=>{document.body.classList.remove("stampa-libro");disegnaAllergeni();},{once:true});
    window.print();
  }
  for(const [id,pubblico] of [["al-stampa",false],["al-esponi",true]]) {
    $(id).addEventListener("click",async()=>{
      $("al-stampa").disabled=$("al-esponi").disabled=true;
      try{await preparaStampaLibro(pubblico);}catch(e){avviso("Stampa interrotta: "+e.message);}
      finally{$("al-stampa").disabled=$("al-esponi").disabled=false;}
    });
  }
