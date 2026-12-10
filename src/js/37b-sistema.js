  /* SISTEMA (19/11/2026): stato dei dati, letture, operazioni automatiche, database */
  const SI_VISTE = [["stato", "Stato dei dati"], ["letture", "Letture dei documenti"], ["operazioni", "Operazioni automatiche"], ["db", "Database"], ["mappa", "Mappa"]];
  let siVista = "stato", siStato = [], siLetture = [], siCode = [], siOper = [], siTab = [], siDb = null, siSoloAttive = true, siMt = [], siMp = [], siSnap = null;
  const siMB = (b) => (b == null ? "" : b >= 1073741824 ? (b / 1073741824).toFixed(2).replace(".", ",") + " GB" : (b / 1048576).toFixed(1).replace(".", ",") + " MB");
  const SI_L = lettureLazy({ stato: ["stato"], letture: ["let", "code"], operazioni: ["oper"], db: ["tab", "db"], mappa: ["mt", "mp", "snap"] }, {
    stato: () => db.from("sistema_stato_dati").select("*").limit(100),
    let: () => db.from("sistema_letture").select("*").order("n", { ascending: false }).limit(200),
    code: () => db.from("sistema_code_lettura").select("*").order("coda"),
    oper: () => db.from("sistema_operazioni").select("*").order("jobname").limit(200),
    tab: () => db.from("sistema_tabelle").select("*").order("byte", { ascending: false }).limit(30),
    db: () => db.from("sistema_database").select("*").limit(1),
    mt: () => db.from("mappa_tabelle").select("*").order("ramo").order("tabella").limit(1000),
    mp: () => db.from("mappa_pagine_elenco").select("*").limit(1000),
    snap: () => db.from("mappa_snapshot").select("aggiornata_il,aggiornata_da").limit(1),
  }, { stato: (d) => { siStato = d; }, let: (d) => { siLetture = d; }, code: (d) => { siCode = d; }, oper: (d) => { siOper = d; }, tab: (d) => { siTab = d; }, db: (d) => { siDb = d[0] || null; }, mt: (d) => { siMt = d; }, mp: (d) => { siMp = d; }, snap: (d) => { siSnap = d[0] || null; } });
  const siMostra = async () => { if (await SI_L.assicura(siVista)) disegnaSistema(); };
  async function caricaSistema() { avviso(""); SI_L.azzera(); siMt = []; siMp = []; siSnap = null; siStato = []; siLetture = []; siCode = []; siOper = []; siTab = []; siDb = null; await siMostra(); }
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
    if (siVista === "mappa") {
      const nonMostrate = siMt.filter((x) => x.stato_pagine !== "mostrata" && !/sistema|copia/.test(x.ruolo || "")), isolate = siMt.filter((x) => x.stato_collegamenti !== "collegata" && !/sistema|copia/.test(x.ruolo || ""));
      const aggiorna = pulsanteGC("Aggiorna la mappa dal codice", async () => {
        avviso("Aggiorno la mappa…");
        try { const r = await fetch("mappa-pagine.json?r=" + Date.now()); if (!r.ok) throw new Error("file mappa-pagine.json non trovato (" + r.status + ")"); const dati = await r.json();
          const q = await db.rpc("mappa_pagine_scrivi", { p: dati }); if (q.error) throw new Error(q.error.message); avviso("Mappa aggiornata: " + q.data + " pagine."); SI_L.azzera(); await siMostra();
        } catch (e) { avviso("Mappa non aggiornata: " + e.message); } });
      box.append(cifreGC([["Pagine mappate", String(siMp.length)], ["Tabelle", String(siMt.length)], ["Non mostrate da nessuna pagina", String(nonMostrate.length), () => { const e = $("si-mappa-nm"); if (e) e.scrollIntoView({ behavior: "smooth" }); }], ["Senza nessun collegamento", String(isolate.length), () => { const e = $("si-mappa-iso"); if (e) e.scrollIntoView({ behavior: "smooth" }); }], ["Mappa aggiornata il", siSnap ? data(String(siSnap.aggiornata_il).slice(0, 10)) : "mai"]]));
      box.append(el("p", { class: "muted" }, "Il codice dice quali tabelle usa ogni pagina; il database dice come le tabelle sono legate (chiavi esterne) e da quali viste e funzioni dipendono. Le chiavi esterne e le dipendenze sono sempre aggiornate; la parte «pagina → tabelle» si aggiorna col pulsante. Il file completo è docs/MAPPA_GESTIONALE.md."), aggiorna);
      const dett = el("div", { class: "card", hidden: "" }); const mostraTabella = async (t) => {
        dett.hidden = false; dett.replaceChildren(el("h3", {}, t.tabella), el("p", { class: "muted" }, "Ramo: " + t.ramo + " · ruolo: " + t.ruolo));
        const [pg, fu, a] = await Promise.all([db.from("mappa_tabella_pagine").select("pagina,via,origine").eq("tabella", t.tabella).limit(200), db.from("mappa_collegamenti").select("a_tabella").eq("da_tabella", t.tabella), db.from("mappa_collegamenti").select("da_tabella").eq("a_tabella", t.tabella)]);
        const nome = (k) => { const x = siMp.find((y) => y.pagina === k); return x ? x.nome + " (" + k + ")" : k; };
        dett.append(el("p", {}, "Punta a: " + ((fu.data || []).map((x) => x.a_tabella).join(", ") || "nessuna")), el("p", {}, "È richiamata da: " + ((a.data || []).map((x) => x.da_tabella).join(", ") || "nessuna")));
        dett.append(tabellaGC([{ t: "Pagina", forte: true, v: (x) => nome(x.pagina) }, { t: "Come ci arriva", v: (x) => x.via + (x.origine !== t.tabella ? " · " + x.origine : "") }], pg.data || [], { clic: (x) => { const [sz, sc] = x.pagina.split("/"); location.hash = "#/" + sz + "/" + sc; } }));
        if (!(pg.data || []).length) dett.append(el("p", { class: "muted" }, "Nessuna pagina arriva a questa tabella.")); dett.scrollIntoView({ behavior: "smooth" }); };
      const cerca = el("input", { type: "search", placeholder: "Cerca una tabella…", "aria-label": "Cerca una tabella", autocomplete: "off" }); const out = el("div", {});
      const lista = () => { out.replaceChildren(); const q = cerca.value.trim().toLowerCase(); const r = siMt.filter((x) => !q || x.tabella.includes(q) || (x.ramo || "").toLowerCase().includes(q)).slice(0, 80);
        out.append(tabellaGC([{ t: "Tabella", forte: true, v: (x) => x.tabella }, { t: "Ramo", v: (x) => x.ramo }, { t: "Pagine", n: true, v: (x) => x.pagine }, { t: "Collegamenti", v: (x) => "→ " + x.collegamenti_in_uscita + " · ← " + x.collegamenti_in_entrata }], r, { clic: mostraTabella })); };
      cerca.addEventListener("input", lista); box.append(el("h3", {}, "Cerca una tabella: da dove arriva e dove va"), cerca, out, dett); lista();
      const elenco = (id, titolo, righe, nota) => { box.append(el("h3", { id }, titolo + " (" + righe.length + ")"), el("p", { class: "muted" }, nota));
        box.append(tabellaGC([{ t: "Tabella", forte: true, v: (x) => x.tabella }, { t: "Ramo", v: (x) => x.ramo }, { t: "Ruolo", v: (x) => x.ruolo }, { t: "Collegamenti", v: (x) => "→ " + x.collegamenti_in_uscita + " · ← " + x.collegamenti_in_entrata }], righe, { clic: mostraTabella })); };
      elenco("si-mappa-nm", "Tabelle che nessuna pagina mostra", nonMostrate, "Né direttamente né da una vista o da una funzione chiamata da una pagina: sono dati che il gestionale non fa vedere.");
      elenco("si-mappa-iso", "Tabelle senza nessun collegamento", isolate, "Nessuna chiave esterna in entrata né in uscita: o sono registri autonomi, o manca il legame con un'altra tabella.");
      return;
    }
    if (siDb) box.append(cifreGC([["Dimensione", siMB(siDb.byte)], ["Tabelle", String(siDb.tabelle)], ["Viste", String(siDb.viste)], ["Funzioni", String(siDb.funzioni)]]));
    if (!siTab.length) { box.append(el("p", { class: "muted" }, "Nessun dato letto.")); return; }
    box.append(el("h3", {}, "Le 30 tabelle più grandi"));
    box.append(tabellaGC([{ t: "Tabella", forte: true, v: (x) => x.tabella }, { t: "Righe (stima)", n: true, v: (x) => x.righe_stimate }, { t: "Dimensione", n: true, v: (x) => siMB(x.byte) }], siTab));
  }
