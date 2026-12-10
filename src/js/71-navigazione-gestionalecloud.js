  // ── Navigazione GestionaleCloud: barra in alto con le 5 aree, menu laterale con le schede, barra in basso su telefono ──
  const AREE = [
    { id: "erp", nome: "ERP", sezioni: ["s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10"] },
    { id: "hr", nome: "HR", sezioni: ["s11", "s12", "s13", "s22"] },
    { id: "lotti", nome: "Lotti", sezioni: ["s14", "s15", "s16", "s17"] },
    { id: "menu", nome: "Menu", sezioni: ["s18"] },
    { id: "bb", nome: "B&B", sezioni: ["s19", "s20", "s21"] } ];
  // Menu dell'area ERP per lavoro da fare (tappa 3, 23/11/2026). Ogni voce è «sezione/scheda»: cambia solo dove si vede nel menu, non l'indirizzo.
  const MENU_ERP = [
    { nome: "Oggi", voci: ["s1/cose-da-guardare", "s1/dashboard", "s1/alert", "s1/inserisci", "s1/importa"] },
    { nome: "Fatture e fornitori", voci: ["s2/fatture", "s2/estere", "s2/emesse", "s2/righeacquisti", "s2/corrispettivi", "s2/fornitori", "s2/listini"] },
    { nome: "Cassa e banca", voci: ["s3/registrazioni", "s3/verificapn", "s3/conti", "s3/collegare", "s3/riconc", "s3/cassa", "s3/partita-doppia", "s3/coerenza", "s3/assegni", "s3/pagare", "s3/previsione", "s3/cartepers", "s3/riconc-stipendi", "s3/riconc-documenti", "s3/bonifici", "s3/distinta-bonifici", "s3/paypal", "s3/regole-banca"] },
    { nome: "Tributi e fisco", voci: ["s5/tributi", "s5/avvisi", "s5/pagopa", "s6/f24", "s6/770", "s6/iva", "s6/inps", "s6/ritenute", "s6/calendario", "s3/pacchetto"] },
    { nome: "Contabilità", voci: ["s4/bilancio", "s4/piano-dei-conti", "s4/finanziaria", "s4/controllomese", "s4/dividendi", "s4/analitiche", "s4/beni"] },
    { nome: "Documenti e posta", voci: ["s2/archivio", "s2/atti", "s2/protocollo", "s2/posta", "s2/posta-parole", "s3/estratti-tutti"] },
    { nome: "Noleggi e veicoli", voci: ["s8/fascicoli-noleggio", "s8/auto-e-conducenti", "s8/verbali-dei-noleggi"] },
    { nome: "Controlli e assistenza", voci: ["s9/controlli-e-consulente"] },
    { nome: "Impostazioni", voci: ["s10/utenti", "s10/collegamenti", "s10/sistema", "s10/fonti-dati", "s10/mittenti"] } ];
  const MENU_LOTTI = [
    { nome: "Produzione", voci: ["s14/produzione", "s14/cassa-pasticceria", "s14/banco", "s14/ricette", "s15/archivio", "s15/etichette", "s17/home-reparti"] },
    { nome: "Magazzino e ordini", voci: ["s14/magazzino", "s14/ricezione", "s14/lavagna", "s14/ordini"] },
    { nome: "HACCP e allergeni", voci: ["s15/haccp", "s15/allergeni", "s15/smaltimenti", "s16/impostazioni-haccp"] },
    { nome: "Fornitori e scorte", voci: ["s14/associa", "s14/costiacq", "s14/cataloghi", "s14/scorte"] },
  ];
  const areaDi = (zid) => AREE.find((x) => x.sezioni.includes(zid)) || AREE[0];
  const inizioArea = (x) => ({ erp: "s1/cose-da-guardare", lotti: "s14/produzione" }[x.id] || x.sezioni[0]);
  // le schede costruite; se una sezione non ne ha ancora, quelle segnaposto
  const schedeVisibili = (z) => { if (z.tutte) return z.schede; const c = z.schede.filter((x) => x.pannello); return c.length ? c : z.schede; };
  function chiudiMenu() { $("menu-velo").hidden = true; $("menu-lat").classList.remove("aperto"); }
  function apriMenu() { $("menu-velo").hidden = false; $("menu-lat").classList.add("aperto"); }
  function vaiNav(h) { chiudiMenu(); if ($("v-elenco").hidden) mostra("v-elenco"); vaiA(h); }
  function disegnaNavigazione(z, s) {
    const area = areaDi(z.id);
    $("prezzi-fab").hidden = area.id === "hr" || area.id === "lotti";
    const tl = $("toplinks"); tl.replaceChildren();
    AREE.forEach((x) => {
      const l = el("a", { href: "#/" + inizioArea(x) }, x.nome);
      if (x === area) { l.className = "active"; l.setAttribute("aria-current", "page"); }
      l.addEventListener("click", (ev) => { ev.preventDefault(); vaiNav(inizioArea(x)); });
      tl.append(l);
    });
    const m = $("menu-lat"); m.replaceChildren();
    const chiudi = el("button", { type: "button", class: "sec small" }, "Chiudi");
    chiudi.addEventListener("click", chiudiMenu);
    m.append(el("div", { class: "menu-tit" }, el("b", {}, area.nome), chiudi));
    const capoGruppo = new Set();
    const voce = (zz, ss) => {
      if (ss.gruppo) { if (capoGruppo.has(ss.gruppo)) return; capoGruppo.add(ss.gruppo); }   // una sola voce per gruppo (Assegni, Carnet, Registro)
      // una scheda nascosta (è una scheda interna di un'altra pagina) accende la voce che ha lo stesso pannello
      const attiva = zz.id === z.id && (ss.id === s.id || (ss.gruppo && ss.gruppo === s.gruppo) || (s.nascosta && ss.pannello === s.pannello));
      const a = el("a", { href: "#/" + zz.id + "/" + ss.id }, el("i", { class: "tiny-dot" }), ss.nome);
      if (attiva) { a.className = "active"; a.setAttribute("aria-current", "page"); }
      a.addEventListener("click", (ev) => { ev.preventDefault(); vaiNav(zz.id + "/" + ss.id); });
      return a;
    };
    const gruppi = [];
    const aggiungiGruppo = (nome, schede) => {
      const voci = schede.map(([zz, ss]) => voce(zz, ss)).filter(Boolean);
      if (!voci.length) return;
      const attivo = voci.some((a) => a.classList.contains("active"));
      const gruppo = el("details", { class: "nav-sezione" },
        el("summary", {}, nome), el("div", { class: "nav-voci" }, voci));
      if (attivo) gruppo.open = true;
      gruppi.push(gruppo);
      m.append(gruppo);
    };
    const struttura = area.id === "erp" ? MENU_ERP : area.id === "lotti" ? MENU_LOTTI : null;
    if (struttura) {
      // I gruppi cambiano il menu laterale senza cambiare gli indirizzi delle pagine.
      const usate = new Set(), cerca = (k) => { const [zid, sid] = k.split("/"), zz = SEZIONI.find((x) => x.id === zid), ss = zz && zz.schede.find((x) => x.id === sid && x.pannello); return zz && ss ? [zz, ss] : null; };
      struttura.forEach((g) => {
        const voci = g.voci.map(cerca).filter(Boolean);
        voci.forEach(([zz, ss]) => usate.add(zz.id + "/" + ss.id));
        aggiungiGruppo(g.nome, voci);
      });
      // rete di sicurezza: una pagina nuova non elencata sopra non sparisce dal menu
      const altre = []; area.sezioni.forEach((zid) => { const zz = SEZIONI.find((x) => x.id === zid); if (zz) zz.schede.forEach((ss) => { if (ss.pannello && !ss.nascosta && !usate.has(zz.id + "/" + ss.id) && !(ss.gruppo && capoGruppo.has(ss.gruppo))) altre.push([zz, ss]); }); });
      aggiungiGruppo("Altre pagine", altre);
    } else {
      area.sezioni.forEach((zid) => {
        const zz = SEZIONI.find((x) => x.id === zid); if (!zz) return;
        aggiungiGruppo(zz.nome, schedeVisibili(zz).filter((ss) => !ss.nascosta).map((ss) => [zz, ss]));
      });
    }
    if (!gruppi.some((gruppo) => gruppo.open) && gruppi[0]) gruppi[0].open = true;
    const att = m.querySelector("a.active");
    m.scrollTop = att ? Math.max(0, att.offsetTop - 140) : 0;
    $("bb-area-nome").textContent = area.nome;
  }
  $("b-menu").addEventListener("click", apriMenu);
  $("menu-velo").addEventListener("click", chiudiMenu);
  document.addEventListener("keydown", (e) => { if (e.key === "Escape" && $("menu-lat").classList.contains("aperto")) chiudiMenu(); });
  $("brand-casa").addEventListener("click", (ev) => { ev.preventDefault(); vaiNav("s1/cose-da-guardare"); });
  $("bb-casa").addEventListener("click", (ev) => { ev.preventDefault(); vaiNav("s1/cose-da-guardare"); });
  $("bb-area").addEventListener("click", (ev) => { ev.preventDefault(); vaiNav(inizioArea(areaDi(sezioneAperta || "s1"))); });
  $("bb-menu").addEventListener("click", (ev) => { ev.preventDefault(); apriMenu(); });
  $("bb-prezzi").addEventListener("click", (ev) => { ev.preventDefault(); $("prezzi-fab").click(); });
  $("b-indietro").addEventListener("click", () => {
    if ($("v-elenco").hidden) { mostra("v-elenco"); return; }
    const prec = pila.length > 1 ? pila[pila.length - 2] : null;
    if (!prec) { sezione(SEZIONI[0].id); return; }
    pila.length -= 2; location.hash = "#/" + prec;
  });

  // Le 21 sezioni in un unico elenco a tendina, numerate come nella guida: meno confusione che 21 bottoni.
  function disegnaSezioni() {
    const n = $("sezioni"); n.replaceChildren();
    const sel = el("select", { id: "sezione-scelta", "aria-label": "Sezione del gestionale", style: "width:100%;font-size:1.05rem;padding:.6rem .8rem;border-radius:10px" });
    SEZIONI.forEach((z, i) => {
      const o = el("option", { value: z.id }, (i + 1) + ". " + z.nome);
      if (z.id === sezioneAperta) o.selected = true;
      sel.append(o);
    });
    sel.addEventListener("change", () => sezione(sel.value));
    n.append(sel);
  }

  // Indirizzo di ogni scheda: https://…/#/<sezione>/<scheda> (per esempio #/s14/magazzino). Si può copiare e incollare.
  // Pagine unite o spostate (tappa 3, 23/11/2026): i vecchi indirizzi continuano a funzionare.
  const INDIRIZZI_VECCHI = { "s1/stanze": "s1/cose-da-guardare", "s1/dafare": "s1/cose-da-guardare", "s9/cose-da-guardare": "s1/cose-da-guardare", "s3/pagopa": "s5/pagopa", "s8/costi-dei-noleggi": "s8/fascicoli-noleggio", "s14/archivio-dolce": "s14/ricette" };
  function apriDaIndirizzo() {
    const m = location.hash.match(/^#\/([a-z0-9-]+)(?:\/([a-z0-9-]+))?(?:\/([a-z0-9._-]+))?$/i); if (!m) return false;
    if (m[1] === "s18" && m[2] === "vetrina") {
      $("pr-filtro").value = "prezzi";
      m[2] = "prodotti";
    }
    const alias = m[2] && INDIRIZZI_VECCHI[m[1] + "/" + m[2]]; if (alias) { m[1] = alias.split("/")[0]; m[2] = alias.split("/")[1]; }
    const z = SEZIONI.find((x) => x.id === m[1]); if (!z) return false;
    if (m[2] && z.schede.some((x) => x.id === m[2] && (x.pannello || x.vuota || z.tutte))) ricorda("scheda_" + z.id, m[2]);
    // terzo pezzo dell'indirizzo: pratica da aprire (#/s5/avvisi/396164: solo lettura, letto a freddo e a ogni hashchange); per le altre schede resta l'elemento da aprire (#/s14/archivio-dolce/r-156)
    pratica = null;
    if (m[2] && m[3] && PRATICHE_SCHEDE.includes(m[2]) && z.schede.some((x) => x.id === m[2])) pratica = { scheda: m[2], chiave: chiavePulita(m[3]), grezza: m[3] };
    else if (m[2] && m[3]) ricorda("apri_" + m[2], m[3]);
    sezione(z.id); return true;
  }
  window.addEventListener("hashchange", () => {
    if (!$("v-elenco").hidden) { apriDaIndirizzo(); return; }
    // Da una scheda di dettaglio (fattura, conto, estratto, prodotto, ricetta) un collegamento verso un'altra pagina deve portare lì (trovato dal vivo il 10/12/2026: l'indirizzo cambiava ma la pagina restava).
    const m = location.hash.match(/^#\/(s\d+)\/([^/?]+)/);
    if (m && ["v-dettaglio", "v-conto", "v-estratto", "v-prodotto", "v-ricetta"].some((v) => !$(v).hidden) && pila[pila.length - 1] !== m[1] + "/" + m[2]) { mostra("v-elenco"); apriDaIndirizzo(); }
  });
  function sezione(id) {
    const z = SEZIONI.find((x) => x.id === id) || SEZIONI[2];
    sezioneAperta = z.id; ricorda("sezione", z.id); disegnaSezioni();
    document.body.classList.toggle("larga", SEZIONI_LARGHE.includes(z.id));
    const n = $("schede"); n.replaceChildren();
    // Mostra solo le schede costruite (con pannello); i segnaposto restano nel codice finche' non si costruiscono.
    // Se una sezione non ha ancora schede costruite, mostra le sue come prima.
    const mostrate = schedeVisibili(z);
    const ricordata = ricorda("scheda_" + z.id);
    const s0 = mostrate.find((x) => x.id === ricordata) || z.schede.find((x) => x.id === ricordata && x.vuota) || mostrate[0];
    mostrate.filter((x) => !x.nascosta).forEach((s) => {
      const b = el("button", { type: "button", "data-scheda": s.id }, s.nome);
      b.addEventListener("click", () => scheda(z, s));
      n.append(b);
    });
    n.hidden = mostrate.filter((x) => !x.nascosta).length < 2;
    scheda(z, s0);
  }

  function scheda(z, s) {
    ricorda("scheda_" + z.id, s.id);
    if (pratica && pratica.scheda !== s.id) pratica = null;
    try { const h = "#/" + z.id + "/" + s.id + (chiavePratica(s.id) ? "/" + chiavePratica(s.id) : ""); if (location.hash !== h) history.replaceState(null, "", h); } catch { /* facoltativo */ }
    $("schede").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.scheda === s.id));
    disegnaNavigazione(z, s);
    { const k = z.id + "/" + s.id; if (pila[pila.length - 1] !== k) pila.push(k); }
    const pc = $("percorso");
    if (pc) {
      pc.replaceChildren();
      const parti = [["Gestionale", () => vaiA("s1/cose-da-guardare")], [z.nome, () => sezione(z.id)], [s.nome, null]];
      parti.forEach(([t, f], i) => {
        if (i) pc.append(el("span", { class: "sep", "aria-hidden": "true" }, "›"));
        if (f) { const b = el("button", { type: "button", class: "crumb" }, t); b.addEventListener("click", f); pc.append(b); }
        else pc.append(el("span", { class: "crumb-ora", "aria-current": "page" }, t));
      });
    }
    $("p-fatture").hidden = s.pannello !== "fatture";
    ["cassapasticceria", "guardare", "cassa", "coerenza", "collegare", "assegni", "primanota", "inserisci", "importa", "dashboard", "alert", "corrispettivi", "righeacquisti", "atti", "protocollo", "emesse", "posta", "postaleggere", "verificapn", "riconc", "finanziaria", "controllomese", "bbstrutture", "bbbanco", "bboff", "bbricariche", "bbcamere", "bbordini", "bbincassi", "bbimpost", "bbalb", "bbospite", "cartaqr", "magazzino", "ricezionemerce", "produzione", "archivio", "collegamenti", "conducenti", "imphaccp", "homerep", "assegnicarnet", "assegniregistro", "archiviodolce", "archiviodoc", "controlli", "utentiacc", "sistema", "mutui", "allergeni", "etichette", "esterno", "ordini", "dapagare", "previsione", "partitadoppia", "cartepers", "pacchetto", "fonti", "estrattitutti", "ritenute", "mittenti", "calendario", "bancov", "smaltimenti", "analitiche", "dipendenti", "lavmag", "scorte", "haccp", "fornitori", "banca", "stato", "f24", "tributi", "estere", "770", "cedolini", "fascpaghe", "docpers", "hrpresenze", "hrturni", "hrferie", "hrtimb", "hrmiss", "hrmens", "hrtfr", "hrf24", "hrcontr", "hrportale", "iva", "inps", "pagopa", "veicoli", "verbali", "paypal", "soci", "cartelle", "bonifici", "regolebanca", "riconcstip", "riconcdoc", "cataloghi", "ordinilocale", "bilancio", "pianoconti", "hrcontrolli", "associa", "prodotti", "ricette", "listini", "costiacq"].forEach((p) => $("p-" + p).hidden = s.pannello !== p);
    $("p-vuota").hidden = !s.vuota;
    disegnaTestata(z, s);
    avviso("");
    const chiaveNonValida = pratica && pratica.scheda === s.id && !pratica.chiave; if (chiaveNonValida) pratica = null;
    const caricatori = { cassapasticceria: cpCarica, guardare: caricaGuardare, fonti: caricaFonti, pacchetto: caricaPacchetto, estere: caricaEstere, tributi: caricaTributi, f24: caricaF24, "770": carica770, cedolini: caricaCedolini, fascpaghe: caricaFascPaghe, docpers: caricaDocPers, hrpresenze: caricaHrPresenze, hrturni: caricaHrTurni, hrferie: caricaHrFerie, hrtimb: caricaHrTimb, hrmiss: caricaHrMiss, hrmens: caricaHrMens, hrtfr: caricaHrTfr, hrf24: caricaHrF24, hrcontr: caricaHrContr, hrportale: caricaHrPortale, iva: caricaIva, inps: caricaInps, pagopa: caricaPagopa, veicoli: caricaVeicoli, mutui: caricaMutui, archiviodoc: caricaArchivioDoc, archiviodolce: caricaArchivioDolce, assegnicarnet: caricaCarnet, collegamenti: caricaCollegamenti, conducenti: caricaConducenti, imphaccp: caricaImpHaccp, homerep: caricaHomeReparti, ricezionemerce: caricaRicezioneMerce, assegniregistro: caricaRegAssegni, controlli: caricaControlli, utentiacc: caricaUtentiAcc, sistema: caricaSistema, cartepers: caricaCartePers, estrattitutti: caricaEstrattiTutti, postaleggere: caricaPostaLeggere, calendario: caricaCalendario, mittenti: caricaMittenti, ritenute: caricaRitenute, verbali: caricaVerbali, paypal: caricaPaypal, soci: caricaSoci, cartelle: caricaCartelle, bonifici: caricaBonifici, regolebanca: caricaRegoleBanca, riconcstip: caricaRiconcStip, riconcdoc: caricaRiconcDoc, cataloghi: caricaCataloghi, ordinilocale: caricaOrdiniLocale, bilancio: caricaBilancio, pianoconti: caricaPianoConti, hrcontrolli: caricaHrControlli, associa: caricaAssocia, prodotti: caricaProdotti, ricette: caricaRicette, costiacq: caricaCostiAcquistati };
    if (s.vuota) disegnaVuota(s.vuota);
    else if (caricatori[s.pannello]) caricatori[s.pannello]();
    else if (s.pannello === "stato") caricaStato();
    else if (s.pannello === "banca") caricaBanca();
    else if (s.pannello === "cassa") caricaCassa();
    else if (s.pannello === "coerenza") caricaCoerenza();
    else if (s.pannello === "collegare") caricaCollegare();
    else if (s.pannello === "assegni") caricaAssegni();
    else if (s.pannello === "primanota") caricaPrimaNota();
    else if (s.pannello === "inserisci") caricaInserisci();
    else if (s.pannello === "dashboard") caricaDashboard();
    else if (s.pannello === "alert") caricaAlert();
    else if (s.pannello === "corrispettivi") caricaCorrispettivi();
    else if (s.pannello === "righeacquisti") caricaRigheAcquisti();
    else if (s.pannello === "listini") caricaListini();
    else if (s.pannello === "previsione") caricaPrevisione();
    else if (s.pannello === "partitadoppia") caricaPartitaDoppia();
    else if (s.pannello === "atti") caricaAtti();
    else if (s.pannello === "protocollo") caricaProtocollo();
    else if (s.pannello === "emesse") caricaEmesse();
    else if (s.pannello === "posta") caricaPosta();
    else if (s.pannello === "verificapn") caricaVerificaPN();
    else if (s.pannello === "riconc") caricaRiconc();
    else if (s.pannello === "finanziaria") caricaFinanziaria();
    else if (s.pannello === "controllomese") caricaControlloMensile();
    else if (s.pannello === "bbstrutture") caricaBbStrutture();
    else if (s.pannello === "bbbanco") caricaBbBanco();
    else if (s.pannello === "bboff") caricaBbOfferte();
    else if (s.pannello === "bbricariche") caricaBbRicariche();
    else if (s.pannello === "bbcamere") caricaBbCamere();
    else if (s.pannello === "bbordini") caricaBbOrdini();
    else if (s.pannello === "bbincassi") caricaBbIncassi();
    else if (s.pannello === "bbimpost") caricaBbImpost();
    else if (s.pannello === "bbalb") caricaBbAlb();
    else if (s.pannello === "bbospite") caricaBbOspite();
    else if (s.pannello === "cartaqr") caricaCartaQr();
    else if (s.pannello === "magazzino") caricaMagazzino();
    else if (s.pannello === "produzione") caricaProduzione();
    else if (s.pannello === "archivio") caricaArchivio();
    else if (s.pannello === "allergeni") caricaAllergeni();
    else if (s.pannello === "etichette") caricaEtichette();
    else if (s.pannello === "fornitori") caricaFornitori();
    else if (s.pannello === "haccp") caricaHaccp();
    else if (s.pannello === "ordini") caricaOrdini(s.tab);
    else if (s.pannello === "dapagare") caricaDaPagare();
    else if (s.pannello === "bancov") caricaBancoV();
    else if (s.pannello === "smaltimenti") caricaSmaltimenti();
    else if (s.pannello === "analitiche") caricaAnalitiche();
    else if (s.pannello === "dipendenti") caricaDipendenti();
    else if (s.pannello === "lavmag") caricaLavMag();
    else if (s.pannello === "scorte") caricaScorte();
    else if (s.pannello === "esterno") mostraEsterno(s.esterno);
    else if (s.pannello !== "importa") versoFatture(ricorda("fatture_verso") || "ricevuta");
    if (chiaveNonValida) avviso("Codice pratica non valido: servono da 5 a 25 tra lettere e cifre.");
  }

