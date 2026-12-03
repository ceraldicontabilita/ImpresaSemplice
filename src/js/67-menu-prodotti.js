  // ── Menu: prodotti ────────────────────────────────────────────────────────
  const ATTIVA = "Questa pagina si attiva quando le tabelle del Menu sono nel database.";
  let prodotti = [], categorie = [], allergeniElenco = [], prodottoAperto = null, importatiQromo = new Map(), letturaProdotti = 0;
  async function caricaCategorie() {
    const [c, a] = await Promise.all([db.from("menu_categorie").select("*").order("ordine"), db.from("allergeni").select("*").order("ordine")]);
    categorie = c.data || []; allergeniElenco = a.data || [];
  }
  async function leggiImportatiQromo() {
    const { data, error } = await db.rpc("menu_importati_qromo");
    if (error) throw error;
    return new Map(lista(data).map((x) => [String(x.prodotto_id), x.esito]));
  }
  const nelCatalogoMenu = (x, importati) => importati.has(String(x.id)) ||
    Boolean(x.ricetta_id && x.visibilita !== "nascosto");
  async function leggiRicetteCatalogo() {
    const { data, error } = await tutteLePagine(() => db.from("ricette_elenco")
      .select("id,nome,catalogo,nascosta,semilavorato").order("id"));
    if (error) return { error };
    return { data: new Map(lista(data).map((r) => [String(r.id), r])) };
  }
  async function caricaProdotti() {
    const numero = ++letturaProdotti;
    const [{ data: d, error }, qromo, ricettario] = await Promise.all([
      tutteLePagine(() => db.from("menu_prodotti_elenco").select("*").order("nome").order("id")),
      leggiImportatiQromo().then((data) => ({ data }), (error) => ({ error })), leggiRicetteCatalogo(), caricaCategorie(),
    ]);
    if (numero !== letturaProdotti) return;
    if (error) { avviso(ATTIVA + " (" + error.message + ")"); prodotti = []; disegnaProdotti(); return; }
    if (qromo.error) {
      prodotti = []; importatiQromo = new Map(); disegnaProdotti();
      avviso("Impossibile leggere i prodotti importati da Qromo. Ricarica il Menu.");
      return;
    }
    if (ricettario.error) {
      prodotti = []; disegnaProdotti();
      avviso("Impossibile leggere le ricette vendibili. Ricarica il catalogo.");
      return;
    }
    importatiQromo = qromo.data;
    prodotti = lista(d).flatMap((p) => {
      const r = ricettario.data.get(String(p.ricetta_id));
      const q = importatiQromo.has(String(p.id));
      const vendibile = r && !r.nascosta && !r.semilavorato &&
        (!r.catalogo || (r.catalogo.ruolo === "vendibile" && !r.catalogo.consultazione));
      if (!vendibile && !q) return [];
      const famiglia = r && ricettario.data.get(String(r.catalogo?.padre || r.id));
      return [{
        ...p,
        titolo: q ? p.nome : r?.catalogo?.nome || p.nome,
        famiglia: famiglia?.catalogo?.nome || famiglia?.nome || "",
        famigliaId: famiglia?.id || null,
      }];
    });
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
    $("pr-n").textContent = prodotti.length; $("pr-dc").textContent = inMenu.filter((x) => lista(x.da_completare).length).length;
    const l = $("pr-lista"); l.replaceChildren();
    const vis = prodotti.filter((x) => {
      if (q && !normalizza([x.titolo, x.nome, x.codice, x.categoria, x.famiglia].join(" ")).includes(q)) return false;
      if (categoria && String(x.categoria_id) !== categoria) return false;
      if (canale && x[canale] == null) return false;
      const nascosto = x.visibilita === "nascosto";
      const importato = importatiQromo.get(String(x.id));
      if (f === "qromo") return Boolean(importato);
      if (f === "qromo-revisione") return nascosto && importato === "inserito";
      if (f === "nascosti") return nascosto;
      if (f === "ricetta") return Boolean(x.ricetta_id);
      if (f === "prezzi") return x.prezzo_banco == null || x.prezzo_tavolo == null;
      if (f === "dc") return !nascosto && lista(x.da_completare).length > 0;
      return f === "tutti" || (f === "vendita" && !nascosto);
    });
    if (!vis.length) { l.append(el("p", { class: "muted" }, prodotti.length ? "Nessun prodotto con questa ricerca." : "Le ricette da aggiungere si selezionano in Lotti › Ricette.")); return; }
    vis.sort((a, b) => (a.categoria || "~").localeCompare(b.categoria || "~") || a.titolo.localeCompare(b.titolo));
    const colonne = [
      { t: "Prodotto", forte: true, v: (x) => x.titolo },
      { t: "Categoria", v: (x) => x.categoria || "Senza categoria" },
      { t: "Codice", v: (x) => x.codice },
      { t: "Origine", v: (x) => [x.ricetta_id ? "Ricetta collegata" : "Prodotto diretto",
        importatiQromo.has(String(x.id)) ? "Qromo" : "",
        x.visibilita === "nascosto" && importatiQromo.get(String(x.id)) === "inserito" ? "Da revisionare" : x.visibilita !== "sempre" ? x.visibilita : ""].filter(Boolean).join(" · ") },
      { t: "Da completare", v: (x) => { const t = el("span", {}); lista(x.da_completare).forEach((d) => t.append(etichettaGC(d, "giallo"))); return t.childNodes.length ? t : ""; } },
      { t: "Banco", n: true, v: (x) => el("b", {}, x.prezzo_banco ? euro(x.prezzo_banco) : "—") },
      { t: "Sala", n: true, v: (x) => x.prezzo_tavolo ? euro(x.prezzo_tavolo) : "—" },
    ];
    const tabella = (righe) => tabellaGC(colonne, righe, { classe: (x) => lista(x.da_completare).length ? "giallo" : "", clic: apriProdotto });
    const gruppi = new Map();
    for (const p of vis) {
      const chiave = p.famigliaId ? "ricetta:" + p.famigliaId :
        importatiQromo.has(String(p.id)) ? "qromo:" + normalizza(p.titolo) : "prodotto:" + p.id;
      if (!gruppi.has(chiave)) gruppi.set(chiave, []);
      gruppi.get(chiave).push(p);
    }
    const singoli = [];
    for (const righe of gruppi.values()) {
      if (righe.length === 1) { singoli.push(righe[0]); continue; }
      const p = righe[0];
      const scheda = el("details", { class: "card" },
        el("summary", {}, (p.famiglia || p.titolo) + " · " + righe.length + (p.famigliaId ? " prodotti della famiglia" : " voci Qromo")),
        tabella(righe));
      scheda.open = Boolean(q);
      l.append(scheda);
    }
    if (singoli.length) l.append(tabella(singoli));
  }
  const ppBozzeMetadati = new Map();
  const ppScritturaEsplicita = new Set();
  function ppBloccaCampi(x, blocca) {
    if (blocca) ppScritturaEsplicita.add(x.id);
    else ppScritturaEsplicita.delete(x.id);
    if (prodottoAperto?.id === x.id) {
      for (const id of ["pp-nome", "pp-cat", "pp-cat-nuova", "pp-salva", "pp-riprova-metadati"]) $(id).disabled = blocca;
    }
  }
  function ppStatoMetadati(x, bozza, messaggio = "") {
    if (prodottoAperto?.id !== x.id) return;
    $("pp-stato-metadati").textContent = messaggio;
    $("pp-riprova-metadati").hidden = !bozza?.errore;
  }
  async function ppSalvaMetadati(x) {
    const bozza = ppBozzeMetadati.get(x.id);
    if (!bozza) return true;
    clearTimeout(bozza.timer);
    if (bozza.inCorso) return bozza.inCorso;
    const campi = {...bozza.campi};
    if (campi.nome === "") {
      ppStatoMetadati(x, bozza, "Inserisci il nome del prodotto.");
      return false;
    }
    bozza.errore = false;
    ppStatoMetadati(x, bozza, "Salvataggio in corso…");
    bozza.inCorso = (async () => {
      try {
        const {data, error} = await db.rpc("menu_salva_prodotto", {p_id: x.id, p_letto: x.aggiornato_il, p_campi: campi});
        if (error || typeof data !== "string") throw new Error(error?.message || "Risposta di salvataggio non disponibile.");
        const aggiornati = {...campi, aggiornato_il: data};
        if ("nome" in campi && importatiQromo.has(String(x.id))) aggiornati.titolo = campi.nome;
        if ("categoria_id" in campi) aggiornati.categoria = categorie.find(c => String(c.id) === campi.categoria_id)?.nome || "";
        Object.assign(x, aggiornati);
        const elenco = prodotti.find(p => p.id === x.id);
        if (elenco) Object.assign(elenco, aggiornati);
        if (prodottoAperto?.id === x.id) {
          Object.assign(prodottoAperto, aggiornati);
          $("pp-testa").querySelector("h1").textContent = prodottoAperto.nome;
        }
        for (const [campo, valore] of Object.entries(campi)) {
          if (bozza.campi[campo] === valore) delete bozza.campi[campo];
        }
        bozza.inCorso = null;
        if (Object.keys(bozza.campi).length) return ppSalvaMetadati(x);
        ppBozzeMetadati.delete(x.id);
        ppStatoMetadati(x, null, "Metadati salvati.");
        return true;
      } catch (e) {
        bozza.inCorso = null;
        bozza.errore = true;
        ppStatoMetadati(x, bozza, "Modifica conservata. " + e.message);
        return false;
      }
    })();
    return bozza.inCorso;
  }
  function ppModificaMetadato(campo, valore) {
    const x = prodottoAperto;
    if (!x || $("v-prodotto").hidden || ppScritturaEsplicita.has(x.id)) return;
    const bozza = ppBozzeMetadati.get(x.id) || {campi: {}};
    if (bozza.campi[campo] === valore || (!bozza.inCorso && !(campo in bozza.campi) && (x[campo] ?? null) === valore)) return;
    ppBozzeMetadati.set(x.id, bozza);
    bozza.campi[campo] = valore;
    bozza.errore = false;
    clearTimeout(bozza.timer);
    ppStatoMetadati(x, bozza, "Modifica in attesa di salvataggio.");
    bozza.timer = setTimeout(() => ppSalvaMetadati(x), 450);
  }
  function apriProdotto(x) {
    prodottoAperto = x; mostra("v-prodotto"); avviso("");
    const sezioneLibro = $("pp-libro"), salvaLibro = $("pp-libro-salva");
    sezioneLibro.open = false; salvaLibro.disabled = true;
    $("pp-libro-ingredienti").value = ""; $("pp-libro-fonte").value = x.allergeni_fonte || "";
    const selezione = $("pp-libro-tracce"); selezione.replaceChildren();
    allergeniElenco.forEach(a => { const o = new Option(a.nome,a.codice); o.selected=(x.tracce||[]).includes(a.codice);selezione.add(o); });
    $("pp-libro-tracce-ok").checked = Array.isArray(x.tracce);
    db.from("prodotti").select("ingredienti_libro,aggiornato_il").eq("id",x.id).single().then(({data,error})=>{
      if(prodottoAperto !== x)return;
      if(error||data.aggiornato_il!==x.aggiornato_il){avviso("Riapri la scheda per aggiornare la composizione.");return;}
      $("pp-libro-ingredienti").value=data.ingredienti_libro||"";salvaLibro.disabled=false;
    });
    salvaLibro.onclick=async()=>{
      if (ppScritturaEsplicita.has(x.id)) return;
      if(!$("pp-libro-tracce-ok").checked){avviso("Verifica le tracce sulla fonte prima di salvare.");return;}
      ppBloccaCampi(x, true);
      salvaLibro.disabled=true;
      try{
        if (!await ppSalvaMetadati(x)) return;
        const {error}=await db.rpc("libro_salva_composizione",{p_id:x.id,p_letto:x.aggiornato_il,p_ingredienti:$("pp-libro-ingredienti").value,
          p_fonte:$("pp-libro-fonte").value,p_tracce:Array.from(selezione.selectedOptions,o=>o.value)});
        if(error)throw error;
        await caricaProdotti(); const nuova=prodotti.find(p=>p.id===x.id);if(nuova)apriProdotto(nuova);
        avviso("Composizione salvata. Verifica lo stato degli allergeni.",true);
      }catch(e){avviso(e.message);}finally{ppBloccaCampi(x, false);if(prodottoAperto===x)salvaLibro.disabled=false;}
    };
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
    const bozza = ppBozzeMetadati.get(x.id);
    $("pp-nome").value = bozza?.campi.nome ?? x.nome;
    const c = $("pp-cat"); c.replaceChildren(el("option", { value: "" }, "Senza categoria"));
    categorie.forEach((k) => c.append(el("option", { value: k.id }, k.nome)));
    c.value = (bozza && "categoria_id" in bozza.campi ? bozza.campi.categoria_id : x.categoria_id) ?? "";
    ppStatoMetadati(x, bozza, bozza ? "Modifica in attesa di salvataggio." : "");
    ppBloccaCampi(x, ppScritturaEsplicita.has(x.id));
    impostaCampo($("pp-banco"), x.prezzo_banco); impostaCampo($("pp-tavolo"), x.prezzo_tavolo);
    $("pp-vis").value = x.visibilita; $("pp-orario").hidden = x.visibilita !== "orario";
    $("pp-vis").disabled = Boolean(x.ricetta_id && !daQromo && x.visibilita === "nascosto");
    $("pp-dalle").value = (x.dalle || "").slice(0, 5); $("pp-alle").value = (x.alle || "").slice(0, 5);
    $("pp-sala").checked = x.sala; $("pp-asporto").checked = x.asporto; $("pp-bb").checked = x.bb;
    const scelti = new Set(x.allergeni || []), proposti = new Set(x.allergeni_proposti || []);
    $("pp-all-nota").textContent = x.allergeni === null || !x.allergeni_confermati
      ? (x.ricetta_id ? "Proposte tratteggiate. Verifica le schede degli ingredienti prima di confermare." : "Allergeni da documentare.")
      : (scelti.size ? "Confermati." : "Confermato: nessun allergene.");
    if (x.allergeni === null) proposti.forEach((a) => scelti.add(a));
    const ch = $("pp-all"); ch.replaceChildren();
    allergeniElenco.forEach((a) => {
      const b = el("button", { type: "button", "data-codice": a.codice }, a.nome);
      b.classList.toggle("on", scelti.has(a.codice)); b.classList.toggle("prop", proposti.has(a.codice));
      b.addEventListener("click", () => { b.classList.toggle("on"); $("pp-all-ok").checked = false; }); ch.append(b);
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
    const x = prodottoAperto; if (!x || ppScritturaEsplicita.has(x.id)) return;
    const campi = {
      prezzo_banco: valoreCampo($("pp-banco")), prezzo_tavolo: valoreCampo($("pp-tavolo")),
      visibilita: $("pp-vis").value, dalle: $("pp-vis").value === "orario" ? $("pp-dalle").value || null : null, alle: $("pp-vis").value === "orario" ? $("pp-alle").value || null : null,
      sala: $("pp-sala").checked, asporto: $("pp-asporto").checked, bb: $("pp-bb").checked,
    };
    if ($("pp-vis").disabled) {
      delete campi.visibilita;
      delete campi.dalle;
      delete campi.alle;
    }
    // Salvare un prezzo non conferma gli allergeni: si mandano solo se confermati.
    if ($("pp-all-ok").checked && x.allergeni_fonte) campi.allergeni_fonte=x.allergeni_fonte;
    if ($("pp-all-ok").checked) campi.allergeni = [...$("pp-all").querySelectorAll("button.on")].map((b) => b.dataset.codice);
    if (campi.prezzo_banco !== null && Number(campi.prezzo_banco) <= 0) { avviso("Il prezzo banco deve essere maggiore di zero, oppure vuoto."); return; }
    if (campi.prezzo_tavolo !== null && Number(campi.prezzo_tavolo) <= 0) { avviso("Il prezzo tavolo deve essere maggiore di zero, oppure vuoto."); return; }
    ppBloccaCampi(x, true);
    try {
      if (!await ppSalvaMetadati(x)) return;
      const { error } = await db.rpc("menu_salva_prodotto", { p_id: x.id, p_letto: x.aggiornato_il, p_campi: campi });
      if (error) throw error;
      const schedaAperta = prodottoAperto === x && !$("v-prodotto").hidden;
      if (schedaAperta) {
        await caricaProdotti();
        const p = prodotti.find((y) => y.id === x.id);
        if (p && prodottoAperto === x) apriProdotto(p);
        avviso("Salvato.", true);
      }
    } catch (e) { avviso("Non salvato: " + e.message); }
    finally { ppBloccaCampi(x, false); }
  }
  $("pp-cat-nuova").addEventListener("click", async () => {
    const x = prodottoAperto;
    const nome = prompt("Nome della nuova categoria"); if (!nome || !nome.trim()) return;
    const { data: id, error } = await db.rpc("menu_nuova_categoria", { p_nome: nome.trim() });
    if (error) { avviso("Non salvato: " + error.message); return; }
    await caricaCategorie();
    if (prodottoAperto !== x || $("v-prodotto").hidden) return;
    $("pp-cat").append(el("option", { value: id }, nome.trim())); $("pp-cat").value = id;
    ppModificaMetadato("categoria_id", String(id));
  });
  $("pp-nome").addEventListener("input", () => ppModificaMetadato("nome", $("pp-nome").value.trim()));
  $("pp-cat").addEventListener("change", () => ppModificaMetadato("categoria_id", $("pp-cat").value || null));
  $("pp-riprova-metadati").addEventListener("click", () => ppSalvaMetadati(prodottoAperto));
  $("pp-vis").addEventListener("change", () => { $("pp-orario").hidden = $("pp-vis").value !== "orario"; });
  $("pp-salva").addEventListener("click", salvaProdotto);
  $("pr-cerca").addEventListener("input", disegnaProdotti); $("pr-filtro").addEventListener("change", disegnaProdotti);
  $("pr-categoria-filtro").addEventListener("change", disegnaProdotti);
  $("pr-canale-filtro").addEventListener("change", disegnaProdotti);

