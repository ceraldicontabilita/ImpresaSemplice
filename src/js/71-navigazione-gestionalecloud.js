  // ── Navigazione GestionaleCloud: barra in alto con le 5 aree, menu laterale con le schede, barra in basso su telefono ──
  const AREE = [
    { id: "erp", nome: "ERP", sezioni: ["s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10"] },
    { id: "hr", nome: "HR", sezioni: ["s11", "s12", "s13", "s22"] },
    { id: "lotti", nome: "Lotti", sezioni: ["s14", "s15", "s16", "s17"] },
    { id: "menu", nome: "Menu", sezioni: ["s18"] },
    { id: "bb", nome: "B&B", sezioni: ["s19", "s20", "s21"] } ];
  const areaDi = (zid) => AREE.find((x) => x.sezioni.includes(zid)) || AREE[0];
  const inizioArea = (x) => (x.id === "erp" ? "s1/stanze" : x.sezioni[0]);
  // le schede costruite; se una sezione non ne ha ancora, quelle segnaposto
  const schedeVisibili = (z) => { if (z.tutte) return z.schede; const c = z.schede.filter((x) => x.pannello); return c.length ? c : z.schede; };
  function chiudiMenu() { $("menu-velo").hidden = true; $("menu-lat").classList.remove("aperto"); }
  function apriMenu() { $("menu-velo").hidden = false; $("menu-lat").classList.add("aperto"); }
  function vaiNav(h) { chiudiMenu(); if ($("v-elenco").hidden) mostra("v-elenco"); vaiA(h); }
  function disegnaNavigazione(z, s) {
    const area = areaDi(z.id);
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
    area.sezioni.forEach((zid) => {
      const zz = SEZIONI.find((x) => x.id === zid); if (!zz) return;
      m.append(el("div", { class: "navgroup" }, zz.nome));
      const viste = schedeVisibili(zz), capoGruppo = new Set();
      viste.forEach((ss) => {
        if (ss.gruppo) { if (capoGruppo.has(ss.gruppo)) return; capoGruppo.add(ss.gruppo); }   // una sola voce per gruppo (Assegni, Carnet, Registro)
        const attiva = zz.id === z.id && (ss.id === s.id || (ss.gruppo && ss.gruppo === s.gruppo));
        const a = el("a", { href: "#/" + zz.id + "/" + ss.id }, el("i", { class: "tiny-dot" }), ss.nome);
        if (attiva) { a.className = "active"; a.setAttribute("aria-current", "page"); }
        a.addEventListener("click", (ev) => { ev.preventDefault(); vaiNav(zz.id + "/" + ss.id); });
        m.append(a);
      });
    });
    m.append(el("div", { class: "sidefoot" }, "ImpresaSemplice", el("br"), "Ceraldi Group srl"));
    const att = m.querySelector("a.active");
    if (att) m.scrollTop = Math.max(0, att.offsetTop - 140);
    $("bb-area-nome").textContent = area.nome;
  }
  $("b-menu").addEventListener("click", apriMenu);
  $("menu-velo").addEventListener("click", chiudiMenu);
  document.addEventListener("keydown", (e) => { if (e.key === "Escape" && $("menu-lat").classList.contains("aperto")) chiudiMenu(); });
  $("brand-casa").addEventListener("click", (ev) => { ev.preventDefault(); vaiNav("s1/stanze"); });
  $("bb-casa").addEventListener("click", (ev) => { ev.preventDefault(); vaiNav("s1/stanze"); });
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
  function apriDaIndirizzo() {
    const m = location.hash.match(/^#\/([a-z0-9-]+)(?:\/([a-z0-9-]+))?(?:\/([a-z0-9._-]+))?$/i); if (!m) return false;
    const z = SEZIONI.find((x) => x.id === m[1]); if (!z) return false;
    if (m[2] && z.schede.some((x) => x.id === m[2] && (x.pannello || z.tutte))) ricorda("scheda_" + z.id, m[2]);
    // terzo pezzo dell'indirizzo: pratica da aprire (#/s5/avvisi/396164: solo lettura, letto a freddo e a ogni hashchange); per le altre schede resta l'elemento da aprire (#/s14/archivio-dolce/r-156)
    pratica = null;
    if (m[2] && m[3] && PRATICHE_SCHEDE.includes(m[2]) && z.schede.some((x) => x.id === m[2])) pratica = { scheda: m[2], chiave: chiavePulita(m[3]), grezza: m[3] };
    else if (m[2] && m[3]) ricorda("apri_" + m[2], m[3]);
    sezione(z.id); return true;
  }
  window.addEventListener("hashchange", () => { if (!$("v-elenco").hidden) apriDaIndirizzo(); });
  function sezione(id) {
    const z = SEZIONI.find((x) => x.id === id) || SEZIONI[2];
    sezioneAperta = z.id; ricorda("sezione", z.id); disegnaSezioni();
    document.body.classList.toggle("larga", SEZIONI_LARGHE.includes(z.id));
    const n = $("schede"); n.replaceChildren();
    // Mostra solo le schede costruite (con pannello); i segnaposto restano nel codice finche' non si costruiscono.
    // Se una sezione non ha ancora schede costruite, mostra le sue come prima.
    const mostrate = schedeVisibili(z);
    const s0 = mostrate.find((x) => x.id === ricorda("scheda_" + z.id)) || mostrate[0];
    mostrate.forEach((s) => {
      const b = el("button", { type: "button", "data-scheda": s.id }, s.nome);
      b.addEventListener("click", () => scheda(z, s));
      n.append(b);
    });
    n.hidden = mostrate.length < 2;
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
      const parti = [["Gestionale", () => vaiA("s1/stanze")], [z.nome, () => sezione(z.id)], [s.nome, null]];
      parti.forEach(([t, f], i) => {
        if (i) pc.append(el("span", { class: "sep", "aria-hidden": "true" }, "›"));
        if (f) { const b = el("button", { type: "button", class: "crumb" }, t); b.addEventListener("click", f); pc.append(b); }
        else pc.append(el("span", { class: "crumb-ora", "aria-current": "page" }, t));
      });
    }
    $("p-fatture").hidden = s.pannello !== "fatture";
    ["guardare", "cassa", "coerenza", "collegare", "assegni", "primanota", "inserisci", "importa", "dashboard", "alert", "corrispettivi", "righeacquisti", "atti", "protocollo", "emesse", "posta", "postaleggere", "verificapn", "riconc", "finanziaria", "controllomese", "bbstrutture", "bbbanco", "bboff", "bbricariche", "bbcamere", "bbordini", "bbincassi", "bbimpost", "bbalb", "bbospite", "cartaqr", "vetrina", "magazzino", "produzione", "archivio", "collegamenti", "conducenti", "imphaccp", "homerep", "assegnicarnet", "assegniregistro", "archiviodolce", "archiviodoc", "controlli", "utentiacc", "sistema", "mutui", "allergeni", "etichette", "esterno", "ordini", "oggi", "stanze", "dapagare", "cartepers", "pacchetto", "fonti", "estrattitutti", "ritenute", "mittenti", "calendario", "bancov", "smaltimenti", "analitiche", "dipendenti", "lavmag", "scorte", "haccp", "fornitori", "banca", "stato", "f24", "tributi", "estere", "770", "cedolini", "fascpaghe", "docpers", "hrpresenze", "hrturni", "hrferie", "hrtimb", "hrmiss", "hrmens", "hrtfr", "hrf24", "hrcontr", "hrportale", "iva", "inps", "pagopa", "veicoli", "verbali", "paypal", "soci", "cartelle", "bonifici", "regolebanca", "riconcstip", "riconcdoc", "cataloghi", "ordinilocale", "bilancio", "pianoconti", "hrcontrolli", "associa", "prodotti", "ricette", "listini", "costiacq"].forEach((p) => $("p-" + p).hidden = s.pannello !== p);
    $("p-vuota").hidden = !s.vuota;
    disegnaTestata(z, s);
    avviso("");
    const chiaveNonValida = pratica && pratica.scheda === s.id && !pratica.chiave; if (chiaveNonValida) pratica = null;
    const caricatori = { guardare: caricaGuardare, fonti: caricaFonti, pacchetto: caricaPacchetto, estere: caricaEstere, tributi: caricaTributi, f24: caricaF24, "770": carica770, cedolini: caricaCedolini, fascpaghe: caricaFascPaghe, docpers: caricaDocPers, hrpresenze: caricaHrPresenze, hrturni: caricaHrTurni, hrferie: caricaHrFerie, hrtimb: caricaHrTimb, hrmiss: caricaHrMiss, hrmens: caricaHrMens, hrtfr: caricaHrTfr, hrf24: caricaHrF24, hrcontr: caricaHrContr, hrportale: caricaHrPortale, iva: caricaIva, inps: caricaInps, pagopa: caricaPagopa, veicoli: caricaVeicoli, mutui: caricaMutui, archiviodoc: caricaArchivioDoc, archiviodolce: caricaArchivioDolce, assegnicarnet: caricaCarnet, collegamenti: caricaCollegamenti, conducenti: caricaConducenti, imphaccp: caricaImpHaccp, homerep: caricaHomeReparti, assegniregistro: caricaRegAssegni, controlli: caricaControlli, utentiacc: caricaUtentiAcc, sistema: caricaSistema, cartepers: caricaCartePers, estrattitutti: caricaEstrattiTutti, postaleggere: caricaPostaLeggere, calendario: caricaCalendario, mittenti: caricaMittenti, ritenute: caricaRitenute, verbali: caricaVerbali, paypal: caricaPaypal, soci: caricaSoci, cartelle: caricaCartelle, bonifici: caricaBonifici, regolebanca: caricaRegoleBanca, riconcstip: caricaRiconcStip, riconcdoc: caricaRiconcDoc, cataloghi: caricaCataloghi, ordinilocale: caricaOrdiniLocale, bilancio: caricaBilancio, pianoconti: caricaPianoConti, hrcontrolli: caricaHrControlli, associa: caricaAssocia, prodotti: caricaProdotti, ricette: caricaRicette, costiacq: caricaCostiAcquistati };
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
    else if (s.pannello === "importa") caricaImporta();
    else if (s.pannello === "dashboard") caricaDashboard();
    else if (s.pannello === "alert") caricaAlert();
    else if (s.pannello === "corrispettivi") caricaCorrispettivi();
    else if (s.pannello === "righeacquisti") caricaRigheAcquisti();
    else if (s.pannello === "listini") caricaListini();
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
    else if (s.pannello === "vetrina") caricaVetrina();
    else if (s.pannello === "magazzino") caricaMagazzino();
    else if (s.pannello === "produzione") caricaProduzione();
    else if (s.pannello === "archivio") caricaArchivio();
    else if (s.pannello === "allergeni") caricaAllergeni();
    else if (s.pannello === "etichette") caricaEtichette();
    else if (s.pannello === "fornitori") caricaFornitori();
    else if (s.pannello === "haccp") caricaHaccp();
    else if (s.pannello === "ordini") caricaOrdini(s.tab);
    else if (s.pannello === "oggi") caricaOggi();
    else if (s.pannello === "stanze") caricaStanze();
    else if (s.pannello === "dapagare") caricaDaPagare();
    else if (s.pannello === "bancov") caricaBancoV();
    else if (s.pannello === "smaltimenti") caricaSmaltimenti();
    else if (s.pannello === "analitiche") caricaAnalitiche();
    else if (s.pannello === "dipendenti") caricaDipendenti();
    else if (s.pannello === "lavmag") caricaLavMag();
    else if (s.pannello === "scorte") caricaScorte();
    else if (s.pannello === "esterno") mostraEsterno(s.esterno);
    else versoFatture(ricorda("fatture_verso") || "ricevuta");
    if (chiaveNonValida) avviso("Codice pratica non valido: servono da 5 a 25 tra lettere e cifre.");
  }

