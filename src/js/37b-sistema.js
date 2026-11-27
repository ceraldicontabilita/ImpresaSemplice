  /* SISTEMA (19/11/2026): stato dei dati, letture, operazioni automatiche, database */
  const SI_VISTE = [["stato", "Stato dei dati"], ["letture", "Letture dei documenti"], ["operazioni", "Operazioni automatiche"], ["db", "Database"]];
  let siVista = "stato", siStato = [], siLetture = [], siCode = [], siOper = [], siTab = [], siDb = null, siSoloAttive = true;
  const siMB = (b) => (b == null ? "" : b >= 1073741824 ? (b / 1073741824).toFixed(2).replace(".", ",") + " GB" : (b / 1048576).toFixed(1).replace(".", ",") + " MB");
  const SI_L = lettureLazy({ stato: ["stato"], letture: ["let", "code"], operazioni: ["oper"], db: ["tab", "db"] }, {
    stato: () => db.from("sistema_stato_dati").select("*").limit(100),
    let: () => db.from("sistema_letture").select("*").order("n", { ascending: false }).limit(200),
    code: () => db.from("sistema_code_lettura").select("*").order("coda"),
    oper: () => db.from("sistema_operazioni").select("*").order("jobname").limit(200),
    tab: () => db.from("sistema_tabelle").select("*").order("byte", { ascending: false }).limit(30),
    db: () => db.from("sistema_database").select("*").limit(1),
  }, { stato: (d) => { siStato = d; }, let: (d) => { siLetture = d; }, code: (d) => { siCode = d; }, oper: (d) => { siOper = d; }, tab: (d) => { siTab = d; }, db: (d) => { siDb = d[0] || null; } });
  const siMostra = async () => { if (await SI_L.assicura(siVista)) disegnaSistema(); };
  async function caricaSistema() { avviso(""); SI_L.azzera(); siStato = []; siLetture = []; siCode = []; siOper = []; siTab = []; siDb = null; await siMostra(); }
  function disegnaSistema() {
    skTabs("si-tabs", SI_VISTE, siVista, (k) => { siVista = k; }, siMostra); const box = $("si-corpo"); box.replaceChildren();
    if (siVista === "stato") {
      const diversi = siStato.filter((x) => Number(x.trovato) !== Number(x.atteso)).length;
      box.append(cifreGC([["Controlli", String(siStato.length)], ["Come atteso", String(siStato.length - diversi)], ["Diversi dall'atteso", String(diversi)]]));
      box.append(el("p", { class: "muted" }, "I valori attesi sono quelli del passaggio di consegne. Un valore diverso non è per forza un errore: può essere lavoro nuovo arrivato dopo (per esempio nuovi file)."));
      if (!siStato.length) { box.append(el("p", { class: "muted" }, "Nessun controllo letto.")); return; }
      box.append(tabellaGC([{ t: "Controllo", forte: true, v: (x) => x.controllo }, { t: "Atteso", n: true, v: (x) => x.atteso }, { t: "Trovato", n: true, v: (x) => x.trovato },
        { t: "Esito", v: (x) => (Number(x.trovato) === Number(x.atteso) ? etichettaGC("come atteso", "fatto") : etichettaGC("diverso", "giallo")) }], siStato, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.nota || ""))); } })); return;
    }
    if (siVista === "letture") {
      box.append(el("h3", {}, "File in arrivo da Drive"), tabellaGC([
        { t: "Coda", v: (x) => x.coda }, { t: "Completati", n: true, v: (x) => x.completati },
        { t: "In lavorazione o in attesa", n: true, v: (x) => x.in_attesa }, { t: "Errori", n: true, v: (x) => x.errori },
        { t: "Primo file aperto dal", v: (x) => x.aperto_dal ? data(x.aperto_dal.slice(0, 10)) : "—" },
      ], siCode), el("h3", {}, "Documenti in archivio"));
      const n = siLetture.reduce((t, x) => t + Number(x.n), 0), det = siLetture.reduce((t, x) => t + Number(x.con_dettaglio), 0);
      box.append(cifreGC([["Documenti", String(n)], ["Con tipo di dettaglio letto", String(det)], ["Errori di lettura", String(siLetture.reduce((t, x) => t + Number(x.errori || 0), 0))], ["In attesa", String(siLetture.reduce((t, x) => t + Number(x.in_attesa || 0), 0))]]));
      box.append(el("p", { class: "muted" }, "«Lettura» è l'esito grezzo registrato per i documenti già presenti in archivio. Il tipo di dettaglio è quello letto dentro il documento: dove manca, il documento non ha ancora un lettore specifico."));
      box.append(tabellaGC([{ t: "Tipo", forte: true, v: (x) => x.tipo_documento || "" }, { t: "Documenti", n: true, v: (x) => x.n }, { t: "Con dettaglio", n: true, v: (x) => x.con_dettaglio },
        { t: "Letti", n: true, v: (x) => x.letti }, { t: "Conservati", n: true, v: (x) => x.conservati }, { t: "Scartati", n: true, v: (x) => x.scartati },
        { t: "Errori", n: true, v: (x) => x.errori }, { t: "In attesa", n: true, v: (x) => x.in_attesa },
        { t: "Aperto dal", v: (x) => x.piu_vecchio_aperto ? data(x.piu_vecchio_aperto.slice(0, 10)) : "—" }], siLetture)); return;
    }
    if (siVista === "operazioni") {
      const sa = el("select", { "aria-label": "Quali operazioni" }, el("option", { value: "attive" }, "Solo quelle attive"), el("option", { value: "tutte" }, "Tutte")); sa.value = siSoloAttive ? "attive" : "tutte"; box.append(skFiltro(["Mostra", sa])); const out = el("div", {}); box.append(out);
      const vai = () => { siSoloAttive = sa.value === "attive"; out.replaceChildren(); const r = siOper.filter((x) => !siSoloAttive || x.active), fall = siOper.filter((x) => Number(x.fallite_24h) > 0).length;
        out.append(cifreGC([["Operazioni", String(siOper.length)], ["Attive", String(siOper.filter((x) => x.active).length)], ["Con errori nelle ultime 24 ore", String(fall)]]));
        if (!r.length) { out.append(el("p", { class: "muted" }, "Nessuna operazione.")); return; }
        out.append(tabellaGC([{ t: "Operazione", forte: true, v: (x) => x.jobname }, { t: "Ogni", v: (x) => x.schedule }, { t: "Stato", v: (x) => (x.active ? etichettaGC("attiva", "fatto") : etichettaGC("spenta", "neutro")) },
          { t: "Ultimo esito", v: (x) => (x.ultimo_stato === "succeeded" ? etichettaGC("riuscita", "fatto") : x.ultimo_stato ? etichettaGC(x.ultimo_stato, "rosso") : "") },
          { t: "Ultima esecuzione", v: (x) => (x.ultima_esecuzione ? data(String(x.ultima_esecuzione).slice(0, 10)) + " " + new Date(x.ultima_esecuzione).toLocaleTimeString("it-IT", { hour: "2-digit", minute: "2-digit" }) : "") },
          { t: "Errori 24 ore", n: true, v: (x) => x.fallite_24h }], r)); };
      sa.addEventListener("change", vai); vai(); return;
    }
    if (siDb) box.append(cifreGC([["Dimensione", siMB(siDb.byte)], ["Tabelle", String(siDb.tabelle)], ["Viste", String(siDb.viste)], ["Funzioni", String(siDb.funzioni)]]));
    if (!siTab.length) { box.append(el("p", { class: "muted" }, "Nessun dato letto.")); return; }
    box.append(el("h3", {}, "Le 30 tabelle più grandi"));
    box.append(tabellaGC([{ t: "Tabella", forte: true, v: (x) => x.tabella }, { t: "Righe (stima)", n: true, v: (x) => x.righe_stimate }, { t: "Dimensione", n: true, v: (x) => siMB(x.byte) }], siTab));
  }
