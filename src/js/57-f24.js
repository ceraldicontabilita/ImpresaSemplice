  // ── F24 ───────────────────────────────────────────────────────────────────
  let f24Anno = [], f24Ids = null, f24Chiave = "", f24Banca = new Map(), f24Soli = [], f24ErroreBanca = "";

  async function f24CaricaDescrizioni(righe) {
    const codici = [...new Set(righe.map((r) => String(r.codice ?? "").trim()).filter(Boolean))];
    const gruppi = [];
    for (let i = 0; i < codici.length; i += 80) gruppi.push(codici.slice(i, i + 80));
    const risposte = await Promise.all(gruppi.map((gruppo) =>
      db.from("codici_tributo").select("tipo,codice,descrizione_ade,etichetta").in("codice", gruppo)));
    const catalogo = risposte.flatMap((r) => r.error ? [] : r.data || []);
    return new Map(catalogo.map((c) => [c.tipo + "|" + c.codice, c.descrizione_ade?.trim() || c.etichetta?.trim()]));
  }

  function f24DescrizioneVoce(riga, catalogo) {
    const sezione = String(riga.sezione || "").trim().toUpperCase();
    const tipo = sezione === "INPS" ? "causale_inps" : sezione === "INAIL" ? "voce_inail" : "codice_tributo";
    const descrizione = catalogo.get(tipo + "|" + String(riga.codice ?? "").trim());
    if (!descrizione) return "Descrizione non disponibile";
    const categoria = String(riga.categoria || "").toLowerCase();
    const dicitura = descrizione.replace(/^ravvedimento\s*[-–·:]\s*/i, "");
    let voce = "Tributo";
    if (/^sanzion[ei]\s+e\s+interessi\b/i.test(dicitura)) voce = "Sanzione e interessi";
    else if (categoria === "sanzione" || /^sanzion[ei]\b/i.test(dicitura)) voce = "Sanzione";
    else if (categoria === "interessi" || /^interessi\b/i.test(dicitura)) voce = "Interessi";
    else if (Number(riga.credito) > 0 && !Number(riga.debito)) voce = "Credito";
    else if (tipo === "causale_inps") voce = "Causale INPS";
    else if (tipo === "voce_inail") voce = "Voce INAIL";
    return voce + " · " + descrizione;
  }

  // Legame F24 ↔ banca (0648-0650): si legge da f24_banca_collegati; il legame si scrive da solo dove la coppia è sicura, il resto si collega a mano dal dettaglio.
  async function f24CaricaBanca() {
    const [a, b] = await Promise.all([tutteLePagine(() => db.from("f24_banca_collegati").select("*").order("movimento_id").order("f24_id")), tutteLePagine(() => db.from("f24_banca_movimenti_senza_f24").select("*").order("data_contabile", { ascending: false }).order("movimento_id"))]);
    f24ErroreBanca = (a.error || b.error)?.message || "";
    f24Banca = new Map((a.error ? [] : a.data || []).map((x) => [String(x.f24_id), x])); f24Soli = b.error ? [] : (b.data || []);
  }
  const f24BancaTag = (x) => { if (f24ErroreBanca) return etichettaGC("verifica non disponibile", "neutro"); const b = f24Banca.get(String(x.id)); if (b) return etichettaGC("in banca il " + data(b.data_contabile) + (b.certezza === "media" ? " (da confermare)" : ""), b.certezza === "media" ? "giallo" : "fatto"); if (Number(x.saldo) === 0) return etichettaGC("saldo zero", "neutro"); if (x.data_versamento < "2017-10-02") return etichettaGC("prima della banca", "neutro"); return etichettaGC("da collegare", "giallo"); };
  function f24BancaDettaglio(x, det) {
    const box = el("div", { class: "fp-dett" }); det.append(box);
    const disegna = () => { box.replaceChildren(); if (f24ErroreBanca) { box.textContent = "Collegamenti bancari non disponibili."; return; } const b = f24Banca.get(String(x.id));
      if (b) {
        if (b.documentale) {
          box.append(el("p", {}, b.fonte + " · Quota del modulo " + euro(b.quota) + " su un addebito di " + euro(b.importo) + " del " + data(b.data_contabile)));
        } else {
          box.append(el("p", {}, "Pagato in banca il " + data(b.data_contabile) + ": " + euro(b.importo) + " · " + b.descrizione + " (" + b.certezza + ")"));
        }
        box.append(pulsanteGC("Scollega", async (bt) => { if (!confirm(b.documentale ? "Scollegare dal movimento tutti i moduli di questa quietanza?" : "Scollegare questo F24 dal movimento di banca?")) return; bt.disabled = true; const r = await db.rpc("f24_scollega_banca", { p_f24: x.id }); if (r.error) { avviso("Non scollegato: " + r.error.message); bt.disabled = false; return; } await f24CaricaBanca(); disegnaF24(); }, "small sec"));
        return; }
      if (Number(x.saldo) === 0) { box.append(el("p", { class: "muted" }, "Saldo zero: compensato, nessun pagamento in banca.")); return; }
      if (x.data_versamento < "2017-10-02") { box.append(el("p", { class: "muted" }, "Prima dell'inizio degli estratti di banca (02/10/2017).")); return; }
      const out = el("div", {});
      box.append(el("p", {}, "Nessun movimento di banca collegato."), pulsanteGC("Cerca il movimento di banca", async (bt) => { bt.disabled = true; const c = await db.rpc("f24_movimenti_candidati", { p_f24: x.id }); bt.disabled = false; if (c.error) { avviso("Lettura non riuscita: " + c.error.message); return; }
        const cand = c.data || []; out.replaceChildren(); if (!cand.length) { out.append(el("p", { class: "muted" }, "Nessun movimento in uscita con lo stesso importo (" + euro(x.saldo) + ") vicino alla data: l'F24 è stato pagato da un altro conto o l'estratto manca.")); return; }
        out.append(tabellaGC([{ t: "Data", v: (z) => data(z.data) }, { t: "Giorni", n: true, v: (z) => z.giorni }, { t: "Importo", n: true, v: (z) => euro(z.importo) }, { t: "Dalla banca", v: (z) => z.descrizione },
          { t: "", az: true, v: (z) => pulsanteGC("Collega", async (b2) => { b2.disabled = true; const r = await db.rpc("f24_collega_banca_manuale", { p_f24: x.id, p_movimento: z.movimento_id }); if (r.error) { avviso("Non collegato: " + r.error.message); b2.disabled = false; return; } await f24CaricaBanca(); disegna(); f24DisegnaSoli(); avviso("F24 collegato al movimento.", true); }, "small") }], cand)); }, "small sec"), out); };
    disegna();
  }
  function f24DisegnaSoli() {
    const w = $("f24-soli"); w.replaceChildren();
    if (f24ErroreBanca) { w.append(el("p", { class: "msg" }, "Lettura dei collegamenti bancari non riuscita: " + f24ErroreBanca), pulsanteGC("Riprova", caricaF24, "small sec")); return; }
    if (!f24Soli.length) return;
    w.append(el("details", {}, el("summary", {}, "Pagamenti in banca senza F24 (" + f24Soli.length + ")"),
      el("p", { class: "muted" }, "Movimenti «I24 Agenzia Entrate», «F24 telematico» e «19 Imposte e Tasse» che nessun F24 letto spiega: l'F24 manca in archivio o va collegato a mano dalla sua riga."),
      tabellaGC([{ t: "Data", v: (z) => data(z.data_contabile) }, { t: "Importo", n: true, v: (z) => euro(z.importo) }, { t: "Dalla banca", v: (z) => z.descrizione }], f24Soli)));
  }
  async function caricaF24() {
    const copia = await listaCopia({ nome: "f24_senza_doppi", lista: "f24", tabella: "f24_elenco", colData: "data_versamento", colChiave: "id" });
    if (copia.error) { avviso("Lettura non riuscita: " + copia.error.message); return; }
    f24Anno = copia.data; f24Ids = null; f24Chiave = ""; await f24CaricaBanca();
    const anni = [...new Set(f24Anno.map((x) => x.data_versamento.slice(0, 4)))];
    const sel = $("f24-anno"); const prima = sel.value; sel.replaceChildren();
    anni.forEach((a) => sel.append(el("option", { value: a }, a)));
    if (anni.includes(prima)) sel.value = prima;
    const kp = chiavePratica("f24"); if (kp) await f24Pratica(kp); else disegnaF24();
  }
  // #/s6/f24/<codice>: codice atto (f24_codice_atto) o protocollo dell'F24. Solo lettura.
  async function f24Pratica(k) {
    const r = await db.from("f24_codice_atto").select("f24_id").eq("codice_atto", k).limit(200);
    if (r.error) { avviso("Ricerca per codice atto non riuscita: " + r.error.message); return; }
    const ids = new Set((r.data || []).map((x) => String(x.f24_id)));
    f24Anno.forEach((x) => { if (corrispondePratica(x, { chiave: k }) || String(x.protocollo || "").startsWith(k + "/")) ids.add(String(x.id)); });
    if (!f24Anno.some((x) => ids.has(String(x.id)))) { disegnaF24(); nessunaPratica(k); return; }
    f24Ids = ids; f24Chiave = k; conPratica({ chiave: k, ids }, disegnaF24);
  }
  function disegnaF24() {
    f24DisegnaSoli();
    const a = $("f24-anno").value, q = $("f24-cerca").value.trim().toLowerCase();
    const anno = f24Ids ? f24Anno.filter((x) => f24Ids.has(String(x.id))) : f24Anno.filter((x) => x.data_versamento.startsWith(a));
    $("f24-n").textContent = anno.length;
    $("f24-tot").textContent = euro(anno.reduce((s, x) => s + Number(x.saldo), 0));
    const l = $("f24-lista"); l.replaceChildren();
    const vis = f24Ids ? anno : anno.filter((x) => !q || (x.protocollo || "").toLowerCase().includes(q) || (x.sezioni || "").toLowerCase().includes(q));
    if (f24Ids) { const bt = el("button", { type: "button", class: "small sec" }, "Togli il filtro"); bt.addEventListener("click", () => { f24Ids = null; f24Chiave = ""; disegnaF24(); }); l.append(el("div", { class: "msg" }, "Pratica " + f24Chiave + ": " + vis.length + (vis.length === 1 ? " F24 " : " F24 "), bt)); }
    if (!vis.length) { l.append(el("p", { class: "muted" }, "Nessun F24 con questa scelta.")); return; }
    l.append(tabellaGC([
      { t: "Data", forte: true, v: (x) => data(x.data_versamento) },
      { t: "Canale", v: (x) => { const t = el("span", {}); if (x.canale === "sportello") t.append(etichettaGC("sportello", "info")); if (Number(x.saldo) === 0) t.append(etichettaGC("a saldo zero", "info")); if (Number(x.n_copie) > 0) t.append(etichettaGC(x.n_copie + (Number(x.n_copie) === 1 ? " copia" : " copie"), "neutro")); return t; } },
      { t: "Sezioni", v: (x) => x.sezioni || "" },
      { t: "Saldo", n: true, v: (x) => el("b", {}, euro(x.saldo)) },
      { t: "Banca", v: (x) => f24BancaTag(x) },
    ], vis, { dettaglio: async (x, det) => {
      det.textContent = "Carico…";
      const { data: r, error } = await db.from("f24_righe").select("*").eq("f24_id", x.id).order("riga");
      if (error) { det.textContent = ""; avviso("Lettura non riuscita: " + error.message); return; }
      const righe = r || [];
      const descrizioni = await f24CaricaDescrizioni(righe);
      const t2 = el("table"); det.replaceChildren(el("p", { class: "muted" }, "Protocollo " + x.protocollo + (x.modello > 1 ? " mod. " + x.modello : "") + (Number(x.n_copie) > 0 ? " · stessa operazione letta anche da " + x.n_copie + (Number(x.n_copie) === 1 ? " altro file" : " altri file") + " (non si contano due volte)" : "")), t2);
      tabella(t2, [["Sezione"], ["Codice"], ["Descrizione"], ["Riferimento"], ["Debito", 1], ["Credito", 1]],
        righe.map((y) => [y.sezione + (y.ente ? " " + y.ente : ""), y.codice || "", f24DescrizioneVoce(y, descrizioni), (y.mese ? String(y.mese).padStart(2, "0") + "/" : "") + (y.anno || ""), euro(y.debito), Number(y.credito) ? euro(y.credito) : ""]));
      if (x.documento_id || x.drive_id) det.append(el("a", { href: originaleArchivioDocumentoUrl(x.documento_id, x.drive_id), target: "_blank", rel: "noopener", class: "btn small" }, "Apri originale ›"));
      f24BancaDettaglio(x, det);
    } }));
  }

