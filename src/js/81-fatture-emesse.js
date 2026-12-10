  // ── Fatture emesse (sola lettura) ──
  async function caricaEmesse() {
    const box = $("em-box"); box.textContent = "Carico…";
    const r = await tutteLePagine(() => db.from("fatture_emesse")
      .select("id,numero,data,tipo_documento,cessionario_nome,cessionario_piva,importo_totale,soggetto_id,nei_corrispettivi")
      .order("data", { ascending: false }).order("numero", { ascending: false }).order("id"));
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    const tot = righe.reduce((t, x) => t + Number(x.importo_totale || 0), 0);
    box.append(cifreGC([["Totale emesso", soldi(tot)], ["Fatture", String(righe.length)], ["Aggiunte ai corrispettivi", String(righe.filter((x) => !x.nei_corrispettivi).length) + " · le altre sono già negli scontrini"]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessuna fattura emessa.")); return; }
    const colonne = [
      { t: "Numero", v: (x) => x.numero, forte: true },
      { t: "Data", v: (x) => data(x.data) },
      { t: "Cliente", v: (x) => x.cessionario_nome || "" },
      { t: "Tipo", v: (x) => { const s = el("span", {}); if (x.tipo_documento) s.append(el("span", { class: "tag neutro" }, x.tipo_documento)); if (x.data < "2026-01-01") s.append(el("span", { class: "tag giallo" }, "storico")); return s; } },
      { t: "Totale", n: true, v: (x) => soldi(x.importo_totale) },
      { t: "Nei ricavi", az: true, v: (x) => {
        const scegli = async (nei) => {
          if (x.nei_corrispettivi === nei) return;
          const e = await db.rpc("fattura_emessa_corrispettivi", { p_id: x.id, p_nei: nei });
          if (e.error) { avviso("Non salvato: " + e.error.message); return; }
          x.nei_corrispettivi = nei; mostraPagina(); avviso("");
        };
        const a = pulsanteGC("Già nei corrispettivi", () => scegli(true), x.nei_corrispettivi ? "btn small" : "btn small sec");
        const b = pulsanteGC("Aggiungi ai corrispettivi", () => scegli(false), x.nei_corrispettivi ? "btn small sec" : "btn small");
        a.title = "La fattura è già dentro gli scontrini: non si somma ai ricavi"; b.title = "La fattura non è negli scontrini: si somma ai ricavi (IVA 22 % scorporata)";
        return el("div", { class: "azioni" }, a, b);
      } },
    ];
    const elenco = el("div", {});
    let pagina = 0;
    function mostraPagina() {
      const dimensione = 100;
      const pagine = Math.ceil(righe.length / dimensione);
      const inizio = pagina * dimensione;
      elenco.replaceChildren(tabellaGC(colonne, righe.slice(inizio, inizio + dimensione)));
      if (pagine > 1) {
        const precedente = pulsanteGC("Precedente", () => { pagina--; mostraPagina(); });
        const successiva = pulsanteGC("Successiva", () => { pagina++; mostraPagina(); });
        precedente.disabled = pagina === 0;
        successiva.disabled = pagina + 1 === pagine;
        elenco.append(el("div", { class: "azioni" }, precedente,
          el("span", { "aria-live": "polite" }, "Pagina " + (pagina + 1) + " di " + pagine), successiva));
      }
    }
    mostraPagina();
    box.append(elenco);
    // Clienti (22/11/2026): stanno nell'anagrafica unica (soggetti); qui il quadro per cliente, letto dalle stesse fatture
    const gruppi = new Map();
    righe.forEach((x) => { const k = x.soggetto_id || "n:" + (x.cessionario_nome || ""); const g = gruppi.get(k) || { nome: x.cessionario_nome || "", piva: x.cessionario_piva || "", n: 0, tot: 0, ultima: "", collegato: !!x.soggetto_id }; g.n++; g.tot += Number(x.importo_totale || 0); if (!g.ultima || x.data > g.ultima) g.ultima = x.data; gruppi.set(k, g); });
    const clienti = [...gruppi.values()].sort((a, b) => b.tot - a.tot);
    box.append(el("h3", { style: "margin:16px 0 6px" }, "Clienti (" + clienti.length + ")"), tabellaGC([
      { t: "Cliente", v: (x) => x.nome, forte: true },
      { t: "Partita IVA", v: (x) => x.piva || "" },
      { t: "Fatture", n: true, v: (x) => String(x.n) },
      { t: "Totale emesso", n: true, v: (x) => soldi(x.tot) },
      { t: "Ultima", v: (x) => data(x.ultima) },
      { t: "Anagrafica", v: (x) => (x.collegato ? etichettaGC("in anagrafica", "fatto") : etichettaGC("manca partita IVA o codice fiscale", "giallo")) },
    ], clienti));
  }

  // Stato della lettura della posta (funzione posta_stato): quanti messaggi mancano, quando finisce, cosa è bloccato.
  const POSTA_STATO = { "-1": "in lavorazione", "-2": "da riprovare", "-3": "bloccato" };
  async function caricaPostaStato() {
    const box = $("po-stato"); box.replaceChildren();
    const r = await db.rpc("posta_stato");
    if (r.error) { box.append(el("p", { class: "muted" }, "Stato della lettura non disponibile: " + r.error.message)); return; }
    const d = r.data || {}, num0 = (v) => (v === null || v === undefined ? "—" : Number(v).toLocaleString("it-IT"));
    const ora = (iso) => (iso ? new Date(iso).toLocaleString("it-IT", { day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }) : "—");
    const storico = d.fase !== "giornaliera";
    box.append(el("details", { class: "card" }, el("summary", { style: "font-weight:700;cursor:pointer" }, (storico ? "Lettura di tutto lo storico" : "Lettura giornaliera") + (storico ? " · mancano " + num0(d.rimasti) + " messaggi" : "")),
      cifreGC([["Messaggi che mancano", num0(d.rimasti)], ["Messaggi trovati", num0(d.trovati)], ["Letti finora", num0(d.messaggi_letti)], ["Allegati caricati", num0(d.allegati_caricati)]]),
      el("p", {}, storico && d.rimasti > 0 ? (d.ore_alla_fine ? "Al ritmo di " + num0(d.ultima_ora) + " messaggi all'ora finisce fra circa " + (d.ore_alla_fine < 1.5 ? "1 ora" : Math.round(d.ore_alla_fine) + " ore") + "." : "Appena parte il prossimo giro si calcola quando finisce.")
        : storico && d.storico_completato_il ? "Storico finito il " + ora(d.storico_completato_il) + "." : storico ? "Il conteggio dei messaggi non è ancora completo." : "Ogni giro rilegge gli ultimi 2 giorni."),
      el("p", { class: "muted" }, "Ultimo giro: " + ora(d.ultimo_giro) + " · cartella: " + (d.casella || "—") + " · in sola lettura.")));
    const note = [];
    if (d.in_lavorazione) note.push(d.in_lavorazione + " in lavorazione");
    if (d.da_riprovare) note.push(d.da_riprovare + " da riprovare");
    if (d.bloccati) note.push(d.bloccati + (d.bloccati === 1 ? " bloccato" : " bloccati"));
    if (d.da_leggere_in_drive) note.push(d.da_leggere_in_drive + " file ancora in «00 DA LEGGERE»");
    if (storico) (d.pronta_giornaliera ? box : (box.querySelector("details") || box)).append(el("div", { class: d.pronta_giornaliera ? "msg ok" : "msg" }, d.pronta_giornaliera ? "Lo storico è finito e tutto è letto e catalogato: si può passare alla lettura giornaliera (lo decide il titolare)." : "La lettura giornaliera non può partire ancora" + (note.length ? ": " + note.join(", ") + "." : (d.rimasti > 0 ? ": mancano ancora messaggi." : "."))));
    if ((d.problemi || []).length) box.append(el("div", { class: "card" }, el("h2", { style: "margin-top:0" }, "Messaggi con problemi"), tabellaGC([
      { t: "Mittente", forte: true, v: (x) => x.mittente },
      { t: "Stato", v: (x) => etichettaGC(POSTA_STATO[String(x.stato)] || String(x.stato), x.stato === -3 ? "rosso" : "giallo") },
      { t: "Ultimo tentativo", v: (x) => ora(x.letto_il) },
    ], d.problemi)));
  }
