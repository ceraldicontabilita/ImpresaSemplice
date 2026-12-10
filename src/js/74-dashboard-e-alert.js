  // ── Dashboard e Alert (sola lettura: funzioni dashboard_riepilogo e alert_riepilogo) ──
  const soldi = (n) => "€ " + Number(n || 0).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  function vaiAPannello(pannello) {
    for (const sez of SEZIONI) for (const sc of sez.schede || []) if (sc.pannello === pannello) { location.hash = "#/" + sez.id + "/" + sc.id; return; }
    avviso("Pagina non trovata nel menu: " + pannello);
  }
  async function caricaDashboard() {
    const box = $("db-box"); box.textContent = "Carico…";
    const r = await db.rpc("dashboard_riepilogo");
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const d = r.data || {}; box.textContent = "";
    const pn = d.prima_nota_2026 || [], fs = d.fatture_stati || {};
    box.append(el("p", { class: "muted" }, "Tocca una cifra o una riga per aprire i documenti che la compongono."));
    box.append(cifreGC([
      ["Fatture ricevute 2026", String(d.fatture_ricevute_2026 ?? 0), () => { location.hash = "#/s2/fatture"; }],
      ["Chiusure di cassa 2026", String(d.corrispettivi_2026 ?? 0), () => { location.hash = "#/s2/corrispettivi"; }]
    ]));
    box.append(el("h2", {}, "Prima nota 2026"));
    if (!pn.length) box.append(el("p", { class: "muted" }, "Nessuna registrazione dal 01/01/2026."));
    else box.append(tabellaGC([
      { t: "Registro", forte: true, v: (x) => x.registro },
      { t: "Righe", n: true, v: (x) => x.righe },
      { t: "Entrate", n: true, v: (x) => soldi(x.entrate) },
      { t: "Uscite", n: true, v: (x) => soldi(x.uscite) },
    ], pn, { clic: (x) => { ricorda("pn_registro", x.registro); location.hash = "#/s3/registrazioni"; } }));
    box.append(el("h2", {}, "Stato dei pagamenti delle fatture 2026"));
    if (!Object.keys(fs).length) box.append(el("p", { class: "muted" }, "Nessuna fattura."));
    else box.append(tabellaGC([
      { t: "Stato", forte: true, v: ([k]) => el("span", {}, el("b", {}, nomeStatoFattura(k)), el("br"), el("span", { class: "muted" }, STATI_FATTURA[k] ? STATI_FATTURA[k][1] : "")) },
      { t: "Fatture", n: true, v: ([, n]) => el("b", {}, String(n)) },
      { t: "Azione", az: true, v: ([k]) => pulsanteGC("Apri", () => apriFattureStato(k), "btn small") },
    ], Object.entries(fs).sort((x, y) => y[1] - x[1]), { clic: ([k]) => apriFattureStato(k) }));
    const b = el("button", { type: "button", class: "btn" }, "Vedi gli alert (" + (d.alert ?? 0) + ")");
    b.onclick = () => vaiAPannello("alert");
    box.append(el("div", { class: "row", style: "margin-top:8px" }, b));
  }
  const CODE_DOCUMENTI_ALERT = new Set(["scarti_documenti", "letti_documenti"]);
  const RIGHE_DOCUMENTI_ALERT = 25;
  let caricamentoDocumentiAlert = 0;

  async function mostraDocumentiAlert(sezione, voce, inizio = 0) {
    const richiesta = ++caricamentoDocumentiAlert;
    sezione.hidden = false;
    const chiudi = pulsanteGC("Chiudi elenco", () => {
      ++caricamentoDocumentiAlert;
      sezione.hidden = true;
    }, "btn small");
    const stato = el("p", { role: "status", class: "muted" }, "Carico i documenti…");
    sezione.replaceChildren(el("h2", {}, voce.titolo), chiudi, stato);
    if (!inizio) sezione.scrollIntoView({ block: "start" });

    const { data: documenti, error } = await db.from("documenti_alert_lettura")
      .select("id,nome_file,tipo,motivo")
      .eq("coda", voce.pannello)
      .order("letto_il", { ascending: false, nullsFirst: false })
      .order("id")
      .range(inizio, inizio + RIGHE_DOCUMENTI_ALERT);
    if (richiesta !== caricamentoDocumentiAlert || !sezione.isConnected) return;
    if (error) {
      stato.textContent = "Impossibile caricare i documenti. Riprova.";
      return;
    }
    if (!documenti.length) {
      stato.textContent = "Nessun documento in attesa.";
      return;
    }
    const visibili = documenti.slice(0, RIGHE_DOCUMENTI_ALERT);
    stato.textContent = "Documenti " + (inizio + 1) + "–" + (inizio + visibili.length);
    sezione.append(tabellaGC([
      { t: "File", forte: true, v: (x) => x.nome_file || "—" },
      { t: "Tipo", v: (x) => (x.tipo || "—").replace(/_/g, " ") },
      { t: "Motivo", v: (x) => x.motivo || (voce.pannello === "letti_documenti" ? "Senza categoria" : "Motivo non disponibile") },
      { t: "Azione", az: true, v: (x) => pulsanteGC("Apri documento", () => apriDocumento(x.id), "btn small") }
    ], visibili));
    const comandi = el("div", { class: "row" });
    if (inizio > 0) comandi.append(pulsanteGC("Precedenti", () => mostraDocumentiAlert(sezione, voce, inizio - RIGHE_DOCUMENTI_ALERT), "btn small"));
    if (documenti.length > RIGHE_DOCUMENTI_ALERT) comandi.append(pulsanteGC("Successivi", () => mostraDocumentiAlert(sezione, voce, inizio + RIGHE_DOCUMENTI_ALERT), "btn small"));
    if (comandi.childElementCount) sezione.append(comandi);
  }

  async function caricaAlert() {
    const box = $("al-box"); box.textContent = "Carico…";
    const r = await db.rpc("alert_riepilogo");
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessun alert aperto.")); return; }
    const ordine = { alta: 0, media: 1, bassa: 2 };
    const documenti = el("section", { class: "card", "aria-label": "Documenti da verificare" });
    documenti.hidden = true;
    const apriAvviso = (voce) => CODE_DOCUMENTI_ALERT.has(voce.pannello)
      ? mostraDocumentiAlert(documenti, voce)
      : vaiAPannello(voce.pannello);
    box.append(tabellaGC([
      { t: "Gravità", v: (x) => etichettaGC(x.gravita, x.gravita === "alta" ? "rosso" : x.gravita === "media" ? "giallo" : "neutro") },
      { t: "Alert", forte: true, v: (x) => x.titolo },
      { t: "Dettaglio", v: (x) => x.dettaglio },
      { t: "Quantità", n: true, v: (x) => x.quantita },
      { t: "Azione", az: true, v: (x) => pulsanteGC("Apri", () => apriAvviso(x), "btn small") },
    ], righe.sort((a, b) => (ordine[a.gravita] ?? 9) - (ordine[b.gravita] ?? 9)), { classe: (x) => x.gravita === "alta" ? "rosso" : x.gravita === "media" ? "giallo" : "" }));
    box.append(documenti);
  }

