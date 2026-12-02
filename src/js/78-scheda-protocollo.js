  // ── Scheda protocollo: percorso di un documento (sola lettura) ──
  const PROTOCOLLO_TIPI = {
    documento: { nome: "Documento", tabella: "documenti", campi: "nome_file,tipo,categoria", voci: (x) => [["File", x.nome_file], ["Tipo", x.tipo], ["Categoria", x.categoria]] },
    fattura: { nome: "Fattura", tabella: "fatture", campi: "numero,data,totale,divisa,documento_id", voci: (x) => [["Numero", x.numero], ["Data", data(x.data)], ["Totale", protocolloImporto(x.totale, x.divisa)]] },
    f24: { nome: "F24", tabella: "f24", campi: "protocollo,data_versamento,saldo,documento_id", voci: (x) => [["Protocollo", x.protocollo], ["Data versamento", data(x.data_versamento)], ["Saldo", protocolloImporto(x.saldo)]] },
    movimento: { nome: "Movimento bancario", tabella: "movimenti_banca", campi: "data_contabile,descrizione,importo,estratto:estratti(documento_id)", voci: (x) => [["Data contabile", data(x.data_contabile)], ["Descrizione", x.descrizione], ["Importo", protocolloImporto(x.importo)]] },
    prima_nota: { nome: "Prima nota", tabella: "prima_nota", campi: "registro,data,importo,riferimento,annullato_il,movimento_id,fattura:fatture(documento_id)", voci: (x) => [["Registro", x.registro], ["Data", data(x.data)], ["Importo", protocolloImporto(x.importo)], ["Riferimento", x.riferimento], ["Stato", x.annullato_il && "Annullata"]] },
    fascicolo_credito: { nome: "Fascicolo credito", tabella: "crediti_fascicoli", chiave: "codice", campi: "codice,descrizione,esito,documento_fonte,documenti", voci: (x) => [["Codice", x.codice], ["Descrizione", x.descrizione], ["Esito", x.esito]] },
    avviso: { nome: "Avviso", tabella: "avvisi", campi: "tipo,scadenza,stato,documento_id", voci: (x) => [["Tipo", x.tipo], ["Scadenza", data(x.scadenza)], ["Stato", x.stato]] },
    ravvedimento: { nome: "Ravvedimento", tabella: "ravvedimenti_proposti", campi: "codice,anno,totale,stato,avviso:avvisi(documento_id)", voci: (x) => [["Codice tributo", x.codice], ["Anno", x.anno], ["Totale", protocolloImporto(x.totale)], ["Stato", x.stato]] },
  };
  const protocolloTipo = (tipo) => Object.hasOwn(PROTOCOLLO_TIPI, tipo) ? PROTOCOLLO_TIPI[tipo] : null;
  const protocolloImporto = (v, divisa) => v == null ? null : divisa && divisa !== "EUR" ? num(v, 2) + " " + divisa : euro(v);
  const protocolloRiga = (a, b) => el("div", { class: "row" }, el("span", {}, a), el("b", { style: "min-width:0;overflow-wrap:anywhere" }, b == null || b === "" ? "–" : String(b)));
  const protocolloIdentita = (tipo, id) => `${tipo}/${id}`;
  let protocolloRichiesta = 0;

  function protocolloRelazioni(tipo) {
    return db.from("collegamenti_bidirezionali").select("altro_tipo,altro_id,relazione,nota").eq("tipo", tipo).order("id");
  }

  async function protocolloDaAvvisi(documento) {
    const avvisi = await db.from("avvisi").select("id").eq("documento_id", documento);
    if (avvisi.error) return avvisi;
    return { data: lista(avvisi.data).map((x) => ({ altro_tipo: "avviso", altro_id: x.id, relazione: "Avviso di questo documento" })) };
  }

  function protocolloDettaglio(c, documento, visitati = []) {
    const tipo = protocolloTipo(c.altro_tipo);
    const nome = tipo ? tipo.nome : "Collegamento non riconosciuto";
    const testo = [nome, c.relazione, c.nota].filter(Boolean).join(" · ");
    const chiave = protocolloIdentita(c.altro_tipo, c.altro_id);
    if (!tipo || !c.altro_id || visitati.includes(chiave)) return el("p", { class: "muted" }, testo);
    const sezione = el("details", {}, el("summary", {}, testo));
    const corpo = el("div", { "aria-live": "polite" });
    sezione.append(corpo);
    let caricato = false;
    sezione.addEventListener("toggle", async () => {
      if (!sezione.open || caricato) return;
      caricato = true;
      corpo.textContent = "Carico il collegamento…";
      const { error } = await mostraCollegamentoProtocollo(c, documento, corpo, [...visitati, chiave]);
      if (error) caricato = false;
    });
    return sezione;
  }

  async function mostraCollegamentoProtocollo(c, documento, box, visitati) {
    const tipo = protocolloTipo(c.altro_tipo);
    const prove = c.altro_tipo === "prima_nota"
      ? db.from("prima_nota_prove").select("documento_id,tipo").eq("prima_nota_id", c.altro_id).eq("valido", true)
      : { data: [] };
    const [entita, relazioni, allegati] = await Promise.all([
      db.from(tipo.tabella).select(tipo.campi).eq(tipo.chiave || "id", c.altro_id).maybeSingle(),
      protocolloRelazioni(c.altro_tipo).eq("id_elemento", c.altro_id),
      prove,
    ]);
    box.replaceChildren();
    if (entita.error || !entita.data) {
      box.textContent = entita.error ? "Scheda non disponibile: " + entita.error.message : "Nessuna scheda disponibile per questo collegamento.";
      return entita;
    }
    const x = entita.data;
    box.append(...tipo.voci(x).filter(([, v]) => v != null && v !== "").map(([a, b]) => protocolloRiga(a, b)));
    const file = new Map();
    const aggiungi = (id, etichetta) => { if (id && id !== documento && !file.has(id)) file.set(id, etichetta); };
    const altri = [];
    for (const r of lista(relazioni.data)) {
      if (r.altro_tipo === "documento") aggiungi(r.altro_id, r.relazione || "Documento collegato");
      else if (!visitati.includes(protocolloIdentita(r.altro_tipo, r.altro_id))) altri.push(r);
    }
    if (c.altro_tipo === "documento") aggiungi(c.altro_id, "Documento collegato");
    aggiungi(x.documento_id, "Documento originale");
    aggiungi(x.estratto?.documento_id, "Estratto conto del movimento");
    aggiungi(x.fattura?.documento_id, "Fattura della registrazione");
    aggiungi(x.avviso?.documento_id, "Documento dell’avviso");
    aggiungi(x.documento_fonte, "Documento fonte del credito");
    lista(x.documenti).forEach((id) => aggiungi(id, "Documento del fascicolo"));
    lista(allegati.data).forEach((p) => aggiungi(p.documento_id, p.tipo || "Prova della prima nota"));
    if (x.movimento_id && !altri.some((r) => r.altro_tipo === "movimento" && String(r.altro_id) === String(x.movimento_id))
        && !visitati.includes(protocolloIdentita("movimento", x.movimento_id))) {
      altri.push({ altro_tipo: "movimento", altro_id: x.movimento_id, relazione: "Movimento della registrazione" });
    }
    for (const [id, etichetta] of file) box.append(pulsanteGC(etichetta, () => mostraProtocollo(id), "btn small"));
    box.append(...altri.map((r) => protocolloDettaglio(r, documento, visitati)));
    const errore = relazioni.error || allegati.error;
    if (errore) box.append(el("p", { class: "muted" }, "Collegamenti non letti: " + errore.message));
    else if (!file.size && !altri.length) box.append(el("p", { class: "muted" }, "Nessun altro documento collegato."));
    return { error: errore };
  }

  async function caricaProtocollo() {
    if (!$("pr-cerca-doc").dataset.legato) {
      $("pr-cerca-doc").dataset.legato = "1";
      $("pr-cerca-doc").oninput = async () => {
        const q = $("pr-cerca-doc").value.trim(); const box = $("pr-risultati"); box.textContent = "";
        if (q.length < 3) return;
        const r = await db.from("documenti").select("id,nome_file,tipo,categoria").ilike("nome_file", "%" + q + "%").limit(20);
        if ($("pr-cerca-doc").value.trim() !== q) return;
        if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
        if (!(r.data || []).length) { box.append(el("p", { class: "muted" }, "Nessun documento trovato.")); return; }
        r.data.forEach((d) => { const b = el("button", { type: "button", class: "btn small", style: "margin:3px 0" }, (d.nome_file || "(senza nome)") + " · " + (d.tipo || "")); b.addEventListener("click", () => mostraProtocollo(d.id)); box.append(b); });
      };
    }
    protocolloRichiesta += 1;
    $("pr-scheda").textContent = "";
  }
  async function mostraProtocollo(id) {
    const richiesta = ++protocolloRichiesta;
    const box = $("pr-scheda"); box.textContent = "Carico…";
    const [d, pos, rif, txt, colleg, avvisi, copia] = await Promise.all([
      db.from("documenti").select("nome_file,tipo,mime,dimensione,categoria,esito_lettura,motivo,anno_riferimento,creato_il,letto_il,guardato_il").eq("id", id).maybeSingle(),
      db.from("documenti_posizioni").select("drive_id,percorso,visto_il").eq("documento_id", id),
      db.from("documenti_riferimenti").select("tipo,valore").eq("documento_id", id),
      db.from("documenti_testo").select("testo,pagine").eq("documento_id", id).maybeSingle(),
      db.from("documenti_collegati").select("altro_documento_id,relazione,altro_tipo,altro_id,nota").eq("documento_id", id),
      protocolloDaAvvisi(id),
      db.from("documenti_originali_storage").select("percorso").eq("documento_id", id).eq("stato", "verificato").maybeSingle(),
    ]);
    if (richiesta !== protocolloRichiesta) return;
    const err = [d, pos, rif, txt].find((x) => x.error);
    if (err) { box.textContent = "Non riuscito: " + err.error.message; return; }
    const x = d.data; box.textContent = "";
    if (!x) { box.append(el("p", { class: "muted" }, "Documento non trovato.")); return; }
    const riga = protocolloRiga;
    const originali = new Map();
    for (const p of lista(pos.data)) if (/^[A-Za-z0-9_-]+$/.test(p.drive_id || "")) originali.set(p.drive_id, p.percorso);
    const percorsoStorage = copia.data?.percorso;
    let apriOriginali;
    if (copia.error) {
      apriOriginali = [el("span", { class: "muted" }, "Verifica dell’originale temporaneamente non disponibile.")];
    } else if (percorsoStorage) {
      apriOriginali = [pulsanteGC("Apri originale", () => apriOriginaleStorage(percorsoStorage, x.nome_file, false), "btn small")];
    } else {
      apriOriginali = [...originali].map(([driveId, percorso]) => el("a", {
        class: "btn small", target: "_blank", rel: "noopener", href: "https://drive.google.com/file/d/" + encodeURIComponent(driveId) + "/view",
      }, originali.size > 1 && percorso ? "Recupera da Drive · " + percorso : "Recupera originale da Drive"));
      if (!apriOriginali.length) apriOriginali = [el("span", { class: "muted" }, "Originale da recuperare.")];
    }
    box.append(el("div", { class: "card" }, el("h2", { style: "margin-top:0" }, x.nome_file || "(senza nome)"),
      el("div", { class: "row" }, ...apriOriginali), el("h3", {}, "Provenienza e lettura"),
      riga("Tipo", x.tipo), riga("Formato", x.mime), riga("Categoria", x.categoria), riga("Esito lettura", x.esito_lettura), riga("Motivo", x.motivo),
      riga("Anno di riferimento", x.anno_riferimento), riga("Acquisito", x.creato_il), riga("Letto", x.letto_il), riga("Visto dal titolare", x.guardato_il)));
    box.append(el("div", { class: "card" }, el("h3", { style: "margin-top:0" }, "Archiviazione"),
      percorsoStorage ? riga("Supabase Storage", "Copia verificata") : null,
      ...(pos.data || []).map((p) => riga(p.percorso || "(senza percorso)", p.visto_il ? "visto " + p.visto_il : "")),
      !percorsoStorage && !(pos.data || []).length ? el("p", { class: "muted" }, "Nessuna posizione archiviata.") : null));
    box.append(el("div", { class: "card" }, el("h3", { style: "margin-top:0" }, "Collegamenti"),
      ...(rif.data || []).map((r) => riga(r.tipo, r.valore)),
      !(rif.data || []).length ? el("p", { class: "muted" }, "Nessun collegamento.") : el("span")));
    const unici = new Map();
    for (const c of [...lista(colleg.data), ...lista(avvisi.data)]) {
      if (c.altro_tipo === "documento" && c.altro_id === id) continue;
      unici.set(JSON.stringify([c.altro_tipo, c.altro_id, c.relazione, c.nota]), c);
    }
    const righeCol = [...unici.values()];
    const nomi = new Map();
    const ids = [...new Set(righeCol.map((c) => c.altro_documento_id).filter((d) => d && d !== id))];
    for (let i = 0; i < ids.length; i += 100) {
      const r = await db.from("documenti").select("id,nome_file").in("id", ids.slice(i, i + 100));
      if (richiesta !== protocolloRichiesta) return;
      for (const a of lista(r.data)) nomi.set(a.id, a.nome_file || "Documento senza nome");
    }
    const erroreLegami = colleg.error || avvisi.error;
    box.append(el("div", { class: "card" }, el("h3", { style: "margin-top:0" }, "Documenti collegati"),
      erroreLegami ? el("p", { class: "muted" }, "Lettura dei collegamenti incompleta: " + erroreLegami.message) : null,
      ...righeCol.map((c) => {
        const nome = nomi.get(c.altro_documento_id);
        return nome ? pulsanteGC([c.relazione, nome, c.nota].filter(Boolean).join(" · "), () => mostraProtocollo(c.altro_documento_id), "btn small")
          : protocolloDettaglio(c, id, [protocolloIdentita("documento", id)]);
      }),
      !righeCol.length && !erroreLegami ? el("p", { class: "muted" }, "Nessun documento collegato.") : null));
    box.append(el("div", { class: "card" }, el("h3", { style: "margin-top:0" }, "Testo letto"),
      el("p", { class: "muted", style: "white-space:pre-wrap" }, txt.data ? (txt.data.testo || "").slice(0, 800) + ((txt.data.testo || "").length > 800 ? " …" : "") : "Nessun testo letto."),
      txt.data ? el("span", { class: "muted" }, "Pagine: " + (txt.data.pagine ?? "–")) : el("span")));
  }

  // Apre la scheda protocollo di un documento da qualunque sezione (per esempio dai collegamenti).
  async function apriDocumento(id) {
    const z = SEZIONI.find((x) => x.schede.some((s) => s.pannello === "protocollo"));
    const s = z && z.schede.find((x) => x.pannello === "protocollo");
    if (!s) return;
    ricorda("scheda_" + z.id, s.id); sezione(z.id);
    await mostraProtocollo(id);
  }
  window.apriDocumento = apriDocumento;

