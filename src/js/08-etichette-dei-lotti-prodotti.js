  // ── Etichette dei lotti prodotti: anteprima, stampa e ristampa registrate ──
  let etProd = [], etStampe = new Map(), etOrig = new Map(), etIngr = new Map(), etProdotti = new Map(), etSchede = new Map();
  let etDaArchivio = null, etLettura = 0;
  function apriEtichettaLotto(x) {
    etDaArchivio = x.id;
    $("et-cerca").value = x.lotto_codice;
    vaiAPannello("etichette");
  }
  const memoLocale = { get: (k) => { try { return localStorage.getItem(k); } catch { return null; } }, set: (k, v) => { try { localStorage.setItem(k, v); } catch { /* */ } } };
  async function caricaEtichette() {
    avviso("");
    $("et-w").value = memoLocale.get("et_w") ?? "80"; $("et-h").value = memoLocale.get("et_h") ?? "210"; impostaModoStampa();
    // Prima le produzioni; poi ingredienti e prodotti SOLO delle ricette che servono (tappa 2, 23/11/2026: prima si leggevano tutti i 1.821 ingredienti anche con zero produzioni).
    const lettura = ++etLettura;
    $("et-lista").replaceChildren(el("p", { class: "muted" }, "Caricamento etichette…"));
    const produzioni = () => db.from("produzioni").select("id,lotto_codice,quantita,unita,destinazione,modalita,prodotto_registrato:web_dati->>product,conservazione_numero:web_dati->>storageEquipment,data_produzione,scadenza,stato,ricetta_id,ricetta:ricette(nome),ingredienti_registrati:produzioni_ingredienti(testo,esito,nome_nostro_id)").eq("stato", "registrata");
    const [ultime, scelta] = await Promise.all([
      produzioni().in("destinazione", ["riserve", "standard"]).order("id", { ascending: false }).limit(500),
      etDaArchivio == null ? Promise.resolve({data: []}) : produzioni().eq("id", etDaArchivio),
    ]);
    if (lettura !== etLettura) return;
    const erroreLotti = ultime.error || scelta.error;
    if (erroreLotti) { $("et-lista").replaceChildren(); avviso("Lettura non riuscita: " + erroreLotti.message); return; }
    const lotti = [...new Map([...lista(scelta.data), ...lista(ultime.data)].map((x) => [x.id, x])).values()];
    const ids = lotti.map((x) => x.id);
    const rid = [...new Set(lotti.map((x) => x.ricetta_id).filter(Boolean))], vuoto = Promise.resolve({ data: [], error: null });
    const [st, og, sc, ing, pd, al] = await Promise.all([
      ids.length ? tutteLePagine(() => db.from("etichette_stampe").select("produzione_id,tipo,copie,stampata_il").in("produzione_id", ids).order("id")) : vuoto,
      ids.length ? tutteLePagine(() => db.from("produzioni_origini").select("produzione_id,descrizione,lotto_fornitore,quantita,unita,fornitore,fattura,data_fattura,fattura_id,nome_nostro_id,nome_nostro").in("produzione_id", ids).order("produzione_id").order("riga_id")) : vuoto,
      ids.length ? tutteLePagine(() => db.from("produzioni_schede").select("produzione_id,schede").in("produzione_id", ids).order("produzione_id")) : vuoto,
      rid.length ? tutteLePagine(() => db.from("ricette_ingredienti").select("ricetta_id,testo,ordine,nome_nostro_id").in("ricetta_id", rid).order("ordine").order("id")) : vuoto,
      rid.length ? tutteLePagine(() => db.from("prodotti").select("ricetta_id,allergeni,allergeni_confermati,tracce").in("ricetta_id", rid).order("id")) : vuoto,
      db.from("allergeni").select("codice,nome"),
    ]);
    if (lettura !== etLettura) return;
    const errore = st.error || og.error || sc.error || ing.error || pd.error || al.error;
    if (errore) { $("et-lista").replaceChildren(); avviso("Lettura non riuscita: " + errore.message); return; }
    etSchede = new Map((sc.data || []).map((x) => [x.produzione_id, x.schede || {}]));
    etProd = lotti; etStampe = new Map(); (st.data || []).forEach((x) => etStampe.set(x.produzione_id, [...(etStampe.get(x.produzione_id) || []), x]));
    etOrig = new Map(); (og.data || []).filter((o) => Number(o.quantita) > 0).forEach((o) => etOrig.set(o.produzione_id, [...(etOrig.get(o.produzione_id) || []), o]));
    etIngr = new Map(); (ing.data || []).forEach((i) => etIngr.set(i.ricetta_id, [...(etIngr.get(i.ricetta_id) || []), i]));
    etProdotti = new Map((pd.data || []).map((x) => [x.ricetta_id, x]));
    alAll = al.data && al.data.length ? al.data : alAll;
    disegnaEtichette();
  }
  const TESTO_PRODUTTORE = "Prodotto da: Ceraldi Group SRL · Piazza Carità, 14 · 80134 Napoli · Tel. 081 552 3488";
  function ingredientiEtichetta(ingredienti, origini) {
    const gruppi = new Map();
    for (const i of ingredienti) {
      const testo = String(i.testo || "").trim();
      if (!testo) continue;
      const chiave = i.nome_nostro_id ? "id:" + i.nome_nostro_id : "testo:" + norm2(testo);
      if (!gruppi.has(chiave)) gruppi.set(chiave, { testo, forniture: new Map() });
    }
    for (const o of origini) {
      const testo = o.nome_nostro || o.descrizione || "Materia prima da identificare";
      const chiave = o.nome_nostro_id ? "id:" + o.nome_nostro_id : "prelievo:" + norm2(testo);
      if (!gruppi.has(chiave)) {
        const chiaveTesto = "testo:" + norm2(testo);
        gruppi.set(chiave, gruppi.get(chiaveTesto) || { testo, forniture: new Map() });
        gruppi.delete(chiaveTesto);
      }
      const gruppo = gruppi.get(chiave);
      if (o.nome_nostro) gruppo.testo = o.nome_nostro;
      const fornitore = (o.fornitore || "Fornitore da verificare").trim().replace(/^"(.*)"$/, "$1");
      const fattura = o.fattura ? "fattura n. " + o.fattura + (o.data_fattura ? " del " + data(o.data_fattura) : "") : "fattura da verificare";
      const riferimento = [fornitore, fattura, o.lotto_fornitore && "lotto " + o.lotto_fornitore].filter(Boolean).join(" · ");
      gruppo.forniture.set(JSON.stringify([o.fattura_id || fattura, fornitore, o.lotto_fornitore || ""]), riferimento);
    }
    return [...gruppi.values()].map(({ testo, forniture }) => ({ testo, forniture: [...forniture.values()] }));
  }
  function datiEtichetta(x) {
    const nome = (c) => (alAll.find((a) => a.codice === c) || { nome: c }).nome;
    const pd = etProdotti.get(x.ricetta_id);
    const ing = x.ingredienti_registrati?.length ? x.ingredienti_registrati : etIngr.get(x.ricetta_id) || [];
    let all = "DA CONFERMARE";
    if (pd && pd.allergeni_confermati && pd.allergeni !== null) { all = lista(pd.allergeni).length ? lista(pd.allergeni).map(nome).join(", ").toUpperCase() : "nessun allergene dichiarato"; if (lista(pd.tracce).length) all += " · Possibili tracce: " + lista(pd.tracce).map(nome).join(", "); }
    const sch = etSchede.get(x.id) || {}, trovati = (sch.allergeni || []).map(nome);
    if (trovati.length) all += (all === "DA CONFERMARE" ? " · " : " · ") + "Da schede tecniche: " + trovati.join(", ").toUpperCase();
    const daVerificare = (x.ingredienti_registrati || []).filter((i) => !["scaricato", "saltato"].includes(i.esito));
    const incomplete = daVerificare.length > 0 || lista(sch.mancanti).length > 0 || lista(sch.da_confermare).length > 0;
    if (incomplete) {
      all = all.replace("nessun allergene dichiarato", "allergeni da verificare");
      all += " · Verificare le schede degli ingredienti senza tracciabilità completa";
    }
    const ingredienti = ingredientiEtichetta(ing, etOrig.get(x.id) || []);
    return {
      titolo: prNomeLotto(x),
      lotto: x.lotto_codice,
      righe: [["Prodotto il", data(x.data_produzione)],
        ["Da consumarsi entro", x.scadenza ? data(x.scadenza) : "scadenza da definire"],
        ["Conservazione", prConservazione(x)],
        ["Quantità", prNum(x.quantita) + " " + prUnita(x.unita)]],
      titoloIngredienti: incomplete ? "Ingredienti da verificare" : "Ingredienti",
      ingredientiConOrigine: ingredienti.filter((i) => i.forniture.length),
      ingredientiSenzaOrigine: ingredienti.filter((i) => !i.forniture.length).map((i) => i.testo).join(", "),
      allergeni: all,
      mancanti: sch.mancanti || [],
      daConfermare: sch.da_confermare || [],
    };
  }
  function costruisciEtichetta(x) {
    const d = datiEtichetta(x); const L = el("div", { class: "et-label" });
    L.append(el("h4", {}, d.titolo), el("p", { class: "et-lotto" }, "Lotto ", el("b", {}, d.lotto)));
    L.append(el("dl", { class: "et-dati" }, d.righe.map(([k, v]) =>
      el("div", {}, el("dt", {}, k), el("dd", {}, v)))));
    const ingredienti = el("div", { class: "et-dichiarazione" }, el("b", {}, d.titoloIngredienti));
    for (const i of d.ingredientiConOrigine) ingredienti.append(el("div", { class: "et-ingrediente" },
      el("strong", {}, i.testo), i.forniture.map((f) => el("p", {}, f))));
    if (d.ingredientiSenzaOrigine || !d.ingredientiConOrigine.length) ingredienti.append(el("p", {}, d.ingredientiSenzaOrigine || "Da indicare"));
    L.append(ingredienti, el("div", { class: "et-dichiarazione" }, el("b", {}, "Allergeni"), el("p", {}, d.allergeni)));
    L.append(el("footer", {}, TESTO_PRODUTTORE));
    return L;
  }
