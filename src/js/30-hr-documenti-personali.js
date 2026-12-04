  // ── HR: Documenti personali ──
  // Legame documento → persona letto dentro i documenti (vista documenti_personali, migrazioni 0364-0366). Mai dal titolo del file.
  const DC_GRUPPI = ["Cedolini", "Bonifici", "CU", "Contratti", "Comunicazioni obbligatorie (Unilav)", "Dimissioni e dichiarazioni", "Formazione e attestati", "Fogli presenze", "Comunicazioni INPS", "Prospetti paghe e Libro unico", "TFR", "Curriculum", "Altri documenti"];
  let dcScelta = "", dcRighe = [], dcAperti = new Set(), dcLimite = 100;
  // Registro Protocollo (22/11/2026): sito a parte, collegato a questo database con la funzione registro-api. Il link non porta né invia PIN o token: il sito chiede il PIN da solo.
  // Si vede solo a chi può leggere i dati personali (utente ammesso, verificato dal database con ammesso()).
  const REGISTRO_PROTOCOLLO_URL = "https://ceraldicontabilita.github.io/registro-protocollo/";
  // Pulsante «Dati personali» nella barra: stesso indirizzo, solo per chi è ammesso (verificato dal database)
  async function mostraDatiPersonaliBarra() { const b = $("b-dati-personali"); if (!b) return; b.hidden = true; try { const r = await db.rpc("ammesso"); if (!r.error && r.data === true) b.hidden = false; } catch (e) { /* resta nascosto */ } }
  async function mostraRegistroProtocollo() {
    const box = $("dc-registro"); box.hidden = true; box.replaceChildren();
    const r = await db.rpc("ammesso"); if (r.error || r.data !== true) return;
    box.append(el("a", { class: "btn small sec", href: REGISTRO_PROTOCOLLO_URL, target: "_blank", rel: "noopener" }, "Dati personali / Registro Protocollo")); box.hidden = false;
  }
  async function caricaDocPers() {
    avviso("");
    mostraRegistroProtocollo();
    const r = await db.from("anagrafica_collaboratori").select("id,nominativo,attivo").order("nominativo").limit(500);
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const sel = $("dc-persona"); sel.replaceChildren(el("option", { value: "" }, "Scegli una persona"));
    const gruppo = (titolo, lista) => { if (!lista.length) return; const g = el("optgroup", { label: titolo }); lista.forEach((x) => g.append(el("option", { value: x.id }, x.nominativo))); sel.append(g); };
    gruppo("In forza", (r.data || []).filter((x) => x.attivo)); gruppo("Cessati", (r.data || []).filter((x) => !x.attivo));
    sel.append(el("option", { value: "__nessuna__" }, "Documenti senza persona"));
    if (dcScelta) sel.value = dcScelta;
    await caricaDocPersona();
  }
  async function caricaDocPersona() {
    dcScelta = $("dc-persona").value; dcRighe = []; dcAperti = new Set(); dcLimite = 100;
    if (!dcScelta) { disegnaDocPers(); return; }
    $("dc-corpo").textContent = "Carico…";
    const q = dcScelta === "__nessuna__"
      ? await tutteLePagine(() => db.from("documenti_senza_persona").select("*").order("anno_riferimento", { ascending: false, nullsFirst: false }).order("creato_il", { ascending: false }).order("documento_id"))
      : await tutteLePagine(() => db.from("documenti_personali").select("*").eq("dipendente_id", dcScelta).order("ordine", { ascending: false, nullsFirst: false }).order("documento_id"));
    if (q.error) { $("dc-corpo").textContent = ""; avviso("Lettura non riuscita: " + q.error.message); return; }
    dcRighe = dcScelta === "__nessuna__" ? q.data.map((x) => ({ ...x, gruppo: (x.categoria || "").replace(/^Personale - /, "") || "Altri documenti", periodo: x.anno_riferimento ? String(x.anno_riferimento) : "", multipla: false })) : q.data;
    disegnaDocPers();
  }
  function disegnaDocPers() {
    const box = $("dc-corpo"); box.replaceChildren(); $("dc-cifre").replaceChildren();
    if (!dcScelta) { box.append(el("p", { class: "muted" }, "Scegli una persona per vedere i suoi documenti.")); return; }
    const t = $("dc-cerca").value.trim().toLowerCase();
    const righe = dcRighe.filter((x) => !t || [x.periodo, x.nome_file, x.gruppo].filter(Boolean).join(" ").toLowerCase().includes(t));
    const gruppi = new Map(); righe.forEach((x) => { if (!gruppi.has(x.gruppo)) gruppi.set(x.gruppo, []); gruppi.get(x.gruppo).push(x); });
    const nomi = [...gruppi.keys()].sort((a, b) => { const i = DC_GRUPPI.indexOf(a), j = DC_GRUPPI.indexOf(b); return (i < 0 ? 99 : i) - (j < 0 ? 99 : j) || (a < b ? -1 : 1); });
    $("dc-cifre").append(cifreGC([["Documenti", String(righe.length)], ["Tipi", String(nomi.length)]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, t ? "Nessun documento con questa ricerca." : "Nessun documento per questa persona.")); return; }
    nomi.forEach((g) => {
      const lista = gruppi.get(g), d = el("details", { class: "card" });
      if (dcAperti.has(g) || t) d.open = true;
      d.addEventListener("toggle", () => { if (d.open) dcAperti.add(g); else dcAperti.delete(g); });
      d.append(el("summary", { style: "font-weight:700;font-size:1.05rem;min-height:44px;display:flex;align-items:center;cursor:pointer" }, g + " (" + lista.length + ")"));
      d.append(tabellaGC([
        { t: "Periodo", forte: true, v: (x) => x.periodo || "—" },
        { t: "Documento", v: (x) => String(x.nome_file || "").slice(0, 70) },
        { t: "Note", v: (x) => (x.multipla ? etichettaGC("Contiene più persone", "info") : "") },
        { t: "Originale", az: true, v: (x) => ((x.documento_id || x.drive_id) ? el("a", {class: "btn small sec", href: originaleArchivioDocumentoUrl(x.documento_id, x.drive_id), target: "_blank", rel: "noopener"}, "Apri originale") : etichettaGC("Originale da collegare", "giallo")) },
      ], lista.slice(0, dcLimite)));
      if (lista.length > dcLimite) { const b = el("button", { type: "button", class: "sec fp-b" }, "Mostra altri (" + (lista.length - dcLimite) + ")"); b.addEventListener("click", () => { dcLimite += 100; dcAperti.add(g); disegnaDocPers(); }); d.append(b); }
      box.append(d);
    });
  }
  $("dc-persona").addEventListener("change", caricaDocPersona); $("dc-cerca").addEventListener("input", disegnaDocPers);
