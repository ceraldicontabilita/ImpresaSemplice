  // ── Copia locale delle liste che crescono ────────────────────────────────
  // La prima volta si scarica tutto; dopo si rilegge solo la coda recente (colonna data) e si uniscono le righe nuove.
  // La copia sta nel browser (IndexedDB). Non è un dato riservato. Dopo 30 giorni si riscarica tutto; prima, a ogni apertura si rileggono le righe segnate in liste_modifiche (0609).
  const COPIA = (() => {
    let base = null;
    const apri = () => base ||= new Promise((ok, ko) => {
      const r = indexedDB.open("impresasemplice", 1);
      r.onupgradeneeded = () => r.result.createObjectStore("liste");
      r.onsuccess = () => ok(r.result); r.onerror = () => ko(r.error);
    });
    const leggi = async (k) => {
      try {
        const d = await apri();
        return await new Promise((ok) => { const q = d.transaction("liste").objectStore("liste").get(k); q.onsuccess = () => ok(q.result || null); q.onerror = () => ok(null); });
      } catch { return null; }
    };
    const scrivi = async (k, v) => {
      try {
        const d = await apri();
        await new Promise((ok) => { const t = d.transaction("liste", "readwrite"); t.objectStore("liste").put(v, k); t.oncomplete = ok; t.onerror = ok; });
      } catch {}
    };
    return { leggi, scrivi };
  })();

  // Tutte le righe di una query, a pagine di 1000 (il server ne restituisce al massimo 1000 per richiesta).
  // La query deve avere un ordine che identifica la riga (per esempio .order("id")), altrimenti tra una pagina e l'altra
  // si possono perdere o ripetere righe. max: tetto facoltativo di righe.
  async function tutteLePagine(costruisci, max = Infinity) {
    const out = [];
    for (let da = 0; da < max; da += 1000) {
      const a = Math.min(da + 999, max - 1);
      const { data, error } = await costruisci().range(da, a);
      if (error) return { data: null, error };
      out.push(...(data || []));
      if (!data || data.length < a - da + 1) break;
    }
    return { data: out, error: null };
  }

  // Lista con copia locale. colData: colonna che ordina nel tempo (data o anno). colChiave: identifica la riga.
  // lista: nome in liste_modifiche (0609). Ogni salvataggio nel database (pagina, posta, lavori pianificati) segna lì
  // la chiave della riga cambiata; qui si rileggono quelle righe, anche se vecchie, e si tolgono quelle che non ci sono più.
  async function listaCopia({ nome, lista, tabella, colData, colChiave, select = "*", filtro = (q) => q, giorniRelettura = 30 }) {
    const copia = await COPIA.leggi(nome);
    // Una copia priva della data dell’ultima lettura completa si ricostruisce una volta.
    const recente = copia && copia.ultimo != null && copia.segno && (Date.now() - copia.lettaPerInteroIl) < giorniRelettura * 864e5;
    const mappa = new Map();
    // Segno = ultima modifica vista sul server, letto prima delle righe: ciò che cambia durante la lettura si rilegge la volta dopo.
    const ult = await db.from("liste_modifiche").select("cambiato_il").eq("lista", lista).order("cambiato_il", { ascending: false }).limit(1);
    if (ult.error) return { error: ult.error };
    const segno = ult.data?.[0]?.cambiato_il || "1970-01-01T00:00:00Z";
    let res;
    if (recente) {
      // coda recente: dall'ultimo valore visto, con un margine per le righe registrate in ritardo
      for (const r of copia.righe) mappa.set(String(r[colChiave]), r);
      const u = copia.ultimo;
      const da = typeof u === "number" ? u - 2 : new Date(new Date(u).getTime() - 60 * 864e5).toISOString().slice(0, 10);
      res = await tutteLePagine(() => filtro(db.from(tabella).select(select)).gte(colData, da).order(colData, { ascending: false }).order(colChiave));
      if (res.error) return { error: res.error };
      // righe cambiate dopo l'ultima lettura (10 minuti di margine per i salvataggi lunghi), di qualunque data
      const da_segno = new Date(new Date(copia.segno).getTime() - 10 * 60e3).toISOString();
      const mod = await tutteLePagine(() => db.from("liste_modifiche").select("chiave").eq("lista", lista).gte("cambiato_il", da_segno).order("chiave"));
      if (mod.error) return { error: mod.error };
      const nellaCoda = new Set(res.data.map((r) => String(r[colChiave])));
      const chiavi = [...new Set(mod.data.map((x) => x.chiave))].filter((k) => !nellaCoda.has(k));
      for (let i = 0; i < chiavi.length; i += 150) {
        const pezzo = chiavi.slice(i, i + 150);
        const { data: nuove, error } = await filtro(db.from(tabella).select(select)).in(colChiave, pezzo);
        if (error) return { error };
        pezzo.forEach((k) => mappa.delete(k));   // annullate, eliminate o uscite dal filtro: spariscono
        (nuove || []).forEach((r) => mappa.set(String(r[colChiave]), r));
      }
    } else {
      res = await tutteLePagine(() => filtro(db.from(tabella).select(select)).order(colData, { ascending: false }).order(colChiave));
      if (res.error) return { error: res.error };
    }
    for (const r of res.data) mappa.set(String(r[colChiave]), r);
    const righe = [...mappa.values()].sort((a, b) => (a[colData] < b[colData] ? 1 : a[colData] > b[colData] ? -1 : 0));
    const ultimo = righe.reduce((m, r) => (r[colData] != null && (m == null || r[colData] > m) ? r[colData] : m), null);
    await COPIA.scrivi(nome, { righe, ultimo, segno, lettaPerInteroIl: recente ? copia.lettaPerInteroIl : Date.now() });
    return { data: righe };
  }

  // Stati di pagamento delle fatture ricevute 2026 (vista fatture_pagamento_controllo): nome in parole semplici e cosa vuol dire.
  const STATI_FATTURA = {
    pagata_in_banca: ["Pagate in banca", "Il bonifico è collegato e copre tutto l'importo."],
    pagata_dichiarata: ["Pagate, dichiarate in prima nota", "Pagamento dichiarato in prima nota (contanti o carta), senza un movimento di banca che lo provi."],
    compensata_nota_credito: ["Compensate con nota di credito", "L'importo è coperto da una nota di credito."],
    pagata_carta_personale: ["Pagate con carta personale", "Le ha pagate una persona con la propria carta: la società le deve il rimborso."],
    pagata_differenza_minima: ["Pagate con differenza minima", "Pagate, con uno scarto fino a 10 centesimi."],
    saldo_cumulativo_documentato: ["Saldo cumulativo documentato", "Incluse in una distinta di pagamento cumulativa, con conferma nei documenti."],
    pagata_in_parte: ["Pagate in parte", "C'è un pagamento ma non copre tutto l'importo."],
    pagata_contanti: ["Pagate in contanti", "Contanti dichiarati dal titolare."],
    non_da_pagare: ["Non da pagare", "Il fornitore è segnato «non si paga»."],
    storico_pagata_da_verificare: ["Pagamento da verificare", "Lo storico dice che è pagata in contanti: manca la prova, da verificare."],
    cassa_da_verificare: ["Cassa da verificare", "Il fornitore si paga in cassa ma non c'è nessun pagamento registrato."],
    senza_metodo: ["Fornitore senza metodo di pagamento", "Il fornitore non ha il metodo di pagamento: scegli cassa o banca nella scheda del fornitore."],
    misto_da_decidere: ["Metodo misto da decidere", "Il fornitore è «misto»: per ogni fattura decidi se si paga in cassa o in banca."],
    banca_da_collegare: ["Bonifico da collegare", "Il fornitore si paga in banca ma nessun movimento è collegato alla fattura."],
  };
  const STATI_DA_COLLEGARE = new Set(["banca_da_collegare", "misto_da_decidere", "senza_metodo", "cassa_da_verificare"]);
  const nomeStatoFattura = (k) => (STATI_FATTURA[k] ? STATI_FATTURA[k][0] : String(k).replace(/_/g, " "));
  // Da qualunque pagina: apre l'elenco delle fatture ricevute 2026 con quello stato di pagamento.
  function apriFattureStato(stato) { ricorda("fat_stato", stato); location.hash = "#/s2/fatture"; }
  async function applicaFiltroStato(stato) {
    const ids = await tutteLePagine(() => db.from("fatture_pagamento_controllo").select("id").eq("stato", stato).order("id"));
    if (ids.error) { avviso("Lettura non riuscita: " + ids.error.message); return; }
    const set = new Set((ids.data || []).map((x) => String(x.id)));
    verso = "ricevuta"; $("fat-verso").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.verso === "ricevuta"));
    const copia = await listaCopia({ nome: "fatture_ricevuta", lista: "fatture", tabella: "fatture_elenco", colData: "data", colChiave: "id", filtro: (q) => q.eq("verso", "ricevuta") });
    if (copia.error) { avviso("Lettura non riuscita: " + copia.error.message); return; }
    righeMese = copia.data.filter((x) => set.has(String(x.id))).sort((a, b) => (a.data < b.data ? 1 : a.data > b.data ? -1 : 0));
    $("n-mese").textContent = String(righeMese.length);
    $("t-mese").textContent = euro(righeMese.reduce((t, x) => t + Number(x.importo || 0), 0)); $("i-mese").textContent = "–"; $("v-mese").textContent = "–";
    const spiega = STATI_FATTURA[stato] ? STATI_FATTURA[stato][1] : "";
    $("nota-mese").textContent = "";
    const banda = el("div", { class: "card", id: "fat-filtro-stato", role: "status" }, el("b", {}, "Fatture 2026: " + nomeStatoFattura(stato) + " (" + righeMese.length + ")"), el("p", { class: "muted" }, spiega));
    const togli = el("button", { type: "button", class: "btn sec small" }, "Mostra tutte le fatture"); togli.onclick = () => { caricaMesi(); };
    banda.append(el("div", { class: "row" }, togli));
    if (STATI_DA_COLLEGARE.has(stato)) { const v = el("a", { class: "btn small", href: "#/s3/collegare" }, "Collega i pagamenti"); banda.querySelector(".row").append(v); }
    $("nota-mese").before(banda);
    disegna();
  }
  function togliFiltroStato() { const b = $("fat-filtro-stato"); if (b) b.remove(); }

  // Archivio storico (titolare, 10/12/2026): fatture ricevute prima del 2026, solo consultazione.
  // Non entrano in da pagare, riconciliazione, pagamenti, prima nota né IVA: servono per andamento prezzi e volume d'affari.
  let mesiArch = [];
  const meseInArchivio = () => verso === "storico" || ($("mese").value && $("mese").value < "2026-01");
  async function caricaMesiStorico() {
    const r = await tutteLePagine(() => db.from("fatture_archivio_mesi").select("*").order("mese", { ascending: false }));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    mesi = r.data || []; mesiArch = mesi;
    const sel = $("mese"); sel.replaceChildren();
    if (!mesi.length) { sel.append(el("option", { value: "" }, "Nessuna fattura")); righeMese = []; disegna(); return; }
    const anni = [...new Set(mesi.map((m) => m.mese.slice(0, 4)))];
    anni.forEach((a) => {
      const g = el("optgroup", { label: a + " · " + mesi.filter((m) => m.mese.startsWith(a)).reduce((t, m) => t + Number(m.fatture), 0) + " fatture" });
      mesi.filter((m) => m.mese.startsWith(a)).forEach((m) => g.append(el("option", { value: m.mese }, nomeMese(m.mese) + " (" + m.fatture + ")")));
      sel.append(g);
    });
    await caricaMeseStorico();
  }
  async function caricaMeseStorico() {
    const m = $("mese").value; if (!/^\d{4}-\d{2}/.test(m)) return;
    const fine = new Date(Date.UTC(Number(m.slice(0, 4)), Number(m.slice(5, 7)), 0)).toISOString().slice(0, 10);
    const r = await tutteLePagine(() => db.from("fatture_archivio").select("*").gte("data", m + "-01").lte("data", fine).order("data", { ascending: false }).order("id"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    righeMese = (r.data || []).map((x) => ({ ...x, denominazione: x.fornitore, partita_iva: x.piva_fornitore, importo: x.totale, totale_scritto: true, archivio: true }));
    const t = mesiArch.find((x) => x.mese === m) || {};
    $("n-mese").textContent = t.fatture ?? "–"; $("t-mese").textContent = euro(t.totale); $("i-mese").textContent = euro(t.imponibile); $("v-mese").textContent = euro(t.imposta);
    $("nota-mese").textContent = "Archivio storico: solo consultazione. Queste fatture non sono da pagare e non entrano in riconciliazione, prima nota o IVA.";
    disegna();
  }
  async function apriArchivio(f) {
    mostra("v-dettaglio"); avviso("");
    const t = $("d-testa"); t.replaceChildren();
    t.append(el("h1", {}, f.denominazione || "Fornitore"));
    t.append(el("p", { class: "muted" }, "P.IVA " + (f.partita_iva || "non indicata")));
    t.append(el("p", {}, (f.nota_credito ? "Nota di credito" : "Fattura") + " n. " + f.numero + " del " + data(f.data) + " (" + f.tipo_documento + ")"));
    t.append(el("div", { class: "msg" }, "Archivio storico: solo consultazione. Non è una fattura da pagare e non entra in prima nota."));
    t.append(cifreGC([["Totale", euro(f.totale)], ["Imponibile", euro(f.imponibile)], ["IVA", euro(f.imposta)]]));
    const az = el("div", { class: "row" });
    if (f.xml_documento_id) az.append(el("a", { class: "btn", target: "_blank", rel: "noopener", href: originaleArchivioDocumentoUrl(f.xml_documento_id, null) }, "Apri originale XML"));
    else az.append(el("span", { class: "muted" }, "Originale XML non ancora in archivio."));
    az.append(pulsanteGC("Andamento prezzi di questo fornitore", () => { ricorda("ra_fornitore", f.partita_iva || ""); location.hash = "#/s2/righeacquisti"; }, "btn sec"));
    t.append(az);
    const hIva = $("d-iva").closest(".card").querySelector("h2"); hIva.textContent = "Volume d'affari con questo fornitore, per anno";
    const [r, v] = await Promise.all([
      f.xml_documento_id ? tutteLePagine(() => db.from("prezzi_acquisto_storico").select("*").eq("documento_id", f.xml_documento_id).order("corpo").order("linea")) : { data: [] },
      f.partita_iva ? db.from("fornitori_volume_anni").select("*").eq("piva_fornitore", f.partita_iva).order("anno", { ascending: false }) : { data: [] },
    ]);
    if (r.error || v.error) avviso("Lettura non riuscita: " + (r.error || v.error).message);
    tabella($("d-righe"), [["Descrizione"], ["Q.tà", 1], ["Prezzo", 1], ["Totale", 1], ["IVA", 1]],
      (r.data || []).map((x) => [x.descrizione || "", num(x.quantita) + (x.unita_misura ? " " + x.unita_misura : ""), num(x.prezzo_unitario, 4), x.prezzo_totale === null ? "" : euro(x.prezzo_totale), x.aliquota_iva === null ? (x.natura || "") : num(x.aliquota_iva) + "%"]));
    tabella($("d-iva"), [["Anno"], ["Fatture", 1], ["Totale", 1]], (v.data || []).map((x) => [String(x.anno), String(x.fatture), euro(x.totale)]));
  }

  async function caricaMesi() {
    togliFiltroStato(); const statoDaAprire = ricorda("fat_stato"); if (statoDaAprire) ricorda("fat_stato", "");
    if (typeof caricaBannerFornitori === "function") caricaBannerFornitori();
    avviso("");
    if (verso === "storico") return caricaMesiStorico();
    const { data: d, error } = await db.from("fatture_mesi").select("*").eq("verso", verso).order("mese", { ascending: false });
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    mesi = d || [];
    const sel = $("mese"); sel.replaceChildren();
    if (!mesi.length) {
      sel.append(el("option", { value: "" }, "Nessuna fattura"));
      righeMese = []; disegna();
      const { data: u } = await db.auth.getUser();
      $("nota-mese").textContent = "Nessun dato visibile. Se le fatture ci sono ma non le vedete, l'indirizzo " + (u?.user?.email || "") + " non è tra quelli ammessi.";
      return;
    }
    mesi.forEach((m) => sel.append(el("option", { value: m.mese }, nomeMese(m.mese) + " (" + m.fatture + ")")));
    if (verso === "ricevuta") {
      const ar = await tutteLePagine(() => db.from("fatture_archivio_mesi").select("*").lt("mese", "2026-01").order("mese", { ascending: false }));
      mesiArch = ar.data || [];
      [...new Set(mesiArch.map((m) => m.mese.slice(0, 4)))].forEach((a) => {
        const g = el("optgroup", { label: a + " · archivio storico (solo consultazione)" });
        mesiArch.filter((m) => m.mese.startsWith(a)).forEach((m) => g.append(el("option", { value: m.mese }, nomeMese(m.mese) + " (" + m.fatture + ")")));
        sel.append(g);
      });
    }
    await caricaMese();
    if (statoDaAprire) await applicaFiltroStato(statoDaAprire);
  }

  async function caricaMese() {
    togliFiltroStato();
    if (meseInArchivio()) return caricaMeseStorico();
    const m = $("mese").value; if (!/^\d{4}-\d{2}/.test(m)) return;
    const a = Number(m.slice(0, 4)), me = Number(m.slice(5, 7));
    const fine = new Date(Date.UTC(a, me, 0)).toISOString().slice(0, 10);
    const copia = await listaCopia({ nome: "fatture_" + verso, lista: "fatture", tabella: "fatture_elenco", colData: "data", colChiave: "id", filtro: (q) => q.eq("verso", verso) });
    if (copia.error) { avviso("Lettura non riuscita: " + copia.error.message); return; }
    righeMese = copia.data.filter((x) => x.data && x.data >= m + "-01" && x.data <= fine)
      .sort((a, b) => (a.data < b.data ? 1 : a.data > b.data ? -1 : (a.numero > b.numero ? 1 : -1))).slice(0, 2000);
    const r = mesi.find((x) => x.mese === m) || {};
    $("n-mese").textContent = r.fatture ?? "–";
    $("t-mese").textContent = euro(r.totale); $("i-mese").textContent = euro(r.imponibile); $("v-mese").textContent = euro(r.imposta);
    const note = [];
    if (a < 2026) note.push("Anno precedente al 2026: dato storico, solo per confronto.");
    if (r.senza_importo) note.push(r.senza_importo + " fatture senza importo leggibile: fuori dal totale.");
    $("nota-mese").textContent = note.join(" ");
    disegna();
  }

  function disegna() {
    const q = ricercaPulita($("cerca")).toLowerCase();
    const lista = $("lista"); lista.replaceChildren();
    const visibili = righeMese.filter((f) => !q || (f.denominazione || "").toLowerCase().includes(q) || (f.numero || "").toLowerCase().includes(q) || (f.partita_iva || "").includes(q));
    if (!visibili.length) { lista.append(el("p", { class: "muted" }, righeMese.length ? "Nessuna fattura con questa ricerca." : "")); return; }
    // tabella a colonne come nel vecchio sito: numero, data, fornitore o cliente, stato, totale
    lista.append(tabellaGC([
      { t: "Numero", v: (f) => f.numero, forte: true },
      { t: "Data", v: (f) => data(f.data) },
      { t: verso === "emessa" ? "Cliente" : "Fornitore", v: (f) => f.denominazione },
      { t: "Stato", v: (f) => {
        const s = el("span", {});
        if (f.archivio) s.append(el("span", { class: "tag neutro" }, "archivio"));
        if (f.nota_credito) s.append(el("span", { class: "tag giallo" }, "nota di credito"));
        if (!f.totale_scritto && f.importo !== null) s.append(el("span", { class: "tag neutro" }, "da riepilogo IVA"));
        return s.childNodes.length ? s : ""; } },
      { t: "Totale", n: true, v: (f) => el("b", { class: Number(f.importo) < 0 ? "neg" : "" }, euro(f.importo)) },
    ], visibili, { clic: (x) => x.archivio ? apriArchivio(x) : apri(x) }));
  }

  function tabella(t, intest, righe) {
    t.replaceChildren();
    if (!righe.length) { t.append(el("caption", { class: "muted", style: "text-align:left" }, "Niente nel documento.")); return; }
    const tr = el("tr"); intest.forEach(([txt, n]) => tr.append(el("th", n ? { class: "n" } : {}, txt))); t.append(tr);
    righe.forEach((r) => { const x = el("tr"); r.forEach((c, i) => x.append(el("td", intest[i][1] ? { class: "n" } : {}, c))); t.append(x); });
  }

  // Tabella a colonne nello stile del vecchio sito (intestazioni in maiuscolo piccolo, importi a destra in carattere a larghezza fissa).
  // colonne: [{ t: "Numero", v: (riga) => testo o elemento, n: true se numerica (allineata a destra), forte: true per il grassetto }]
  // Su telefono ogni riga diventa una scheda con l'etichetta davanti a ogni valore. opz.clic(riga): tocco sulla riga.
