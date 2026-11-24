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
    const r = await tutteLePagine(() => db.from("banca_movimenti_spiegati").select("id,data_contabile,importo,descrizione,spiegazione").order("data_contabile", { ascending: false }).order("id"));
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || [], aperti = righe.filter((x) => !x.spiegazione);
    box.textContent = "";
    box.append(cifreGC([["Movimenti dal 2026", String(righe.length)], ["Spiegati", String(righe.length - aperti.length)], ["Da chiarire", String(aperti.length)]]));
    // «Come si legge»: che cosa vuol dire «spiegato» e quanti ne spiega ogni regola
    const conteggio = {}; righe.forEach((x) => { if (x.spiegazione) conteggio[x.spiegazione] = (conteggio[x.spiegazione] || 0) + 1; });
    const aiuto = el("div", { class: "card", hidden: "" });
    aiuto.append(el("p", {}, "Ogni movimento della banca deve avere un motivo. Il gestionale lo cerca da solo; qui restano solo quelli senza motivo."),
      el("p", { class: "muted" }, "Spiegati da: " + Object.entries(conteggio).sort((a, b) => b[1] - a[1]).map(([k, n]) => k + " " + n).join(" · ") + "."),
      el("p", { class: "muted" }, "Per chiarirne uno: collega la fattura da «Da collegare», oppure scrivilo in prima nota. I bonifici a un fornitore senza fattura collegata sono pagamenti da abbinare."));
    const bt = el("button", { type: "button", class: "small sec" }, "Come si legge");
    bt.addEventListener("click", () => { aiuto.hidden = !aiuto.hidden; bt.textContent = aiuto.hidden ? "Come si legge" : "Nascondi"; });
    box.append(el("div", { class: "row" }, bt), aiuto);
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

