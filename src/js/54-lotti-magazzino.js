  // ── Lotti · Magazzino (FIFO) ──
  let mgArt = [], mgSaldi = [], mgTab = "giacenze", mgFiltro = "tutti", mgCarrello = [];
  const giorniDa = (d) => Math.floor((Date.now() - new Date(d + "T12:00:00").getTime()) / 86400000);
  async function caricaMagazzino() {
    avviso("");
    const [ar, ca, mo, saldi] = await Promise.all([
      tutteLePagine(() => db.from("magazzino_articoli").select("*").order("descrizione").order("soggetto_id").order("chiave").order("unita").order("nome_nostro_id")),
      db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id"),
      db.from("magazzino_movimenti").select("id,creato_il,tipo,quantita,unita,origine,operatore,riga:fatture_righe(descrizione)").order("creato_il", { ascending: false }).limit(60),
      tutteLePagine(() => db.from("magazzino_saldi_canonici").select("*").order("nome_nostro").order("nome_nostro_id").order("unita_saldo").order("formato")),
    ]);
    const errore = ar.error || ca.error || mo.error || saldi.error; if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    mgArt = ar.data || []; mgSaldi = saldi.data || []; mgCarrello = ca.data || [];
    $("mg-n").textContent = new Set(mgSaldi.map(x => x.nome_nostro_id)).size; $("mg-car").textContent = mgCarrello.length; $("mg-sc").textContent = mgArt.filter((x) => giorniDa(x.prima_data) > 30).length; $("mg-da").textContent = mgArt.filter((x) => !x.nome_nostro_id).length;
    disegnaMagazzino(); disegnaMgCarrello();
    const m = $("lista-mg-mov"); m.replaceChildren();
    (mo.data || []).forEach((x) => { const r = el("div", { class: "inv" + (x.tipo === "storno" ? " giallo" : "") }); r.append(el("span", { class: "f" }, (x.riga && x.riga.descrizione) || "–"), el("span", { class: "a" }, (x.tipo === "storno" ? "+" : "−") + Number(x.quantita) + " " + (x.unita || "")));
      r.append(el("span", { class: "m", style: "grid-column:1/-1" }, new Date(x.creato_il).toLocaleString("it-IT") + " · " + x.origine + " · " + (x.operatore || ""))); m.append(r); });
    if (!(mo.data || []).length) m.append(el("p", { class: "muted" }, "Nessun movimento ancora."));
  }
  function mostraTabMg(t) {
    mgTab = t; $("mg-tab").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.t === t));
    $("mg-giacenze").hidden = t !== "giacenze" && t !== "forniture"; $("mg-carrello").hidden = t !== "carrello"; $("mg-movimenti").hidden = t !== "movimenti";
    if (t === "giacenze" || t === "forniture") disegnaMagazzino();
  }
  $("mg-tab").addEventListener("click", (e) => { const b = e.target.closest("button"); if (b) mostraTabMg(b.dataset.t); });
  $("mg-filtro").addEventListener("click", (e) => { const b = e.target.closest("button"); if (!b) return; mgFiltro = b.dataset.f; $("mg-filtro").querySelectorAll("button").forEach((x) => x.classList.toggle("on", x === b)); disegnaMagazzino(); });
  function disegnaMgCarrello() {
    const c = $("mg-carrello"); c.replaceChildren();
    c.append(el("p", { class: "muted" }, "Qui vedi cosa hai messo nel carrello. L'ordine si conferma e si invia, diviso per fornitore, in Lotti › Ordini."));
    if (!mgCarrello.length) { c.append(el("p", { class: "muted" }, "Il carrello è vuoto.")); return; }
    mgCarrello.forEach((x) => { const r = el("div", { class: "inv" + (x.automatica ? " giallo" : "") }); const fd = el("span", { class: "f" }, x.descrizione); if (x.automatica) fd.append(el("span", { class: "tag giallo" }, "Sotto scorta: da confermare")); r.append(fd, el("span", { class: "a" }, prNum(x.quantita) + " " + (x.unita || ""))); c.append(r); });
    const v = el("button", { type: "button", class: "btn" }, "Vai a Ordini per inviare"); v.addEventListener("click", () => { const b = document.querySelector('#schede button[data-scheda="ordini"]'); if (b) b.click(); }); c.append(v);
  }
  function disegnaMagazzino() {
    const q = norm2(ricercaPulita($("mg-cerca")) || ""), l = $("lista-mg"); l.replaceChildren();
    const corrisponde = (x) => (!q || norm2(x.descrizione + " " + (x.fornitore || "") + " " + (x.nome_nostro || "")).includes(q)) && (mgFiltro === "tutti" || (mgFiltro === "scad" && giorniDa(x.prima_data) > 30) || (mgFiltro === "carrello" && Number(x.in_carrello) > 0));
    if (mgTab === "giacenze") {
      const perRiga = new Map();
      mgArt.forEach(art => lista(art.righe).forEach(id => perRiga.set(String(id),art)));
      const conFonti = mgSaldi.map(saldo => {
        const fonti = [...new Set(lista(saldo.righe).map(id => perRiga.get(String(id))).filter(Boolean))];
        return {saldo,fonti};
      }).filter(({saldo,fonti}) => (!q && mgFiltro === "tutti") || fonti.some(corrisponde) ||
        (mgFiltro === "tutti" && norm2(saldo.nome_nostro || "").includes(q)));
      if (!conFonti.length) {
        l.append(el("p", {class:"muted"}, mgSaldi.length ? "Nessun prodotto con questa scelta." : "Nessuna giacenza associata a un nome canonico."));
        return;
      }
      l.append(tabellaGC([
        {t:"Nome canonico",forte:true,v:({saldo}) => saldo.nome_nostro},
        {t:"Giacenza totale",n:true,v:({saldo}) => el("b",{},prNum(saldo.giacenza) + " " + (saldo.unita_saldo || "") + (saldo.formato ? " · formato da verificare" : ""))},
        {t:"Fornitori",n:true,v:({saldo}) => String(saldo.fornitori)},
        {t:"Lotti",n:true,v:({saldo}) => String(saldo.lotti)},
        {t:"Azioni",az:true,v:({saldo},apri) => el("div", {class:"row"},
          pulsanteGC("Vedi forniture",apri,"small sec"),
          pulsanteGC("Invia alla lavagna",() => apriLavagnaDaMagazzino(saldo),"small sec"))}
      ],conFonti.slice(0,80),{dettaglio:({fonti},det) => {
        det.replaceChildren();
        if (fonti.length) tabellaFornitureMagazzino(fonti,det);
        else det.append(el("p",{class:"muted"},"Ricarica il magazzino per aggiornare le forniture."));
      }}));
      if (conFonti.length>80) l.append(el("p",{class:"muted"},"Mostrati 80 saldi su " + conFonti.length + ". Restringi la ricerca."));
      return;
    }
    const vis = mgArt.filter(corrisponde);
    if (!vis.length) { l.append(el("p", { class: "muted" }, mgArt.length ? "Nessun articolo con questa scelta." : "Il magazzino è vuoto: nasce dalle fatture di fornitori «merce» dal 1° settembre 2026.")); return; }
    tabellaFornitureMagazzino(vis,l);
  }
  function tabellaFornitureMagazzino(vis,l) {
    l.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => { const t = el("span", {}, x.descrizione), vecchio = giorniDa(x.prima_data);
        if (vecchio > 30) t.append(el("span", { class: "tag giallo", title: "Il lotto più vecchio ha oltre 30 giorni" }, "lotto di " + vecchio + " giorni"));
        if (Number(x.in_carrello) > 0) t.append(etichettaGC("nel carrello: " + prNum(x.in_carrello), "info"));
        if (!x.nome_nostro) t.append(etichettaGC("senza nome nostro", "neutro"));
        return t; } },
      { t: "Fornitore", v: (x) => x.fornitore },
      { t: "Lotti", v: (x) => x.lotti + (x.lotti === 1 ? " lotto" : " lotti") + " dal " + data(x.prima_data) + " al " + data(x.ultima_data) },
      { t: "Ultimo prezzo", n: true, v: (x) => x.ultimo_prezzo ? euro(x.ultimo_prezzo) + (x.unita ? " / " + x.unita : "") : "" },
      { t: "Giacenza", n: true, v: (x) => el("b", {}, prNum(x.giacenza) + " " + (x.unita || "")) },
      { t: "Azioni", az: true, v: (x, apri) => pulsanteGC("Preleva / Ordina / Butta", apri, "small") },
    ], vis.slice(0, 80), { classe: (x) => giorniDa(x.prima_data) > 30 ? "giallo" : "", dettaglio: (x, det) => {
      det.replaceChildren();
      const qn = el("input", { type: "text", inputmode: "decimal", value: "1", "aria-label": "Quantità", style: "width:90px;min-height:40px" });
      const um = el("span", { class: "m" }, x.unita || "");
      const nota = el("select", { "aria-label": "A cosa serve" }); ["Produzione", "Bar", "Banco", "Altro"].forEach((o) => nota.append(el("option", { value: o }, "Per: " + o)));
      const prel = el("button", { type: "button", class: "btn small" }, "Preleva"), ord = el("button", { type: "button", class: "btn small sec" }, "Ordina"), butta = el("button", { type: "button", class: "btn small sec" }, "Butta");
      const letto = () => { const n = Number(qn.value.replace(",", ".")); if (!(n > 0)) { avviso("Scrivi una quantità maggiore di zero."); return null; } return n; };
      prel.addEventListener("click", async () => { const n = letto(); if (n === null) return; prel.disabled = true; const { data: j, error } = await db.rpc("magazzino_preleva", { p_righe: x.righe, p_quantita: n, p_nota: nota.value, p_chiave: crypto.randomUUID() }); prel.disabled = false;
        if (error) { avviso(error.message); return; } if (j.esito === "giacenza_insufficiente") { avviso("In magazzino ci sono solo " + prNum(j.disponibile) + " " + (x.unita || "") + "."); return; } avviso("Prelevati " + prNum(n) + " " + (x.unita || "") + " di " + x.descrizione + ".", true); await caricaMagazzino(); });
      ord.addEventListener("click", async () => { const n = letto(); if (n === null) return; ord.disabled = true; const { error } = await db.rpc("ordini_carrello_aggiungi", { p_soggetto: x.soggetto_id, p_chiave: x.chiave, p_descrizione: x.descrizione, p_unita: x.unita, p_quantita: n, p_prezzo: x.ultimo_prezzo, p_nota: null }); ord.disabled = false;
        if (error) { avviso(error.message); return; } avviso("Nel carrello: " + prNum(n) + " " + (x.unita || "") + " di " + x.descrizione + ". La giacenza non cambia.", true); await caricaMagazzino(); });
      butta.addEventListener("click", () => { const b = document.querySelector('#schede button[data-scheda="smaltimenti"]'); if (b) { b.click(); setTimeout(() => { $("sm-cerca").value = x.descrizione.split(" ").slice(0, 2).join(" "); cercaLottiSmaltimento(); }, 300); } });
      det.append(el("div", { class: "row", style: "align-items:center;margin-top:6px;gap:8px" }, qn, um, nota), el("div", { class: "row", style: "margin-top:6px;gap:8px" }, prel, ord, butta));
      det.append(el("p", { class: "muted", style: "margin:.4rem 0 0;font-size:.82rem" }, "Preleva: esce ora · Ordina: va nel carrello, la giacenza non cambia · Butta: spreco con motivo."));
    } }));
    if (vis.length > 80) l.append(el("p", { class: "muted" }, "Mostrati 80 su " + vis.length + ": restringi la ricerca."));
  }
  $("mg-cerca").addEventListener("input", () => { clearTimeout(mgTimer); mgTimer = setTimeout(disegnaMagazzino, 250); });
  let mgTimer = null;

