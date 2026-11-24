  // ── Coerenza POS: XML elettronico contro POS del giorno (vista coerenza_pos_giornaliera) ──
  let coerenzaGiorni = [];
  // Lista dei giorni «da verificare» (battuto sotto il POS). Senza note né tasto «controllato» (richiesta del titolare, 19/11/2026):
  // la tabella coerenza_pos_controlli resta nel database con i controlli già fatti, ma la pagina non la usa più.
  function disegnaDaControllare() {
    const l = $("lista-da-controllare"); l.replaceChildren();
    const giorni = coerenzaGiorni.filter((x) => x.esito === "da_verificare" && String(x.data) >= "2026-01-01");
    $("co-titolo-controllare").textContent = "Da controllare · " + giorni.length + (giorni.length === 1 ? " giorno" : " giorni");
    if (!giorni.length) { l.append(el("p", { class: "muted" }, "Nessun giorno da controllare.")); return; }
    l.append(tabellaGC([
      { t: "Giorno", forte: true, v: (g) => data(g.data) },
      { t: "XML", n: true, v: (g) => euro(g.xml_elettronico) },
      { t: "POS", n: true, v: (g) => (Number(g.pos_giorni_uniti || 0) > 0 ? euro(g.pos_totale) + " (con " + euro(g.pos_giorni_uniti) + " dei giorni prima)" : euro(g.pos_totale)) },
      { t: "Differenza", n: true, v: (g) => el("b", {}, euro(g.differenza)) },
      { t: "Motivo", v: motivoBreveCoerenza },
    ], giorni, { classe: () => "rosso" }));
  }
  // Credito verso SumUp (0588): vista pos_crediti_sumup. Niente da scrivere a mano: l'incassato viene dalle API SumUp, l'accredito dal resoconto SumUp.
  async function disegnaCreditoSumup() {
    const box = $("co-sumup"); box.replaceChildren();
    const { data: r, error } = await tutteLePagine(() => db.from("pos_crediti_sumup").select("*").order("data", { ascending: false }));
    if (error) { box.append(el("p", { class: "muted" }, "Lettura non riuscita: " + error.message)); return; }
    const righe = r || [], somma = (k, f = () => true) => righe.filter(f).reduce((t, x) => t + Number(x[k] || 0), 0);
    const aperti = righe.filter((x) => x.stato !== "accreditato");
    box.append(cifreGC([["Incassato SumUp", euro(somma("vendite"))], ["Accreditato", euro(somma("accreditato"))], ["Commissioni", euro(somma("commissione"))], ["Credito aperto", euro(somma("credito_aperto")) + (aperti.length ? " (" + aperti.length + " giorni)" : "")]]));
    const mancanti = righe.filter((x) => x.stato === "mancante");
    if (mancanti.length) box.append(el("p", { class: "avviso-r" }, mancanti.length + " giorni senza accredito anche se il resoconto SumUp li copre: da controllare."));
    const stato = (x) => (x.stato === "accreditato" ? etichettaGC("Accreditato il " + data(x.accreditato_il), "fatto") : x.stato === "mancante" ? etichettaGC("Accredito mancante", "rosso") : etichettaGC("In attesa del resoconto", "giallo"));
    box.append(tabellaGC([
      { t: "Giorno", forte: true, v: (x) => data(x.data) }, { t: "Incassato", n: true, v: (x) => euro(x.vendite) },
      { t: "Accreditato", n: true, v: (x) => (x.accreditato === null || x.accreditato === undefined ? "" : euro(x.accreditato)) },
      { t: "Commissione", n: true, v: (x) => (x.commissione === null || x.commissione === undefined ? "" : euro(x.commissione) + " (" + String(x.commissione_perc).replace(".", ",") + " %)") },
      { t: "Stato", v: stato },
    ], righe.slice(0, 20)));
    if (righe.length > 20) box.append(el("p", { class: "muted" }, "Mostrati gli ultimi 20 giorni su " + righe.length + "."));
  }
  const ESITO_COERENZA = {
    quadra: ["Quadra", ""],
    coerente_xml_sopra: ["Coerente", ""],
    da_verificare: ["Da verificare", "rosso"],
    pos_senza_xml: ["In attesa XML", "giallo"],
    senza_corrispettivo: ["Senza corrispettivo", "info"],
    chiusa_col_giorno_dopo: ["Chiusa col giorno dopo", "giallo"],
    fonte_bancaria_mancante: ["Estratto mancante", "giallo"],
  };
  // Motivo in due parole (richiesta del titolare, 19/11/2026). «Battuto» = incasso dell'XML (chiusura del registratore telematico).
  // Il testo lungo resta nel database (colonna motivo); qui si mostra solo il confronto: > corretto, < da controllare.
  const motivoBreveCoerenza = (g) => {
    const m = String(g.motivo || "");
    if (g.esito === "coerente_xml_sopra") return "Battuto > POS";
    if (g.esito === "quadra") return "Battuto = POS";
    if (g.esito === "da_verificare") return /più basso/.test(m) ? "Battuto < POS" : "Senza POS";
    if (g.esito === "pos_senza_xml") return "POS senza battuto";
    if (g.esito === "senza_corrispettivo") return "Nessun battuto: non è un errore";
    if (g.esito === "chiusa_col_giorno_dopo") return "Chiusa il giorno dopo";
    if (g.esito === "fonte_bancaria_mancante") return "Estratto mancante";
    return m;
  };
  async function caricaCoerenza() {
    avviso("");
    const { data: d, error } = await db.from("coerenza_pos_giornaliera").select("*").order("data", { ascending: false });
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    coerenzaGiorni = d || [];
    disegnaDaControllare();
    disegnaCreditoSumup();
    const sel = $("mese-coerenza"); const prima = sel.value; sel.replaceChildren();
    const mesi = [...new Set(coerenzaGiorni.map((x) => String(x.data).slice(0, 7)))];
    if (!mesi.length) { sel.append(el("option", { value: "" }, "Nessun dato")); $("lista-coerenza").replaceChildren(); return; }
    mesi.forEach((m) => sel.append(el("option", { value: m }, nomeMese(m))));
    if (mesi.includes(prima)) sel.value = prima;
    disegnaCoerenza();
  }
  function disegnaCoerenza() {
    const m = $("mese-coerenza").value; if (!m) return;
    const giorni = coerenzaGiorni.filter((x) => String(x.data).startsWith(m));
    const somma = (k) => giorni.reduce((s, x) => s + Number(x[k] || 0), 0);
    const daVerificare = giorni.filter((x) => x.esito === "da_verificare").length;
    $("co-xml").textContent = euro(somma("xml_elettronico"));
    // il POS dei giorni coperti dalla chiusura del giorno dopo sta già nella riga di chiusura: si toglie per non contarlo due volte
    const senzaCorr = giorni.filter((x) => x.esito === "senza_corrispettivo");
    const posSenza = senzaCorr.reduce((t, x) => t + Number(x.pos_totale || 0), 0);
    $("co-pos").textContent = euro(somma("pos_totale") - somma("pos_giorni_uniti") - posSenza);
    $("co-da-verificare").textContent = daVerificare + " di " + giorni.length;
    // Giorni senza corrispettivo: non c'è l'XML di riferimento, il POS (SumUp e altri) si mostra ma non si confronta e non è un errore (titolare, 21/11/2026).
    $("co-nota").textContent = [senzaCorr.length ? senzaCorr.length + (senzaCorr.length === 1 ? " giorno senza corrispettivo" : " giorni senza corrispettivo") + ": POS " + euro(posSenza) + " mostrato nella tabella ma non confrontato (nessun XML di riferimento), non è un errore." : "",
      giorni.filter((x) => x.esito === "fonte_bancaria_mancante").length ? "Dopo l'ultimo estratto bancario letto i giorni non hanno ancora un dato POS: non sono zero." : ""].filter(Boolean).join(" ");
    const l = $("lista-coerenza"); l.replaceChildren();
    if (!giorni.length) return;
    l.append(tabellaGC([
      { t: "Giorno", forte: true, v: (g) => data(g.data) },
      { t: "Esito", v: (g) => { const [testo, colore] = ESITO_COERENZA[g.esito] || [g.esito, ""];
        return etichettaGC(testo, colore || "fatto"); } },
      { t: "XML", n: true, v: (g) => euro(g.xml_elettronico) },
      { t: "POS", n: true, v: (g) => (Number(g.pos_giorni_uniti || 0) > 0 ? euro(g.pos_totale) + " (con " + euro(g.pos_giorni_uniti) + " dei giorni prima)" : euro(g.pos_totale)) },
      { t: "Differenza", n: true, v: (g) => g.differenza !== null && g.differenza !== undefined && g.esito !== "fonte_bancaria_mancante" ? euro(g.differenza) : "" },
      { t: "Motivo", v: motivoBreveCoerenza },
    ], giorni, { classe: (g) => (ESITO_COERENZA[g.esito] || [])[1] === "rosso" ? "rosso" : "" }));
  }

