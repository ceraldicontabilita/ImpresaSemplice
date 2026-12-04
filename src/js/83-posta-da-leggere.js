  // ── Posta da leggere (21/11/2026, migrazione 0560): messaggi scattati dalle parole chiave, con allegati e giudizio ──
  async function caricaPostaLeggere() {
    avviso("");
    const c = $("pl-corpo"); c.replaceChildren(el("p", { class: "muted" }, "Carico…"));
    const [m, al, rg, st, sc] = await Promise.all([
      tutteLePagine(() => db.from("posta_da_leggere").select("*").order("data", { ascending: false }).order("message_id"), 1500),
      db.from("posta_allegati_conteggi").select("giudizio,n"),   // solo i conteggi (0671); gli allegati di un messaggio si leggono quando lo si apre
      db.from("posta_regole").select("*").order("area").order("parola").limit(500),
      db.from("impostazioni_leggibili").select("chiave,valore").like("chiave", "posta_parole%"),
      db.from("posta_mittenti_scartati").select("*").order("id")]);
    if (m.error) { c.replaceChildren(el("p", { class: "muted" }, "Lettura non riuscita: " + m.error.message)); return; }
    const mess = (m.data || []).filter((x) => !String(x.message_id).startsWith("errore-uid-")), contaAll = new Map((al.data || []).map((x) => [x.giudizio, Number(x.n)])), regole = rg.data || [];
    const imp = {}; (st.data || []).forEach((x) => { imp[x.chiave] = x.valore; });
    const dataBr = (iso) => (iso ? new Date(iso).toLocaleDateString("it-IT", { day: "2-digit", month: "2-digit", year: "numeric" }) : "—");
    const giudizio = { da_elaborare: ["da elaborare", "fatto"], da_cestinare: ["da cestinare", "giallo"], da_valutare: ["da leggere", "info"] };
    const conta = (g) => contaAll.get(g) || 0;
    c.replaceChildren();
    c.append(cifreGC([["Messaggi da leggere", String(mess.filter((x) => x.stato === "da_leggere").length)], ["Messaggi trovati", String(mess.length)],
      ["Allegati da elaborare", String(conta("da_elaborare"))], ["Allegati da cestinare", String(conta("da_cestinare"))], ["Allegati ancora da leggere", String(conta("da_valutare"))]]));
    const ora = (iso) => (iso ? new Date(iso).toLocaleString("it-IT", { day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }) : "—");
    const esito = el("p", { class: "muted" }, "Fase: " + (imp.posta_parole_fase === "giornaliera" ? "ultimi 3 giorni" : "tutta la posta") + " · trovati da Gmail: " + (imp.posta_parole_trovati || "—") + " · ancora da prendere: " + (imp.posta_parole_rimasti || "—") + " · ultimo giro: " + ora(imp.posta_parole_ultimo_giro));
    const bottone = pulsanteGC("Cerca nella posta adesso", async (b) => {
      b.disabled = true; esito.textContent = "Cerco…";
      try { const r = await chiamaFunzione("posta-parole", {}); esito.textContent = r.esito === "ok" ? ("Messaggi nuovi: " + r.messaggi_nuovi + " · allegati scaricati: " + r.allegati_scaricati + " · rimasti: " + r.rimasti + (r.errori && r.errori.length ? " · errori: " + r.errori.length : "")) : (r.messaggio || r.esito); }
      catch (err) { esito.textContent = "Non riuscito: " + err.message; }
      b.disabled = false;
    }, "btn primary");

    // Filtri
    const aree = [...new Set(regole.map((x) => x.area))].sort();
    const fArea = el("select", {}, el("option", { value: "" }, "Tutte le aree"), ...aree.map((a) => el("option", { value: a }, a)));
    const fStato = el("select", {}, el("option", { value: "da_leggere" }, "Da leggere"), el("option", { value: "letto" }, "Letti"), el("option", { value: "collegato" }, "Collegati"), el("option", { value: "ignorato" }, "Ignorati"), el("option", { value: "" }, "Tutti"));
    const fTesto = el("input", { type: "search", placeholder: "Cerca nell'oggetto o nel mittente" });
    c.append(el("div", { class: "row" }, bottone, fArea, fStato, fTesto), esito);
    const lista = el("div"); c.append(lista);
    function disegna() {
      lista.replaceChildren();
      const t = fTesto.value.trim().toLowerCase();
      const f = mess.filter((x) => (!fArea.value || (x.aree || []).includes(fArea.value)) && (!fStato.value || x.stato === fStato.value)
        && (!t || ((x.oggetto || "") + " " + (x.mittente || "")).toLowerCase().includes(t)));
      if (!f.length) { lista.append(el("p", { class: "muted" }, "Nessun messaggio con questi filtri.")); return; }
      lista.append(tabellaGC([
        { t: "Data", v: (x) => dataBr(x.data) },
        { t: "Da", forte: true, v: (x) => x.mittente || "" },
        { t: "Oggetto", v: (x) => x.oggetto || "(senza oggetto)" },
        { t: "Perché è qui", v: (x) => ((x.regole || []).length ? (x.regole || []).slice(0, 4).join(", ") : (x.nota || "trovato da Gmail")) },
        { t: "Allegati", v: (x) => (x.n_allegati ? x.n_allegati + (x.allegati_da_cestinare ? " (" + x.allegati_da_cestinare + " da cestinare)" : "") : "") },
        { t: "Stato", v: (x) => etichettaGC({ da_leggere: "da leggere", letto: "letto", collegato: "collegato", ignorato: "ignorato" }[x.stato] || x.stato, x.stato === "da_leggere" ? "rosso" : "neutro") },
      ], f, { dettaglio: async (x, box) => {
        box.replaceChildren(el("p", { class: "muted" }, "Carico il testo…"));
        const r = await db.from("posta_messaggi").select("testo,nota,regole,aree").eq("message_id", x.message_id).limit(1);
        box.replaceChildren();
        const d = (r.data || [])[0] || {};
        box.append(el("p", { class: "muted" }, "Aree: " + ((d.aree || []).join(", ") || "—") + " · parole: " + ((d.regole || []).join(", ") || "—") + (d.nota ? " · " + d.nota : "")));
        box.append(el("pre", { style: "white-space:pre-wrap;max-height:22rem;overflow:auto;margin:.4rem 0" }, d.testo || "(il messaggio non ha testo)"));
        const al2 = await db.from("posta_allegati").select("id,nome,dimensione,drive_id,percorso_storage,giudizio,motivo").eq("message_id", x.message_id).order("id"), ll = al2.data || [];
        if (ll.length) box.append(tabellaGC([
          { t: "Allegato", forte: true, v: (y) => y.nome }, { t: "Giudizio", v: (y) => etichettaGC(...(giudizio[y.giudizio] || [y.giudizio, "neutro"])) },
          { t: "Motivo", v: (y) => y.motivo || "" },
          { t: "", az: true, v: (y) => y.percorso_storage
            ? pulsanteGC("Apri", () => apriOriginaleStorage(y.percorso_storage, y.nome, false))
            : ((y.documento_id || y.drive_id) ? el("a", { href: originaleArchivioDocumentoUrl(y.documento_id, y.drive_id), target: "_blank", rel: "noopener" }, "Apri") : "") },
        ], ll));
        const cambia = async (stato, b) => { b.disabled = true; const u = await db.from("posta_messaggi").update({ stato }).eq("message_id", x.message_id); if (u.error) { avviso("Non riuscito: " + u.error.message); b.disabled = false; return; } x.stato = stato; disegna(); };
        box.append(el("div", { class: "row" }, pulsanteGC("Segna come letto", (b) => cambia("letto", b)), pulsanteGC("Ignora", (b) => cambia("ignorato", b)), pulsanteGC("Rimetti da leggere", (b) => cambia("da_leggere", b))));
      } }));
    }
    [fArea, fStato, fTesto].forEach((e) => e.addEventListener(e === fTesto ? "input" : "change", disegna));
    disegna();

    // Parole chiave: si accendono, si spengono e si aggiungono senza toccare il codice (una parola non si cancella)
    const parole = el("details", { class: "card modulo-compatto" }, el("summary", {}, "Parole che la posta cerca (" + regole.filter((x) => x.attiva).length + " attive su " + regole.length + ")"),
      el("p", { class: "muted" }, "«Solo oggetto» = la parola si cerca solo nell'oggetto (per parole corte o comuni, come CU o rata). Per cambiare l'elenco: accendi o spegni, oppure aggiungi una parola."));
    const nuova = el("input", { type: "text", placeholder: "nuova parola o frase" });
    const nArea = el("select", {}, ...aree.map((a) => el("option", { value: a }, a)), el("option", { value: "Altro" }, "Altro"));
    const nSolo = el("label", {}, el("input", { type: "checkbox" }), " solo oggetto");
    parole.append(el("div", { class: "row" }, nuova, nArea, nSolo, pulsanteGC("Aggiungi", async (b) => {
      const v = nuova.value.trim().toLowerCase(); if (!v) return; b.disabled = true;
      const r = await db.from("posta_regole").insert({ parola: v, area: nArea.value, solo_oggetto: nSolo.firstChild.checked });
      if (r.error) { avviso("Non riuscito: " + (r.error.code === "23505" ? "questa parola c'è già" : r.error.message)); b.disabled = false; return; }
      caricaPostaLeggere();
    })));
    parole.append(tabellaGC([
      { t: "Parola", forte: true, v: (x) => x.parola }, { t: "Area", v: (x) => x.area }, { t: "Dove", v: (x) => (x.solo_oggetto ? "solo oggetto" : "oggetto e testo") },
      { t: "Stato", az: true, v: (x) => pulsanteGC(x.attiva ? "Attiva: spegni" : "Spenta: accendi", async (b) => {
        b.disabled = true; const r = await db.from("posta_regole").update({ attiva: !x.attiva }).eq("id", x.id);
        if (r.error) { avviso("Non riuscito: " + r.error.message); b.disabled = false; return; } x.attiva = !x.attiva; b.textContent = x.attiva ? "Attiva: spegni" : "Spenta: accendi"; b.disabled = false;
      }) },
    ], regole));
    c.append(parole);

    // Mittenti scartati: la ricerca li esclude, per accorciare la lista (si riattivano con un tocco; niente si cancella)
    const scarti = sc.data || [];
    const bloccoScarti = el("details", { class: "card modulo-compatto" }, el("summary", {}, "Mittenti scartati (" + scarti.filter((x) => x.attivo).length + " attivi)"),
      el("p", { class: "muted" }, "La ricerca non prende i messaggi di questi mittenti: sono avvisi automatici. Per riprenderli, spegni lo scarto. Per scartare un mittente nuovo, scrivi l'indirizzo (nome@sito.it) o il dominio (sito.it)."));
    const nuovoScarto = el("input", { type: "text", placeholder: "indirizzo o dominio da scartare" }), motivoScarto = el("input", { type: "text", placeholder: "perché (facoltativo)" });
    bloccoScarti.append(el("div", { class: "row" }, nuovoScarto, motivoScarto, pulsanteGC("Scarta", async (b) => {
      const v = nuovoScarto.value.trim().toLowerCase(); if (!v) return; b.disabled = true;
      const r = await db.from("posta_mittenti_scartati").insert({ mittente: v, motivo: motivoScarto.value.trim() || null });
      if (r.error) { avviso("Non riuscito: " + (r.error.code === "23505" ? "questo mittente è già nella lista" : r.error.message)); b.disabled = false; return; }
      caricaPostaLeggere();
    })));
    if (scarti.length) bloccoScarti.append(tabellaGC([
      { t: "Mittente", forte: true, v: (x) => x.mittente }, { t: "Perché", v: (x) => x.motivo || "" },
      { t: "Stato", az: true, v: (x) => pulsanteGC(x.attivo ? "Scartato: riprendi" : "Ripreso: scarta", async (b) => {
        b.disabled = true; const r = await db.from("posta_mittenti_scartati").update({ attivo: !x.attivo }).eq("id", x.id);
        if (r.error) { avviso("Non riuscito: " + r.error.message); b.disabled = false; return; } x.attivo = !x.attivo; b.textContent = x.attivo ? "Scartato: riprendi" : "Ripreso: scarta"; b.disabled = false;
      }) },
    ], scarti));
    c.append(bloccoScarti);
  }

