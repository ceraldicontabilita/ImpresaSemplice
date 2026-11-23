  // ── Scheda protocollo: percorso di un documento (sola lettura) ──
  async function caricaProtocollo() {
    if (!$("pr-cerca-doc").dataset.legato) {
      $("pr-cerca-doc").dataset.legato = "1";
      $("pr-cerca-doc").oninput = async () => {
        const q = $("pr-cerca-doc").value.trim(); const box = $("pr-risultati"); box.textContent = "";
        if (q.length < 3) return;
        const r = await db.from("documenti").select("id,nome_file,tipo,categoria").ilike("nome_file", "%" + q + "%").limit(20);
        if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
        if (!(r.data || []).length) { box.append(el("p", { class: "muted" }, "Nessun documento trovato.")); return; }
        r.data.forEach((d) => { const b = el("button", { type: "button", class: "btn small", style: "margin:3px 0" }, (d.nome_file || "(senza nome)") + " · " + (d.tipo || "")); b.addEventListener("click", () => mostraProtocollo(d.id)); box.append(b); });
      };
    }
    $("pr-scheda").textContent = "";
  }
  async function mostraProtocollo(id) {
    const box = $("pr-scheda"); box.textContent = "Carico…";
    const [d, pos, rif, txt, colleg] = await Promise.all([
      db.from("documenti").select("nome_file,tipo,mime,dimensione,categoria,esito_lettura,motivo,anno_riferimento,creato_il,letto_il,guardato_il").eq("id", id).maybeSingle(),
      db.from("documenti_posizioni").select("drive_id,percorso,visto_il").eq("documento_id", id),
      db.from("documenti_riferimenti").select("tipo,valore").eq("documento_id", id),
      db.from("documenti_testo").select("testo,pagine").eq("documento_id", id).maybeSingle(),
      db.from("documenti_collegati").select("altro_documento_id,relazione,direzione,altro_tipo,altro_id,fonte,nota").eq("documento_id", id).limit(300),
    ]);
    const err = [d, pos, rif, txt].find((x) => x.error);
    if (err) { box.textContent = "Non riuscito: " + err.error.message; return; }
    const x = d.data; box.textContent = "";
    if (!x) { box.append(el("p", { class: "muted" }, "Documento non trovato.")); return; }
    const riga = (a, b) => el("div", { class: "row" }, el("span", {}, a), el("b", {}, b == null || b === "" ? "–" : String(b)));
    box.append(el("div", { class: "card" }, el("h2", { style: "margin-top:0" }, x.nome_file || "(senza nome)"),
      el("h3", {}, "Provenienza e lettura"),
      riga("Tipo", x.tipo), riga("Formato", x.mime), riga("Categoria", x.categoria), riga("Esito lettura", x.esito_lettura), riga("Motivo", x.motivo),
      riga("Anno di riferimento", x.anno_riferimento), riga("Acquisito", x.creato_il), riga("Letto", x.letto_il), riga("Visto dal titolare", x.guardato_il)));
    box.append(el("div", { class: "card" }, el("h3", { style: "margin-top:0" }, "Archiviazione"),
      ...(pos.data || []).map((p) => riga(p.percorso || "(senza percorso)", p.visto_il ? "visto " + p.visto_il : "")),
      !(pos.data || []).length ? el("p", { class: "muted" }, "Nessuna posizione archiviata.") : el("span")));
    box.append(el("div", { class: "card" }, el("h3", { style: "margin-top:0" }, "Collegamenti"),
      ...(rif.data || []).map((r) => riga(r.tipo, r.valore)),
      !(rif.data || []).length ? el("p", { class: "muted" }, "Nessun collegamento.") : el("span")));
    // Documenti collegati nei due sensi (tabella collegamenti): si passa da un documento all'altro.
    const righeCol = colleg.error ? [] : (colleg.data || []);
    const altri = await (async () => {
      const ids = [...new Set(righeCol.map((c) => c.altro_documento_id).filter(Boolean))];
      if (!ids.length) return {};
      const r = await db.from("documenti").select("id,nome_file,categoria").in("id", ids.slice(0, 200));
      return Object.fromEntries((r.data || []).map((x) => [x.id, x]));
    })();
    box.append(el("div", { class: "card" }, el("h3", { style: "margin-top:0" }, "Documenti collegati"),
      colleg.error ? el("p", { class: "muted" }, "Non riuscito: " + colleg.error.message) : el("span"),
      ...righeCol.map((c) => {
        const a = c.altro_documento_id && altri[c.altro_documento_id];
        const testo = c.relazione + " · " + (a ? (a.nome_file || "(senza nome)") : c.altro_tipo + " " + c.altro_id) + (c.nota ? " · " + c.nota : "");
        if (!a) return el("p", { class: "muted", style: "margin:2px 0" }, testo);
        const b = el("button", { type: "button", class: "btn small", style: "margin:3px 0;text-align:left" }, testo);
        b.addEventListener("click", () => mostraProtocollo(a.id));
        return b;
      }),
      !righeCol.length && !colleg.error ? el("p", { class: "muted" }, "Nessun documento collegato.") : el("span")));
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

