  // ── Menu: prodotti ────────────────────────────────────────────────────────
  const ATTIVA = "Questa pagina si attiva quando le tabelle del Menu sono nel database.";
  let prodotti = [], ricette = [], categorie = [], allergeniElenco = [], prodottoAperto = null, importatiQromo = new Map(), letturaProdotti = 0;
  async function caricaCategorie() {
    const [c, a] = await Promise.all([db.from("menu_categorie").select("*").order("ordine"), db.from("allergeni").select("*").order("ordine")]);
    categorie = c.data || []; allergeniElenco = a.data || [];
  }
  async function caricaProdotti() {
    const numero = ++letturaProdotti;
    $("pr-scelta").hidden = true;
    const [{ data: d, error }, qromo] = await Promise.all([
      tutteLePagine(() => db.from("menu_prodotti_elenco").select("*").order("nome").order("id")),
      db.rpc("menu_importati_qromo"), caricaCategorie(),
    ]);
    if (numero !== letturaProdotti) return;
    if (error) { avviso(ATTIVA + " (" + error.message + ")"); prodotti = []; disegnaProdotti(); return; }
    prodotti = d || [];
    importatiQromo = new Map(lista(qromo.data).map((x) => [String(x.prodotto_id), x.esito]));
    const filtro = $("pr-categoria-filtro"), corrente = filtro.value;
    filtro.replaceChildren(el("option", { value: "" }, "Tutte le categorie"),
      ...categorie.map((c) => el("option", { value: c.id }, c.nome)));
    if (categorie.some((c) => String(c.id) === corrente)) filtro.value = corrente;
    disegnaProdotti();
  }
  function disegnaProdotti() {
    const normalizza = (valore) => String(valore || "").normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();
    const q = normalizza($("pr-cerca").value.trim()), f = $("pr-filtro").value;
    const categoria = $("pr-categoria-filtro").value, canale = $("pr-canale-filtro").value;
    const inMenu = prodotti.filter((x) => x.visibilita !== "nascosto");
    $("pr-n").textContent = inMenu.length; $("pr-dc").textContent = inMenu.filter((x) => lista(x.da_completare).length).length;
    const l = $("pr-lista"); l.replaceChildren();
    const vis = prodotti.filter((x) => {
      if (q && !normalizza([x.nome,x.codice,x.categoria].join(" ")).includes(q)) return false;
      if (categoria && String(x.categoria_id) !== categoria) return false;
      if (canale && x[canale] == null) return false;
      const nascosto = x.visibilita === "nascosto";
      const importato = importatiQromo.get(String(x.id));
      if (f === "qromo") return Boolean(importato);
      if (f === "qromo-revisione") return nascosto && importato === "inserito";
      if (f === "nascosti") return nascosto;
      if (f === "qualunque") return true;
      return !nascosto && (f === "tutti" || (f === "dc" ? lista(x.da_completare).length : x.origine === f));
    });
    if (!vis.length) { l.append(el("p", { class: "muted" }, prodotti.length ? "Nessun prodotto con questa ricerca." : "Nessun prodotto: aggiungilo da una ricetta o come prodotto che non produciamo.")); return; }
    vis.sort((a, b) => (a.categoria || "~").localeCompare(b.categoria || "~") || a.nome.localeCompare(b.nome));
    l.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => x.nome },
      { t: "Categoria", v: (x) => x.categoria || "Senza categoria" },
      { t: "Codice", v: (x) => x.codice },
      { t: "Origine", v: (x) => [x.origine === "ricetta" ? "Da ricetta" : "Prodotto diretto",
        importatiQromo.has(String(x.id)) ? "Qromo" : "",
        x.visibilita === "nascosto" && importatiQromo.get(String(x.id)) === "inserito" ? "Da revisionare" : x.visibilita !== "sempre" ? x.visibilita : ""].filter(Boolean).join(" · ") },
      { t: "Da completare", v: (x) => { const t = el("span", {}); lista(x.da_completare).forEach((d) => t.append(etichettaGC(d, "giallo"))); return t.childNodes.length ? t : ""; } },
      { t: "Banco", n: true, v: (x) => el("b", {}, x.prezzo_banco ? euro(x.prezzo_banco) : "—") },
      { t: "Sala", n: true, v: (x) => x.prezzo_tavolo ? euro(x.prezzo_tavolo) : "—" },
    ], vis, { classe: (x) => lista(x.da_completare).length ? "giallo" : "", clic: apriProdotto }));
  }
  async function sceltaRicetta() {
    const box = $("pr-scelta"); box.hidden = !box.hidden; if (box.hidden) return;
    const { data: d, error } = await db.from("ricette_elenco").select("id,nome,base_nome,semilavorato,prodotto_id,catalogo").is("prodotto_id", null).eq("semilavorato", false).eq("nascosta", false).order("nome");
    if (error) { avviso(ATTIVA + " (" + error.message + ")"); return; }
    ricette = lista(d).filter((r) => !r.catalogo || (!r.catalogo.consultazione && r.catalogo.ruolo === "vendibile"))
      .map((r) => ({ ...r, nome: r.catalogo?.nome || r.nome }));
    disegnaSceltaRicetta();
  }
  function disegnaSceltaRicetta() {
    const q = $("pr-cerca-r").value.trim().toLowerCase(), l = $("pr-lista-r"); l.replaceChildren();
    const vis = ricette.filter((r) => !q || r.nome.toLowerCase().includes(q));
    if (!vis.length) { l.append(el("p", { class: "muted" }, ricette.length ? "Nessuna ricetta con questa ricerca." : "Tutte le ricette sono già nel Menu (le preparazioni interne non ci vanno).")); return; }
    vis.slice(0, 60).forEach((r) => {
      const b = el("button", { type: "button", class: "inv" }); b.append(el("span", { class: "f" }, r.nome), el("span", { class: "m" }, r.base_nome ? "da " + r.base_nome : ""));
      b.addEventListener("click", async () => {
        b.disabled = true;
        const { data: id, error } = await db.rpc("menu_da_ricetta", { p_ricetta: r.id });
        if (error) { avviso("Non salvato: " + error.message); b.disabled = false; return; }
        await caricaProdotti(); const p = prodotti.find((x) => x.id === id); if (p) apriProdotto(p);
      });
      l.append(b);
    });
  }
  async function nuovoDiretto() {
    const nome = prompt("Nome del prodotto (per esempio: Caffè, Coca-Cola 33 cl)");
    if (!nome || !nome.trim()) return;
    const { data: id, error } = await db.rpc("menu_nuovo_diretto", { p_nome: nome.trim() });
    if (error) { avviso("Non salvato: " + error.message); return; }
    await caricaProdotti(); const p = prodotti.find((x) => x.id === id); if (p) apriProdotto(p);
  }
  function apriProdotto(x) {
    prodottoAperto = x; mostra("v-prodotto"); avviso("");
    const t = $("pp-testa"); t.replaceChildren(el("h1", {}, x.nome));
    const daQromo = importatiQromo.has(String(x.id));
    t.append(el("p", { class: "muted" }, [x.codice, daQromo ? "Scheda prodotto da Qromo" : ""].filter(Boolean).join(" · ")));
    if (x.ricetta_id) {
      const fonte = el("p", { class: "muted", role: "status" }, "Lettura della fonte della ricetta…");
      const a = el("button", { type: "button", class: "sec small" }, x.ricetta_nome ? "Apri «" + x.ricetta_nome + "»" : "Apri la ricetta");
      a.addEventListener("click", () => apriRicettaDaId(x.ricetta_id)); t.append(fonte, a);
      leggiFonteProdotto(x.ricetta_id, fonte, a);
    } else {
      t.append(el("p", { class: "muted" }, "Nessuna ricetta collegata."));
    }
    if (lista(x.da_completare).length) t.append(el("p", { class: "msg" }, "Da completare: " + lista(x.da_completare).join(", ") + "."));
    $("pp-nome").value = x.nome;
    const c = $("pp-cat"); c.replaceChildren(el("option", { value: "" }, "Senza categoria"));
    categorie.forEach((k) => c.append(el("option", { value: k.id }, k.nome))); c.value = x.categoria_id ?? "";
    impostaCampo($("pp-banco"), x.prezzo_banco); impostaCampo($("pp-tavolo"), x.prezzo_tavolo);
    $("pp-vis").value = x.visibilita; $("pp-orario").hidden = x.visibilita !== "orario";
    $("pp-dalle").value = (x.dalle || "").slice(0, 5); $("pp-alle").value = (x.alle || "").slice(0, 5);
    $("pp-sala").checked = x.sala; $("pp-asporto").checked = x.asporto; $("pp-bb").checked = x.bb;
    const scelti = new Set(x.allergeni || []), proposti = new Set(x.allergeni_proposti || []);
    $("pp-all-nota").textContent = x.allergeni === null || !x.allergeni_confermati
      ? (x.origine === "ricetta" ? "Non ancora confermati. Tratteggiati: proposti dagli ingredienti della ricetta, da controllare." : "Non ancora compilati: un dato mancante non vuol dire «nessun allergene».")
      : (scelti.size ? "Confermati." : "Confermato: nessun allergene.");
    if (x.allergeni === null) proposti.forEach((a) => scelti.add(a));
    const ch = $("pp-all"); ch.replaceChildren();
    allergeniElenco.forEach((a) => {
      const b = el("button", { type: "button", "data-codice": a.codice }, a.nome);
      b.classList.toggle("on", scelti.has(a.codice)); b.classList.toggle("prop", proposti.has(a.codice));
      b.addEventListener("click", () => { b.classList.toggle("on"); $("pp-all-ok").checked = true; }); ch.append(b);
    });
    $("pp-all-ok").checked = !!(x.allergeni_confermati && x.allergeni !== null);
  }
  async function leggiFonteProdotto(id, fonte, apri) {
    try {
      const { data: ricetta, error } = await db.from("ricette_elenco").select("fonte,nome,catalogo").eq("id", id).maybeSingle();
      if (error) throw error;
      fonte.textContent = ricetta?.fonte ? "Fonte della ricetta · " + ricetta.fonte : "Fonte della ricetta non registrata.";
      if (ricetta?.nome) apri.textContent = "Apri «" + titoloRicetta(ricetta) + "»";
    } catch {
      fonte.textContent = "Fonte della ricetta non disponibile in questo momento.";
    }
  }
  async function salvaProdotto() {
    const x = prodottoAperto; if (!x) return;
    const campi = {
      nome: $("pp-nome").value.trim(), categoria_id: $("pp-cat").value || null,
      prezzo_banco: valoreCampo($("pp-banco")), prezzo_tavolo: valoreCampo($("pp-tavolo")),
      visibilita: $("pp-vis").value, dalle: $("pp-vis").value === "orario" ? $("pp-dalle").value || null : null, alle: $("pp-vis").value === "orario" ? $("pp-alle").value || null : null,
      sala: $("pp-sala").checked, asporto: $("pp-asporto").checked, bb: $("pp-bb").checked,
    };
    // Salvare un prezzo non conferma gli allergeni: si mandano solo se confermati.
    if ($("pp-all-ok").checked) campi.allergeni = [...$("pp-all").querySelectorAll("button.on")].map((b) => b.dataset.codice);
    if (campi.prezzo_banco !== null && Number(campi.prezzo_banco) <= 0) { avviso("Il prezzo banco deve essere maggiore di zero, oppure vuoto."); return; }
    if (campi.prezzo_tavolo !== null && Number(campi.prezzo_tavolo) <= 0) { avviso("Il prezzo tavolo deve essere maggiore di zero, oppure vuoto."); return; }
    $("pp-salva").disabled = true;
    const { error } = await db.rpc("menu_salva_prodotto", { p_id: x.id, p_letto: x.aggiornato_il, p_campi: campi });
    $("pp-salva").disabled = false;
    if (error) { avviso("Non salvato: " + error.message); return; }
    await caricaProdotti(); const p = prodotti.find((y) => y.id === x.id); if (p) apriProdotto(p);
    avviso("Salvato.", true);
  }
  $("pp-cat-nuova").addEventListener("click", async () => {
    const nome = prompt("Nome della nuova categoria"); if (!nome || !nome.trim()) return;
    const { data: id, error } = await db.rpc("menu_nuova_categoria", { p_nome: nome.trim() });
    if (error) { avviso("Non salvato: " + error.message); return; }
    await caricaCategorie(); $("pp-cat").append(el("option", { value: id }, nome.trim())); $("pp-cat").value = id;
  });
  $("pp-vis").addEventListener("change", () => { $("pp-orario").hidden = $("pp-vis").value !== "orario"; });
  $("pp-salva").addEventListener("click", salvaProdotto);
  $("pr-cerca").addEventListener("input", disegnaProdotti); $("pr-filtro").addEventListener("change", disegnaProdotti);
  $("pr-categoria-filtro").addEventListener("change", disegnaProdotti);
  $("pr-canale-filtro").addEventListener("change", disegnaProdotti);
  $("pr-da-ricetta").addEventListener("click", sceltaRicetta); $("pr-cerca-r").addEventListener("input", disegnaSceltaRicetta);
  $("pr-diretto").addEventListener("click", nuovoDiretto);

