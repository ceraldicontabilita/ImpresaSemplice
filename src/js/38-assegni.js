  // ── Assegni: movimenti «VOSTRO ASSEGNO N.» (vista assegni_banca), registro degli emessi, numeri mancanti ──
  const STATO_ASSEGNO = {
    riconciliato: ["Riconciliato", ""], collegato_in_parte: ["Collegato in parte", "giallo"],
    registrato_da_collegare: ["Registrato, da collegare", "giallo"], non_registrato: ["Non registrato", "giallo"],
    importo_diverso: ["Importo diverso", "rosso"], duplicato: ["Numero duplicato", "rosso"],
  };
  let assegniBanca = [], assegniNonTransitati = [], assegniMancanti = [], assegniProposte = [], assegniConferme = new Map(), assegniRapporto = new Map();
  let fornitoriAssegni = [], assegniProveStoriche = new Map();
  async function caricaAssegni() {
    avviso("");
    if (!fornitoriAssegni.length) { const fr = await tutteLePagine(() => db.from("fornitori_anagrafica").select("nome").order("nome").order("chiave")); fornitoriAssegni = [...new Set((fr.data || []).map((x) => x.nome).filter(Boolean))]; }
    const [ab, nt, nm, pr, cf, rp, storiche] = await Promise.all([
      tutteLePagine(() => db.from("assegni_banca").select("*").gte("data", "2026-01-01").order("data", { ascending: false }).order("movimento_id")),
      db.from("assegni_non_transitati").select("*").order("data_consegna").limit(500),
      db.from("assegni_numeri_mancanti").select("numero").order("numero", { ascending: false }).limit(500),
      tutteLePagine(() => db.from("banca_proposte_collegamento").select("*").not("numero_assegno", "is", null).order("fattura_id").order("movimento_id")),
      asLeggiConferme(),
      tutteLePagine(() => db.from("report_fatture_2026").select("numero,totale,movimenti").like("movimenti", "B,%").order("id")),
      db.from("assegni_prove_storiche").select("movimento_id,relazione,nota,documento_id,nome_file,percorso").order("documento_id"),
    ]);
    const errore = ab.error || nt.error || nm.error || pr.error || cf.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    assegniBanca = ab.data || []; assegniNonTransitati = nt.data || []; assegniMancanti = nm.data || []; assegniProposte = pr.data || [];
    assegniConferme = asMappaConferme(cf.data || []);
    assegniRapporto = new Map();
    (rp.data || []).forEach((x) => { const m = String(x.movimenti || "").match(/(\d{8,})\s*$/); if (m) assegniRapporto.set(m[1], x); });
    assegniProveStoriche = new Map();
    for (const prova of storiche.data || []) {
      const prove = assegniProveStoriche.get(prova.movimento_id) || [];
      prove.push(prova);
      assegniProveStoriche.set(prova.movimento_id, prove);
    }
    disegnaAssegni();
    if (storiche.error) avviso("Prove storiche non disponibili. Ricarica per riprovare.");
  }
  function disegnaAssegni() {
    const somma = assegniBanca.reduce((s, x) => s + Number(x.importo || 0), 0);
    const aperti = [], chiusi = [];
    for (const x of assegniBanca) (asDaRiconciliare(x, assegniConferme) ? aperti : chiusi).push(x);
    $("as-n").textContent = assegniBanca.length;
    $("as-tot").textContent = euro(somma);
    $("as-ric").textContent = chiusi.length + " di " + assegniBanca.length;
    $("as-aperti").textContent = aperti.length;
    $("as-nota").textContent = "Numeri letti dalle causali della banca («VOSTRO ASSEGNO N. …»). Con il foglio degli assegni emessi l'abbinamento a fattura è automatico: stesso numero, stesso importo; senza, importo uguale e un solo candidato è una proposta che conferma il titolare.";
    const perMovimento = new Map();
    assegniProposte.forEach((p) => perMovimento.set(p.movimento_id, [...(perMovimento.get(p.movimento_id) || []), p]));
    const confDi = (x) => asConfermaPendente(x, assegniConferme);
    const colonne = [
      { t: "Data", forte: true, v: (x) => data(x.data) },
      { t: "Numero", forte: true, v: (x) => x.numero },
      { t: "Stato", v: (x) => { const [testo, colore] = STATO_ASSEGNO[x.stato] || [x.stato, ""]; const conf = assegniConferme.get(x.movimento_id); const t = el("span", {});
        t.append(confDi(x) ? etichettaGC("Associazione da confermare", "giallo") : etichettaGC(testo, colore || "fatto"));
        if (conf && conf.confermato_il) t.append(etichettaGC("Confermata", "fatto")); return t; } },
      { t: "Dettaglio", v: (x) => { const conf = confDi(x); const w = el("div", {});
        if (!conf && asDaRiconciliare(x, assegniConferme) && asBeneficiarioManca(x)) {
          w.append(el("b", {}, "Beneficiario da identificare"), el("div", {}, AS_PROVA_BENEFICIARIO));
        } else {
          w.append(el("div", {}, x.fatture_fornitori || (x.beneficiario ? "Beneficiario " + x.beneficiario : "Nessuna fattura collegata")));
        }
        if (conf) {
          w.append(el("div", { class: "m" }, "Associata a: fatt. " + conf.fattura + " del " + data(conf.data_fattura) + " · " + conf.denominazione + " (importo uguale al centesimo, unica possibilità)"));
          if (conf.data_fattura && conf.data_fattura.slice(0, 4) < String(x.data).slice(0, 4)) w.append(el("div", { class: "m" }, "Fattura " + conf.data_fattura.slice(0, 4) + ": resta nella contabilità " + conf.data_fattura.slice(0, 4) + " (competenza); il pagamento è del " + String(x.data).slice(0, 4) + ", alla data del movimento in banca."));
        }
        if (x.stato === "collegato_in_parte")
          w.append(el("div", { class: "m" }, "Collegato " + euro(x.collegato) + " · Residuo da documentare " + euro(Number(x.importo) - Number(x.collegato))));
        for (const prova of assegniProveStoriche.get(x.movimento_id) || []) {
          const originale = prova.percorso
            ? pulsanteGC("Scarica XML storico", () => apriOriginaleStorage(prova.percorso, prova.nome_file, true), "btn small sec")
            : pulsanteGC("Scheda documento", () => mostraProtocollo(prova.documento_id), "btn small sec");
          w.append(el("div", { class: "m" }, prova.nota, " ", originale));
        }
        const rap = assegniRapporto.get(x.numero);
        if (rap && x.stato !== "riconciliato" && !conf) w.append(el("div", { class: "m" }, "Nel tuo foglio: fattura " + rap.numero + " di " + euro(rap.totale) + (x.stato === "non_registrato" ? " (la fattura non è ancora nel gestionale)" : "")));
        return w; } },
      { t: "Importo", n: true, v: (x) => el("b", {}, euro(x.importo)) },
      { t: "Azioni", az: true, v: (x) => { const conf = confDi(x); const w = el("span", {});
        if (conf) {
          const bc = pulsanteGC("Conferma associazione", async () => {
            bc.disabled = true;
            const { error } = await db.rpc("assegno_conferma", { p_collegamento: conf.collegamento_id });
            if (error) { bc.disabled = false; avviso("Non confermata: " + error.message); return; }
            await caricaAssegni();
          }, "btn small");
          const bn = pulsanteGC("Non è questa: ritira", async () => {
            bn.disabled = true;
            const { error } = await db.rpc("banca_scollega", { p_collegamento: conf.collegamento_id, p_motivo: "Associazione ritirata dal titolare: non è la fattura di questo assegno" });
            if (error) { bn.disabled = false; avviso("Non ritirata: " + error.message); return; }
            await caricaAssegni();
          }, "btn small sec");
          w.append(bc, " ", bn);
        } else if (x.stato !== "riconciliato") {
          (perMovimento.get(x.movimento_id) || []).slice(0, 3).forEach((p) => {
            const b = pulsanteGC("Collega fatt. " + p.numero_fattura + " · " + p.denominazione + (p.candidati_fattura > 1 || p.fatture_movimento > 1 ? " (più candidati)" : ""), async () => {
              b.disabled = true;
              const err = await collegaMovimento(p.movimento_id, p.fattura_id, "Assegno " + x.numero + ": importo uguale al centesimo, confermato dal titolare");
              if (err) { b.disabled = false; avviso("Non collegato: " + err.message); return; }
              await caricaAssegni();
            }, "btn small");
            w.append(b, " ");
          });
          if (x.assegno_id) w.append(el("a", { class: "btn small sec", href: "#/s3/registro-assegni/" + x.assegno_id, "aria-label": "Apri scheda assegno " + x.numero }, "Apri scheda"));
        }
        return w; } },
    ];
    const listaAperti = $("lista-assegni-aperti"), listaChiusi = $("lista-assegni");
    listaAperti.replaceChildren(aperti.length ? tabellaGC(colonne, aperti, {
      classe: (x) => STATO_ASSEGNO[x.stato]?.[1] === "rosso" ? "rosso" : "giallo",
    }) : el("p", { class: "muted" }, "Nessun assegno da riconciliare."));
    listaChiusi.replaceChildren(chiusi.length ? tabellaGC(colonne, chiusi) : el("p", { class: "muted" }, "Nessun assegno riconciliato."));
    // Assegni del carnet ancora da compilare (senza beneficiario e senza importo): si compilano qui, il gestionale lega la fattura in anticipo.
    const bianchi = assegniNonTransitati.filter((a) => !a.beneficiario && (a.importo === null || a.importo === undefined));
    const compilati = assegniNonTransitati.filter((a) => !bianchi.includes(a));
    const bl = $("lista-as-bianchi"); bl.replaceChildren();
    if (!bianchi.length) bl.append(el("p", { class: "muted" }, "Nessun assegno da compilare. Genera un carnet qui sopra."));
    else {
      const dl = el("datalist", { id: "as-fornitori-dl" }); fornitoriAssegni.forEach((f) => dl.append(el("option", { value: f }))); bl.append(dl);
      bl.append(tabellaGC([
        { t: "N.", forte: true, v: (a) => a.numero },
        { t: "Beneficiario", v: (a) => { const i = el("input", { type: "text", placeholder: "Fornitore", list: "as-fornitori-dl", autocomplete: "off", "aria-label": "Beneficiario dell'assegno " + a.numero }); a._ben = i; return i; } },
        { t: "Importo", v: (a) => { const i = el("input", { type: "text", inputmode: "decimal", placeholder: "0,00", "aria-label": "Importo dell'assegno " + a.numero }); a._imp = i; return i; } },
        { t: "Salva", az: true, v: (a) => { const b = pulsanteGC("Salva", async () => {
          const imp = Number(String(a._imp.value).trim().replace(/\./g, "").replace(",", "."));
          if (!a._ben.value.trim() || !Number.isFinite(imp) || imp <= 0) { avviso("Scrivi il beneficiario e l'importo."); return; }
          b.disabled = true;
          const { data: msg, error } = await db.rpc("assegno_compila", { p_numero: a.numero, p_beneficiario: a._ben.value.trim(), p_importo: imp, p_causale: null });
          if (error) { b.disabled = false; avviso("Non salvato: " + error.message); return; }
          avviso(String(msg || "Salvato."), true); await caricaAssegni();
        }, "btn small"); return b; } },
      ], bianchi));
    }
    const n = $("lista-as-non-transitati"); n.replaceChildren();
    if (compilati.length) n.append(tabellaGC([
      { t: "N.", forte: true, n: true, v: (a) => a.numero },
      { t: "Beneficiario", v: (a) => a.beneficiario || "" },
      { t: "Consegna", v: (a) => a.data_consegna ? data(a.data_consegna) : "non registrata" },
      { t: "Attesa", v: (a) => Number(a.giorni) > 7 ? etichettaGC("da " + a.giorni + " giorni", "giallo") : "" },
      { t: "Causale", v: (a) => a.causale || "" },
      { t: "Importo", n: true, v: (a) => a.importo === null ? "–" : el("b", {}, euro(a.importo)) },
    ], compilati, { classe: (a) => Number(a.giorni) > 7 ? "giallo" : "" }));
    if (!compilati.length) n.append(el("p", { class: "muted" }, "Nessun assegno compilato in attesa."));
    const m = $("lista-as-mancanti"); m.replaceChildren();
    m.append(el("p", { class: "muted", style: "overflow-wrap:anywhere" }, assegniMancanti.length ? assegniMancanti.map((x) => x.numero).join(" · ") : "Nessun numero mancante."));
  }
  $("as-form-b").addEventListener("click", () => { const f = $("as-form"); f.hidden = !f.hidden; $("as-form-b").textContent = f.hidden ? "Registra un solo assegno" : "Nascondi"; });
  $("as-carnet-b").addEventListener("click", async () => {
    const primo = $("as-carnet").value.trim();
    if (!/^\d{4,15}$/.test(primo)) { avviso("Il numero ha solo cifre, con gli zeri iniziali (per esempio 0208771001)."); return; }
    $("as-carnet-b").disabled = true;
    const { data: n, error } = await db.rpc("assegni_genera_carnet", { p_primo: primo, p_quanti: 10 });
    $("as-carnet-b").disabled = false;
    if (error) { avviso("Non creato: " + error.message); return; }
    $("as-carnet-esito").textContent = n + " assegni creati, da " + primo + ". Compilali qui sotto quando li scrivi: il gestionale lega in anticipo la fattura.";
    $("as-carnet").value = ""; await caricaAssegni();
  });
  $("as-salva").addEventListener("click", async () => {
    const numero = $("as-numero").value.trim();
    if (!/^\d+$/.test(numero)) { avviso("Il numero assegno ha solo cifre, con gli zeri iniziali."); return; }
    const testoImporto = $("as-importo").value.trim().replace(",", ".");
    const importo = testoImporto === "" ? null : Number(testoImporto);
    if (importo !== null && !Number.isFinite(importo)) { avviso("Importo non valido."); return; }
    const riga = { numero, importo, beneficiario: $("as-beneficiario").value.trim() || null, data_consegna: $("as-consegna").value || null, causale: $("as-causale").value.trim() || null, stato: "emesso" };
    const { error } = await db.from("assegni").insert(riga);
    if (error) { avviso(/duplicate|unique/i.test(error.message) ? "Questo numero è già registrato." : "Non salvato: " + error.message); return; }
    ["as-numero", "as-importo", "as-beneficiario", "as-consegna", "as-causale"].forEach((id) => { $(id).value = ""; });
    await caricaAssegni();
  });

