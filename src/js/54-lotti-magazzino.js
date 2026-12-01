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
    if (mgTab === "giacenze" || mgTab === "forniture") disegnaMagazzino();
    disegnaMgCarrello();
    const m = $("lista-mg-mov"); m.replaceChildren();
    (mo.data || []).forEach((x) => { const r = el("div", { class: "inv" + (x.tipo === "storno" ? " giallo" : "") }); r.append(el("span", { class: "f" }, (x.riga && x.riga.descrizione) || "–"), el("span", { class: "a" }, (x.tipo === "storno" ? "+" : "−") + Number(x.quantita) + " " + (x.unita || "")));
      r.append(el("span", { class: "m", style: "grid-column:1/-1" }, new Date(x.creato_il).toLocaleString("it-IT") + " · " + x.origine + " · " + (x.operatore || ""))); m.append(r); });
    if (!(mo.data || []).length) m.append(el("p", { class: "muted" }, "Nessun movimento ancora."));
  }
  function mostraTabMg(t) {
    mgTab = t; $("mg-tab").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.t === t));
    $("mg-giacenze").hidden = t !== "giacenze" && t !== "forniture"; $("mg-carrello").hidden = t !== "carrello"; $("mg-movimenti").hidden = t !== "movimenti";
    $("mg-conta").hidden = t !== "conta";
    if (t === "giacenze" || t === "forniture") disegnaMagazzino();
    if (t === "conta") caricaNomiContaMagazzino();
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
          pulsanteGC("Invia alla lavagna",() => apriLavagnaDaMagazzino(saldo),"small sec"),
          pulsanteGC("Conta fisica",() => apriContaMagazzino({ id: saldo.nome_nostro_id, nome: saldo.nome_nostro }),"small sec"))}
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
      det.append(pulsanteGC("Conta fisica", () => apriContaMagazzino({ nome:x.descrizione, righe:lista(x.righe) }), "small sec"));
      det.append(el("p", { class: "muted", style: "margin:.4rem 0 0;font-size:.82rem" }, "Preleva: esce ora · Ordina: va nel carrello, la giacenza non cambia · Butta: spreco con motivo."));
    } }));
    if (vis.length > 80) l.append(el("p", { class: "muted" }, "Mostrati 80 su " + vis.length + ": restringi la ricerca."));
  }
  $("mg-cerca").addEventListener("input", () => { clearTimeout(mgTimer); mgTimer = setTimeout(disegnaMagazzino, 250); });
  let mgTimer = null;


  // Conta fisica: si conferma l'unità riportata sul lotto e si conserva la differenza nei movimenti.
  let mgNomiConta = null, mgSelezioneConta = null;
  const mgTentativiConta = new Map();
  const mgNumConta = new Intl.NumberFormat("it-IT", { maximumFractionDigits: 5 });

  async function caricaNomiContaMagazzino() {
    if (mgNomiConta === null) {
      const r = await tutteLePagine(() => db.from("nomi_nostri").select("id,nome").order("nome").order("id"));
      if (r.error) { avviso("Ricerca dei prodotti non riuscita: " + r.error.message); return; }
      mgNomiConta = r.data || [];
    }
    disegnaRicercaContaMagazzino();
  }

  function disegnaRicercaContaMagazzino() {
    const box = $("mg-conta-risultati"); box.replaceChildren();
    const testo = norm2(ricercaPulita($("mg-conta-cerca")));
    if (testo.length < 2 || !mgNomiConta) return;
    if (mgSelezioneConta && norm2(mgSelezioneConta.nome) === testo) return;
    const nomi = mgNomiConta.filter(n => norm2(n.nome).includes(testo));
    if (!nomi.length) {
      box.append(el("p", {class:"muted"}, "Nessun prodotto trovato. Puoi contare una fornitura dal suo dettaglio."));
      return;
    }
    const azioni = el("div", {class:"row"});
    nomi.slice(0,15).forEach(n => azioni.append(pulsanteGC(n.nome, () => apriContaMagazzino(n), "small sec")));
    box.append(azioni);
    if (nomi.length > 15) box.append(el("p", {class:"muted"}, "Aggiungi qualche lettera per restringere la ricerca."));
  }

  $("mg-conta-cerca").addEventListener("input", () => {
    mgSelezioneConta = null; $("mg-conta-lotti").replaceChildren();
    disegnaRicercaContaMagazzino();
  });

  function apriContaMagazzino(prodotto) {
    mgSelezioneConta = prodotto;
    $("mg-conta-cerca").value = prodotto.nome;
    mostraTabMg("conta");
    caricaLottiContaMagazzino(prodotto);
  }

  async function caricaLottiContaMagazzino(prodotto) {
    const box = $("mg-conta-lotti");
    box.replaceChildren(el("p", {class:"muted"}, "Caricamento dei lotti…"));
    const lotti = await tutteLePagine(() => {
      const q = db.from("magazzino_lotti")
        .select("riga_id,descrizione,fornitore,numero,data_fattura,lotto_fornitore,unita,giacenza")
        .order("data_fattura", { ascending:false }).order("riga_id", { ascending:false });
      return prodotto.id ? q.eq("nome_nostro_id", prodotto.id) : q.in("riga_id", prodotto.righe);
    });
    if (mgSelezioneConta !== prodotto) return;
    if (lotti.error) { box.textContent = lotti.error.message; return; }
    const righe = lotti.data || [];
    box.replaceChildren();
    if (!righe.length) {
      box.append(el("p", {class:"muted"}, "Per questo prodotto non risultano lotti da contare."));
      return;
    }
    box.append(el("p", {class:"muted"}, "Scegli il lotto che hai contato e inserisci la quantità presente nell’unità indicata."));
    box.append(tabellaGC([
      { t:"Lotto", forte:true, v:x => x.lotto_fornitore || "Fattura " + x.numero },
      { t:"Prodotto e fornitore", v:x => x.descrizione + " · " + x.fornitore },
      { t:"Fattura", v:x => x.numero + " del " + data(x.data_fattura) },
      { t:"Giacenza", n:true, v:x => mgNumConta.format(Number(x.giacenza)) + " " + (x.unita || "") },
      { t:"Azione", az:true, v:(x, apri) => x.unita ? pulsanteGC("Conta lotto", apri, "small") : "Unità da verificare" },
    ],righe,{ dettaglio: (x, det) => disegnaContaLotto(x,det,prodotto) }));
  }

  function disegnaContaLotto(x,det,prodotto) {
    const form = el("form",{class:"lavoro-campi"});
    const qta = el("input",{type:"text",inputmode:"decimal",required:true,autocomplete:"off"});
    const nota = el("input",{type:"text",maxlength:"200",autocomplete:"off"});
    const b = el("button",{type:"submit",class:"btn"},"Conferma quantità contata");
    const esito = el("p",{role:"status",class:"lavoro-intero"});
    form.append(el("label",{},"Quantità contata ("+x.unita+")",qta),el("label",{},"Nota facoltativa",nota),b,esito);
    const ultima = el("p",{class:"muted"});
    det.replaceChildren(ultima,form);
    db.from("magazzino_conteggi").select("contata,unita,contato_il")
      .eq("riga_id",x.riga_id).order("contato_il",{ascending:false}).limit(1).maybeSingle().then(r => {
        if (!r.error && r.data && ultima.isConnected) {
          ultima.textContent="Ultima conta: "+mgNumConta.format(Number(r.data.contata))+" "+r.data.unita+
            " · "+new Date(r.data.contato_il).toLocaleString("it-IT");
        }
      });
    form.addEventListener("submit",async e => {
      e.preventDefault();
      if (b.disabled) return;
      const valore = qta.value.trim().replace(",",".");
      if (!/^\d{1,11}(?:\.\d{1,5})?$/.test(valore)) {
        esito.textContent="Inserisci la quantità contata, anche zero."; qta.focus(); return;
      }
      const contata = Number(valore);
      const testo = nota.value.trim();
      const comando = JSON.stringify([x.riga_id,x.giacenza,contata,testo]);
      if (!mgTentativiConta.has(comando)) mgTentativiConta.set(comando,crypto.randomUUID());
      const chiave = mgTentativiConta.get(comando);
      let registrata = false;
      b.disabled=qta.disabled=nota.disabled=true; esito.textContent="";
      try {
        const { data:j,error } = await db.rpc("magazzino_conta_fisica",{
          p_riga:x.riga_id,p_attesa:x.giacenza,p_contata:contata,p_nota:testo,p_chiave:chiave
        });
        if (error) { esito.textContent=error.message; return; }
        if (j.esito==="giacenza_cambiata") {
          mgTentativiConta.delete(comando);
          await caricaLottiContaMagazzino(prodotto);
          avviso("La giacenza del lotto è cambiata. Controlla il saldo aggiornato prima di confermare.");
          return;
        }
        if (j.esito!=="ok") {
          const messaggi={pezzi_interi:"Per questo lotto inserisci un numero intero di pezzi.",
            rettifica_non_rappresentabile:"La differenza supera la precisione dei movimenti. Verifica la quantità del lotto.",
            lotto_non_disponibile:"Il lotto non è più disponibile per la conta."};
          esito.textContent=messaggi[j.esito] || "Controlla la quantità e il lotto.";
          return;
        }
        mgTentativiConta.delete(comando);
        registrata = true;
        const differenza=Number(j.differenza);
        const risultato="Conta registrata: "+mgNumConta.format(Number(j.giacenza))+" "+x.unita+
          (differenza ? " ("+(differenza>0?"+":"")+mgNumConta.format(differenza)+" "+x.unita+")" : ".");
        esito.textContent=risultato;
        await caricaMagazzino();
        if (mgSelezioneConta===prodotto) await caricaLottiContaMagazzino(prodotto);
        avviso(risultato,true);
      } catch {
        if (registrata) avviso("Conta registrata. Ricarica la pagina per aggiornare il saldo.",true);
        else esito.textContent="Collegamento interrotto. Riprova con la stessa quantità.";
      } finally { b.disabled=qta.disabled=nota.disabled=false; }
    });
  }
