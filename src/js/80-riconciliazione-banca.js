  // ── Riconciliazione banca (sola lettura) ──
  // Riconciliazione banca (rifatta il 19/11/2026): ogni movimento dal 2026 ha una spiegazione da solo (vista banca_movimenti_spiegati:
  // fattura, prima nota, F24, PayPal, incasso POS, commissioni, stipendi). Si mostrano solo quelli senza spiegazione, raggruppati per tipo.
  const gruppoMovimento = (d) => {
    const t = String(d || "").replace(/\s+/g, " ").trim();
    let m;
    const senzaNumeri = (x) => x.split(" ").filter((w) => !/\d/.test(w)).join(" ").slice(0, 32).trim();
    if ((m = t.match(/^VS\.DISP\. RIF\. \S+ FAVORE (.+)$/i))) return "Bonifici a " + senzaNumeri(m[1]);
    if ((m = t.match(/^BON\.DA (.+)$/i))) return "Bonifici da " + senzaNumeri(m[1]);
    if (/^VERSAMENTO CONTANTI/i.test(t)) return "Versamenti di contanti";
    if (/^VOSTRO ASSEGNO/i.test(t)) return "Assegni emessi";
    return t.replace(/[0-9]{4,}.*/, "").slice(0, 32).trim() || "Altro";
  };
  async function caricaRiconc() {
    const box = $("rc-box"); box.textContent = "Carico…";
    // S1 dell'audit (0577): prima chiedeva 6.000 righe in una volta e ne riceveva 1.000 (limite del server): 1.000 movimenti e 163 da chiarire contro 2.032 e 360. Ora legge a pagine.
    const [r, verifiche] = await Promise.all([
      tutteLePagine(() => db.from("banca_movimenti_spiegati").select("id,data_contabile,importo,descrizione,spiegazione").order("data_contabile", { ascending: false }).order("id")),
      tutteLePagine(() => db.from("banca_verifiche_elenco").select("*").order("data_contabile", { ascending: false }).order("collegamento_id")),
    ]);
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || [], aperti = righe.filter((x) => !x.spiegazione);
    box.textContent = "";
    const giorniFa = (g) => new Date(Date.now() - g * 86400000).toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
    const vaiAiAperti = () => { const u = box.lastElementChild; if (u) u.scrollIntoView({ block: "start" }); };
    const oltre30 = aperti.filter((x) => x.data_contabile < giorniFa(30)), oltre90 = aperti.filter((x) => x.data_contabile < giorniFa(90));
    const piuVecchio = aperti.length ? aperti.reduce((m, x) => (x.data_contabile < m ? x.data_contabile : m), aperti[0].data_contabile) : null;
    box.append(cifreGC([["Movimenti dal 2026", String(righe.length)], ["Spiegati", String(righe.length - aperti.length)], ["Da chiarire", String(aperti.length), vaiAiAperti], ["Senza motivo da oltre 30 giorni", String(oltre30.length), vaiAiAperti], ["Senza motivo da oltre 90 giorni", String(oltre90.length), vaiAiAperti], ["Il più vecchio senza motivo", piuVecchio ? data(piuVecchio) : "nessuno"]]));
    // Quadratura degli estratti (logica di Dolibarr): saldo iniziale + movimenti = saldo finale; il saldo iniziale è il finale del precedente.
    const quad = el("div", {}); box.append(quad);
    Promise.resolve(db.from("estratti_quadratura").select("*").order("data_fine", { ascending: false })).then((q) => {
      if (q.error) { quad.append(el("p", { class: "muted" }, "Quadratura estratti non disponibile: " + q.error.message)); return; }
      const tutti = q.data || [], male = tutti.filter((x) => Math.abs(Number(x.differenza) || 0) >= 0.01 || Math.abs(Number(x.salto_rispetto_precedente) || 0) >= 0.01);
      const vivo = tutti[0] ? tutti.filter((x) => x.conto_id === tutti[0].conto_id) : [];
      const det = el("details", { class: "card" }, el("summary", { style: "font-weight:700;cursor:pointer" }, "Quadratura degli estratti: " + (tutti.length - male.length) + " su " + tutti.length + " quadrano" + (male.length ? " · " + male.length + " con un salto rispetto al precedente (estratto di un periodo precedente non caricato, non un errore di somma)" : "")));
      det.append(el("p", { class: "muted" }, "Per ogni estratto: saldo iniziale + movimenti caricati deve dare il saldo finale, e il saldo iniziale deve essere il finale del precedente. Qui il conto " + (vivo[0] ? (vivo[0].banca || "") + " …" + vivo[0].fine_iban : "") + ". Un estratto «provvisorio» è un periodo non ancora chiuso dalla banca."));
      det.append(cifreGC([["Estratti controllati", String(tutti.length)], ["Quadrano", String(tutti.length - male.length)], ["Con periodo mancante prima", String(male.length)], ["Saldo dell'ultimo estratto", soldi(vivo[0] ? vivo[0].saldo_finale : 0) + (vivo[0] ? " al " + data(vivo[0].data_fine) : "")]]));
      det.append(tabellaGC([
        { t: "Periodo", forte: true, v: (x) => data(x.data_inizio) + " – " + data(x.data_fine) + (x.provvisorio ? " · provvisorio" : "") },
        { t: "Saldo iniziale", n: true, v: (x) => soldi(x.saldo_iniziale) },
        { t: "Movimenti", n: true, v: (x) => soldi(x.movimenti) },
        { t: "Saldo finale", n: true, v: (x) => soldi(x.saldo_finale) },
        { t: "Quadra", v: (x) => (Math.abs(Number(x.differenza)) < 0.01 && Math.abs(Number(x.salto_rispetto_precedente) || 0) < 0.01 ? etichettaGC("sì", "fatto") : etichettaGC("differenza " + soldi(x.differenza) + (x.salto_rispetto_precedente ? " · salto " + soldi(x.salto_rispetto_precedente) : ""), "giallo")) },
      ], vivo.slice(0, 24), { clic: () => { location.hash = "#/s3/estratti-tutti"; } }));
      quad.append(det);
    });
    // «Come si legge»: che cosa vuol dire «spiegato» e quanti ne spiega ogni regola
    const conteggio = {}; righe.forEach((x) => { if (x.spiegazione) conteggio[x.spiegazione] = (conteggio[x.spiegazione] || 0) + 1; });
    const aiuto = el("div", { class: "card", hidden: "" });
    aiuto.append(el("p", {}, "Ogni movimento della banca deve avere un motivo. Il gestionale lo cerca da solo; qui restano solo quelli senza motivo."),
      el("p", { class: "muted" }, "Spiegati da: " + Object.entries(conteggio).sort((a, b) => b[1] - a[1]).map(([k, n]) => k + " " + n).join(" · ") + "."),
      el("p", { class: "muted" }, "Per chiarirne uno: collega la fattura da «Da collegare», oppure scrivilo in prima nota. I bonifici a un fornitore senza fattura collegata sono pagamenti da abbinare."));
    const bt = el("button", { type: "button", class: "small sec" }, "Come si legge");
    bt.addEventListener("click", () => { aiuto.hidden = !aiuto.hidden; bt.textContent = aiuto.hidden ? "Come si legge" : "Nascondi"; });
    box.append(el("div", { class: "row" }, bt), aiuto);
    if (verifiche.error) {
      box.append(el("p", { class: "avviso" }, "Verifiche documentali non disponibili: " + verifiche.error.message));
    } else if (verifiche.data.length) {
      const esiti = { documentato: "Documentata", confermato_titolare: "Confermata dal titolare", ripartizione_da_verificare: "Quota da verificare" };
      const daVerificare = verifiche.data.filter((v) => v.esito === "ripartizione_da_verificare").length;
      box.append(el("h3", {}, "Verifica delle quote fattura"), el("p", { class: "muted" },
        "Quote con riscontro registrato: " + verifiche.data.length + ". Ripartizioni da verificare: " + daVerificare + ". Apri la riga per consultare le prove."));
      box.append(tabellaGC([
        { t: "Fattura", forte: true, v: (v) => v.denominazione + " · " + v.numero },
        { t: "Data addebito", v: (v) => data(v.data_contabile) },
        { t: "Quota fattura", n: true, v: (v) => euro(v.quota) },
        { t: "Movimento banca", n: true, v: (v) => euro(v.importo_banca) },
        { t: "Imputazione", v: (v) => esiti[v.esito] || v.esito },
      ], verifiche.data, { dettaglio: (v, td) => {
        const d = el("div", { class: "fp-dett" }, el("p", {}, v.motivazione),
          el("p", {}, "Movimento " + v.movimento_id + " · " + v.descrizione),
          el("p", {}, (v.provvisorio ? "Lista movimenti provvisoria" : "Estratto conto") + " · " + (v.estratto || "Documento") + " · riga " + v.riga));
        const prova = (url, titolo) => d.append(el("a", { href: url, target: "_blank", rel: "noopener noreferrer" }, titolo), " ");
        if (v.fattura_drive_id) prova(originaleArchivioUrl(v.fattura_drive_id), "Fattura originale");
        if (v.estratto_drive_id) prova(originaleArchivioUrl(v.estratto_drive_id), "Estratto originale");
        if (v.lista_banca_url && v.lista_banca_url.startsWith("https://drive.google.com/")) prova(originaleArchivioUrlDaProvenienza(v.lista_banca_url), "Apri lista movimenti BPM");
        if (v.messaggio_url && v.messaggio_url.startsWith("https://mail.google.com/")) prova(v.messaggio_url, "Comunicazione e allegati");
        td.replaceChildren(d);
      } }));
    }
    if (!aperti.length) { box.append(el("p", { class: "muted" }, "Tutti i movimenti hanno una spiegazione.")); return; }
    const gruppi = new Map();
    aperti.forEach((x) => { const g = gruppoMovimento(x.descrizione); if (!gruppi.has(g)) gruppi.set(g, []); gruppi.get(g).push(x); });
    const lista = [...gruppi.entries()].map(([nome, mov]) => ({ nome, mov, netto: mov.reduce((t, x) => t + Number(x.importo), 0), lordo: mov.reduce((t, x) => t + Math.abs(Number(x.importo)), 0) }))
      .sort((a, b) => b.lordo - a.lordo);
    box.append(tabellaGC([
      { t: "Da chiarire", forte: true, v: (g) => g.nome },
      { t: "Movimenti", n: true, v: (g) => g.mov.length },
      { t: "Importo", n: true, v: (g) => el("b", {}, soldi(g.netto)) },
    ], lista.slice(0, 60), { classe: () => "giallo", dettaglio: (g, det) => {
      det.replaceChildren(tabellaGC([
        { t: "Data", forte: true, v: (x) => data(x.data_contabile) },
        { t: "Descrizione", v: (x) => x.descrizione || "" },
        { t: "Importo", n: true, v: (x) => soldi(x.importo) },
      ], g.mov.slice(0, 100)));
    } }));
    if (lista.length > 60) box.append(el("p", { class: "muted" }, "Mostrati 60 gruppi su " + lista.length + "."));
  }


