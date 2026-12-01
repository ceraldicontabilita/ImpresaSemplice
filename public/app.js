(() => {
  const URL_DB = "https://qswbzkfyphpzivjogthe.supabase.co";
  const CHIAVE_PUBBLICA = "sb_publishable_8HozqKCYGdsUh2ai1Euk8g_QvlqG2ir"; // chiave pubblica: da sola non legge nulla
  const $ = (id) => document.getElementById(id);
  const avviso = (testo, ok) => { const a = $("avviso"); a.textContent = testo || ""; a.hidden = !testo; a.className = "msg" + (ok ? " ok" : ""); };
  if (!window.supabase) { avviso("La pagina non è riuscita a caricarsi del tutto. Ricaricate."); return; }
  let inRecupero = /type=recovery/.test(location.hash + location.search); // link «password dimenticata» arrivato per email
  const db = window.supabase.createClient(URL_DB, CHIAVE_PUBBLICA);

  const euro = (v) => v === null || v === undefined ? "non indicato"
    : Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + " €";
  const num = (v, max = 3) => v === null || v === undefined ? "" : Number(v).toLocaleString("it-IT", { maximumFractionDigits: max });
  const data = (iso) => iso ? iso.slice(8, 10) + "/" + iso.slice(5, 7) + "/" + iso.slice(0, 4) : "";
  const MESI = ["gennaio","febbraio","marzo","aprile","maggio","giugno","luglio","agosto","settembre","ottobre","novembre","dicembre"];
  const nomeMese = (m) => MESI[Number(m.slice(5, 7)) - 1] + " " + m.slice(0, 4);
  // Un elemento con attributi e, dopo, testo o altri elementi (stringhe e numeri diventano testo; null, undefined e false si saltano).
  const el = (tag, attrs = {}, ...figli) => { const e = document.createElement(tag); Object.entries(attrs).forEach(([k, v]) => e.setAttribute(k, v)); figli.flat(Infinity).forEach((f) => { if (f === undefined || f === null || f === false) return; e.append(f instanceof Node ? f : document.createTextNode(String(f))); }); return e; };

  let verso = "ricevuta", mesi = [], righeMese = [], datiPersonaliVerificati = false;

  function mostra(vista) {
    ["v-accesso", "v-elenco", "v-dettaglio", "v-conto", "v-estratto", "v-prodotto", "v-ricetta"].forEach((v) => $(v).hidden = v !== vista);
    $("esci").hidden = vista === "v-accesso";
    if (vista === "v-accesso") { $("b-dati-personali").hidden = true; datiPersonaliVerificati = false; } else if (!datiPersonaliVerificati) { datiPersonaliVerificati = true; mostraDatiPersonaliBarra(); }
    document.body.classList.toggle("dentro", vista !== "v-accesso");
    $("prezzi-fab").hidden = vista === "v-accesso";
    window.scrollTo(0, 0);
  }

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

  async function caricaMesi() {
    if (typeof caricaBannerFornitori === "function") caricaBannerFornitori();
    avviso("");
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
    await caricaMese();
  }

  async function caricaMese() {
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
        if (f.nota_credito) s.append(el("span", { class: "tag giallo" }, "nota di credito"));
        if (!f.totale_scritto && f.importo !== null) s.append(el("span", { class: "tag neutro" }, "da riepilogo IVA"));
        return s.childNodes.length ? s : ""; } },
      { t: "Totale", n: true, v: (f) => el("b", { class: Number(f.importo) < 0 ? "neg" : "" }, euro(f.importo)) },
    ], visibili, { clic: apri }));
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
  // ── Pratica aperta da un indirizzo esterno (22/11/2026): #/s5/avvisi/396164 ──
  // Solo lettura. La chiave è testo: si accetta solo 5-25 lettere o cifre e non entra mai nell'HTML se non come testo (el() e textContent).
  // praticaAttiva = { chiave, ids?, trova? } vale solo per UN giro di disegno: le tabelle aprono e evidenziano la riga che corrisponde (se è una sola).
  const PRATICHE_SCHEDE = ["avvisi", "tributi", "pagopa", "f24", "inps", "verbali-dei-noleggi"];
  // Un campo che deve essere un elenco ma arriva vuoto o in altra forma non deve rompere la pagina (24/11/2026).
  const lista = (v) => (Array.isArray(v) ? v : []);
  let pratica = null, praticaAttiva = null, praticaTrovate = 0;
  const chiavePulita = (v) => { const t = String(v == null ? "" : v).trim(); return /^[A-Za-z0-9]{5,25}$/.test(t) ? t : null; };
  const chiavePratica = (scheda) => (pratica && pratica.scheda === scheda && pratica.chiave ? pratica.chiave : null);
  const nessunaPratica = (k) => avviso("Nessuna pratica con codice " + k);
  function corrispondePratica(x, att) {
    if (!att || !x || typeof x !== "object") return false;
    if (att.trova) return !!att.trova(x);
    if (att.ids && x.id !== undefined && att.ids.has(String(x.id))) return true;
    const k = att.chiave, uguale = (v) => { const t = String(v); return t === k || t === k + "000" || t + "000" === k; };
    return Object.values(x).some((v) => (Array.isArray(v) ? v.some((e) => (typeof e === "string" || typeof e === "number") && uguale(e)) : (typeof v === "string" || typeof v === "number") && uguale(v)));
  }
  // disegna una pagina con la pratica attiva: dopo il giro la chiave non resta (le ricerche successive sono normali)
  function conPratica(att, disegna) { praticaAttiva = att; praticaTrovate = 0; try { disegna(); } finally { praticaAttiva = null; } return praticaTrovate; }
  function tabellaGC(colonne, righe, opz = {}) {
    const tw = el("div", { class: "gc-tw" }), t = el("table", { class: "gc" });
    const intest = el("tr"); colonne.forEach((c) => intest.append(el("th", c.n ? { class: "n" } : {}, c.t))); t.append(el("thead", {}, intest));
    const tb = el("tbody");
    const dentro = (e) => e.target.closest && e.target.closest("button, a, input, select, textarea, label");
    // opz.gruppo(riga) = chiave del gruppo (es. il giorno), opz.titoloGruppo(chiave, righeDelGruppo) = testo della fascia scura che apre il gruppo
    const gruppi = new Map(); let gruppoPrec;
    if (opz.gruppo) righe.forEach((x) => { const g = opz.gruppo(x); if (!gruppi.has(g)) gruppi.set(g, []); gruppi.get(g).push(x); });
    const att = praticaAttiva, trovateP = att ? righe.filter((x) => corrispondePratica(x, att)) : [], unicaP = trovateP.length === 1 ? trovateP[0] : null; if (att) praticaTrovate += trovateP.length;
    righe.forEach((x) => {
      if (opz.gruppo) { const g = opz.gruppo(x); if (g !== gruppoPrec) { gruppoPrec = g; const gtd = el("td", { colspan: String(colonne.length) }, opz.titoloGruppo(g, gruppi.get(g))); tb.append(el("tr", { class: "gc-gruppo" }, gtd)); } }
      const cl = ["gc-r"]; if (opz.clic || opz.dettaglio) cl.push("clic"); const st = opz.classe ? opz.classe(x) : ""; if (st) cl.push(st);
      const tr = el("tr", { class: cl.join(" ") });
      let apriDett = () => {};
      colonne.forEach((c) => {
        const v = c.v(x, () => apriDett()), td = el("td", { "data-l": c.t, class: (c.n ? "n " : "") + (c.forte ? "forte" : "") + (c.az ? "az" : "") });
        if (v instanceof Node) td.append(v); else if (v !== null && v !== undefined && v !== "") td.append(String(v));
        tr.append(td);
      });
      tb.append(tr); if (unicaP && x === unicaP) { tr.classList.add("pratica"); setTimeout(() => { try { tr.scrollIntoView({ block: "center", behavior: "smooth" }); } catch { /* facoltativo */ } }, 120); }
      if (opz.dettaglio) {
        const dtr = el("tr", { class: "gc-det", hidden: "" }), dtd = el("td", { colspan: String(colonne.length) }); dtr.append(dtd); tb.append(dtr);
        dtd.addEventListener("click", (e) => e.stopPropagation());
        apriDett = () => { if (!dtr.hidden) { dtr.hidden = true; tr.classList.remove("aperta"); return; } opz.dettaglio(x, dtd); dtr.hidden = false; tr.classList.add("aperta"); };
        tr.addEventListener("click", (e) => { if (!dentro(e)) apriDett(); });
        if ((opz.aperta && opz.aperta(x)) || (unicaP && x === unicaP)) { const pa = praticaAttiva; praticaAttiva = null; try { opz.dettaglio(x, dtd); } finally { praticaAttiva = pa; } dtr.hidden = false; tr.classList.add("aperta"); }
      } else if (opz.clic) tr.addEventListener("click", (e) => { if (!dentro(e)) opz.clic(x); });
    });
    t.append(tb); tw.append(t); osservaGC(tw); return tw;
  }
  // Tabelle fluide (22/11/2026): se la tabella non sta nello spazio che ha (scorrerebbe di lato) o lo spazio è sotto 720 px, ogni riga diventa una scheda; si ricalcola quando cambia la larghezza
  const osservatoreGC = typeof ResizeObserver === "function" ? new ResizeObserver((voci) => voci.forEach((v) => adattaGC(v.target))) : null;
  function adattaGC(tw) {
    const w = Math.round(tw.clientWidth); if (!w) return; if (tw._wGC === w && tw._okGC) return; tw._wGC = w;
    tw.classList.remove("gc-cards"); if (w < 720 || tw.scrollWidth > tw.clientWidth + 1) tw.classList.add("gc-cards"); tw._okGC = true;
  }
  function osservaGC(tw) { if (osservatoreGC) { osservatoreGC.observe(tw); new MutationObserver(() => { tw._okGC = false; requestAnimationFrame(() => adattaGC(tw)); }).observe(tw, { childList: true, subtree: true }); } }

  // Pulsante grande dentro una riga di tabella (min 44 px come da regola del titolare): tabellaGC({... az: true, v: (x) => pulsanteGC("Apri", () => ...) })
  function pulsanteGC(testo, fn, classe = "small") {
    const b = el("button", { type: "button", class: classe }, testo); b.addEventListener("click", (e) => { e.stopPropagation(); fn(b, e); }); return b;
  }
  // Etichetta colorata: tipo = info | giallo | rosso | fatto | neutro
  const etichettaGC = (testo, tipo = "neutro") => el("span", { class: "tag " + tipo }, testo);
  // Cifre riassuntive in alto: [["Etichetta", "valore"], ...]
  function cifreGC(voci) {
    const box = el("div", { class: "tot" });
    voci.forEach(([e, v], i) => box.append(el("div", i === 0 ? { class: "hero" } : {}, el("span", {}, e), el("b", {}, v))));
    return box;
  }

  // Vista ASSO Software: la funzione restituisce l'XML originale da Drive, il browser applica il foglio di stile.
  function mostraAsso(driveId, box) { return mostraXml(driveId, box, true); }

  // Visualizzazione generica di un XML: sezioni e valori in ordine, leggibili su telefono.
  function righeXml(nodo, prefisso, out) {
    [...nodo.children].forEach((f) => {
      const nome = f.localName;
      if (f.children.length) { out.push({ titolo: true, testo: nome }); righeXml(f, prefisso + nome + " › ", out); }
      else out.push({ chiave: prefisso + nome, valore: f.textContent.trim() });
    });
    return out;
  }
  function tabellaXml(doc) {
    const righe = righeXml(doc.documentElement, "", []);
    const t = el("div", { style: "font-size:1rem;line-height:1.5" });
    righe.forEach((r) => {
      if (r.titolo) t.append(el("h3", { style: "margin:14px 0 4px;font-size:1.05rem" }, r.testo));
      else t.append(el("div", { style: "display:grid;grid-template-columns:minmax(0,1fr) auto;gap:8px;border-bottom:1px solid #e5e0d4;padding:4px 0" },
        el("span", { style: "color:#5b6470;overflow-wrap:anywhere" }, r.chiave), el("b", { style: "text-align:right" }, r.valore)));
    });
    return t;
  }

  async function mostraXml(driveId, box, usaAsso) {
    box.replaceChildren(el("p", { class: "muted" }, "Carico il documento…"));
    try {
      const { data: s } = await db.auth.getSession();
      if (!s.session) throw new Error("sessione scaduta: riaccedete");
      const r = await fetch(URL_DB + "/functions/v1/fattura-xml?drive_id=" + encodeURIComponent(driveId), {
        headers: { Authorization: "Bearer " + s.session.access_token },
      });
      if (!r.ok) throw new Error("errore " + r.status);
      const xml = new DOMParser().parseFromString(await r.text(), "text/xml");
      let fattura;
      if (usaAsso) {
        const xsl = new DOMParser().parseFromString(await (await fetch("FoglioStileAssoSoftware.xsl")).text(), "text/xml");
        const proc = new XSLTProcessor();
        proc.importStylesheet(xsl);
        fattura = proc.transformToFragment(xml, document);
      } else {
        fattura = tabellaXml(xml);
      }
      box.replaceChildren(el("p", { class: "muted" }, "Vista pronta."));
      // La fattura ASSO è larga circa 900 px: si apre a schermo intero, con scorrimento laterale.
      const sopra = el("div", { style: "position:fixed;inset:0;z-index:50;background:#fff;overflow:auto;-webkit-overflow-scrolling:touch" });
      const chiudi = el("button", { class: "btn", type: "button", style: "position:sticky;top:0;margin:8px;z-index:51" }, "Chiudi");
      chiudi.addEventListener("click", () => sopra.remove());
      const corpo = el("div", { style: (usaAsso ? "min-width:900px;" : "max-width:640px;margin:0 auto;padding:0 16px;") + "padding-bottom:24px" });
      corpo.append(fattura);
      sopra.append(chiudi, corpo);
      document.body.append(sopra);
    } catch (e) {
      box.replaceChildren(el("p", { class: "muted" }, "Vista non disponibile: " + e.message));
    }
  }

  async function apri(f) {
    mostra("v-dettaglio"); avviso("");
    const t = $("d-testa"); t.replaceChildren();
    t.append(el("h1", {}, f.denominazione));
    t.append(el("p", { class: "muted" }, "P.IVA " + (f.partita_iva || "non indicata") + (f.codice_fiscale && f.codice_fiscale !== f.partita_iva ? " · C.F. " + f.codice_fiscale : "")));
    t.append(el("p", {}, (f.nota_credito ? "Nota di credito" : "Fattura") + " n. " + f.numero + " del " + data(f.data) + " (" + f.tipo_documento + ")"));
    const g = el("div", { class: "tot" });
    [["Importo" + (f.totale_scritto ? "" : " (da riepilogo IVA)"), euro(f.importo)], ["Imponibile", euro(f.imponibile)], ["IVA", euro(f.imposta)], ["Ritenuta", f.ritenuta === null ? "nessuna" : euro(f.ritenuta)]]
      .forEach(([a, b]) => { const d = el("div"); d.append(el("span", {}, a), el("b", {}, b)); g.append(d); });
    t.append(g);
    if (f.causale) t.append(el("p", { class: "muted" }, "Causale: " + f.causale));
    if (f.drive_id) {
      const vista = el("div", { class: "asso-vista" });
      const bottone = el("button", { class: "btn", type: "button" }, "Vedi come ASSO Software");
      bottone.addEventListener("click", () => mostraAsso(f.drive_id, vista));
      t.append(bottone, vista, el("a", { class: "muted", target: "_blank", rel: "noopener", href: "https://drive.google.com/file/d/" + encodeURIComponent(f.drive_id) + "/view" }, "Apri originale su Drive"));
    }
    else t.append(el("p", { class: "muted" }, "Originale su Drive: non disponibile."));
    t.append(el("p", { class: "muted" }, "File: " + f.nome_file));

    const [r, i] = await Promise.all([
      db.from("fatture_righe").select("*").eq("fattura_id", f.id).order("numero_linea"),
      db.from("fatture_iva").select("*").eq("fattura_id", f.id).order("aliquota_iva"),
    ]);
    const err = r.error || i.error; if (err) avviso("Lettura non riuscita: " + err.message);
    tabella($("d-righe"), [["Descrizione"], ["Q.tà", 1], ["Prezzo", 1], ["Totale", 1], ["IVA", 1]],
      (r.data || []).map((x) => [x.descrizione || "", num(x.quantita) + (x.unita_misura ? " " + x.unita_misura : ""), num(x.prezzo_unitario, 4), x.prezzo_totale === null ? "" : euro(x.prezzo_totale), x.aliquota_iva === null ? (x.natura || "") : num(x.aliquota_iva) + "%"]));
    tabella($("d-iva"), [["Aliquota"], ["Imponibile", 1], ["Imposta", 1]],
      (i.data || []).map((x) => [num(x.aliquota_iva) + "%" + (x.natura ? " (" + x.natura + ")" : ""), euro(x.imponibile), euro(x.imposta)]));
  }

  let contoAperto = null, movimentiEstratto = [];
  const ok = (cond) => el("span", { class: "tag" + (cond ? " info" : "") }, cond ? "quadra" : "da verificare");

  async function caricaBanca() {
    avviso("");
    const { data: d, error } = await db.from("conti_riepilogo").select("*").order("banca").order("iban");
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    const l = $("lista-conti"); l.replaceChildren();
    if (!d || !d.length) { l.append(el("p", { class: "muted" }, "Nessun estratto ancora entrato. La lettura da Drive è in corso: guardate la scheda Caricamento.")); return; }
    l.append(tabellaGC([
      { t: "Banca", forte: true, v: (c) => { const n = el("span", {}, c.banca); if (c.salti_di_saldo > 0) n.append(etichettaGC(c.salti_di_saldo + " salti di saldo", "giallo")); return n; } },
      { t: "IBAN", v: (c) => c.iban },
      { t: "Estratti", n: true, v: (c) => c.estratti + " dal " + data(c.dal) },
      { t: "Movimenti", n: true, v: (c) => num(c.movimenti) },
      { t: "Al", v: (c) => data(c.al) },
      { t: "Ultimo saldo", n: true, v: (c) => el("b", { class: Number(c.ultimo_saldo) < 0 ? "neg" : "" }, euro(c.ultimo_saldo)) },
    ], d, { classe: (c) => c.salti_di_saldo > 0 ? "giallo" : "", clic: apriConto }));
  }

  async function apriConto(c) {
    contoAperto = c; mostra("v-conto"); avviso("");
    const t = $("c-testa"); t.replaceChildren();
    t.append(el("h1", {}, c.banca), el("p", { class: "muted" }, c.iban + (c.intestazione ? " · " + c.intestazione : "")));
    const g = el("div", { class: "tot" });
    [["Ultimo saldo", euro(c.ultimo_saldo) + " al " + data(c.al)], ["Estratti", String(c.estratti)], ["Dal", data(c.dal)], ["Salti di saldo", String(c.salti_di_saldo)]]
      .forEach(([a, b]) => { const x = el("div"); x.append(el("span", {}, a), el("b", {}, b)); g.append(x); });
    t.append(g);
    const { data: d, error } = await db.from("estratti_elenco").select("*").eq("conto_id", c.id).order("data_fine", { ascending: false });
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    const l = $("c-estratti"); l.replaceChildren();
    const salto = (x) => x.saldo_finale_precedente !== null && Number(x.saldo_finale_precedente) !== Number(x.saldo_iniziale);
    if ((d || []).length) l.append(tabellaGC([
      { t: "Periodo", forte: true, v: (x) => { const t = el("span", {}, data(x.data_inizio) + " – " + data(x.data_fine)); if (salto(x)) t.append(etichettaGC("salto di saldo", "giallo")); return t; } },
      { t: "Movimenti", n: true, v: (x) => x.movimenti },
      { t: "Saldo iniziale", n: true, v: (x) => euro(x.saldo_iniziale) },
      { t: "Saldo finale", n: true, v: (x) => el("b", { class: Number(x.saldo_finale) < 0 ? "neg" : "" }, euro(x.saldo_finale)) },
      { t: "Controllo", v: (x) => salto(x) ? el("span", { class: "msg" }, "L'estratto precedente (al " + data(x.fine_precedente) + ") chiude a " + euro(x.saldo_finale_precedente) + ", questo parte da " + euro(x.saldo_iniziale)) : etichettaGC("quadra", "fatto") },
    ], d, { classe: (x) => salto(x) ? "giallo" : "", clic: apriEstratto }));
  }

  async function apriEstratto(x) {
    mostra("v-estratto"); avviso("");
    const t = $("e-testa"); t.replaceChildren();
    t.append(el("h1", {}, x.banca + " · " + data(x.data_inizio) + " – " + data(x.data_fine)), el("p", { class: "muted" }, x.iban));
    const g = el("div", { class: "tot" });
    [["Saldo iniziale", euro(x.saldo_iniziale)], ["Saldo finale", euro(x.saldo_finale)], ["Entrate", euro(x.entrate)], ["Uscite", euro(x.uscite)]]
      .forEach(([a, b]) => { const y = el("div"); y.append(el("span", {}, a), el("b", {}, b)); g.append(y); });
    t.append(g);
    t.append(el("p", { class: "muted" }, "Controllo: " + euro(x.saldo_iniziale) + " + " + euro(Number(x.entrate) + Number(x.uscite)) + " = " + euro(x.saldo_finale) + " ✓"));
    if (x.drive_id) t.append(el("a", { class: "btn", target: "_blank", rel: "noopener", href: "https://drive.google.com/file/d/" + encodeURIComponent(x.drive_id) + "/view" }, "Apri estratto originale su Drive"));
    t.append(el("p", { class: "muted" }, "File: " + x.nome_file));
    $("e-cerca").value = "";
    const { data: d, error } = await tutteLePagine(() => db.from("movimenti_banca").select("riga,data_contabile,data_valuta,importo,descrizione").eq("estratto_id", x.id).order("riga").order("id"));
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    movimentiEstratto = d || []; disegnaMovimenti();
  }

  function disegnaMovimenti() {
    const q = $("e-cerca").value.trim().toLowerCase();
    const l = $("e-movimenti"); l.replaceChildren();
    const vis = movimentiEstratto.filter((m) => !q || m.descrizione.toLowerCase().includes(q) || String(m.importo).includes(q.replace(",", ".")));
    if (!vis.length) { l.append(el("p", { class: "muted" }, "Nessun movimento con questa ricerca.")); return; }
    l.append(tabellaGC([
      { t: "Data", v: (m) => data(m.data_contabile) },
      { t: "Valuta", v: (m) => m.data_valuta && m.data_valuta !== m.data_contabile ? data(m.data_valuta) : "" },
      { t: "Descrizione", forte: true, v: (m) => m.descrizione },
      { t: "Importo", n: true, v: (m) => el("b", { class: Number(m.importo) < 0 ? "neg" : "" }, euro(m.importo)) },
    ], vis));
  }

  let mesiCassa = [];
  // Saldo di cassa iniziale modificabile e saldo calcolato (20/11/2026): tabella cassa_riporti e vista cassa_saldo_giornaliero
  async function disegnaRiportoCassa() {
    const box = $("cs-riporto"); box.replaceChildren();
    const [r, g] = await Promise.all([db.from("cassa_riporti").select("*").eq("anno", 2026).is("annullato_il", null).limit(1), db.from("cassa_saldo_giornaliero").select("data,saldo").order("data", { ascending: false }).limit(1)]);
    if (r.error || g.error) { box.append(el("p", { class: "muted" }, "Saldo di cassa non letto: " + (r.error || g.error).message)); return; }
    const rip = (r.data || [])[0], oggi = (g.data || [])[0];
    box.append(cifreGC([["Saldo di cassa al 01/01/2026", rip ? euro(rip.importo) : "non indicato"], ["Saldo di cassa calcolato al " + (oggi ? data(oggi.data) : "oggi"), oggi ? euro(oggi.saldo) : "non calcolabile"]]));
    const inp = el("input", { type: "text", inputmode: "decimal", "aria-label": "Saldo di cassa al 1 gennaio 2026", value: rip ? String(rip.importo).replace(".", ",") : "" });
    const nota = el("input", { type: "text", "aria-label": "Nota", placeholder: "Nota (facoltativa)" });
    box.append(el("div", { class: "row" }, el("label", {}, "Saldo di cassa al 01/01/2026 € ", inp), nota, pulsanteGC("Modifica il saldo iniziale", async () => {
      const v = Number(inp.value.replace(",", ".")); if (inp.value.trim() === "" || !Number.isFinite(v)) { avviso("Scrivi l'importo del saldo di cassa."); return; }
      const x = await db.rpc("cassa_riporto_imposta", { p_anno: 2026, p_importo: v, p_nota: nota.value || null }); if (x.error) { avviso(x.error.message); return; }
      avviso("Saldo di cassa iniziale aggiornato a " + euro(v) + ". Il vecchio valore resta nello storico."); disegnaRiportoCassa();
    }, "btn small")));
    box.append(el("p", { class: "muted" }, "Il saldo calcolato = saldo iniziale + contanti dei corrispettivi + movimenti della Prima nota cassa − contanti versati in banca. Si usa per la data dei rimborsi delle carte personali."));
  }
  async function caricaCassa() {
    avviso(""); disegnaRiportoCassa();
    const { data: d, error } = await db.from("corrispettivi_mesi").select("*").order("mese", { ascending: false });
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    mesiCassa = d || [];
    const sel = $("mese-cassa"); sel.replaceChildren();
    if (!mesiCassa.length) { sel.append(el("option", { value: "" }, "Nessun corrispettivo")); $("lista-chiusure").replaceChildren(); return; }
    mesiCassa.forEach((m) => sel.append(el("option", { value: m.mese }, nomeMese(m.mese) + (m.da_verificare ? " · " + m.da_verificare + " da verificare" : ""))));
    await caricaMeseCassa();
  }
  async function caricaMeseCassa() {
    const m = $("mese-cassa").value; if (!/^\d{4}-\d{2}/.test(m)) return;
    const a = Number(m.slice(0, 4)), me = Number(m.slice(5, 7));
    const fine = new Date(Date.UTC(a, me, 0)).toISOString().slice(0, 10);
    const r = mesiCassa.find((x) => x.mese === m) || {};
    $("cs-venduto").textContent = euro(r.venduto); $("cs-chiusure").textContent = (r.chiusure ?? "–") + " in " + (r.giorni ?? "–") + " giorni";
    $("cs-contanti").textContent = euro(r.contanti); $("cs-pos").textContent = euro(r.elettronico);
    $("cs-nota").textContent = (r.storico ? "Anno precedente al 2026: dato storico, solo per confronto. " : "") + (r.da_verificare ? r.da_verificare + " chiusure da confrontare con lo scontrino." : "");
    const copia = await listaCopia({ nome: "corrispettivi_q", lista: "corrispettivi", tabella: "corrispettivi_elenco", colData: "data", colChiave: "id" });
    if (copia.error) { avviso("Lettura non riuscita: " + copia.error.message); return; }
    const tutte = copia.data.filter((x) => x.data && x.data >= m + "-01" && x.data <= fine);
    // Fatture emesse del giorno (0589): accanto al corrispettivo, con il numero in evidenza; il pulsante apre la fattura. «Già nel corrispettivo» = scontrino scritto nella causale (numero di chiusura dell'RT).
    const fe = await db.from("fatture_emesse_corrispettivo").select("*").limit(500);
    const feMap = new Map(); (fe.data || []).filter((f) => f.corrispettivo_id).forEach((f) => { if (!feMap.has(f.corrispettivo_id)) feMap.set(f.corrispettivo_id, []); feMap.get(f.corrispettivo_id).push(f); });
    const FE_ESITO = { nel_corrispettivo: ["già nel corrispettivo", "fatto"], in_piu: ["in più del corrispettivo", "giallo"], da_decidere: ["da decidere", "giallo"], da_verificare: ["scontrino non trovato", "rosso"] };
    const feBottone = (f) => { const b = el("button", { class: "btn small sec", type: "button", title: "Fattura emessa il " + data(f.data_fattura) + (f.cliente ? " a " + f.cliente : "") }, "Fattura ", el("mark", { style: "background:#ffe08a;font-weight:700;padding:0 4px;border-radius:3px" }, f.numero), " · " + euro(f.totale));
      if (f.drive_id) b.addEventListener("click", () => mostraAsso(f.drive_id, el("span"))); else b.disabled = true; return b; };
    const l = $("lista-chiusure"); l.replaceChildren();
    if (!tutte.length) { l.append(el("p", { class: "muted" }, "Nessuna chiusura in questo mese.")); return; }
    // Quadratura (0585, come il vecchio): rosso se mancano 50 € o più o se i pagamenti superano il venduto, giallo sotto 50 €, azzurro per gli annulli dentro i pagamenti.
    const coloreCh = (c) => (c.gravita === "alta" || c.gravita === "errore" ? "rosso" : c.gravita === "bassa" ? "giallo" : "");
    const contr = el("select", { "aria-label": "Quali chiusure" }, el("option", { value: "tutte" }, "Tutte le chiusure"), el("option", { value: "controllare" }, "Da controllare con lo scontrino (" + tutte.filter((x) => ["alta", "bassa", "errore"].includes(x.gravita)).length + ")"), el("option", { value: "annulli" }, "Con annulli (" + tutte.filter((x) => x.gravita === "annulli").length + ")"));
    const corpo = el("div", {});
    const disegna = () => {
      corpo.replaceChildren();
      const d = tutte.filter((x) => contr.value === "controllare" ? ["alta", "bassa", "errore"].includes(x.gravita) : contr.value === "annulli" ? x.gravita === "annulli" : true);
      if (!d.length) { corpo.append(el("p", { class: "muted" }, "Nessuna chiusura con questo filtro.")); return; }
      corpo.append(tabellaGC([
        { t: "Data", forte: true, v: (c) => data(c.data) },
        { t: "Chiusura", n: true, v: (c) => c.progressivo },
        { t: "Controllo", v: (c) => (c.gravita === "alta" || c.gravita === "bassa" ? etichettaGC((c.gravita === "alta" ? "Da verificare " : "Differenza ") + euro(Math.abs(Number(c.differenza))), coloreCh(c))
          : c.gravita === "errore" ? etichettaGC("Pagamenti oltre il venduto " + euro(Math.abs(Number(c.differenza))), "rosso")
          : c.gravita === "annulli" ? etichettaGC("Annulli/resi " + euro(Number(c.annulli_lordi || 0) + Number(c.resi_lordi || 0)), "info")
          : c.gravita === "ok" ? "Quadra" : "Non verificabile") },
        { t: "Venduto", n: true, v: (c) => el("b", {}, euro(c.venduto)) },
        { t: "Contanti", n: true, v: (c) => (c.gravita === "annulli" ? euro(c.contanti_effettivi) + " (stampati " + euro(c.pagato_contanti) + ")" : euro(c.contanti_effettivi ?? c.pagato_contanti)) },
        { t: "POS", n: true, v: (c) => euro(c.pagato_elettronico) },
        { t: "Ticket / non riscosso", n: true, v: (c) => [c.pagato_ticket ? "ticket " + euro(c.pagato_ticket) : "", c.non_riscosso ? "non riscosso " + euro(c.non_riscosso) : ""].filter(Boolean).join(" · ") },
        { t: "Scontrini", n: true, v: (c) => c.documenti_commerciali ?? "" },
        { t: "Fattura emessa", az: true, v: (c) => { const l = feMap.get(c.id) || []; if (!l.length) return ""; return el("span", { style: "display:flex;flex-direction:column;gap:4px;align-items:flex-start" }, ...l.map((f) => el("span", { style: "display:flex;gap:6px;align-items:center;flex-wrap:wrap" }, feBottone(f), etichettaGC(...(FE_ESITO[f.esito] || [f.esito, ""]))))); } },
        { t: "XML", az: true, v: (c, apri) => c.drive_id ? pulsanteGC("Vedi XML", apri) : "" },
      ], d, { classe: coloreCh, dettaglio: async (c, det) => {
        det.replaceChildren();
        const iv = await db.from("corrispettivi_iva").select("aliquota_iva,natura,ammontare,importo_parziale,imposta,annulli,resi").eq("corrispettivo_id", c.id).order("aliquota_iva");
        if (!iv.error && (iv.data || []).length) det.append(el("h3", { style: "margin:.2rem 0" }, "IVA per aliquota"), tabellaGC([
          { t: "Aliquota", forte: true, v: (x) => (x.natura ? "Natura " + x.natura : (x.aliquota_iva ?? 0) + " %") },
          { t: "Imponibile", n: true, v: (x) => euro(x.importo_parziale ?? x.ammontare) }, { t: "IVA", n: true, v: (x) => euro(x.imposta) },
          { t: "Annulli", n: true, v: (x) => (Number(x.annulli || 0) ? euro(x.annulli) : "") }, { t: "Resi", n: true, v: (x) => (Number(x.resi || 0) ? euro(x.resi) : "") },
        ], iv.data));
        if (c.gravita === "alta" || c.gravita === "bassa") det.append(el("p", { class: "muted" }, "Il venduto dei riepiloghi supera i pagamenti di " + euro(c.differenza) + ": non è né non riscosso né credito. Si confronta con lo scontrino cartaceo."));
        if (c.gravita === "annulli") det.append(el("p", { class: "muted" }, "L'RT ha lasciato gli annulli dentro i pagamenti: lo scontrino annullato non è denaro in cassa, quindi i contanti sono venduto − POS = " + euro(c.contanti_effettivi) + "."));
        const fl = feMap.get(c.id) || [];
        if (fl.length) {
          det.append(el("h3", { style: "margin:.4rem 0 .2rem" }, "Fatture emesse del giorno"));
          fl.forEach((f) => {
            const riga = el("div", { style: "margin:4px 0;padding:6px 8px;border:1px solid var(--bordo,#ddd);border-radius:6px" });
            riga.append(feBottone(f), " ", etichettaGC(...(FE_ESITO[f.esito] || [f.esito, ""])), el("p", { class: "muted", style: "margin:.2rem 0" }, "Emessa il " + data(f.data_fattura) + (f.cliente ? " a " + f.cliente : "") + ". " + f.fonte_esito + (f.scontrino ? " (scontrino " + f.scontrino + ")" : "") + (f.esito === "nel_corrispettivo" ? ": non aumenta ricavi né IVA." : f.esito === "in_piu" ? ": si somma al corrispettivo." : "")));
            if (f.esito === "in_piu") riga.append(el("p", {}, "Corrispettivo " + euro(c.venduto) + " + fattura in più " + euro(f.totale) + " = totale del giorno " + euro(Number(c.venduto) + Number(f.totale))));
            if (["da_decidere", "da_verificare", "in_piu", "nel_corrispettivo"].includes(f.esito) && f.fonte_esito !== "autofattura per omaggi") {
              const scegli = (esito) => async (b) => { b.disabled = true; const r = await db.rpc("fattura_emessa_decidi", { p_fattura: f.fattura_id, p_esito: esito, p_nota: null, p_corrispettivo: esito === "nel_corrispettivo" ? c.id : null }); if (r.error) { avviso("Non salvato: " + r.error.message); b.disabled = false; return; } avviso("Salvato.", true); caricaMeseCassa(); };
              const az = el("div", { class: "row" });
              if (f.esito !== "nel_corrispettivo") az.append(pulsanteGC("È già nel corrispettivo", scegli("nel_corrispettivo"), "small"));
              if (f.esito !== "in_piu") az.append(pulsanteGC("È in più del corrispettivo", scegli("in_piu"), "small sec"));
              riga.append(az);
            }
            det.append(riga);
          });
        }
        if (c.drive_id) mostraXml(c.drive_id, det, false);
      } }));
    };
    contr.addEventListener("change", disegna); l.append(el("div", { class: "row", style: "margin:6px 0" }, contr), corpo); disegna();
    // Giorni senza corrispettivo con incasso POS (informativo): il file dell'RT non c'è, il POS si vede ma non si confronta.
    const gs = await db.from("corrispettivi_giorni_senza").select("*").gte("data", m + "-01").lte("data", fine).order("data");
    if (!gs.error && (gs.data || []).length) {
      l.append(el("h3", { style: "margin:.8rem 0 .3rem" }, "Giorni senza corrispettivo con incasso POS"), el("p", { class: "muted" }, "Il corrispettivo di questi giorni non è stato caricato: il POS è quello già incassato, non c'è un XML di riferimento e non è un errore."));
      l.append(tabellaGC([{ t: "Giorno", forte: true, v: (g) => data(g.data) }, { t: "POS incassato", n: true, v: (g) => euro(g.pos_totale) }, { t: "Circuito", v: (g) => g.circuiti }], gs.data));
    }
  }

  let coerenzaGiorni = [];
  const ESITO_COERENZA = {
    quadra: ["Quadra", "fatto"], da_verificare: ["Da verificare", "rosso"],
    senza_corrispettivo: ["XML assente", "giallo"], pos_senza_xml: ["XML assente", "giallo"],
    chiusa_col_giorno_dopo: ["Possibile chiusura differita", "giallo"],
    fonte_bancaria_mancante: ["Copertura estratto da verificare", "giallo"],
  };
  function importoDocumentato(importo) {
    return importo == null ? "—" : euro(importo);
  }
  function totaleDocumentato(righe, campo) {
    const presenti = righe.filter((x) => x[campo] != null);
    return presenti.length ? euro(presenti.reduce((tot, x) => tot + Number(x[campo]), 0)) : "—";
  }
  function haImportoPos(x) {
    return x.numia_letto != null || x.sumup_letto != null || Boolean(Number(x.nexi) || Number(x.pagobancomat)) || Number(x.pos_giorni_uniti) > 0;
  }
  function tabellaCoerenza(giorni) {
    return tabellaGC([
      { t: "Giorno", forte: true, v: (x) => data(x.data) },
      { t: "Esito", v: (x) => etichettaGC(...(ESITO_COERENZA[x.esito] || [x.esito, "info"])) },
      { t: "Elettronico XML", n: true, v: (x) => x.xml_elettronico == null ? "XML assente" : euro(x.xml_elettronico) },
      { t: "Numia", n: true, v: (x) => importoDocumentato(x.numia_letto) },
      { t: "SumUp POS", n: true, v: (x) => importoDocumentato(x.sumup_letto) },
      { t: "Nexi / PagoBancomat", n: true, v: (x) => Number(x.nexi) || Number(x.pagobancomat) ? euro(Number(x.nexi) + Number(x.pagobancomat)) : "—" },
      { t: "POS confrontato", n: true, v: (x) => haImportoPos(x) ? euro(x.pos_totale) : "—" },
      { t: "Differenza", n: true, v: (x) => x.esito === "fonte_bancaria_mancante" ? "—" : importoDocumentato(x.differenza) },
      { t: "Dettaglio", v: (x) => x.esito === "chiusa_col_giorno_dopo" ? "Verificare la chiusura del " + data(x.prossima_chiusura_positiva) : Number(x.pos_giorni_uniti) > 0 ? "Il confronto include " + euro(x.pos_giorni_uniti) + " di POS precedente secondo la regola storica." : x.xml_elettronico == null ? "Occorre l’XML originale." : x.motivo },
    ], giorni);
  }
  async function disegnaCreditoSumup() {
    const box = $("co-sumup");
    const r = await tutteLePagine(() => db.from("pos_crediti_sumup").select("*").order("data", { ascending: false }));
    if (r.error) { box.textContent = "Lettura non riuscita: " + r.error.message; return; }
    const righe = r.data || [];
    box.replaceChildren(cifreGC([["Vendite POS lorde", totaleDocumentato(righe, "vendite")],
      ["Accrediti riscontrati sul conto SumUp", totaleDocumentato(righe, "accreditato")],
      ["Commissioni dai payout API", totaleDocumentato(righe, "commissione")],
      ["Vendite lorde da riscontrare", totaleDocumentato(righe, "credito_aperto")]]));
    box.append(tabellaGC([
      { t: "Vendite del", v: (x) => data(x.data) }, { t: "Lordo", n: true, v: (x) => euro(x.vendite) },
      { t: "Accredito documentato", n: true, v: (x) => importoDocumentato(x.accreditato) },
      { t: "Ultimo accredito abbinato", v: (x) => x.accreditato_il ? data(x.accreditato_il) : "—" },
      { t: "Commissioni documentate", n: true, v: (x) => importoDocumentato(x.commissione) },
      { t: "Vendite riscontrate", v: (x) => x.riscontrate + " / " + x.vendite_pos },
    ], righe));
  }
  async function caricaCoerenza() {
    avviso("");
    const [giorni, registri] = await Promise.all([
      tutteLePagine(() => db.from("coerenza_pos_giornaliera").select("*").order("data", { ascending: false })),
      tutteLePagine(() => db.from("pos_registri_giorni").select("data,circuito,importo").order("data").order("circuito")),
    ]);
    const errore = giorni.error || registri.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    const letti = new Map(registri.data.map((x) => [x.data + x.circuito, x.importo]));
    coerenzaGiorni = giorni.data.map((x) => ({ ...x, numia_letto: letti.get(x.data + "NUMIA"), sumup_letto: letti.get(x.data + "SUMUP") }));
    const copertura = ["NUMIA","SUMUP"].map((c) => {
      const date = registri.data.filter((x) => x.circuito === c).map((x) => x.data);
      return c + (date.length ? " dal " + data(date[0]) + " al " + data(date[date.length-1]) : " senza righe documentate");
    });
    $("co-copertura").textContent = copertura.join(" · ");
    const verificare = coerenzaGiorni.filter((x) => x.esito === "da_verificare" && x.data >= "2026-01-01");
    $("co-titolo-controllare").textContent = "Giorni da controllare · " + verificare.length;
    $("lista-da-controllare").replaceChildren(verificare.length ? tabellaCoerenza(verificare) : el("p", {}, "Nessuno scarto nel periodo."));
    const sel = $("mese-coerenza"), precedente = sel.value;
    const mesi = [...new Set(coerenzaGiorni.map((x) => x.data.slice(0,7)))];
    sel.replaceChildren(...mesi.map((m) => el("option", { value: m }, nomeMese(m))));
    if (mesi.includes(precedente)) sel.value = precedente;
    disegnaCoerenza();
    await disegnaCreditoSumup();
  }
  function disegnaCoerenza() {
    const giorni = coerenzaGiorni.filter((x) => x.data.startsWith($("mese-coerenza").value));
    $("co-xml").textContent = totaleDocumentato(giorni,"xml_elettronico");
    $("co-pos").textContent = giorni.some(haImportoPos) ? euro(giorni.reduce((n, x) => n + Number(x.pos_totale) - Number(x.pos_giorni_uniti),0)) : "—";
    $("co-da-verificare").textContent = giorni.filter((x) => x.esito === "da_verificare").length;
    $("co-nota").textContent = "Numia " + totaleDocumentato(giorni,"numia_letto") + " · SumUp POS al netto dei rimborsi " + totaleDocumentato(giorni,"sumup_letto") + " · Giorni senza XML " + giorni.filter((x) => x.xml_elettronico == null).length;
    $("lista-coerenza").replaceChildren(giorni.length ? tabellaCoerenza(giorni) : el("p", {}, "Nessun giorno disponibile."));
  }
  // ── Da collegare: fatture ↔ movimenti bancari (viste banca_proposte_collegamento e fatture_pagamento_controllo) ──
  // Regola del vecchio gestionale: l'importo da solo genera una proposta, la conferma è del titolare. Il collegamento
  // si fa con banca_collega e si ritira con banca_scollega: niente si cancella.
  const MOTIVO_TITOLARE = "Confermato dal titolare: importo uguale al centesimo, nessun altro candidato";
  async function collegaMovimento(movimento, fattura, motivo) {
    const { error } = await db.rpc("banca_collega", { p_movimento: movimento, p_fattura: fattura, p_motivo: motivo });
    return error;
  }
  let propCollegare = [], fattureCollegare = [], perCollegare = [], clClasse = "";
  async function caricaCollegare() {
    avviso("");
    // Prima collega da solo ciò che PayPal prova (fattura = pagamento PayPal = addebito in banca): il titolare non deve controllare.
    await db.rpc("banca_collega_paypal").then((r) => r, () => null);
    const [pr, fa, pe] = await Promise.all([
      tutteLePagine(() => db.from("banca_proposte_collegamento").select("*").order("data_fattura", { ascending: false }).order("fattura_id").order("movimento_id")),
      tutteLePagine(() => db.from("fatture_pagamento_controllo").select("id,soggetto_id,denominazione,partita_iva,dovuto,stato").in("stato", ["banca_da_collegare", "misto_da_decidere", "senza_metodo", "cassa_da_verificare"]).order("id")),
      tutteLePagine(() => db.from("fatture_da_collegare_dettaglio").select("*").order("data", { ascending: false }).order("fattura_id")),
    ]);
    const errore = pr.error || fa.error || pe.error;
    if (errore) {
      propCollegare = []; fattureCollegare = []; perCollegare = [];
      $("cl-conferma-tutte").hidden = true;
      for (const id of ["lista-cl-uniche", "lista-cl-ambigue", "lista-cl-metodi", "lista-cl-perche",
        "cl-fatture", "cl-uniche", "cl-ambigue", "cl-senza", "cl-nota"]) $(id).replaceChildren();
      avviso("Lettura non riuscita: " + errore.message); return;
    }
    perCollegare = pe.data || [];
    const documentate = new Set(perCollegare.filter((x) => x.classe === "quote_da_ripartire").map((x) => x.fattura_id));
    propCollegare = (pr.data || []).filter((x) => !documentate.has(x.fattura_id));
    fattureCollegare = (fa.data || []).filter((x) => !documentate.has(x.id));
    disegnaCollegare();
  }
  function tabellaProposte(lista, testo) {
    return tabellaGC([
      { t: "Fornitore e fattura", forte: true, v: (p) => p.denominazione + " · fatt. " + p.numero_fattura + " del " + data(p.data_fattura) },
      { t: "Movimento", v: (p) => data(p.data_movimento) + " · " + p.descrizione + (p.fatture_movimento > 1 ? " · compatibile anche con altre " + (p.fatture_movimento - 1) + " fatture" : "") },
      { t: "Importo", n: true, v: (p) => el("b", {}, euro(p.dovuto)) },
      { t: "Azione", az: true, v: (p) => { const b = pulsanteGC(testo, async () => {
        b.disabled = true;
        const err = await collegaMovimento(p.movimento_id, p.fattura_id, MOTIVO_TITOLARE);
        if (err) { b.disabled = false; avviso("Non collegato: " + err.message); return; }
        await caricaCollegare();
      }, "btn small"); return b; } },
    ], lista);
  }
  function disegnaCollegare() {
    const uniche = propCollegare.filter((p) => p.forza === "unico");
    const ambigue = propCollegare.filter((p) => p.forza !== "unico");
    const fattureAmbigue = [...new Set(ambigue.map((p) => p.fattura_id))];
    const conProposta = new Set(propCollegare.map((p) => p.fattura_id));
    const senza = fattureCollegare.filter((x) => x.stato === "senza_metodo");
    $("cl-fatture").textContent = fattureCollegare.length;
    $("cl-uniche").textContent = uniche.length;
    $("cl-ambigue").textContent = fattureAmbigue.length;
    $("cl-senza").textContent = new Set(senza.map((x) => x.soggetto_id)).size + " fornitori";
    $("cl-nota").textContent = (fattureCollegare.length - conProposta.size) + " fatture non hanno nessun movimento bancario con lo stesso importo: pagate a rate, con carta o PayPal, da un altro conto, oppure non ancora pagate.";
    const lu = $("lista-cl-uniche"); lu.replaceChildren();
    if (uniche.length) lu.append(tabellaProposte(uniche, "Conferma collegamento"));
    else lu.append(el("p", { class: "muted" }, "Nessuna proposta con un solo candidato."));
    $("cl-conferma-tutte").hidden = !uniche.length;
    $("cl-conferma-tutte").onclick = async () => {
      const lista = propCollegare.filter((p) => p.forza === "unico");
      if (!lista.length || !confirm("Collegare " + lista.length + " fatture ai loro movimenti? Ogni collegamento si può ritirare.")) return;
      let ok = 0, ko = 0, primo = "";
      for (const p of lista) {
        const err = await collegaMovimento(p.movimento_id, p.fattura_id, MOTIVO_TITOLARE);
        if (err) { ko++; primo = primo || err.message; } else ok++;
      }
      avviso(ok + " collegamenti fatti" + (ko ? "; " + ko + " non riusciti: " + primo : "."));
      await caricaCollegare();
    };
    const la = $("lista-cl-ambigue"); la.replaceChildren();
    fattureAmbigue.forEach((id) => {
      const cand = ambigue.filter((p) => p.fattura_id === id);
      const gruppo = el("div", { class: "card", style: "margin:.4rem 0" });
      gruppo.append(el("p", { class: "muted" }, cand[0].denominazione + " · fatt. " + cand[0].numero_fattura + " del " + data(cand[0].data_fattura) + " · " + euro(cand[0].dovuto) + " · " + cand.length + " candidati"));
      gruppo.append(tabellaProposte(cand, "Collega questo movimento"));
      la.append(gruppo);
    });
    if (!fattureAmbigue.length) la.append(el("p", { class: "muted" }, "Nessuna fattura con più candidati."));
    const lm = $("lista-cl-metodi"); lm.replaceChildren();
    const fornitori = new Map();
    senza.forEach((x) => {
      const v = fornitori.get(x.soggetto_id) || { soggetto_id: x.soggetto_id, nome: x.denominazione, piva: x.partita_iva, n: 0, somma: 0 };
      v.n++; v.somma += Number(x.dovuto || 0); fornitori.set(x.soggetto_id, v);
    });
    if (fornitori.size) lm.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (v) => v.nome },
      { t: "Partita IVA", v: (v) => v.piva || "" },
      { t: "Fatture", n: true, v: (v) => v.n },
      { t: "Importo", n: true, v: (v) => el("b", {}, euro(v.somma)) },
      { t: "Come si paga", az: true, v: (v) => { const w = el("span", {});
        ["cassa", "banca", "misto"].forEach((metodo) => { const b = pulsanteGC(metodo[0].toUpperCase() + metodo.slice(1), async () => {
          b.disabled = true;
          // una sola fonte: l'anagrafica del fornitore (la stessa che salva e mostra la scheda fornitore, 0610)
          const { error } = await db.rpc("fornitore_salva", { p_soggetto: v.soggetto_id, p_campi: { metodo } });
          if (error) { b.disabled = false; avviso("Non salvato: " + error.message); return; }
          await caricaCollegare();
        }, "btn small"); w.append(b, " "); });
        return w; } },
    ], [...fornitori.values()]));
    if (!fornitori.size) lm.append(el("p", { class: "muted" }, "Tutti i fornitori hanno un metodo."));
    const lp = $("lista-cl-perche"); lp.replaceChildren();
    const NOME_CL = { storico_pagata_da_verificare: "Storico indica pagata · prova da verificare", quote_da_ripartire: "Saldo documentato, quote da ripartire", recente: "Fattura recente", contanti_da_verificare: "Cassa da confermare (non nell'app di Valerio)", banca_non_trovato: "Pagamento non trovato (metodo del fornitore: banca)", metodo_misto: "Fornitore misto: da decidere", senza_metodo: "Metodo del fornitore non scritto", parziale: "Pagata in parte" };
    if (!perCollegare.length) { lp.append(el("p", { class: "muted" }, "Nessuna fattura aperta.")); return; }
    const classi = [...new Set(perCollegare.map((x) => x.classe))], sc = el("select", { "aria-label": "Motivo" }, el("option", { value: "" }, "Tutti i motivi"), ...classi.map((c) => el("option", { value: c }, (NOME_CL[c] || c) + " (" + perCollegare.filter((x) => x.classe === c).length + ")")));
    sc.value = clClasse; const fuori = el("div", {});
    const mostra = () => { clClasse = sc.value; fuori.replaceChildren(); const r = perCollegare.filter((x) => !clClasse || x.classe === clClasse);
      fuori.append(cifreGC([["Fatture", String(r.length)], ["Residuo da verificare", euro(r.reduce((t, x) => ["quote_da_ripartire", "storico_pagata_da_verificare"].includes(x.classe) ? t : t + Number(x.resta || 0), 0))],
        ["Storico indica pagata · prova da verificare", euro(r.reduce((t, x) => x.classe === "storico_pagata_da_verificare" ? t + Number(x.resta || 0) : t, 0))],
        ["Quote documentate da ripartire", euro(r.reduce((t, x) => x.classe === "quote_da_ripartire" ? t + Number(x.resta || 0) : t, 0))]]));
      fuori.append(tabellaGC([
        { t: "Fornitore e fattura", forte: true, v: (x) => x.denominazione + " · " + x.numero },
        { t: "Data", v: (x) => data(x.data) },
        { t: "Metodo del fornitore", v: (x) => x.metodo || "non scritto" },
        { t: "Residuo", n: true, v: (x) => el("b", {}, euro(x.resta)) },
        { t: "Motivo", v: (x) => etichettaGC(NOME_CL[x.classe] || x.classe, x.classe === "recente" ? "neutro" : x.classe === "parziale" ? "rosso" : "giallo") },
      ], r, { dettaglio: (x, td) => { const d = el("div", { class: "fp-dett" }, el("p", {}, x.perche));
        if (x.distinta_drive_id) d.append(el("a", { href: "https://drive.google.com/open?id=" + encodeURIComponent(x.distinta_drive_id), target: "_blank", rel: "noopener noreferrer" }, "Apri distinta"));
        td.replaceChildren(d); } })); };
    sc.addEventListener("change", mostra); lp.append(skFiltro(["Motivo", sc]), fuori); mostra();
  }
  // ── Produzione: anteprima (dosi, scarichi FIFO, scadenza), registrazione con lotto P…, storico e annullamento con storno ──
  const ESITO_PR = { scaricato: ["Si scarica dal magazzino", ""], insufficiente: ["Giacenza insufficiente: segnalato, scarico a mano", "giallo"], senza_nome: ["Senza nome nostro: scarico a mano", "giallo"],
    senza_quantita: ["Senza quantità nella ricetta", "giallo"], nessuna_unita: ["Senza unità nella ricetta", "giallo"], non_convertibile: ["Unità non convertibile: scarico a mano", "giallo"], saltato: ["Non conta (acqua, ghiaccio)", ""] };
  let prRicette = [], prRichiesta = null, prAnte = null, prDaScheda = null, prVersione = 0, prScelte = {}, prSalvataggio = false;
  const prNum = (n) => n == null || !Number.isFinite(Number(n)) ? "–" : num(n);
  function mostraProduzione() {
    const dialogo = $("pr-dialogo");
    if (!dialogo.open) dialogo.showModal();
  }
  function avvisoProduzione(messaggio) {
    const errore = $("pr-errore");
    errore.textContent = messaggio;
    errore.hidden = !messaggio;
  }
  async function caricaProduzione() {
    avviso("");
    const [ri, st] = await Promise.all([
      tutteLePagine(() => db.from("ricette").select("id,nome,semilavorato,nascosta,porzioni,peso_pezzo_g,dosi_base").eq("nascosta", false).order("nome").order("id")),
      db.from("produzioni").select("id,lotto_codice,quantita,unita,destinazione,modalita,data_produzione,scadenza,scadenza_stato,stato,annullata_motivo,ricetta:ricette(nome),ingredienti:produzioni_ingredienti(testo,esito,scaricato_quantita,scaricato_unita)").order("id", { ascending: false }).limit(50),
    ]);
    const errore = ri.error || st.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    prRicette = ri.data || [];
    const sel = $("pr-ricetta"); const corrente = sel.value; sel.replaceChildren();
    if (!prRicette.length) sel.append(el("option", { value: "" }, "Nessuna ricetta: inseriscile in Lotti › Ricette"));
    prRicette.forEach((x) => sel.append(el("option", { value: x.id }, x.nome + (x.semilavorato ? " (preparazione interna)" : ""))));
    const scelta = prDaScheda;
    if (scelta || corrente) sel.value = scelta || corrente;
    if (scelta) {
      prDaScheda = null;
      azzeraAnteprima();
      $("pr-ricevuta").replaceChildren();
      const r = prRicette.find((x) => String(x.id) === sel.value);
      $("pr-u").value = "pz";
      $("pr-q").value = r && Number(r.porzioni) > 0 ? r.porzioni : "";
      $("pr-misurate").value = "";
      if (!$("p-produzione").hidden) mostraProduzione();
    }
    mostraResaProduzione();
    if (!$("pr-data").value) $("pr-data").value = new Date().toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
    disegnaStoricoProduzione(st.data || []);
  }
  function azioniLottoProduzione(lotto, destinazione) {
    const azioni = el("div", { class: "row" });
    for (const [pagina, filtro, titolo] of [["archivio", "ar-cerca", "Apri lotto in archivio"], ["etichette", "et-cerca", "Apri etichetta"]]) {
      if (pagina === "etichette" && destinazione === "banco") continue;
      azioni.append(pulsanteGC(titolo, () => {
        $(filtro).value = lotto;
        if (pagina === "archivio") $("ar-filtro").selectedIndex = 0;
        vaiAPannello(pagina);
      }, "small sec"));
    }
    return azioni;
  }
  function disegnaStoricoProduzione(righe) {
    const l = $("pr-storico"); l.replaceChildren();
    if (righe.length) l.append(tabellaGC([
      { t: "Lotto", forte: true, v: (x) => { const t = el("span", {}, x.lotto_codice + " · " + ((x.ricetta && x.ricetta.nome) || "ricetta")); if (x.stato === "annullata") t.append(etichettaGC("Annullata", "rosso")); return t; } },
      { t: "Produzione", v: (x) => el("div", {}, data(x.data_produzione), el("small", { class: "lavoro-secondario" }, [x.destinazione, x.modalita].filter(Boolean).join(" · "))) },
      { t: "Quantità e scadenza", v: (x) => el("div", {}, el("b", {}, prNum(x.quantita) + " " + (x.unita === "kg" ? "kg" : "pz")), el("small", { class: "lavoro-secondario" }, x.scadenza ? "Scade " + data(x.scadenza) : "Scadenza da definire")) },
      { t: "Ingredienti", v: (x) => {
        if (x.stato === "annullata") return x.annullata_motivo || "Produzione annullata";
        const ingredienti = lista(x.ingredienti);
        const daVerificare = ingredienti.filter((i) => !["scaricato", "saltato"].includes(i.esito));
        if (!ingredienti.length) return "Nessun ingrediente registrato";
        const riepilogo = el("div", {}, (ingredienti.length - daVerificare.length) + " a posto");
        if (daVerificare.length) riepilogo.append(el("details", {},
          el("summary", {}, daVerificare.length + " da verificare"),
          el("ul", { class: "lavoro-ingredienti" }, daVerificare.map((i) => el("li", {}, i.testo)))));
        return riepilogo;
      } },
      { t: "Azione", az: true, v: (x) => x.stato === "annullata" ? "" : el("div", {}, azioniLottoProduzione(x.lotto_codice, x.destinazione), pulsanteGC("Annulla produzione", async (b) => {
        const motivo = window.prompt("Perché annulli la produzione " + x.lotto_codice + "?");
        if (!motivo || !motivo.trim()) return;
        b.disabled = true;
        const { error } = await db.rpc("produzione_annulla", { p_id: x.id, p_motivo: motivo.trim() });
        if (error) { b.disabled = false; avviso("Non annullata: " + error.message); return; }
        await caricaProduzione();
      }, "small sec")) },
    ], righe, { classe: (x) => x.stato === "annullata" ? "rosso" : "" }));
    if (!righe.length) l.append(el("p", { class: "muted" }, "Nessuna produzione registrata."));
  }
  function mostraResaProduzione() {
    const r = prRicette.find((x) => String(x.id) === $("pr-ricetta").value);
    const senzaPezzi = !(Number(r?.porzioni) > 0);
    const senzaPeso = $("pr-u").value === "kg" && !(Number(r?.peso_pezzo_g) > 0);
    $("pr-misurate-label").hidden = !r || !(senzaPezzi || senzaPeso);
    const resa = [];
    if (Number(r?.porzioni) > 0) resa.push(prNum(r.porzioni) + " pezzi per dose");
    if (Number(r?.peso_pezzo_g) > 0) resa.push(prNum(r.peso_pezzo_g) + " g per pezzo");
    if (r && (senzaPezzi || senzaPeso)) resa.push("Manca la resa per questa unità. Indica le dosi lavorate e la quantità ottenuta.");
    $("pr-resa").textContent = resa.join(" · ");
  }
  function azzeraAnteprima() {
    prVersione++;
    prAnte = null; prRichiesta = null; prScelte = {};
    $("pr-anteprima").replaceChildren();
    avvisoProduzione("");
  }
  async function anteprimaProduzione() {
    if (prSalvataggio) return;
    const modifiche = [...$("pr-anteprima").querySelectorAll("[data-ingrediente]")];
    for (const campo of modifiche) {
      const quantita = campo.querySelector("input");
      const lotto = campo.querySelector("select");
      if (!quantita.reportValidity() || !(Number(quantita.value) > 0)) { avvisoProduzione("Controlla la quantità effettiva."); return; }
      if (Number(quantita.value) !== Number(campo.dataset.previsto) || lotto.value) {
        prScelte[campo.dataset.ingrediente] = { quantita: Number(quantita.value), lotto: lotto.value || null };
      } else delete prScelte[campo.dataset.ingrediente];
    }
    const versione = ++prVersione;
    avvisoProduzione("");
    prAnte = null;
    $("pr-anteprima").replaceChildren();
    const q = Number($("pr-q").value);
    const misurate = $("pr-misurate-label").hidden ? null : Number($("pr-misurate").value);
    if (!$("pr-ricetta").value || !(q > 0) || !$("pr-data").value) { avvisoProduzione("Scegli la ricetta e compila quantità e data."); return; }
    if ($("pr-u").value === "pz" && !Number.isInteger(q)) { avvisoProduzione("I pezzi sono numeri interi."); return; }
    if (misurate !== null && !(misurate > 0)) { avvisoProduzione("Scrivi quante dosi hai effettivamente lavorato."); return; }
    const arg = { p_ricetta: $("pr-ricetta").value, p_quantita: q, p_unita: $("pr-u").value, p_modalita: $("pr-mod").value,
      p_data: $("pr-data").value, p_dosi_misurate: misurate, p_scelte: { ...prScelte } };
    $("pr-anteprima").textContent = "Calcolo delle dosi e dei lotti…";
    const { data: ris, error } = await db.rpc("produzione_piano", arg);
    if (versione !== prVersione) return;
    $("pr-anteprima").replaceChildren();
    if (error || !ris) {
      avvisoProduzione(error?.message || "Anteprima non disponibile.");
      if (Object.keys(prScelte).length) $("pr-anteprima").append(pulsanteGC("Riparti dai lotti FIFO", () => {
        prScelte = {};
        anteprimaProduzione();
      }, "small sec"));
      return;
    }
    prRichiesta ||= window.crypto?.randomUUID();
    prAnte = { arg, ris };
    disegnaAnteprimaProduzione();
  }
  function disegnaAnteprimaProduzione() {
    const box = $("pr-anteprima"); box.replaceChildren();
    if (!prAnte) return;
    const { arg, ris } = prAnte;
    const c = el("div", { class: "card" });
    let modifichePendenti = false;
    const righe = ris.ingredienti || [];
    const manuali = righe.filter((i) => !["scaricato", "saltato"].includes(i.esito));
    const scaricabili = righe.filter((i) => i.esito === "scaricato").length;
    const ricetta = prRicette.find((x) => String(x.id) === String(arg.p_ricetta));
    const dosi = Number(ris.dosi) * (Number(ricetta?.dosi_base) || 1);
    c.append(el("h3", {}, "Anteprima · " + prNum(arg.p_quantita) + " " + arg.p_unita + " · " + prNum(dosi) + (dosi === 1 ? " dose" : " dosi")),
      el("p", {}, scaricabili + (scaricabili === 1 ? " ingrediente da scaricare" : " ingredienti da scaricare") + " · " + manuali.length + " da verificare"));
    if (manuali.length) c.append(el("p", { class: "msg" }, "Restano da verificare: " + manuali.map((i) => i.testo).join(", ") + "."));
    (ris.ingredienti || []).forEach((i) => {
      const [testo, colore] = ESITO_PR[i.esito] || [i.esito, ""];
      const r = el("div", { class: "inv" + (colore === "giallo" ? " giallo" : "") });
      const t = el("span", { class: "f" }, i.testo);
      t.append(el("span", { class: "tag " + (colore || "info") }, testo));
      const um = i.famiglia === "massa" ? "g" : i.famiglia === "volume" ? "ml" : "pz";
      r.append(t, el("span", { class: "a" }, i.richiesto_base == null ? "–" : prNum(i.richiesto_base) + " " + um));
      r.append(el("span", { class: "m", style: "grid-column:1/-1" }, (i.nome_nostro ? "Nome nostro: " + i.nome_nostro : "Nessun nome nostro") + (i.disponibile_base !== null && i.disponibile_base !== undefined ? " · in magazzino " + prNum(i.disponibile_base) + " " + um : "") + (i.esito !== "saltato" ? " · conservazione " + (i.giorni ? i.giorni + " giorni" : "non scritta") : "")));
      if (i.modificabile) {
        const dettaglio = el("details", { "data-ingrediente": i.chiave, "data-previsto": i.previsto_base, style: "grid-column:1/-1;min-width:0" });
        dettaglio.append(el("summary", {}, "Quantità effettiva e lotto"));
        const scelta = prScelte[i.chiave] || {};
        const quantita = el("input", { type: "number", min: "0.001", step: "0.001", value: i.richiesto_base, inputmode: "decimal" });
        const lotto = el("select", {}, el("option", { value: "" }, "FIFO · dalla fattura più vecchia"));
        (i.lotti || []).forEach((o) => lotto.append(el("option", { value: o.riga }, o.descrizione + " · " + o.fornitore + " · " + (o.lotto || "lotto non rilevato nell’XML") + " · fatt. " + o.fattura + " del " + data(o.data) + " · " + prNum(o.disponibile) + " " + um)));
        lotto.value = scelta.lotto || "";
        const applica = el("button", { type: "button", class: "sec small" }, "Ricalcola con questi dati");
        const cambiato = () => { modifichePendenti = true; reg.disabled = true; avvisoProduzione("Ricalcola prima di registrare le modifiche."); };
        quantita.addEventListener("input", cambiato); lotto.addEventListener("change", cambiato);
        applica.addEventListener("click", anteprimaProduzione);
        dettaglio.append(el("label", {}, "Quantità usata (" + um + ")", quantita), el("label", {}, "Primo lotto usato", lotto), applica);
        r.append(dettaglio);
      }
      (i.prelievi || []).forEach((m) => {
        const o = i.lotti.find((v) => v.riga === m.riga);
        if (o) r.append(el("div", { class: "m", style: "grid-column:1/-1" }, prNum(m.base) + " " + um + " · " + o.descrizione + " · " + o.fornitore + " · " + (o.lotto || "lotto non rilevato nell’XML") + " · fattura " + o.fattura + " del " + data(o.data)));
      });
      if (i.nome_nostro_id && i.esito !== "saltato" && !i.giorni) {
        const riga = el("div", { class: "row", style: "grid-column:1/-1" });
        const inp = el("input", { type: "number", inputmode: "numeric", min: "1", max: "90", placeholder: "Giorni di conservazione (" + arg.p_modalita + ")", "aria-label": "Giorni di conservazione" });
        const b = el("button", { class: "btn small sec", type: "button" }, "Salva durata");
        b.addEventListener("click", async () => {
          const g = Number(inp.value);
          if (!Number.isInteger(g) || g < 1 || g > 90) { avvisoProduzione("La durata va da 1 a 90 giorni."); return; }
          const { error } = await db.rpc("conservazione_salva", { p_nome: i.nome_nostro_id, p_modalita: arg.p_modalita, p_giorni: g });
          if (error) { avvisoProduzione("Non salvata: " + error.message); return; }
          await anteprimaProduzione();
        });
        riga.append(inp, b); r.append(riga);
      }
      c.append(r);
    });
    const sc = ris.scadenza || {};
    c.append(el("p", { class: sc.stato === "calcolata" ? "msg ok" : "msg" }, sc.stato === "calcolata" ? "Scadenza: " + data(sc.scadenza) : "Scadenza da definire: manca la durata di conservazione di almeno un ingrediente (scrivila sopra) o la ricetta non ha ingredienti."));
    const reg = el("button", { type: "button", style: "display:flex;margin:10px auto" }, "Registra produzione");
    reg.addEventListener("click", async () => {
      if (!$("pr-dest").value) { avvisoProduzione("Scegli la destinazione della produzione."); $("pr-dest").focus(); return; }
      if (!prRichiesta || prSalvataggio || prAnte?.ris !== ris) return;
      prSalvataggio = true;
      const comandi = [...$("p-produzione").querySelectorAll("input,select,button")].filter((x) => !x.disabled);
      comandi.forEach((x) => { x.disabled = true; });
      const destinazione = $("pr-dest").value;
      try {
        const { data: out, error } = await db.rpc("produzione_conferma_piano", { ...arg, p_request: prRichiesta, p_destinazione: destinazione, p_impronta: ris.impronta });
        if (error || !out?.lotto) { avvisoProduzione("Registrazione da verificare. " + (error?.message || "Riprova con gli stessi dati.")); return; }
        $("pr-dialogo").close();
        azzeraAnteprima(); $("pr-q").value = ""; $("pr-misurate").value = "";
        const ricevuta = $("pr-ricevuta");
        ricevuta.replaceChildren(el("h3", {}, "Produzione registrata · " + out.lotto));
        ricevuta.append(azioniLottoProduzione(out.lotto, destinazione));
        await caricaProduzione();
        ricevuta.scrollIntoView({ block: "center" });
      } finally {
        prSalvataggio = false;
        comandi.forEach((x) => { x.disabled = false; });
      }
    });
    if (manuali.length) {
      const accetto = el("input", { type: "checkbox" });
      reg.disabled = true;
      accetto.addEventListener("change", () => { reg.disabled = !accetto.checked || modifichePendenti; });
      c.append(el("label", {}, accetto, " Ho verificato gli ingredienti che resteranno senza scarico automatico."));
    }
    c.append(reg);
    box.append(c);
  }
  $("pr-nuova").addEventListener("click", mostraProduzione);
  $("pr-apri-lotti").addEventListener("click", () => {
    $("ar-cerca").value = "";
    $("ar-filtro").value = "tutti";
    vaiAPannello("archivio");
  });
  $("pr-chiudi").addEventListener("click", () => $("pr-dialogo").close());
  $("pr-dialogo").addEventListener("cancel", (e) => { if (prSalvataggio) e.preventDefault(); });
  $("pr-calcola").addEventListener("click", anteprimaProduzione);
  ["pr-ricetta", "pr-q", "pr-u", "pr-mod", "pr-data", "pr-misurate"].forEach((id) => {
    const campo = $(id);
    campo.addEventListener(campo.tagName === "SELECT" ? "change" : "input", () => {
      azzeraAnteprima(); mostraResaProduzione();
      $("pr-ricevuta").replaceChildren();
    });
  });
  // ── Lotti e archivio: ricerca dei lotti prodotti, scadenze e rintracciabilità (richiamo) ──
  let arProd = [], arOrig = [];
  const norm2 = (t) => String(t || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
  async function caricaArchivio() {
    avviso("");
    const [pr, og] = await Promise.all([
      tutteLePagine(() => db.from("produzioni").select("id,lotto_codice,quantita,unita,destinazione,modalita,data_produzione,scadenza,scadenza_stato,stato,annullata_motivo,ricetta:ricette(nome),ingredienti:produzioni_ingredienti(testo,esito)").order("id", { ascending: false })),
      tutteLePagine(() => db.from("produzioni_origini").select("*").order("produzione_id").order("riga_id")),
    ]);
    const errore = pr.error || og.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    arProd = pr.data || []; arOrig = og.data || [];
    disegnaArchivio();
  }
  const oggiRoma = () => new Date().toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
  function statoScadenza(x) {
    if (x.stato === "annullata") return "annullato";
    if (!x.scadenza) return "definire";
    const oggi = oggiRoma(); const lim = new Date(oggi + "T12:00:00"); lim.setDate(lim.getDate() + 3);
    if (x.scadenza < oggi) return "scaduto";
    if (x.scadenza <= lim.toLocaleDateString("sv-SE")) return "scadenza";
    return "ok";
  }
  function disegnaArchivio() {
    const q = norm2(ricercaPulita($("ar-cerca")));
    const fl = $("ar-filtro").value;
    const orig = new Map(); arOrig.forEach((o) => orig.set(o.produzione_id, [...(orig.get(o.produzione_id) || []), o]));
    const conteggi = { scadenza: 0, scaduto: 0, definire: 0 };
    arProd.forEach((x) => { const s = statoScadenza(x); if (conteggi[s] !== undefined) conteggi[s]++; });
    $("ar-n").textContent = arProd.length; $("ar-sc").textContent = conteggi.scadenza; $("ar-sd").textContent = conteggi.scaduto; $("ar-df").textContent = conteggi.definire;
    const corrisponde = (x) => {
      if (!q) return true;
      const campi = [x.lotto_codice, x.ricetta && x.ricetta.nome, ...(x.ingredienti || []).map((i) => i.testo), ...(orig.get(x.id) || []).flatMap((o) => [o.lotto_fornitore, o.fornitore, o.fattura, o.descrizione])];
      return campi.some((c) => norm2(c).includes(q));
    };
    const origineDaVerificare = (o) => Number(o.quantita) > 0 && !String(o.lotto_fornitore || "").trim();
    const vis = arProd.filter((x) => { const s = statoScadenza(x); return corrisponde(x) && (fl === "tutti" || (fl === "scadenza" && s === "scadenza") || (fl === "scaduti" && s === "scaduto") || (fl === "definire" && s === "definire") || (fl === "annullati" && s === "annullato") || (fl === "xml-da-verificare" && s !== "annullato" && (orig.get(x.id) || []).some(origineDaVerificare))); });
    // Richiamo: se la ricerca coincide con un lotto fornitore, elenco di chi lo ha usato
    const rb = $("ar-richiamo"); rb.replaceChildren();
    if (q.length >= 3) {
      const trovati = arOrig.filter((o) => o.stato !== "annullata" && Number(o.quantita) > 0 && (norm2(o.lotto_fornitore).includes(q) || norm2(o.fornitore).includes(q) || norm2(o.fattura) === q));
      if (trovati.length) {
        const prodotti = [...new Set(trovati.map((o) => o.lotto_codice))];
        const box = el("div", { class: "card" });
        box.append(el("h3", { style: "margin:0 0 6px" }, "Rintracciabilità: " + prodotti.length + (prodotti.length === 1 ? " lotto prodotto" : " lotti prodotti") + " con «" + $("ar-cerca").value.trim() + "»"));
        const righe = prodotti.map((c) => { const p = arProd.find((x) => x.lotto_codice === c) || {}; const o = trovati.find((t) => t.lotto_codice === c);
          return c + " · " + (o.ricetta || "") + " · prodotto il " + data(o.data_produzione) + " · " + (p.destinazione || "") + " · " + (p.quantita !== undefined ? prNum(p.quantita) + " " + (p.unita === "kg" ? "kg" : "pz") : "") + " · scadenza " + (p.scadenza ? data(p.scadenza) : "da definire") + " · da " + o.fornitore + (o.lotto_fornitore ? " lotto " + o.lotto_fornitore : " fattura " + o.fattura); });
        righe.forEach((r) => box.append(el("div", { class: "m", style: "padding:3px 0" }, r)));
        const cp = el("button", { type: "button", class: "btn small sec", style: "margin-top:8px" }, "Copia l'elenco");
        cp.addEventListener("click", async () => { try { await navigator.clipboard.writeText(righe.join("\n")); cp.textContent = "Copiato"; } catch { avviso("Copia non riuscita: selezionate il testo a mano."); } });
        box.append(cp); rb.append(box);
      }
    }
    const l = $("ar-lista"); l.replaceChildren();
    const ETICH_AR = { annullato: ["Annullato", "rosso"], scaduto: ["Scaduto", "rosso"], scadenza: ["Scade a breve", "giallo"], definire: ["Scadenza da definire", "giallo"], ok: ["In corso", "info"] };
    if (vis.length) l.append(tabellaGC([
      { t: "Lotto", forte: true, v: (x) => x.lotto_codice + " · " + ((x.ricetta && x.ricetta.nome) || "ricetta") },
      { t: "Prodotto il", v: (x) => data(x.data_produzione) },
      { t: "Destinazione", v: (x) => x.destinazione + " · " + x.modalita },
      { t: "Scadenza", v: (x) => x.scadenza ? data(x.scadenza) : "da definire" },
      { t: "Stato", v: (x) => { const e = ETICH_AR[statoScadenza(x)]; return etichettaGC(e[0], e[1]); } },
      { t: "Quantità", n: true, v: (x) => el("b", {}, prNum(x.quantita) + " " + (x.unita === "kg" ? "kg" : "pz")) },
    ], vis, { classe: (x) => { const s = statoScadenza(x); return s === "scaduto" ? "rosso" : s === "scadenza" || s === "definire" ? "giallo" : ""; }, dettaglio: (x, det) => {
      const pannello = el("section", { class: "ar-scheda", "aria-label": "Tracciabilità del lotto " + x.lotto_codice });
      const testa = el("div", { class: "ar-testa" }, el("h3", {}, "Tracciabilità del lotto"));
      if (x.stato === "registrata") {
        testa.append(pulsanteGC("Stampa / ristampa etichetta", () => apriEtichettaLotto(x), "btn small"));
      }
      pannello.append(testa);
      if (x.annullata_motivo) pannello.append(el("p", {}, "Motivo dell’annullamento: " + x.annullata_motivo));
      const origini = (orig.get(x.id) || []).filter((o) => Number(o.quantita) > 0);
      if (origini.length) {
        pannello.append(el("h4", {}, "Ingredienti scaricati"));
        const righe = el("ul", { class: "ar-origini" });
        const campo = (titolo, valore) => el("div", {}, el("small", {}, titolo), valore);
        for (const o of origini) {
          const fattura = [o.fattura, data(o.data_fattura)].filter(Boolean).join(" · ");
          righe.append(el("li", {},
            el("div", {}, el("strong", {}, o.descrizione || "Ingrediente"), el("span", { class: "ar-fornitore" }, o.fornitore || "Fornitore non indicato")),
            campo("Quantità", [prNum(o.quantita), o.unita].filter(Boolean).join(" ")),
            campo("Fattura", fattura || "Non indicata"),
            campo("Lotto fornitore", o.lotto_fornitore || "Lotto non rilevato nell’XML · da verificare su etichetta o DDT")));
        }
        pannello.append(righe);
      }
      const mancanti = lista(x.ingredienti).filter((i) => !["scaricato", "saltato"].includes(i.esito));
      if (mancanti.length) {
        pannello.append(el("h4", {}, "Ingredienti senza scarico automatico"),
          el("ul", { class: "ar-mancanti" }, mancanti.map((i) => el("li", {}, i.testo))));
      }
      if (!origini.length && !mancanti.length) pannello.append(el("p", { class: "muted" }, "Nessun ingrediente registrato per questo lotto."));
      det.replaceChildren(pannello);
    } }));
    if (!vis.length) l.append(el("p", { class: "muted" }, arProd.length ? "Nessun lotto con questa ricerca." : "Nessun lotto: si creano da Lotti › Produzione."));
  }
  $("ar-cerca").addEventListener("input", disegnaArchivio); $("ar-filtro").addEventListener("change", disegnaArchivio);

  // ── Carico merci: righe documentate e verifica del codice di lotto ──
  let rmRighe = [], rmVisibili = 50;
  const rmHaLotto = (r) => Boolean(String(r.lotto_fornitore || "").trim());
  function rmCellaLotto(r) {
    if (!rmHaLotto(r)) return etichettaGC("Lotto non riportato nell’XML", "giallo");
    if (r.lotto_fonte !== "PDF") return String(r.lotto_fornitore);
    const date = [...new Set((r.lotti_pdf || []).map((lotto) => lotto.scadenza).filter(Boolean))];
    const fonte = date.length ? "PDF · Scadenza " + date.map(data).join(" / ") : "Da PDF";
    return el("div", {}, String(r.lotto_fornitore), el("small", { class: "lavoro-secondario" }, fonte));
  }
  async function caricaRicezioneMerce() {
    $("rm-conteggi").replaceChildren();
    $("rm-lista").textContent = "Caricamento dei carichi…";
    const { data: righe, error } = await tutteLePagine(() =>
      db.from("magazzino_lotti")
        .select("riga_id,numero,data_fattura,fornitore,descrizione,nome_nostro,lotto_fornitore,lotto_fonte,lotti_pdf,carico,giacenza,unita")
        .order("data_fattura", { ascending: false }).order("riga_id", { ascending: false }));
    rmRighe = error ? [] : righe || [];
    if (error) { $("rm-lista").textContent = "Carichi non disponibili: " + error.message; return; }
    rmVisibili = 50;
    disegnaRicezioneMerce();
  }
  function disegnaRicezioneMerce() {
    const testo = norm2(ricercaPulita($("rm-cerca")));
    const filtro = $("rm-filtro").value;
    const vis = rmRighe.filter((r) => {
      if (filtro !== "tutti" && rmHaLotto(r) !== (filtro === "presente")) return false;
      return !testo || [r.descrizione, r.nome_nostro, r.fornitore, r.numero, r.lotto_fornitore].some((v) => norm2(v).includes(testo));
    });
    $("rm-conteggi").replaceChildren(cifreGC([["Righe trovate", String(vis.length)], ["Da verificare", String(vis.filter((r) => !rmHaLotto(r)).length)]]));
    const box = $("rm-lista");
    box.replaceChildren();
    if (!vis.length) { box.textContent = "Nessun carico corrispondente."; return; }
    box.append(tabellaGC([
      { t: "Prodotto e fornitore", forte: true, v: (r) => el("div", {}, r.nome_nostro || r.descrizione, el("small", { class: "lavoro-secondario" }, r.fornitore || "–")) },
      { t: "Fattura", v: (r) => el("div", {}, String(r.numero || "–"), el("small", { class: "lavoro-secondario" }, r.data_fattura ? data(r.data_fattura) : "–")) },
      { t: "Lotto fornitore", v: rmCellaLotto },
      { t: "Carico / residuo", v: (r) => [prNum(r.carico), prNum(r.giacenza)].join(" / ") + " " + (r.unita || "") },
    ], vis.slice(0, rmVisibili)));
    if (rmVisibili < vis.length) box.append(pulsanteGC("Mostra altre righe", () => {
      rmVisibili += 50;
      disegnaRicezioneMerce();
      $("rm-lista").querySelector("button")?.focus();
    }, "btn sec"));
  }
  ["rm-cerca", "rm-filtro"].forEach((id) => {
    $(id).addEventListener(id === "rm-cerca" ? "input" : "change", () => {
      rmVisibili = 50;
      disegnaRicezioneMerce();
    });
  });
  // ── Libro allergeni: consultazione di ingredienti, allergeni e tracce (sola lettura; si conferma in Menu › Prodotti) ──
  let alProd = [], alAll = [], alIngr = new Map();
  async function caricaAllergeni() {
    avviso("");
    const [pr, al, ing] = await Promise.all([
      tutteLePagine(() => db.from("menu_prodotti_elenco").select("id,codice,nome,categoria,origine,ricetta_id,ricetta_nome,allergeni,allergeni_confermati,allergeni_fonte,tracce,allergeni_proposti").order("nome").order("id")),
      db.from("allergeni").select("codice,nome,ordine").order("ordine"),
      tutteLePagine(() => db.from("ricette_ingredienti").select("ricetta_id,testo,quantita,unita,ordine").order("ordine").order("id")),
    ]);
    const errore = pr.error || al.error || ing.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    alProd = pr.data || []; alAll = al.data || []; alIngr = new Map();
    (ing.data || []).forEach((x) => alIngr.set(x.ricetta_id, [...(alIngr.get(x.ricetta_id) || []), x]));
    const sel = $("al-con"); const prima = sel.value; sel.replaceChildren(el("option", { value: "" }, "Qualsiasi allergene"));
    alAll.forEach((a) => sel.append(el("option", { value: a.codice }, "Contiene: " + a.nome))); sel.value = prima;
    disegnaAllergeni();
  }
  const statoAllergeni = (x) => x.allergeni_confermati && x.allergeni !== null ? "confermati" : ((x.allergeni_proposti || []).length ? "proposti" : "mancanti");
  function disegnaAllergeni() {
    const q = norm2(ricercaPulita($("al-cerca"))), st = $("al-stato").value, con = $("al-con").value, vista = $("al-vista").value;
    const nome = (c) => (alAll.find((a) => a.codice === c) || { nome: c }).nome;
    const cont = { confermati: 0, proposti: 0, mancanti: 0 }; alProd.forEach((x) => cont[statoAllergeni(x)]++);
    $("al-n").textContent = alProd.length; $("al-ok").textContent = cont.confermati; $("al-pr").textContent = cont.proposti; $("al-ma").textContent = cont.mancanti;
    const vis = alProd.filter((x) => {
      const s = statoAllergeni(x);
      if (st !== "tutti" && st !== s) return false;
      if (con && !((x.allergeni || []).includes(con) || (s === "proposti" && lista(x.allergeni_proposti).includes(con)))) return false;
      if (!q) return true;
      return norm2(x.nome).includes(q) || (alIngr.get(x.ricetta_id) || []).some((i) => norm2(i.testo).includes(q));
    });
    const l = $("al-lista"); l.replaceChildren();
    if (!vis.length) { l.append(el("p", { class: "muted" }, alProd.length ? "Nessun prodotto con questa scelta." : "Nessun prodotto nel Menu: si creano in Menu › Prodotti.")); return; }
    if (vista === "tabella") {
      const w = el("div", { class: "tw ced-tw" }); const t = el("table", { class: "al" });
      const h = el("tr"); h.append(el("th", {}, "Prodotto")); alAll.forEach((a) => h.append(el("th", { title: a.nome }, a.nome.replace("Cereali con ", "").replace("Frutta a ", "").slice(0, 10)))); h.append(el("th", {}, "Stato")); t.append(h);
      vis.forEach((x) => {
        const s = statoAllergeni(x); const r = el("tr"); r.append(el("td", {}, x.nome));
        alAll.forEach((a) => {
          const pres = lista(x.allergeni).includes(a.codice), prop = s === "proposti" && lista(x.allergeni_proposti).includes(a.codice), tr = lista(x.tracce).includes(a.codice);
          r.append(el("td", { title: a.nome }, s === "confermati" ? (pres ? "●" : tr ? "○" : "–") : prop ? "◐" : "?"));
        });
        r.append(el("td", {}, { confermati: "Confermato", proposti: "Da confermare", mancanti: "Mancante" }[s])); t.append(r);
      });
      w.append(t); l.append(w, el("p", { class: "muted" }, "● presente (confermato) · ○ possibili tracce (confermate) · – assente (confermato) · ◐ proposto dagli ingredienti, da confermare · ? dato mancante")); return;
    }
    vis.forEach((x) => {
      const s = statoAllergeni(x);
      const d = el("details", { class: "inv" + (s === "mancanti" ? " giallo" : ""), style: "display:block" });
      const t = el("summary", {}, x.nome + (x.categoria ? " · " + x.categoria : "") + " ");
      t.append(el("span", { class: "tag " + (s === "confermati" ? "info" : "giallo") }, { confermati: "Confermato", proposti: "Da confermare", mancanti: "Dato mancante" }[s])); d.append(t);
      const box = el("div", { style: "padding:6px 0" });
      if (s === "confermati") {
        if (lista(x.allergeni).length) lista(x.allergeni).forEach((c) => box.append(el("span", { class: "al-chip" }, nome(c)))); else box.append(el("span", { class: "m" }, "Nessun allergene (confermato)."));
      } else if (s === "proposti") { (x.allergeni_proposti || []).forEach((c) => box.append(el("span", { class: "al-chip prop" }, nome(c)))); box.append(el("div", { class: "m" }, "Proposti dagli ingredienti: non ancora confermati dal titolare.")); }
      else box.append(el("div", { class: "m" }, "Allergeni non compilati: un dato mancante non vuol dire «nessun allergene»."));
      if (x.tracce === null || x.tracce === undefined) box.append(el("div", { class: "m" }, "Tracce: non dichiarate."));
      else if (!lista(x.tracce).length) box.append(el("div", { class: "m" }, "Tracce: nessuna dichiarata."));
      else { box.append(el("span", { class: "m" }, "Possibili tracce: ")); lista(x.tracce).forEach((c) => box.append(el("span", { class: "al-chip trac" }, nome(c)))); }
      d.append(box);
      const ing = alIngr.get(x.ricetta_id) || [];
      d.append(el("div", { class: "m", style: "padding:2px 0" }, ing.length ? "Ingredienti: " + ing.map((i) => i.testo).join(", ") + "." : (x.origine === "ricetta" ? "Ricetta senza ingredienti scritti." : "Prodotto non prodotto da noi: ingredienti dalla scheda del fornitore (non ancora collegata).")));
      if (x.allergeni_fonte) d.append(el("div", { class: "m" }, "Fonte: " + x.allergeni_fonte));
      const b = el("button", { type: "button", class: "btn small sec", style: "margin-top:6px" }, "Apri in Prodotti per confermare");
      b.addEventListener("click", () => { location.hash = "#/s18/prodotti"; }); d.append(b);
      l.append(d);
    });
  }
  ["al-cerca"].forEach((id) => $(id).addEventListener("input", disegnaAllergeni)); ["al-stato", "al-con", "al-vista"].forEach((id) => $(id).addEventListener("change", disegnaAllergeni));
  $("al-stampa").addEventListener("click", () => {
    const aperti = [...document.querySelectorAll("#al-lista details")]; aperti.forEach((d) => { d.dataset.era = d.open ? "1" : ""; d.open = true; });
    document.body.classList.add("stampa-libro");
    const fine = () => { document.body.classList.remove("stampa-libro"); aperti.forEach((d) => { d.open = d.dataset.era === "1"; }); window.removeEventListener("afterprint", fine); };
    window.addEventListener("afterprint", fine); window.print();
  });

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
    const produzioni = () => db.from("produzioni").select("id,lotto_codice,quantita,unita,destinazione,modalita,data_produzione,scadenza,stato,ricetta_id,ricetta:ricette(nome),ingredienti_registrati:produzioni_ingredienti(testo,esito,nome_nostro_id)").eq("stato", "registrata");
    const [ultime, scelta] = await Promise.all([
      produzioni().in("destinazione", ["riserve", "standard"]).order("id", { ascending: false }).limit(500),
      etDaArchivio == null ? Promise.resolve({data: []}) : produzioni().eq("id", etDaArchivio),
    ]);
    if (lettura !== etLettura) return;
    const erroreLotti = ultime.error || scelta.error;
    if (erroreLotti) { $("et-lista").replaceChildren(); avviso("Lettura non riuscita: " + erroreLotti.message); return; }
    const lotti = [...new Map([...lista(scelta.data), ...lista(ultime.data)].map((x) => [x.id, x])).values()];
    const rid = [...new Set(lotti.map((x) => x.ricetta_id).filter(Boolean))], vuoto = Promise.resolve({ data: [], error: null });
    const [st, og, sc, ing, pd, al] = await Promise.all([
      lotti.length ? tutteLePagine(() => db.from("etichette_stampe").select("produzione_id,tipo,copie,stampata_il").order("id")) : vuoto,
      lotti.length ? tutteLePagine(() => db.from("produzioni_origini").select("produzione_id,descrizione,lotto_fornitore,quantita,unita,fornitore,fattura,data_fattura").order("produzione_id").order("riga_id")) : vuoto,
      lotti.length ? tutteLePagine(() => db.from("produzioni_schede").select("produzione_id,schede").order("produzione_id")) : vuoto,
      rid.length ? tutteLePagine(() => db.from("ricette_ingredienti").select("ricetta_id,testo,ordine").in("ricetta_id", rid).order("ordine").order("id")) : vuoto,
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
  function datiEtichetta(x) {
    const nome = (c) => (alAll.find((a) => a.codice === c) || { nome: c }).nome;
    const pd = etProdotti.get(x.ricetta_id);
    const ing = x.ingredienti_registrati?.length ? x.ingredienti_registrati : etIngr.get(x.ricetta_id) || [];
    let all = "DA CONFERMARE";
    if (pd && pd.allergeni_confermati && pd.allergeni !== null) { all = lista(pd.allergeni).length ? lista(pd.allergeni).map(nome).join(", ").toUpperCase() : "nessun allergene dichiarato"; if (lista(pd.tracce).length) all += " · Possibili tracce: " + lista(pd.tracce).map(nome).join(", "); }
    const sch = etSchede.get(x.id) || {}, trovati = (sch.allergeni || []).map(nome);
    if (trovati.length) all += (all === "DA CONFERMARE" ? " · " : " · ") + "Da schede tecniche: " + trovati.join(", ").toUpperCase();
    const daVerificare = (x.ingredienti_registrati || []).filter((i) => !["scaricato", "saltato"].includes(i.esito));
    const incomplete = daVerificare.length > 0 || (sch.mancanti || []).length > 0;
    if (incomplete) {
      all = all.replace("nessun allergene dichiarato", "allergeni da verificare");
      all += " · Verificare le schede degli ingredienti senza tracciabilità completa";
    }
    const origini = etOrig.get(x.id) || [];
    return {
      titolo: (x.ricetta && x.ricetta.nome) || "Prodotto",
      righe: [[(incomplete ? "Ingredienti da verificare: " : "Ingredienti: "), ing.length ? ing.map((i) => i.testo).join(", ") : ""], ["Allergeni: ", all],
        ["Lotto: ", x.lotto_codice + "   Prodotto il: " + data(x.data_produzione)],
        ["Da consumarsi entro: ", x.scadenza ? data(x.scadenza) : "(scadenza da definire)"],
        ["Quantità: ", prNum(x.quantita) + " " + (x.unita === "kg" ? "kg" : "pz") + "   Conservazione: " + x.modalita]],
      piccole: [origini.length ? "Ingredienti da: " + origini.map((o) => o.descrizione + " · " + prNum(o.quantita) + " " + (o.unita || "") + " · " + (o.lotto_fornitore || "lotto fornitore non indicato") + " · " + o.fornitore + ", fattura " + o.fattura + " del " + data(o.data_fattura)).join("; ") : null, TESTO_PRODUTTORE].filter(Boolean),
      mancanti: sch.mancanti || [],
    };
  }
  function costruisciEtichetta(x) {
    const d = datiEtichetta(x); const L = el("div", { class: "et-label" });
    L.append(el("h4", {}, d.titolo));
    d.righe.forEach(([k, v]) => L.append(el("div", {}, [el("b", {}, k), v])));
    d.piccole.forEach((t) => L.append(el("div", { style: "font-size:9px" }, t)));
    return L;
  }
  // ── Stampa diretta sulla Epson TM-T20III di rete (ePOS-Print XML), come nel vecchio gestionale ──
  const EPOS_LARGHEZZA = 576, EPOS_NS = "http://www.epson-pos.com/schemas/2011/03/epos-print";
  const MSG_EPOS = { DeviceNotFound: "risponde ma non trova il dispositivo con questo ID: controlla l'ID dispositivo ePOS nella configurazione web", SchemaError: "non ha accettato il comando", PrintSystemError: "segnala un errore del sistema di stampa: spegnila e riaccendila", EPTR_COVER_OPEN: "ha il coperchio aperto", EPTR_REC_EMPTY: "ha finito la carta", EPTR_CUTTER: "ha la taglierina bloccata", EPTR_MECHANICAL: "ha un errore meccanico", EX_DEVICE_BUSY: "è occupata con un altro lavoro: riprova tra qualche secondo", EX_TIMEOUT: "non ha finito di stampare in tempo: controlla carta e coperchio" };
  function righeCanvas(ctx, testo, maxW) { const out = []; let cur = ""; String(testo || "").split(/\s+/).filter(Boolean).forEach((w) => { const t = cur ? cur + " " + w : w; if (cur && ctx.measureText(t).width > maxW) { out.push(cur); cur = w; } else cur = t; }); if (cur) out.push(cur); return out; }
  function disegnaEtichettaCanvas(x) {
    const d = datiEtichetta(x), W = EPOS_LARGHEZZA, P = 10, maxW = W - 2 * P;
    const prova = document.createElement("canvas"); prova.width = W; prova.height = 10; const c0 = prova.getContext("2d");
    const blocchi = [];
    c0.font = "bold 32px Arial"; righeCanvas(c0, d.titolo, maxW).forEach((t) => blocchi.push({ t, f: "bold 32px Arial", h: 38 }));
    d.righe.forEach(([k, v]) => { c0.font = "bold 22px Arial"; righeCanvas(c0, k + v, maxW).forEach((t, i) => blocchi.push({ t, f: i === 0 ? "bold 22px Arial" : "22px Arial", h: 27 })); });
    c0.font = "18px Arial"; d.piccole.forEach((txt) => righeCanvas(c0, txt, maxW).forEach((t) => blocchi.push({ t, f: "18px Arial", h: 22 })));
    const H = blocchi.reduce((a, b) => a + b.h, 0) + 2 * P;
    const cv = document.createElement("canvas"); cv.width = W; cv.height = H; const c = cv.getContext("2d");
    c.fillStyle = "#fff"; c.fillRect(0, 0, W, H); c.fillStyle = "#000"; c.textBaseline = "top";
    let y = P; blocchi.forEach((b) => { c.font = b.f; c.fillText(b.t, P, y); y += b.h; });
    return { cv, c, W, H };
  }
  function rasterizza(data, w, h, soglia) { const per = Math.ceil(w / 8), out = new Uint8Array(per * h); for (let y = 0; y < h; y++) for (let xx = 0; xx < w; xx++) { const i = (y * w + xx) * 4; const lum = data[i + 3] === 0 ? 255 : 0.299 * data[i] + 0.587 * data[i + 1] + 0.114 * data[i + 2]; if (lum < (soglia || 160)) out[y * per + (xx >> 3)] |= 0x80 >> (xx & 7); } return out; }
  function xmlEpos(bytes, w, h) { let b = ""; for (let i = 0; i < bytes.length; i += 0x8000) b += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
    return '<?xml version="1.0" encoding="utf-8"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><epos-print xmlns="' + EPOS_NS + '"><image width="' + w + '" height="' + h + '" color="color_1" mode="mono">' + btoa(b) + '</image><feed line="2"/><cut type="feed"/></epos-print></s:Body></s:Envelope>'; }
  async function inviaEpos(ip, devid, xml) {
    if (!ip) throw new Error("Scrivi l'indirizzo IP della stampante.");
    if (!/^[A-Za-z0-9_.-]{1,30}$/.test(devid)) throw new Error("ID dispositivo ePOS non valido: solo lettere, cifre, «_», «.» e «-», al massimo 30 caratteri.");
    const ctrl = new AbortController(); const t = setTimeout(() => ctrl.abort(), 12000); let res;
    try { res = await fetch("https://" + ip + "/cgi-bin/epos/service.cgi?devid=" + encodeURIComponent(devid) + "&timeout=10000", { method: "POST", headers: { "Content-Type": "text/xml; charset=utf-8", SOAPAction: '""' }, body: xml, signal: ctrl.signal, targetAddressSpace: "local" }); }
    catch (e) { throw new Error(e.name === "AbortError" ? "La stampante non risponde (" + ip + "): controlla che sia accesa, nella stessa rete wifi e che l'IP sia giusto." : "Non riesco a parlare con la stampante. Controlla: 1) apri https://" + ip + " in Chrome e accetta il certificato; 2) consenti a Chrome l'accesso alla rete locale (lucchetto accanto all'indirizzo); 3) stampante accesa e IP giusto; 4) ePOS-Print attivo nella configurazione web."); }
    finally { clearTimeout(t); }
    if (!res.ok) throw new Error("La stampante ha risposto con errore " + res.status + ": verifica che ePOS-Print sia attivo nella sua configurazione web.");
    const corpo = await res.text(); if (/success="true"/i.test(corpo)) return true;
    const code = (corpo.match(/code="([^"]*)"/i) || [])[1] || ""; throw new Error("La stampante " + (MSG_EPOS[code] || "ha rifiutato il lavoro" + (code ? " (" + code + ")" : "")) + ".");
  }
  async function stampaEpsonEtichetta(x, copie) {
    const ip = $("et-ip").value.trim(), devid = $("et-devid").value.trim() || "local_printer";
    for (let i = 0; i < copie; i++) { const { c, W, H } = disegnaEtichettaCanvas(x); const img = c.getImageData(0, 0, W, H); await inviaEpos(ip, devid, xmlEpos(rasterizza(img.data, W, H), W, H)); }
  }
  function impostaModoStampa() {
    const m = memoLocale.get("et_modo") === "epson" ? "epson" : "finestra"; $("et-modo").value = m; $("et-epson").hidden = m !== "epson";
    $("et-ip").value = memoLocale.get("et_ip") || "192.168.1.23"; $("et-devid").value = memoLocale.get("et_devid") || "local_printer_pasticceria";
  }
  $("et-modo").addEventListener("change", () => { memoLocale.set("et_modo", $("et-modo").value); $("et-epson").hidden = $("et-modo").value !== "epson"; });
  ["et-ip", "et-devid"].forEach((id) => $(id).addEventListener("change", () => memoLocale.set(id.replace("-", "_"), $(id).value.trim())));
  $("et-prova").addEventListener("click", async () => {
    const e = $("et-esito-epson"); e.textContent = "Invio la prova…"; memoLocale.set("et_ip", $("et-ip").value.trim()); memoLocale.set("et_devid", $("et-devid").value.trim());
    try { await stampaEpsonEtichetta({ ricetta: { nome: "Prova di stampa" }, ricetta_id: null, id: 0, lotto_codice: "PROVA", data_produzione: new Date().toLocaleDateString("sv-SE"), scadenza: null, quantita: 1, unita: "pz", modalita: "frigo" }, 1); e.textContent = "Prova inviata: se la stampante ha stampato, è tutto a posto."; }
    catch (err) { e.textContent = err.message; }
  });

  function disegnaEtichette() {
    const q = norm2(ricercaPulita($("et-cerca"))); const l = $("et-lista"); l.replaceChildren();
    const vis = etProd.filter((x) => !q || norm2(x.lotto_codice).includes(q) || norm2(x.ricetta && x.ricetta.nome).includes(q));
    vis.forEach((x) => {
      const volte = etStampe.get(x.id) || [];
      const r = el("details", { class: "inv", style: "display:block" });
      r.open = !!q && q === norm2(x.lotto_codice);
      const t = el("summary", {}, x.lotto_codice + " · " + ((x.ricetta && x.ricetta.nome) || "") + " · " + prNum(x.quantita) + " " + (x.unita === "kg" ? "kg" : "pz") + " · " + x.destinazione + " ");
      t.append(el("span", { class: "tag " + (volte.length ? "info" : "giallo") }, volte.length ? "Stampata " + volte.reduce((a, v) => a + v.copie, 0) + " copie in " + volte.length + (volte.length === 1 ? " volta" : " volte") : "Mai stampata")); r.append(t);
      const anteprima = el("div", { style: "border:1px dashed var(--line);padding:6px;margin:6px 0;background:#fff;color:#000;font:12px/1.3 Arial,sans-serif" });
      anteprima.append(costruisciEtichetta(x).cloneNode(true)); r.append(anteprima);
      const mc = datiEtichetta(x).mancanti; if (mc.length) r.append(el("p", { class: "msg", style: "grid-column:1/-1" }, "Manca la scheda tecnica di: " + mc.join(", ") + ". Gli allergeni di questi prodotti non sono controllati (Fornitori e dizionario › Schede tecniche)."));
      const f = el("div", { class: "row" });
      const copie = el("input", { type: "number", min: "1", max: "100", value: "1", inputmode: "numeric", "aria-label": "Copie" });
      const b = el("button", { type: "button", class: "btn small" }, volte.length ? "Ristampa" : "Stampa");
      b.addEventListener("click", async () => {
        const n = Number(copie.value); if (!Number.isInteger(n) || n < 1 || n > 100) { avviso("Le copie vanno da 1 a 100."); return; }
        b.disabled = true;
        const { data: out, error } = await db.rpc("etichetta_registra", { p_produzione: x.id, p_copie: n });
        if (error) { b.disabled = false; avviso("Non registrata: " + error.message); return; }
        if ($("et-modo").value === "epson") {
          try { await stampaEpsonEtichetta(x, n); avviso((out.tipo === "ristampa" ? "Ristampa" : "Stampa") + " inviata alla stampante per " + out.lotto, true); }
          catch (err) { avviso("Registrata, ma la stampante non ha stampato: " + err.message); }
        } else {
        const box = $("et-stampa"); box.replaceChildren();
        const w = Number($("et-w").value), h = Number($("et-h").value);
        memoLocale.set("et_w", $("et-w").value); memoLocale.set("et_h", $("et-h").value);
        const stile = document.getElementById("et-pagina") || document.head.appendChild(el("style", { id: "et-pagina" }));
        stile.textContent = w > 0 && h > 0 ? "@media print{@page{size:" + w + "mm " + h + "mm;margin:0} #et-stampa .et-label{width:" + w + "mm;height:" + h + "mm}}" : "";
        for (let i = 0; i < n; i++) box.append(costruisciEtichetta(x));
        document.body.classList.add("stampa-etichetta");
        const fine = () => { document.body.classList.remove("stampa-etichetta"); box.replaceChildren(); window.removeEventListener("afterprint", fine); };
        window.addEventListener("afterprint", fine); window.print();
        avviso(out.tipo === "ristampa" ? "Ristampa registrata per " + out.lotto : "Stampa registrata per " + out.lotto, true);
        }
        await caricaEtichette();
      });
      f.append(copie, b); r.append(f);
      if (volte.length) r.append(el("div", { class: "m" }, "Ultima stampa: " + new Date(volte.map((v) => v.stampata_il).sort().pop()).toLocaleString("it-IT")));
      l.append(r);
    });
    if (!vis.length) l.append(el("p", { class: "muted" }, etProd.length ? "Nessun lotto con questa ricerca." : "Nessuna etichetta in elenco. Per stampare un lotto destinato al banco, aprilo in Lotti e archivio."));
  }
  $("et-cerca").addEventListener("input", disegnaEtichette);

  // ── Fornitori: anagrafica unica (Fatture, Banca, Lotti) con richiesta dei dati mancanti ──
  let fornTutti = [], fornApri = null;
  async function caricaBannerFornitori() {
    const { data: d } = await db.from("fornitori_scheda").select("soggetto_id,denominazione,mancanti").eq("origine", "fattura").eq("cessato", false).limit(200);
    const nuovi = (d || []).filter((x) => (x.mancanti || []).length);
    document.querySelectorAll(".forn-banner").forEach((b) => {
      b.replaceChildren();
      if (!nuovi.length) return;
      const m = el("div", { class: "msg" }, nuovi.length + (nuovi.length === 1 ? " fornitore nuovo da completare: " : " fornitori nuovi da completare: ") + nuovi.slice(0, 3).map((x) => x.denominazione).join(", ") + (nuovi.length > 3 ? "…" : "") + ". Servono email, PEC, telefono, agente, email agente, email per gli ordini e modalità di pagamento. ");
      const bt = el("button", { type: "button", class: "small sec" }, "Completa ora");
      bt.addEventListener("click", () => { ricorda("forn_filtro", "nuovi"); location.hash = "#/s2/fornitori"; });
      m.append(bt); b.append(m);
    });
  }
  async function caricaFornitori() {
    avviso("");
    $("fo-filtro").value = ricorda("forn_filtro") || "tutti";
    const r = await tutteLePagine(() => db.from("fornitori_scheda").select("*").order("ultima_fattura", { ascending: false, nullsFirst: false }).order("soggetto_id"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    fornTutti = r.data || [];
    disegnaFornitori(); caricaBannerFornitori();
  }
  function disegnaFornitori() {
    const q = norm2(ricercaPulita($("fo-cerca"))), fl = $("fo-filtro").value; ricorda("forn_filtro", fl);
    const nuovi = fornTutti.filter((x) => x.origine === "fattura" && (x.mancanti || []).length && !x.cessato);
    $("fo-n").textContent = fornTutti.length; $("fo-nu").textContent = nuovi.length;
    $("fo-ma").textContent = fornTutti.filter((x) => (x.mancanti || []).length && !x.cessato && x.origine !== "storico").length;
    $("fo-me").textContent = fornTutti.filter((x) => x.lotti_stato === "merce").length;
    const vis = fornTutti.filter((x) => {
      if (q && !(norm2(x.denominazione).includes(q) || String(x.partita_iva || "").includes(q))) return false;
      if (fl === "nuovi") return x.origine === "fattura" && (x.mancanti || []).length && !x.cessato;
      if (fl === "mancanti") return (x.mancanti || []).length && !x.cessato && x.origine !== "storico";
      if (fl === "merce" || fl === "non_merce" || fl === "da_decidere") return x.lotti_stato === fl;
      if (fl === "fuori_magazzino") return x.escluso_magazzino;
      if (fl === "cessati") return x.cessato;
      if (fl === "m_cassa") return x.metodo === "cassa" && !x.cessato;
      if (fl === "m_banca") return x.metodo === "banca" && !x.cessato;
      if (fl === "m_misto") return x.metodo === "misto" && !x.cessato;
      if (fl === "m_nonsipaga") return x.metodo === "non si paga" && !x.cessato;
      if (fl === "m_nessuno") return !x.metodo && !x.cessato;
      return true;
    });
    const l = $("fo-lista"); l.replaceChildren();
    if (vis.length) l.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (x) => x.denominazione },
      { t: "Partita IVA", v: (x) => x.partita_iva || "–" },
      { t: "Stato", v: (x) => {
        const t = el("span", {});
        if (x.origine === "fattura") t.append(etichettaGC("Nuovo", "giallo"));
        if (lista(x.mancanti).length) t.append(el("span", { class: "tag giallo", title: lista(x.mancanti).join(", ") }, "Mancano " + lista(x.mancanti).length));
        t.append(etichettaGC(({ merce: "Merce", non_merce: "Fuori da Lotti", da_decidere: "Lotti: da decidere" })[x.lotti_stato] || "Lotti: –", x.lotti_stato === "merce" ? "info" : "neutro"));
        if (x.escluso_magazzino) t.append(etichettaGC("Fuori dal magazzino", "neutro"));
        if (x.cessato) t.append(etichettaGC("Cessato", "rosso"));
        return t; } },
      { t: "Metodo di pagamento", v: (x) => x.metodo ? etichettaGC(({ cassa: "Cassa (contanti)", banca: "Banca", misto: "Misto", "non si paga": "Non si paga" })[x.metodo] || x.metodo, x.metodo === "banca" ? "info" : x.metodo === "cassa" ? "giallo" : "neutro") : etichettaGC("non scritto", "neutro") },
      { t: "Fatture", n: true, v: (x) => num(x.n_fatture) },
      { t: "Ultima", v: (x) => x.ultima_fattura ? data(x.ultima_fattura) : "" },
      { t: "Scheda", az: true, v: (x) => el("span", { class: "tag " + ((x.mancanti || []).length && x.origine === "fattura" ? "giallo" : "neutro") }, "Apri e completa") },
    ], vis.slice(0, 300), { classe: (x) => (x.mancanti || []).length && x.origine === "fattura" ? "giallo" : "", aperta: (x) => fornApri === x.soggetto_id, dettaglio: (x, det) => { det.replaceChildren(rigaFornitore(x)); } }));
    if (vis.length > 300) l.append(el("p", { class: "muted" }, "Mostrati i primi 300 su " + vis.length + ": restringi la ricerca."));
    if (!vis.length) l.append(el("p", { class: "muted" }, fornTutti.length ? "Nessun fornitore con questa scelta." : "Nessun fornitore: nascono dalle fatture ricevute."));
  }
  function rigaFornitore(x) {
    const d = el("div", {});
    if (lista(x.mancanti).length) d.append(el("div", { class: "msg" }, "Mancano: " + lista(x.mancanti).join(", ") + "."));
    const na = new Set(x.non_applicabile || []);
    const campi = {}, nac = {};
    const blocco = (chiave, etichetta, valore, tipo, naChiave) => {
      const w = el("div", { style: "margin:6px 0" });
      w.append(el("label", { style: "margin:0 0 2px" }, etichetta));
      const i = el("input", { type: tipo === "email" ? "email" : tipo === "tel" ? "tel" : "text", value: valore || "", autocomplete: "off", "aria-label": etichetta + " di " + x.denominazione });
      campi[chiave] = i; w.append(i);
      if (naChiave) {
        const c = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:6px" }); c.checked = na.has(naChiave); nac[naChiave] = c;
        c.addEventListener("change", () => { i.disabled = c.checked; }); i.disabled = c.checked;
        w.append(el("label", { style: "display:flex;align-items:center;margin:4px 0 0" }, c, "Non c'è / non serve"));
      }
      return w;
    };
    const f = el("div", { style: "margin-top:6px" });
    f.append(blocco("email", "Email", x.email, "email", "email"), blocco("pec", "PEC", x.pec, "email", "pec"), blocco("telefono", "Telefono", x.telefono, "tel", "telefono"));
    f.append(blocco("agente_nome", "Agente (nome)", x.agente_nome, "text", "agente"), blocco("agente_telefono", "Telefono dell'agente", x.agente_telefono, "tel", null), blocco("agente_email", "Email dell'agente", x.agente_email, "email", "email_agente"));
    f.append(blocco("email_ordini", "Email per gli ordini", x.email_ordini, "email", "email_ordini"), blocco("iban", "IBAN", x.iban, "text", null));
    const sm = el("select", { "aria-label": "Modalità di pagamento" }); sm.append(el("option", { value: "" }, "— scegli —"));
    [["cassa", "Cassa (contanti)"], ["banca", "Banca (pagamento tracciato)"], ["misto", "Misto (si decide fattura per fattura)"], ["non si paga", "Non si paga"]].forEach(([v, n]) => sm.append(el("option", { value: v }, n))); sm.value = x.metodo || "";
    f.append(el("label", { style: "margin:8px 0 2px" }, "Metodo di pagamento (decide dove va la fattura)"), sm,
      el("p", { class: "muted", style: "margin:2px 0 6px" }, "Solo questo campo decide: «Cassa» → la fattura va in Prima nota cassa; «Banca» → resta in attesa del movimento in Prima nota banca; «Misto» → si decide fattura per fattura. Il metodo scritto nella fattura XML non si legge mai."));
    // Due scelte indipendenti (come nel vecchio gestionale): «Escludi da Lotti» e «Escludi dal magazzino». Nulla viene cancellato: si può sempre tornare indietro.
    const sl = el("select", { "aria-label": "Escludi da Lotti" });
    [["merce", "No: è merce, alimenta Lotti"], ["non_merce", "Sì: non è merce, fuori da Lotti"], ["da_decidere", "Da decidere"]].forEach(([v, n]) => sl.append(el("option", { value: v }, n))); sl.value = x.lotti_stato || "da_decidere";
    f.append(el("label", { style: "margin:10px 0 2px" }, "Escludi da Lotti (non entra nelle ricette, nei nomi nostri e nella coda «da associare»; resta ordinabile)"), sl);
    const cm = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:6px" }); cm.checked = !!x.escluso_magazzino;
    const lm = el("label", { style: "display:flex;align-items:center;margin:8px 0 2px" }, cm, "Escludi dal magazzino (non compare in lavagna e carrello; esclude anche da Lotti)");
    f.append(lm);
    const sMot = el("select", { "aria-label": "Motivo dell'esclusione" }); sMot.append(el("option", { value: "" }, "— motivo (facoltativo) —"));
    [["servizi_utenze", "Servizi / utenze"], ["non_alimentare", "Non alimentare"], ["consumo_diretto", "Consumo diretto (non va a scorta)"], ["occasionale", "Acquisto occasionale"], ["bevande", "Bevande / liquori"], ["pulizia", "Pulizia / detersivi"], ["attrezzature", "Attrezzature / minuteria"], ["altro", "Altro"]].forEach(([v, n]) => sMot.append(el("option", { value: v }, n)));
    sMot.value = x.motivo_esclusione || x.motivo_magazzino || "";
    const aggiornaEsclusioni = () => {
      if (cm.checked) { sl.value = "non_merce"; sl.disabled = true; } else { sl.disabled = false; }
      sMot.style.display = (sl.value === "non_merce" || cm.checked) ? "" : "none";
    };
    sl.addEventListener("change", aggiornaEsclusioni); cm.addEventListener("change", aggiornaEsclusioni); aggiornaEsclusioni();
    f.append(sMot);
    const quando = [x.lotti_deciso_il ? "Lotti deciso il " + data(x.lotti_deciso_il) : "", x.magazzino_deciso_il ? "magazzino deciso il " + data(x.magazzino_deciso_il) : ""].filter(Boolean).join(" · ");
    if (quando) f.append(el("p", { class: "muted", style: "margin:4px 0" }, quando + "."));
    const ce = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:6px" }); ce.checked = !!x.cessato;
    f.append(el("label", { style: "display:flex;align-items:center;margin:8px 0" }, ce, "Fornitore cessato"));
    const esito = el("span", { class: "m" });
    const sv = el("button", { type: "button", class: "btn", style: "margin-top:8px" }, "Salva la scheda");
    sv.addEventListener("click", async () => {
      sv.disabled = true; esito.textContent = "Salvo…";
      const corpo = {}; Object.keys(campi).forEach((k) => { corpo[k] = campi[k].value.trim() || null; });
      corpo.metodo = sm.value || null; corpo.cessato = ce.checked;
      corpo.non_applicabile = Object.keys(nac).filter((k) => nac[k].checked);
      let { error } = await db.rpc("fornitore_salva", { p_soggetto: x.soggetto_id, p_campi: corpo });
      if (!error) ({ error } = await db.rpc("fornitore_esclusioni_salva", { p_soggetto: x.soggetto_id, p_lotti_stato: sl.value, p_escludi_magazzino: cm.checked, p_motivo: sMot.value || null }));
      sv.disabled = false;
      if (error) { esito.textContent = "Non salvata: " + error.message; return; }
      fornApri = x.soggetto_id; await caricaFornitori();
    });
    f.append(sv, el("div", {}, esito)); d.append(f);
    return d;
  }
  $("fo-cerca").addEventListener("input", disegnaFornitori); $("fo-filtro").addEventListener("change", disegnaFornitori);

  // ── Ordini, Lavagna richieste, Comparatore prezzi: si usa l'applicazione Ordini del titolare (non le pagine del vecchio gestionale) ──
  function mostraEsterno(x) {
    $("es-titolo").textContent = x.titolo; $("es-nota").textContent = x.nota; $("es-apri").href = x.url;
    $("es-apri").textContent = "Apri " + x.titolo;
  }
  // ── HACCP: quattordici registri, punti di controllo, misure firmate, rettifiche, anomalie ──
  let hcReg = [], hcPunti = [], hcRegs = [], hcAnom = [], hcAperto = new Set();
  const registriPerFase = {
    apertura: ["checklist", "pulizie", "infestanti", "temperature", "sanificazione"],
    servizio: ["temperature", "cottura", "mantenimento_caldo", "scongelamento", "olio", "ricezione", "abbattimento", "reclami"],
    chiusura: ["checklist", "pulizie", "sanificazione", "manutenzioni", "smaltimenti"],
    sanificazione: ["sanificazione", "pulizie"],
    abbattimento: ["abbattimento"],
  };
  function apriFaseHaccp(fase) {
    $("hc-fase").value = fase;
    vaiA("s15/haccp");
  }
  $("hc-fase").addEventListener("change", disegnaHaccp);
  const ESITO_HC = { conforme: ["Conforme", "info"], non_conforme: ["Non conforme", "rosso"], non_valutabile: ["Non valutabile", "giallo"] };
  async function caricaHaccp() {
    avviso("");
    const [rg, pt, rs, an] = await Promise.all([
      db.from("haccp_registri").select("*").order("ordine"),
      db.from("haccp_punti").select("*").eq("attivo", true).order("nome"),
      db.from("haccp_registrazioni").select("*").order("misurata_il", { ascending: false }).limit(600),
      db.from("haccp_anomalie").select("*,reg:haccp_registrazioni(id,registro,misurata_il,valore_num,valore_testo,punto:haccp_punti(nome,sede))").is("chiusa_il", null).order("creato_il", { ascending: false }).limit(200),
    ]);
    const errore = rg.error || pt.error || rs.error || an.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    hcReg = rg.data || []; hcPunti = pt.data || []; hcRegs = rs.data || []; hcAnom = an.data || [];
    disegnaHaccp();
  }
  const misuraPunto = (pt) => pt.misura || (hcReg.find((r) => r.codice === pt.registro) || {}).misura;
  const unitaPunto = (pt) => pt.unita || (hcReg.find((r) => r.codice === pt.registro) || {}).unita || "";
  function valoreHc(x, pt) { return x.valore_num !== null && x.valore_num !== undefined ? prNum(x.valore_num) + " " + (pt ? unitaPunto(pt) : "") : (x.valore_testo === "si" ? "Sì" : x.valore_testo === "no" ? "No" : (x.valore_testo || "–")); }
  function disegnaHaccp() {
    const oggi = oggiRoma(); const trenta = new Date(Date.now() - 30 * 86400000).toISOString();
    const vivi = hcRegs.filter((x) => !x.archiviata_il);
    $("hc-dc").textContent = hcReg.filter((r) => !hcPunti.some((p) => p.registro === r.codice)).length;
    $("hc-oggi").textContent = vivi.filter((x) => new Date(x.misurata_il).toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" }) === oggi).length;
    $("hc-an").textContent = hcAnom.length; $("hc-nv").textContent = vivi.filter((x) => x.esito === "non_valutabile" && x.misurata_il >= trenta).length;
    const A = $("hc-anomalie"); A.replaceChildren();
    if (hcAnom.length) {
      const box = el("div", { class: "card" }); box.append(el("h3", { style: "margin:0 0 6px" }, "Anomalie aperte"));
      hcAnom.forEach((a) => {
        const r = el("div", { class: "inv rosso" });
        r.append(el("span", { class: "f" }, a.descrizione), el("span", { class: "a" }, a.reg ? valoreHc(a.reg, null) : ""));
        r.append(el("span", { class: "m", style: "grid-column:1/-1" }, (a.reg ? new Date(a.reg.misurata_il).toLocaleString("it-IT") : "") + (a.azione_correttiva ? " · azione: " + a.azione_correttiva + " · verifica: " + (a.verifica_esito || "") : " · azione correttiva da scrivere")));
        const az = el("input", { type: "text", placeholder: "Azione correttiva", value: a.azione_correttiva || "", "aria-label": "Azione correttiva", style: "grid-column:1/-1" });
        const ve = el("select", { "aria-label": "Esito della verifica", style: "grid-column:1/-1" });
        [["", "Esito della verifica…"], ["positivo", "Verifica positiva: chiude l'anomalia"], ["negativo", "Verifica negativa: resta aperta"], ["sconosciuto", "Esito sconosciuto: resta aperta"]].forEach(([v, n]) => ve.append(el("option", { value: v }, n)));
        const sv = el("button", { type: "button", class: "btn small", style: "grid-column:1/-1" }, "Salva azione e verifica");
        sv.addEventListener("click", async () => {
          if (!ve.value) { avviso("Scegli l'esito della verifica."); return; }
          sv.disabled = true; const { error } = await db.rpc("haccp_anomalia_azione", { p_id: a.id, p_azione: az.value, p_verifica: ve.value });
          if (error) { sv.disabled = false; avviso(error.message); return; } await caricaHaccp();
        });
        r.append(az, ve, sv); box.append(r);
      });
      A.append(box);
    }
    const L = $("hc-lista"); L.replaceChildren();
    const codici = registriPerFase[$("hc-fase").value];
    hcReg.filter((rg) => !codici || codici.includes(rg.codice)).forEach((rg) => {
      const punti = hcPunti.filter((p) => p.registro === rg.codice);
      const ult = hcRegs.find((x) => x.registro === rg.codice && !x.archiviata_il);
      const d = el("details", { class: "inv" + (punti.length ? "" : " giallo"), style: "display:block" }); d.open = hcAperto.has(rg.codice);
      d.addEventListener("toggle", () => { d.open ? hcAperto.add(rg.codice) : hcAperto.delete(rg.codice); });
      const t = el("summary", {}, rg.ordine + ". " + rg.nome + " ");
      t.append(el("span", { class: "tag " + (punti.length ? "info" : "giallo") }, punti.length ? punti.length + (punti.length === 1 ? " punto" : " punti") : "Da configurare"));
      if (ult) t.append(el("span", { class: "m" }, " · ultima " + new Date(ult.misurata_il).toLocaleDateString("it-IT")));
      d.append(t, el("div", { class: "m" }, rg.descrizione || ""));
      punti.forEach((pt) => d.append(bloccoPunto(rg, pt)));
      if (!punti.length) d.append(el("div", { class: "msg" }, "Nessun punto di controllo: aggiungine uno (nome, sede, frequenza e, se la conosci con la sua fonte, la soglia)."));
      const nd = el("details", { style: "margin-top:8px" }); nd.append(el("summary", { style: "font-weight:700;cursor:pointer;min-height:40px;display:flex;align-items:center" }, "+ Aggiungi un punto di controllo"), formPunto(rg, null)); d.append(nd);
      L.append(d);
    });
  }
  function formPunto(rg, pt) {
    const campi = {}; const f = el("div", { style: "margin:6px 0" });
    const add = (k, et, v, tipo) => { const i = el("input", { type: tipo || "text", value: v === null || v === undefined ? "" : String(v), autocomplete: "off", "aria-label": et }); if (/^Soglia/.test(et)) i.setAttribute("inputmode", "decimal"); campi[k] = i; f.append(el("label", { style: "margin:6px 0 2px" }, et), i); };
    add("nome", "Nome del punto (es. Frigo 1)", pt && pt.nome); add("sede", "Sede o area", pt && pt.sede); add("frequenza", "Frequenza (es. ogni giorno, ogni consegna)", pt && pt.frequenza);
    const m = misuraPunto(pt || { registro: rg.codice });
    if (m === "temperatura") { add("soglia_min", "Soglia minima (°C), se documentata", pt && pt.soglia_min, "text"); add("soglia_max", "Soglia massima (°C), se documentata", pt && pt.soglia_max, "text"); add("soglia_fonte", "Fonte della soglia (obbligatoria per avere un esito)", pt && pt.soglia_fonte); }
    const sv = el("button", { type: "button", class: "btn small", style: "margin-top:8px" }, pt ? "Salva il punto" : "Aggiungi il punto"); const es = el("span", { class: "m" });
    sv.addEventListener("click", async () => {
      const c = {}; Object.keys(campi).forEach((k) => { c[k] = campi[k].value.trim().replace(",", "."); if (k === "nome" || k === "sede" || k === "frequenza" || k === "soglia_fonte") c[k] = campi[k].value.trim(); });
      if (!c.nome) { es.textContent = "Scrivi il nome del punto."; return; }
      if ((c.soglia_min || c.soglia_max) && !c.soglia_fonte) { es.textContent = "Una soglia senza la sua fonte non dà un esito: scrivi la fonte o lascia vuote le soglie."; return; }
      sv.disabled = true; c.registro = rg.codice;
      const { error } = await db.rpc("haccp_punto_salva", { p_id: pt ? pt.id : null, p_campi: c });
      if (error) { sv.disabled = false; es.textContent = "Non salvato: " + error.message; return; } hcAperto.add(rg.codice); await caricaHaccp();
    });
    f.append(sv, es); return f;
  }
  function bloccoPunto(rg, pt) {
    const m = misuraPunto(pt); const u = unitaPunto(pt);
    const c = el("div", { class: "card", style: "margin:8px 0" });
    c.append(el("div", { style: "font-weight:700" }, pt.nome + (pt.sede ? " · " + pt.sede : "")));
    const sogl = (pt.soglia_min !== null || pt.soglia_max !== null) && pt.soglia_fonte ? "Soglia " + (pt.soglia_min !== null ? "da " + prNum(pt.soglia_min) : "") + (pt.soglia_max !== null ? " a " + prNum(pt.soglia_max) : "") + " " + u + " · fonte: " + pt.soglia_fonte : (m === "temperatura" ? "Soglia non documentata: la misura si registra ma l'esito resta «non valutabile»." : "");
    c.append(el("div", { class: "m" }, (pt.frequenza ? "Frequenza: " + pt.frequenza + (sogl ? " · " : "") : "") + sogl));
    const f = el("div", { style: "display:grid;grid-template-columns:1fr;gap:6px;margin-top:6px" }); let inp, sino;
    if (m === "temperatura" || m === "quantita") inp = el("input", { type: "text", inputmode: "decimal", placeholder: "Misura" + (u ? " (" + u + ")" : ""), "aria-label": "Misura di " + pt.nome, autocomplete: "off" });
    else if (m === "si_no") { sino = el("select", { "aria-label": "Esito del controllo" }); [["", "Scegli…"], ["si", "Sì, a posto"], ["no", "No, non a posto"]].forEach(([v, n]) => sino.append(el("option", { value: v }, n))); }
    else inp = el("input", { type: "text", placeholder: "Cosa hai rilevato", "aria-label": "Rilevazione di " + pt.nome, autocomplete: "off" });
    const nota = el("input", { type: "text", placeholder: "Nota (facoltativa)", "aria-label": "Nota", autocomplete: "off" });
    const go = el("button", { type: "button", class: "btn small" }, "Registra la misura"); const es = el("span", { class: "m" }); let req = null;
    go.addEventListener("click", async () => {
      let num = null, testo = null;
      if (m === "temperatura" || m === "quantita") { const v = inp.value.trim().replace(",", "."); if (v === "" || !Number.isFinite(Number(v))) { es.textContent = "Scrivi la misura (zero compreso): il campo vuoto non vale zero."; return; } num = Number(v); }
      else if (m === "si_no") { if (!sino.value) { es.textContent = "Scegli sì o no."; return; } testo = sino.value; }
      else { if (!inp.value.trim()) { es.textContent = "Scrivi cosa hai rilevato."; return; } testo = inp.value.trim(); }
      if (!req) req = crypto.randomUUID(); go.disabled = true; es.textContent = "Registro…";
      const { data: r, error } = await db.rpc("haccp_registra", { p_request: req, p_punto: pt.id, p_num: num, p_testo: testo, p_nota: nota.value.trim() || null, p_quando: null });
      go.disabled = false; if (error) { es.textContent = "Non registrata: " + error.message; return; }
      req = null; hcAperto.add(rg.codice); await caricaHaccp();
      avviso("Misura registrata: " + (ESITO_HC[r.esito_controllo] || ["", ""])[0] + (r.esito_controllo === "non_conforme" ? ". Si è aperta un'anomalia: scrivi l'azione correttiva." : r.esito_controllo === "non_valutabile" ? ". Manca una soglia documentata per valutarla." : "."), r.esito_controllo !== "non_conforme");
    });
    f.append(inp || sino, nota, go, es); c.append(f);
    const recenti = hcRegs.filter((x) => x.punto_id === pt.id).slice(0, 6);
    recenti.forEach((x) => {
      const r = el("div", { class: "m", style: "padding:4px 0;border-top:1px solid var(--line)" + (x.archiviata_il ? ";text-decoration:line-through;opacity:.7" : "") });
      r.append(new Date(x.misurata_il).toLocaleString("it-IT") + " · " + valoreHc(x, pt) + " · ", el("span", { class: "tag " + ESITO_HC[x.esito][1] }, ESITO_HC[x.esito][0]), " · " + x.operatore + (x.versione > 1 ? " · rettificata (v" + x.versione + ")" : "") + (x.nota ? " · " + x.nota : "") + (x.archiviata_il ? " · archiviata: " + x.archiviata_motivo : ""));
      if (!x.archiviata_il) {
        const rt = el("button", { type: "button", class: "small sec", style: "margin-left:6px;min-height:32px;padding:2px 8px" }, "Rettifica");
        rt.addEventListener("click", async () => {
          let num = null, testo = null;
          if (m === "temperatura" || m === "quantita") { const v = (window.prompt("Valore corretto" + (u ? " (" + u + ")" : "") + " — era " + valoreHc(x, pt)) || "").trim().replace(",", "."); if (v === "" || !Number.isFinite(Number(v))) return; num = Number(v); }
          else if (m === "si_no") { const v = (window.prompt("Risposta corretta (si o no)") || "").trim().toLowerCase().replace("sì", "si"); if (!["si", "no"].includes(v)) return; testo = v; }
          else { testo = (window.prompt("Testo corretto") || "").trim(); if (!testo) return; }
          const motivo = (window.prompt("Motivo della rettifica (obbligatorio)") || "").trim(); if (!motivo) return;
          const { error } = await db.rpc("haccp_rettifica", { p_id: x.id, p_versione: x.versione, p_num: num, p_testo: testo, p_motivo: motivo });
          if (error) { avviso(error.message); return; } hcAperto.add(rg.codice); await caricaHaccp();
        });
        const ar = el("button", { type: "button", class: "small sec", style: "margin-left:4px;min-height:32px;padding:2px 8px" }, "Archivia");
        ar.addEventListener("click", async () => {
          const motivo = (window.prompt("Motivo dell'archiviazione (obbligatorio). La registrazione resta nello storico.") || "").trim(); if (!motivo) return;
          const { error } = await db.rpc("haccp_archivia", { p_id: x.id, p_versione: x.versione, p_motivo: motivo });
          if (error) { avviso(error.message); return; } hcAperto.add(rg.codice); await caricaHaccp();
        });
        r.append(rt, ar);
      }
      c.append(r);
    });
    const md = el("details", { style: "margin-top:6px" }); md.append(el("summary", { style: "cursor:pointer;min-height:36px;display:flex;align-items:center" }, "Modifica il punto"), formPunto(rg, pt)); c.append(md);
    return c;
  }

  // ── Ordini ai fornitori sul database di ImpresaSemplice: catalogo dalle fatture, carrello, invio, lavagna, confronto prezzi ──
  let orTab = "ordina", orForn = [], orFornTutti = new Map(), orArt = [], orCarrello = [], orRichieste = [], orInviati = [], orConfrontoAll = [];
  const orEuro = (n) => euro(Number(n));
  const orMetrichePrezzo = [["prezzo_per_pezzo","€/pezzo"],["prezzo_per_kg","€/kg"],["prezzo_per_litro","€/litro"],["prezzo_per_collo","€/collo"],["prezzo_per_cartone","€/cartone"],["prezzo_per_confezione","€/confezione"]];
  function differenzaPrezzo(x, campo, righe) {
    if (x[campo] == null) return null;
    const concorrenti = righe.filter(y => y.soggetto_id !== x.soggetto_id && y[campo] != null);
    if (!concorrenti.length) return null;
    const minimo = Math.min(...concorrenti.map(y => Number(y[campo])));
    const delta = Number(x[campo]) - minimo;
    if (delta <= 0.00005 || minimo <= 0) return null;
    return { euro: delta, percento: delta / minimo * 100, campo, minimo };
  }
  function bloccoOrdinePrezzo(x, righe = orConfrontoAll) {
    const corrente = righe.find(y => y.soggetto_id === x.soggetto_id && y.chiave === x.chiave);
    if (!corrente || !corrente.nome_nostro_id) return null;
    const gruppo = righe.filter(y => y.nome_nostro_id === corrente.nome_nostro_id);
    for (const [campo, unita] of orMetrichePrezzo) {
      const diff = differenzaPrezzo(corrente, campo, gruppo);
      if (diff) return { ...diff, unita, prodotto: corrente.prodotto };
    }
    return null;
  }
  function testoBloccoPrezzo(d) {
    return d ? "Prezzo superiore di " + orEuro(d.euro) + " (" + d.percento.toFixed(2).replace(".", ",") + "%) rispetto al fornitore più conveniente: ordine bloccato." : "";
  }
  const orGiorni = (d) => Math.floor((Date.now() - new Date(d + "T12:00:00").getTime()) / 86400000);
  async function caricaOrdini(tab) {
    avviso(""); if (tab) orTab = tab;
    const [fo, ca, rq, iv, pc] = await Promise.all([
      tutteLePagine(() => db.from("fornitori_scheda").select("soggetto_id,denominazione,lotti_stato,escluso_magazzino,cessato,ultima_fattura,email,email_ordini,agente_email,telefono,agente_telefono,agente_nome").order("denominazione").order("soggetto_id")),
      db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id"),
      db.from("ordini_richieste").select("*").order("id", { ascending: false }).limit(300),
      db.from("ordini").select("*,righe:ordini_righe(descrizione,quantita,unita,prezzo_unitario)").order("id", { ascending: false }).limit(100),
      tutteLePagine(() => db.from("confronto_prezzi_fornitori").select("soggetto_id,nome_nostro_id,chiave,prodotto,prezzo_per_pezzo,prezzo_per_kg,prezzo_per_litro,prezzo_per_collo,prezzo_per_cartone,prezzo_per_confezione").order("prodotto").order("soggetto_id").order("chiave")),
    ]);
    const errore = fo.error || ca.error || rq.error || iv.error || pc.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    orFornTutti = new Map((fo.data || []).map((x) => [x.soggetto_id, x]));
    orForn = (fo.data || []).filter((x) => !x.escluso_magazzino && !x.cessato);
    orCarrello = ca.data || []; orRichieste = rq.data || []; orInviati = iv.data || []; orConfrontoAll = pc.data || [];
    const sel = $("or-forn"); const prima = sel.value || ricorda("or_forn") || ""; sel.replaceChildren(el("option", { value: "" }, "Scegli il fornitore…"));
    orForn.forEach((x) => sel.append(el("option", { value: x.soggetto_id }, x.denominazione))); if (prima && orForn.some((x) => x.soggetto_id === prima)) sel.value = prima;
    vaiTabOrdini(orTab);
  }
  function vaiTabOrdini(t) {
    orTab = t; $("or-tab").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.t === t));
    ["ordina", "lavagna", "confronta", "inviati"].forEach((x) => { $("or-" + x).hidden = x !== t; });
    if (t === "ordina") { caricaArticoliOrdini(); disegnaCarrelloOrdini(); } else if (t === "lavagna") disegnaRichieste(); else if (t === "confronta") disegnaConfronto(); else disegnaInviati();
  }
  $("or-tab").querySelectorAll("button").forEach((b) => b.addEventListener("click", () => vaiTabOrdini(b.dataset.t)));
  async function caricaArticoliOrdini() {
    const id = $("or-forn").value; ricorda("or_forn", id);
    if (!id) { orArt = []; disegnaArticoliOrdini(); return; }
    const r = await tutteLePagine(() => db.from("ordini_prezzi_ultimi").select("*").eq("soggetto_id", id).order("data_fattura", { ascending: false }).order("descrizione").order("chiave"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } orArt = r.data || []; disegnaArticoliOrdini();
  }
  function rigaArticolo(x, conForn) {
    const r = el("div", { class: "inv" });
    const vecchio = x.data_fattura && orGiorni(x.data_fattura) > 180;
    const blocco = bloccoOrdinePrezzo(x);
    r.append(el("span", { class: "f" }, x.descrizione), el("span", { class: "a" }, orEuro(x.prezzo_unitario) + (x.unita ? " / " + x.unita : "")));
    r.append(el("span", { class: "m", style: "grid-column:1/-1" }, (conForn ? (orFornTutti.get(x.soggetto_id) || {}).denominazione + " · " : "") + "fattura " + x.fattura + " del " + data(x.data_fattura) + (vecchio ? " · prezzo vecchio: controlla" : "") + (x.prezzo_confronto ? " · " + orEuro(x.prezzo_confronto) + " " + x.unita_confronto.replace("€", "") : " · non confrontabile")));
    if (blocco) r.append(el("span", { class: "m", style: "grid-column:1/-1;color:#a11" }, testoBloccoPrezzo(blocco)));
    const q = el("input", { type: "text", inputmode: "decimal", value: "1", "aria-label": "Quantità", style: "width:80px;min-height:40px" });
    const b = el("button", { type: "button", class: "btn small", disabled: !!blocco, title: testoBloccoPrezzo(blocco) }, blocco ? "Bloccato" : "+ Carrello");
    b.addEventListener("click", async () => {
      if (blocco) { avviso(testoBloccoPrezzo(blocco)); return; }
      const n = Number(q.value.replace(",", ".")); if (!(n > 0)) { avviso("Scrivi una quantità maggiore di zero."); return; }
      b.disabled = true; const { error } = await db.rpc("ordini_carrello_aggiungi", { p_soggetto: x.soggetto_id, p_chiave: x.chiave, p_descrizione: x.descrizione, p_unita: x.unita, p_quantita: n, p_prezzo: x.prezzo_unitario, p_nota: null });
      b.disabled = false; if (error) { avviso(error.message); return; }
      const c = await db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id"); orCarrello = c.data || []; disegnaCarrelloOrdini();
      b.textContent = "Aggiunto ✓"; setTimeout(() => { b.textContent = "+ Carrello"; }, 1200);
    });
    const w = el("div", { class: "row", style: "grid-column:1/-1;justify-content:flex-start;align-items:center" }, q, b); r.append(w); return r;
  }
  // nome del prodotto senza misure e confezioni: «MASCARPONE G.250 YMA» e «MASCARPONE KG.2» → «mascarpone yma» / «mascarpone»
  const baseProdotto = (d) => norm2(String(d || "").replace(/\b(?:CT|CF|CRT|KAR|PZ)\s*\.?\s*\d+\b/gi, " ").replace(/\b(?:CT|CF|CRT|KAR)\b/gi, " ").replace(/\bX\s*\d+\b/gi, " ").replace(/\d+(?:[.,]\d+)?\s*(?:KG|GR|G|LT|L|ML|CL|PZ)\b\.?/gi, " ").replace(/\b(?:KG|GR|G|LT|L|ML|CL)\.?\s*\d+(?:[.,]\d+)?/gi, " ").replace(/\d+/g, " ")).replace(/\s+/g, " ").trim();
  const misuraDi = (d) => { const m = String(d || "").replace(",", ".").match(/(\d+(?:\.\d+)?)\s*(KG|GR|G|LT|L|ML|CL)\b|\b(KG|GR|G|LT|L|ML|CL)\.?\s*(\d+(?:\.\d+)?)/i); if (!m) return null; const v = m[1] || m[4], u = (m[2] || m[3]).toLowerCase(); return v + " " + (u === "gr" ? "g" : u === "lt" ? "l" : u); };
  const NOME_UNITA = { CT: "collo", CRT: "cartone", KAR: "cartone", CF: "confezione", PZ: "pezzo", KG: "al kg", LT: "al litro", L: "al litro" };
  function schedaFormati(g) {
    const ordinati = [...g].sort((a, b) => (a.data_fattura < b.data_fattura ? 1 : -1));
    const nome = g.map((x) => x.descrizione).sort((a, b) => a.length - b.length)[0];
    const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, nome), el("span", { class: "a" }, g.length + " formati"));
    const unitaTutte = [...new Set(g.map((x) => (x.unita || "").toUpperCase()))];
    const aColli = unitaTutte.length === 1 && ["CT", "CRT", "KAR", "CF"].includes(unitaTutte[0]);
    r.append(el("span", { class: "m", style: "grid-column:1/-1" }, aColli ? "Lo compri sempre a " + (NOME_UNITA[unitaTutte[0]] || "collo") + ": in fattura trovi «1 " + unitaTutte[0] + "»." : unitaTutte.length > 1 ? "L'hai comprato in più modi (" + unitaTutte.map((u) => NOME_UNITA[u] || u || "senza unità").join(", ") + "): scegli come ordinarlo." : "Stesso prodotto in misure diverse: scegli il formato."));
    let scelto = ordinati[0];
    const lista = el("div", { style: "grid-column:1/-1;display:grid;gap:6px" });
    ordinati.forEach((x, i) => {
      const id = "fmt" + Math.random().toString(36).slice(2, 8);
      const rb = el("input", { type: "radio", name: "g" + id.slice(3, 6) + nome.length, id, style: "width:auto;min-height:0;margin-right:8px" }); if (i === 0) rb.checked = true;
      rb.addEventListener("change", () => { scelto = x; const d = bloccoOrdinePrezzo(x); b.disabled = !!d; b.textContent = d ? "Bloccato" : "+ Carrello"; b.title = testoBloccoPrezzo(d); });
      const mis = misuraDi(x.descrizione);
      const et = el("label", { for: id, style: "display:flex;align-items:center;flex-wrap:wrap;gap:4px;cursor:pointer" }, rb,
        el("b", {}, (mis ? mis + " · " : "") + (NOME_UNITA[(x.unita || "").toUpperCase()] || x.unita || "senza unità")),
        el("span", { class: "muted" }, " " + orEuro(x.prezzo_unitario) + (x.unita ? " / " + x.unita : "") + (x.prezzo_confronto ? " · " + orEuro(x.prezzo_confronto) + " " + x.unita_confronto.replace("€", "") : "") + " · ultimo " + data(x.data_fattura) + (i === 0 ? " · più recente" : "") + (bloccoOrdinePrezzo(x) ? " · " + testoBloccoPrezzo(bloccoOrdinePrezzo(x)) : "")));
      lista.append(et);
    });
    r.append(lista);
    const q = el("input", { type: "text", inputmode: "decimal", value: "1", "aria-label": "Quantità", style: "width:80px;min-height:40px" });
    const bloccoIni = bloccoOrdinePrezzo(scelto);
    const b = el("button", { type: "button", class: "btn small", disabled: !!bloccoIni, title: testoBloccoPrezzo(bloccoIni) }, bloccoIni ? "Bloccato" : "+ Carrello");
    b.addEventListener("click", async () => {
      const blocco = bloccoOrdinePrezzo(scelto); if (blocco) { avviso(testoBloccoPrezzo(blocco)); return; }
      const nq = Number(q.value.replace(",", ".")); if (!(nq > 0)) { avviso("Scrivi una quantità maggiore di zero."); return; }
      b.disabled = true; const { error } = await db.rpc("ordini_carrello_aggiungi", { p_soggetto: scelto.soggetto_id, p_chiave: scelto.chiave, p_descrizione: scelto.descrizione, p_unita: scelto.unita, p_quantita: nq, p_prezzo: scelto.prezzo_unitario, p_nota: null });
      b.disabled = false; if (error) { avviso(error.message); return; }
      const c = await db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id"); orCarrello = c.data || []; disegnaCarrelloOrdini();
      b.textContent = "Aggiunto ✓"; setTimeout(() => { b.textContent = "+ Carrello"; }, 1200);
    });
    r.append(el("div", { class: "row", style: "grid-column:1/-1;justify-content:flex-start;align-items:center" }, q, b));
    return r;
  }
  function disegnaArticoliOrdini() {
    const l = $("or-articoli"); l.replaceChildren(); const q = norm2(ricercaPulita($("or-cerca")));
    if (!$("or-forn").value) { l.append(el("p", { class: "muted" }, orForn.length ? "Scegli un fornitore." : "Nessun fornitore ordinabile: in Fornitori togli «Escludi dal magazzino».")); return; }
    const limite = new Date(Date.now() - 365 * 86400000).toISOString().slice(0, 10), tutti = $("or-vecchi").checked;
    const vis = orArt.filter((x) => (tutti || x.data_fattura >= limite) && (!q || norm2(x.descrizione).includes(q)));
    // stesso prodotto in più formati (250 g / 500 g, collo / pezzi): una scheda sola con la scelta del formato
    const gruppi = new Map();
    vis.forEach((x) => { const k = baseProdotto(x.descrizione); if (!gruppi.has(k)) gruppi.set(k, []); gruppi.get(k).push(x); });
    let n = 0;
    for (const g of gruppi.values()) {
      if (n >= 150) break;
      l.append(g.length > 1 ? schedaFormati(g) : rigaArticolo(g[0], false)); n++;
    }
    if (gruppi.size > 150) l.append(el("p", { class: "muted" }, "Mostrati 150 su " + gruppi.size + " prodotti: restringi la ricerca."));
    if (!vis.length) l.append(el("p", { class: "muted" }, orArt.length ? "Nessun prodotto con questa scelta (prova a includere i prodotti più vecchi)." : "Questo fornitore non ha righe con prezzo nelle fatture dal 2025."));
  }
  $("or-forn").addEventListener("change", caricaArticoliOrdini); $("or-cerca").addEventListener("input", disegnaArticoliOrdini); $("or-vecchi").addEventListener("change", disegnaArticoliOrdini);
  const numTel = (t) => { const d = String(t || "").replace(/[^\d+]/g, ""); if (!d) return ""; if (d.startsWith("+")) return d.slice(1); if (d.startsWith("00")) return d.slice(2); return d.startsWith("39") && d.length >= 11 ? d : "39" + d; };
  function disegnaCarrelloOrdini() {
    const box = $("or-carrello"); box.replaceChildren();
    if (!orCarrello.length) { box.append(el("p", { class: "muted" }, "Il carrello è vuoto.")); return; }
    const gruppi = new Map(); orCarrello.forEach((x) => gruppi.set(x.soggetto_id, [...(gruppi.get(x.soggetto_id) || []), x]));
    gruppi.forEach((righe, sid) => {
      const f = orFornTutti.get(sid) || {}; const c = el("div", { class: "card" });
      const tot = righe.reduce((a, x) => a + (x.prezzo_unitario ? x.quantita * x.prezzo_unitario : 0), 0);
      c.append(el("div", { style: "font-weight:700" }, f.denominazione || "Fornitore"), el("div", { class: "m" }, "Totale stimato (prezzi dell'ultima fattura): " + orEuro(tot)));
      c.append(tabellaGC([
        { t: "Prodotto", forte: true, v: (x) => { const t = el("span", {}, x.descrizione); if (x.automatica) t.append(etichettaGC("Sotto scorta: da confermare", "giallo")); return t; } },
        { t: "Quantità", v: (x) => { const q = el("input", { type: "text", inputmode: "decimal", value: String(x.quantita), "aria-label": "Quantità di " + x.descrizione });
          q.addEventListener("change", async () => { const n = Number(q.value.replace(",", ".")); const { error } = await db.rpc("ordini_carrello_quantita", { p_id: x.id, p_quantita: Number.isFinite(n) ? n : 0 }); if (error) { avviso(error.message); return; } const cc = await db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id"); orCarrello = cc.data || []; disegnaCarrelloOrdini(); });
          return el("span", {}, q, " " + (x.unita || "")); } },
        { t: "Totale", n: true, v: (x) => x.prezzo_unitario ? orEuro(x.quantita * x.prezzo_unitario) : "–" },
        { t: "Azione", az: true, v: (x) => pulsanteGC("Togli", async () => { await db.rpc("ordini_carrello_quantita", { p_id: x.id, p_quantita: 0 }); orCarrello = orCarrello.filter((y) => y.id !== x.id); disegnaCarrelloOrdini(); }, "small sec") },
      ], righe, { classe: (x) => x.automatica ? "giallo" : "" }));
      const nota = el("input", { type: "text", placeholder: "Nota per il fornitore (facoltativa)", "aria-label": "Nota per il fornitore", autocomplete: "off" }); c.append(nota);
      const testo = () => "Buongiorno" + (f.agente_nome ? " " + f.agente_nome : "") + ", vorrei ordinare per Ceraldi Caffè:\n" + righe.map((x) => "• " + x.descrizione + " × " + x.quantita + (x.unita ? " " + x.unita : "")).join("\n") + (nota.value.trim() ? "\nNota: " + nota.value.trim() : "") + "\nGrazie.";
      const invia = async (canale, apri) => {
        const t = testo(); const { error } = await db.rpc("ordine_invia", { p_soggetto: sid, p_canale: canale, p_nota: nota.value.trim() || null, p_testo: t });
        if (error) { avviso("Ordine non registrato: " + error.message); return; }
        if (apri) window.open(apri(t), "_blank", "noopener");
        avviso("Ordine registrato (" + canale + "). Controlla che il messaggio sia partito.", true); await caricaOrdini("ordina");
      };
      const mail = f.email_ordini || f.agente_email || f.email, tel = numTel(f.agente_telefono || f.telefono);
      const bw = el("button", { type: "button", class: "btn small" }, "Invia su WhatsApp"); bw.addEventListener("click", () => { if (!tel) { avviso("Manca il telefono di " + f.denominazione + ": completa la scheda in Fornitori."); return; } invia("whatsapp", (t) => "https://wa.me/" + tel + "?text=" + encodeURIComponent(t)); });
      const be = el("button", { type: "button", class: "btn small sec" }, "Invia per email"); be.addEventListener("click", async () => {
        if (!mail) { avviso("Manca l'email per gli ordini di " + f.denominazione + ": completa la scheda in Fornitori."); return; }
        if (!confirm("Inviare ora l'ordine a " + f.denominazione + " (" + mail + ")?")) return;
        be.disabled = true; let j = null;
        try { j = await chiamaFunzione("ordine-email", { soggetto_id: sid, testo: testo() }); } catch (e) { j = { ok: false, errore: e.message }; }
        be.disabled = false;
        if (j && j.ok) { await invia("email", null); avviso("Email inviata a " + j.a + " e ordine registrato.", true); return; }
        if (j && j.esito === "non_configurato") { avviso("Invio automatico non ancora attivo: apro il programma di posta."); invia("email", (t) => "mailto:" + mail + "?subject=" + encodeURIComponent("Ordine Ceraldi Caffè") + "&body=" + encodeURIComponent(t)); return; }
        avviso("Email NON inviata: " + ((j && j.errore) || "errore") + ". Ordine non registrato.");
      });
      const bt = el("button", { type: "button", class: "btn small sec" }, "Ordinato per telefono"); bt.addEventListener("click", () => { if (confirm("Registrare l'ordine come fatto per telefono?")) invia("telefono", null); });
      c.append(el("div", { class: "row", style: "margin-top:8px" }, bw, be, bt));
      const info = []; if (!tel) info.push("telefono"); if (!mail) info.push("email per gli ordini");
      if (info.length) c.append(el("div", { class: "m" }, "Nella scheda del fornitore manca: " + info.join(", ") + "."));
      box.append(c);
    });
  }
  function disegnaRichieste() {
    const l = $("rq-lista"); l.replaceChildren();
    const ord = { nuova: 0, in_carrello: 1, evasa: 2, scartata: 3 }; const vis = orRichieste.slice().sort((a, b) => ord[a.stato] - ord[b.stato] || b.id - a.id);
    if (vis.length) l.append(tabellaGC([
      { t: "Richiesta", forte: true, v: (x) => x.testo + (x.quantita ? " · " + x.quantita : "") },
      { t: "Stato", v: (x) => etichettaGC({ nuova: "Nuova", in_carrello: "In carrello", evasa: "Evasa", scartata: "Scartata" }[x.stato], x.stato === "nuova" ? "giallo" : "info") },
      { t: "Chi e quando", v: (x) => [x.reparto, x.richiesto_da, new Date(x.creato_il).toLocaleDateString("it-IT")].filter(Boolean).join(" · ") },
      { t: "Azioni", az: true, v: (x) => { const w = el("span", {});
        if (x.stato === "nuova") {
          w.append(pulsanteGC("Cerca il prodotto", () => { $("cf-cerca").value = x.testo; vaiTabOrdini("confronta"); disegnaConfronto(); }), " ",
            pulsanteGC("Messa nel carrello", async () => { await db.rpc("richiesta_stato", { p_id: x.id, p_stato: "in_carrello" }); await caricaOrdini("lavagna"); }, "small sec"), " ");
        }
        if (x.stato === "nuova" || x.stato === "in_carrello") {
          w.append(pulsanteGC("Evasa", async () => { await db.rpc("richiesta_stato", { p_id: x.id, p_stato: "evasa" }); await caricaOrdini("lavagna"); }, "small sec"), " ",
            pulsanteGC("Scarta", async () => { const m = window.prompt("Perché la scarti?"); if (!m || !m.trim()) return; await db.rpc("richiesta_stato", { p_id: x.id, p_stato: "scartata", p_nota: m }); await caricaOrdini("lavagna"); }, "small sec"));
        }
        return w; } },
    ], vis, { classe: (x) => x.stato === "nuova" ? "giallo" : "" }));
    if (!vis.length) l.append(el("p", { class: "muted" }, "Nessuna richiesta."));
  }
  $("rq-aggiungi").addEventListener("click", async () => {
    const t = $("rq-testo").value.trim(); if (!t) { avviso("Scrivi cosa serve."); return; }
    const { error } = await db.rpc("richiesta_aggiungi", { p_testo: t, p_quantita: $("rq-q").value, p_reparto: $("rq-rep").value, p_da: $("rq-da").value });
    if (error) { avviso(error.message); return; } ["rq-testo", "rq-q"].forEach((i) => { $(i).value = ""; }); await caricaOrdini("lavagna");
  });
  let cfTimer = null;
  async function disegnaConfronto() {
    const q = ricercaPulita($("cf-cerca")); const l = $("cf-lista"); l.replaceChildren();
    if (q.length < 3) { l.append(el("p", { class: "muted" }, "Scrivi almeno 3 lettere del prodotto normalizzato.")); return; }
    let qq = db.from("confronto_prezzi_fornitori").select("*").ilike("prodotto", "%" + q.replace(/[%_]/g, "") + "%").order("prodotto").order("fornitore").order("prezzo_acquisto").limit(600);
    if (!$("cf-vecchi").checked) qq = qq.gte("data_fattura", new Date(Date.now() - 365 * 86400000).toISOString().slice(0, 10));
    const r = await qq;
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const righe = r.data || [];
    if (!righe.length) { l.append(el("p", { class: "muted" }, "Nessun articolo associato a un prodotto normalizzato trovato nel periodo. Per confrontare fornitori diversi, associa prima gli articoli allo stesso «nome nostro».")); return; }
    const euroVal = (v) => v == null || !Number.isFinite(Number(v)) ? "—" : orEuro(v);
    const metrics = [
      ["prezzo_per_pezzo", "€/pezzo"], ["prezzo_per_kg", "€/kg"], ["prezzo_per_litro", "€/litro"],
      ["prezzo_per_collo", "€/collo"], ["prezzo_per_cartone", "€/cartone"], ["prezzo_per_confezione", "€/confezione"],
    ];
    const grouped = new Map();
    righe.forEach((x) => { const k = x.nome_nostro_id; if (!grouped.has(k)) grouped.set(k, []); grouped.get(k).push(x); });
    for (const g of grouped.values()) {
      const nome = g[0].prodotto;
      const card = el("div", { class: "card" });
      card.append(el("h3", { style: "margin:0 0 .25rem" }, nome));
      card.append(el("p", { class: "muted", style: "margin:.2rem 0 .6rem" }, "Confronto tra fornitori associati allo stesso prodotto. «—» indica che la fattura o la confezione non consente una conversione documentata."));
      const mins = {};
      metrics.forEach(([k]) => { const values = g.filter(x => x[k] != null).map(x => Number(x[k])).filter(Number.isFinite); if (values.length) mins[k] = Math.min(...values); });
      const t = el("table", { class: "tab", style: "width:100%;font-size:.88rem" });
      const th = el("thead", {}, el("tr", {}, el("th", {}, "Fornitore e articolo"), ...metrics.map(([,label]) => el("th", {}, label)), el("th", {}, "Prezzo fattura"), el("th", {}, "")));
      t.append(th); const tb = el("tbody");
      g.forEach((x) => {
        const blocco = bloccoOrdinePrezzo(x, g);
        const bt = el("button", { type: "button", class: "btn small", "aria-label": blocco ? "Ordine bloccato per sovrapprezzo" : "Aggiungi al carrello", disabled: !!blocco, title: testoBloccoPrezzo(blocco) }, blocco ? "Bloccato" : "+");
        bt.addEventListener("click", async () => {
          if (blocco) { avviso(testoBloccoPrezzo(blocco)); return; }
          bt.disabled = true;
          const { error } = await db.rpc("ordini_carrello_aggiungi", { p_soggetto: x.soggetto_id, p_chiave: x.chiave, p_descrizione: x.articolo_fornitore, p_unita: x.unita_acquisto, p_quantita: 1, p_prezzo: x.prezzo_acquisto, p_nota: null });
          bt.disabled = false;
          if (error) { avviso(error.message); return; }
          const c = await db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id");
          orCarrello = c.data || []; disegnaCarrelloOrdini(); bt.textContent = "✓"; setTimeout(() => { bt.textContent = "+"; }, 1200);
        });
        const age = orGiorni(x.data_fattura) > 180 ? " · prezzo vecchio" : "";
        const supplier = el("td", {}, el("b", {}, x.fornitore), el("br"), x.articolo_fornitore, el("br"), el("small", { class: "muted" }, "fattura " + (x.fattura || "") + " · " + data(x.data_fattura) + age));
        const cells = metrics.map(([k]) => {
          const td = el("td", { style: "white-space:nowrap" });
          if (x[k] == null || !Number.isFinite(Number(x[k]))) { td.textContent = "—"; return td; }
          const delta = differenzaPrezzo(x, k, g);
          td.append(el("b", {}, (Number(x[k]) === mins[k] && g.filter(z => z[k] != null && Number.isFinite(Number(z[k]))).length > 1 ? "★ " : "") + euroVal(x[k])));
          if (delta) td.append(el("small", { class: "rosso", style: "display:block" }, "↑ +" + orEuro(delta.euro) + " (+" + delta.percento.toFixed(2).replace(".", ",") + "%) vs migliore"));
          return td;
        });
        const paid = el("td", { style: "white-space:nowrap" }, euroVal(x.prezzo_acquisto) + (x.unita_acquisto ? " / " + x.unita_acquisto : ""));
        tb.append(el("tr", {}, supplier, ...cells, paid, el("td", {}, bt)));
      });
      t.append(tb); card.append(t);
      l.append(card);
    }
  }
  $("cf-cerca").addEventListener("input", () => { clearTimeout(cfTimer); cfTimer = setTimeout(disegnaConfronto, 350); }); $("cf-vecchi").addEventListener("change", disegnaConfronto);
  function disegnaInviati() {
    const l = $("oi-lista"); l.replaceChildren();
    if (orInviati.length) l.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (o) => (orFornTutti.get(o.soggetto_id) || {}).denominazione || "Fornitore" },
      { t: "Quando", v: (o) => new Date(o.creato_il).toLocaleString("it-IT") },
      { t: "Come", v: (o) => o.canale },
      { t: "Righe", v: (o) => lista(o.righe).map((x) => x.descrizione + " × " + x.quantita).join(", ") + (o.stato === "annullato" ? " · ANNULLATO: " + o.annullato_motivo : "") },
      { t: "Totale stimato", n: true, v: (o) => o.totale_stimato ? orEuro(o.totale_stimato) : "–" },
      { t: "Azione", az: true, v: (o) => o.stato === "inviato" ? pulsanteGC("Annulla l'ordine", async () => { const m = window.prompt("Perché annulli l'ordine?"); if (!m || !m.trim()) return; const { error } = await db.rpc("ordine_annulla", { p_id: o.id, p_motivo: m }); if (error) { avviso(error.message); return; } await caricaOrdini("inviati"); }, "small sec") : "" },
    ], orInviati, { classe: (o) => o.stato === "annullato" ? "rosso" : "" }));
    if (!orInviati.length) l.append(el("p", { class: "muted" }, "Nessun ordine inviato."));
  }

  // ── Aiuti per andare a una pagina (la vecchia pagina «Oggi» è stata unita a «Cose da guardare», tappa 3, 23/11/2026) ──
  const vaiA = (h) => { location.hash = "#/" + h; };
  // ── Da pagare ──
  let daPagare = [];
  async function caricaDaPagare() {
    avviso(""); const r = await tutteLePagine(() => db.from("fatture_da_pagare").select("*").order("data").order("id")); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    daPagare = r.data || []; disegnaDaPagare();
  }
  function disegnaDaPagare() {
    const st = $("dp-stato").value, q = norm2(ricercaPulita($("dp-cerca")) || ""); const vis = daPagare.filter((x) => (!st || x.stato === st) && (!q || norm2(x.fornitore + " " + x.numero).includes(q)));
    const sum = (a) => a.reduce((s2, x) => s2 + Number(x.importo || 0), 0);
    const storico = daPagare.filter((x) => x.stato === "storico_pagata_da_verificare");
    const gruppo = daPagare.filter((x) => x.stato === "saldo_cumulativo_documentato");
    const aperte = daPagare.filter((x) => !["storico_pagata_da_verificare", "saldo_cumulativo_documentato"].includes(x.stato));
    $("dp-gruppo").textContent = gruppo.length + " · " + euro(sum(gruppo));
    $("dp-storico").textContent = storico.length + " · " + euro(sum(storico));
    $("dp-n").textContent = aperte.length; $("dp-tot").textContent = euro(sum(aperte)); $("dp-np").textContent = daPagare.filter((x) => x.stato === "pagata_in_parte").length; $("dp-nu").textContent = daPagare.filter((x) => x.stato === "senza_metodo").length;
    const l = $("dpg-lista"); l.replaceChildren(); const per = new Map(); vis.forEach((x) => { if (!per.has(x.fornitore)) per.set(x.fornitore, []); per.get(x.fornitore).push(x); });
    if (!vis.length) { l.append(el("p", { class: "muted" }, "Nessuna fattura con questa scelta.")); return; }
    const ordine = [...per.entries()].sort((a, b) => sum(b[1]) - sum(a[1])).flatMap(([, fa]) => fa);
    const STATI_DP = {
      banca_da_collegare: ["Attesa riscontro banca", "info"],
      cassa_da_verificare: ["Cassa da confermare", "giallo"],
      misto_da_decidere: ["Misto da decidere", "giallo"],
      saldo_cumulativo_documentato: ["Saldo documentato per il gruppo · riparto aperto · nessuna nuova uscita", "info"],
      storico_pagata_da_verificare: ["Storico indica pagata · prova da verificare", "giallo"],
      pagata_in_parte: ["Pagata in parte", "info"],
      senza_metodo: ["Metodo da impostare in scheda", "giallo"],
    };
    l.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (x) => x.fornitore },
      { t: "Fattura", v: (x) => x.numero },
      { t: "Data", v: (x) => data(x.data) },
      { t: "Giorni", n: true, v: (x) => x.giorni },
      { t: "Metodo del fornitore", v: (x) => x.metodo || "non scritto" },
      { t: "Stato", v: (x) => { const [t, c] = STATI_DP[x.stato] || [x.stato || "", "neutro"]; return etichettaGC(t, c); } },
      { t: "Origine del metodo storico", v: (x) => x.stato === "storico_pagata_da_verificare" ? x.origine_pagamento_storico || "non indicata" : "–" },
      { t: "Importo da verificare", n: true, v: (x) => el("b", {}, euro(x.importo)) },
    ], ordine, { classe: (x) => x.giorni > 60 ? "giallo" : "" }));
  }
  $("dp-stato").addEventListener("change", disegnaDaPagare); $("dp-cerca").addEventListener("input", disegnaDaPagare);

  // ── Ritenute d'acconto (20/11/2026): fatture dei professionisti e versamenti F24 1040 ──
  let rtAnno = "";
  async function caricaRitenute() {
    avviso("");
    const [m, f] = await Promise.all([
      tutteLePagine(() => db.from("ritenute_mese").select("*").order("anno", { ascending: false }).order("mese", { ascending: false })),
      tutteLePagine(() => db.from("ritenute_fatture").select("*").order("data", { ascending: false }).order("fattura_id")),
    ]);
    const err = m.error || f.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    const mesi = m.data || [], fatt = f.data || [], c = $("rt-corpo"); c.replaceChildren();
    const anni = [...new Set([...mesi.map((x) => x.anno), ...fatt.filter((x) => !x.pagata_il && x.data).map((x) => Number(x.data.slice(0, 4)))])].sort((a, b) => b - a);
    if (!rtAnno || !anni.includes(Number(rtAnno))) rtAnno = String(anni[0] || "");
    const sel = el("select", { "aria-label": "Anno" }); anni.forEach((a) => sel.append(el("option", { value: String(a) }, String(a)))); sel.value = rtAnno; sel.addEventListener("change", () => { rtAnno = sel.value; caricaRitenute(); });
    const dellAnno = mesi.filter((x) => String(x.anno) === rtAnno), somma = (a, k) => a.reduce((t, x) => t + Number(x[k] || 0), 0);
    const conQuietanza = dellAnno.filter((x) => x.versato_f24 != null);
    const daVerificare = dellAnno.length - conQuietanza.length;
    const diverse = dellAnno.filter((x) => x.esito === "Versato, importo diverso");
    const senzaPag = fatt.filter((x) => !x.pagata_il && String(x.data).slice(0, 4) === rtAnno);
    c.append(el("div", { class: "row" }, el("label", {}, "Anno ", sel)));
    c.append(cifreGC([
      ["Ritenute sulle fatture pagate " + rtAnno, euro(somma(dellAnno, "ritenute_fatture"))],
      ["Versamenti con quietanza F24 1040", conQuietanza.length ? euro(somma(conQuietanza, "versato_f24")) : "Nessuna quietanza abbinata"],
      ["Mesi con versamento da verificare", String(daVerificare)],
      ["Mesi con importo diverso", String(diverse.length)],
      ["Ritenute su fatture dell’anno senza pagamento registrato", euro(somma(senzaPag, "ritenuta"))],
    ]));
    const TAG = { "Versato, torna": "fatto", "Versato con ravvedimento": "info", "Versato, importo diverso": "giallo", "Versamento da verificare": "giallo" };
    c.append(el("h3", {}, "Mese per mese (mese del pagamento della fattura)"));
    if (!dellAnno.length) c.append(el("p", { class: "muted" }, "Nessuna ritenuta su fatture pagate in questo anno."));
    else c.append(tabellaGC([
      { t: "Mese", forte: true, v: (x) => String(x.mese).padStart(2, "0") + "/" + x.anno }, { t: "Fatture", v: (x) => x.fatture },
      { t: "Ritenute", n: true, v: (x) => euro(x.ritenute_fatture) },
      { t: "Versato F24 1040", n: true, v: (x) => x.versato_f24 == null ? "Da verificare" : euro(x.versato_f24) },
      { t: "Differenza", n: true, v: (x) => x.differenza == null ? "Da verificare" : euro(x.differenza) },
      { t: "Scadenza", v: (x) => x.scadenza ? data(x.scadenza) + " · " + x.fonte_scadenza : "Da verificare" },
      { t: "Esito", v: (x) => etichettaGC(x.esito, TAG[x.esito] || "neutro") },
    ], dellAnno, { classe: (x) => TAG[x.esito] === "giallo" ? "giallo" : "", dettaglio: (x, d) => {
      const prove = (x.protocolli || []).filter(Boolean);
      d.replaceChildren(
        el("p", {}, "Dovuto nel modello F24 o nel 770: " + euro(x.dovuto_f24)),
        el("p", {}, prove.length ? "Protocolli delle quietanze F24: " + prove.join(", ") : "Nessuna quietanza F24 abbinata al periodo."),
        el("p", { class: "muted" }, x.versato_f24 != null && x.ultimo_versamento ? "Ultimo versamento documentato: " + data(x.ultimo_versamento) : "Verificare l’originale della quietanza e il periodo indicato prima di attribuire il versamento."),
      );
    } }));
    c.append(el("h3", {}, "Fatture con ritenuta"));
    const elenco = fatt.filter((x) => String(x.pagata_il || x.data).slice(0, 4) === rtAnno || (!x.pagata_il && String(x.data).slice(0, 4) === rtAnno));
    if (!elenco.length) c.append(el("p", { class: "muted" }, "Nessuna fattura."));
    else c.append(tabellaGC([
      { t: "Fattura", forte: true, v: (x) => x.fornitore + " · " + x.numero }, { t: "Data", v: (x) => data(x.data) },
      { t: "Imponibile", n: true, v: (x) => euro(x.imponibile) }, { t: "Ritenuta", n: true, v: (x) => euro(x.ritenuta) }, { t: "Netto da pagare", n: true, v: (x) => euro(x.netto_da_pagare) },
      { t: "Pagata il", v: (x) => (x.pagata_il ? data(x.pagata_il) : etichettaGC("pagamento da verificare", "giallo")) },
    ], elenco, { classe: (x) => (x.pagata_il ? "" : "giallo") }));
  }

  // ── Mittenti email attendibili (20/11/2026): sola lettura della tabella mittenti_attendibili ──
  async function caricaMittenti() {
    avviso(""); const r = await db.from("mittenti_attendibili").select("*").order("attivo", { ascending: false }).order("tipo").limit(300);
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const righe = r.data || [], c = $("mt-corpo"); c.replaceChildren();
    const incompleti = righe.filter((x) => x.attivo && /@$/.test(x.email));
    c.append(cifreGC([["Mittenti", String(righe.length)], ["Attivi", String(righe.filter((x) => x.attivo).length)], ["Non attivi", String(righe.filter((x) => !x.attivo).length)], ["Indirizzi da completare", String(incompleti.length)]]));
    if (!righe.length) { c.append(el("p", { class: "muted" }, "Nessun mittente.")); return; }
    c.append(tabellaGC([
      { t: "Indirizzo", forte: true, v: (x) => x.email }, { t: "Che cosa è", v: (x) => x.descrizione || "" }, { t: "Tipo", v: (x) => x.tipo || "" },
      { t: "Canale", v: (x) => x.canale || "" }, { t: "Va a finire in", v: (x) => x.destinazione || "" },
      { t: "Stato", v: (x) => (!x.attivo ? etichettaGC("non attivo", "giallo") : /@$/.test(x.email) ? etichettaGC("indirizzo da completare", "rosso") : etichettaGC("attivo", "fatto")) },
    ], righe, { classe: (x) => (!x.attivo ? "giallo" : /@$/.test(x.email) ? "rosso" : "") }));
  }

  // ── Da dove arrivano i dati (0591): registro delle fonti. Ogni nuovo lettore o cartella si registra in fonti_dati. ──
  async function caricaFonti() {
    avviso("");
    const [f, st] = await Promise.all([db.from("fonti_dati").select("*").order("gruppo").order("dato").limit(200), db.rpc("fonti_dati_stato")]);
    if (f.error) { avviso("Lettura non riuscita: " + f.error.message); return; }
    const stato = new Map(); (st.data || []).forEach((x) => { if (!stato.has(x.chiave)) stato.set(x.chiave, new Map()); stato.get(x.chiave).set(String(x.lavoro).replace(/\s*\(spento\)\s*$/, ""), x.attivo); });
    const righe = f.data || [], box = $("fonti-corpo"); box.replaceChildren();
    const gruppi = [...new Set(righe.map((x) => x.gruppo))];
    box.append(cifreGC([["Dati descritti", String(righe.length)], ["Gruppi", String(gruppi.length)]]));
    const campo = (t, v) => (v && v !== "—" ? el("p", { style: "margin:.25rem 0" }, el("b", {}, t + ": "), v) : null);
    gruppi.forEach((g) => {
      box.append(el("h3", { style: "margin:.9rem 0 .3rem" }, g));
      righe.filter((x) => x.gruppo === g).forEach((x) => {
        const det = el("details", { class: "card", style: "margin:4px 0" });
        det.append(el("summary", {}, el("b", {}, x.dato), x.cartella_drive && x.cartella_drive !== "—" ? " · " + x.cartella_drive : ""));
        const lav = lista(x.lavori).map((l) => { const nome = String(l).replace(/\s*\(spento\)\s*$/, ""), on = stato.get(x.chiave) ? stato.get(x.chiave).get(nome) : undefined; return etichettaGC(nome + (on === true ? " · attivo" : on === false ? " · spento" : ""), on === true ? "fatto" : on === false ? "giallo" : "info"); });
        [campo("Arriva da", x.arriva_da), campo("Cartella su Drive", x.cartella_drive), campo("Come si legge", x.si_legge_da)].forEach((n) => n && det.append(n));
        if (lav.length) det.append(el("p", { style: "margin:.25rem 0;display:flex;gap:4px;flex-wrap:wrap;align-items:center" }, el("b", {}, "Lavori: "), ...lav));
        [campo("Tabelle", x.tabelle), campo("Viste", x.viste), campo("Pagine", x.pagine), campo("Come si associa", x.associazione)].forEach((n) => n && det.append(n));
        box.append(det);
      });
    });
  }
  // ── Pacchetto mensile per il commercialista (21/11/2026): sette elenchi del mese, ognuno scaricabile in Excel (CSV), tutto in un ZIP ──
  const pkUrlDrive = (id, scarica) => scarica ? "https://drive.google.com/uc?export=download&id=" + encodeURIComponent(id) : "https://drive.google.com/file/d/" + encodeURIComponent(id) + "/view";
  const pkPlaceholder = /^\s*causale aggiuntiva descrizione\s*$/i; // etichetta del campo nelle ricevute, non è una causale
  const pkCsv = (colonne, righe) => {
    const cella = (v) => { if (v === null || v === undefined) return ""; const t = typeof v === "number" ? String(v).replace(".", ",") : String(v); return /[;"\n\r]/.test(t) ? '"' + t.replace(/"/g, '""') + '"' : t; };
    return "﻿" + [colonne.map((c) => cella(c[0])).join(";"), ...righe.map((r) => colonne.map((c) => cella(c[1](r))).join(";"))].join("\r\n");
  };
  const pkScarica = (nome, contenuto, tipo) => { const b = contenuto instanceof Blob ? contenuto : new Blob([contenuto], { type: tipo || "text/csv;charset=utf-8" }); const u = URL.createObjectURL(b); const a = el("a", { href: u, download: nome }); document.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(u), 4000); };
  async function caricaPacchetto() {
    avviso("");
    const inp = $("pk-mese");
    if (!inp.value) { const o = new Date(); o.setDate(1); o.setMonth(o.getMonth() - 1); inp.value = o.getFullYear() + "-" + String(o.getMonth() + 1).padStart(2, "0"); inp.addEventListener("change", caricaPacchetto); }
    const m = inp.value, da = m + "-01", a = new Date(Date.UTC(Number(m.slice(0, 4)), Number(m.slice(5, 7)), 0)).toISOString().slice(0, 10);
    const corpo = $("pk-corpo"); corpo.replaceChildren(el("p", { class: "muted" }, "Carico gli elenchi di " + nomeMese(da) + "…")); $("pk-cifre").replaceChildren(); $("pk-zip").replaceChildren();
    const q = (t) => db.from(t).select("*");
    const [es, cs, as, bo, fe, rm, rf, f2] = await Promise.all([
      q("estratti_documenti").gte("mese", da).lte("mese", a).order("societa").order("conto").limit(500),
      tutteLePagine(() => q("prima_nota_cassa_libro").gte("data", da).lte("data", a).order("seq")),
      q("assegni_registro").or("and(data_emissione.gte." + da + ",data_emissione.lte." + a + "),and(data_addebito.gte." + da + ",data_addebito.lte." + a + ")").order("numero").limit(1000),
      tutteLePagine(() => q("pacchetto_bonifici_emessi").gte("data", da).lte("data", a).order("data").order("importo", { ascending: false }).order("conto").order("beneficiario").order("tipo").order("descrizione_estratto")),
      q("fatture_estere_elenco").gte("data_ricezione", da).lte("data_ricezione", a).order("data_ricezione").limit(500),
      q("ritenute_mese").eq("anno", Number(m.slice(0, 4))).eq("mese", Number(m.slice(5, 7))).limit(5),
      q("ritenute_fatture").eq("anno_pagamento", Number(m.slice(0, 4))).eq("mese_pagamento", Number(m.slice(5, 7))).order("data").limit(1000),
      q("f24_elenco").gte("data_versamento", da).lte("data_versamento", a).order("data_versamento").limit(500),
    ]);
    const err = [es, cs, as, bo, fe, rm, rf, f2].find((x) => x.error); if (err) { corpo.replaceChildren(); avviso("Lettura non riuscita: " + err.error.message); return; }
    const d = (x) => (x ? data(String(x).slice(0, 10)) : "");
    const ritM = (rm.data || [])[0] || null;
    const causaleBon = (x) => x.causale_estratto || (x.causale_ricevuta && !pkPlaceholder.test(x.causale_ricevuta) ? x.causale_ricevuta : "");
    const fonteCau = (x) => (x.causale_estratto ? "estratto conto" : x.causale_ricevuta && !pkPlaceholder.test(x.causale_ricevuta) ? "ricevuta del bonifico" : x.nessuna_causale_nell_estratto ? "nessuna causale nell'estratto (NOTPROVIDE)" : "non letta");
    const sezioni = [
      { k: "estratti", file: "01_estratti.csv", titolo: "Estratti del mese (PDF originali)", righe: es.data || [], nota: "Estratti dei conti, delle carte e dei circuiti (PayPal, SumUp, POS) del mese. Il PDF si scarica dal Drive.",
        col: [["Società", (x) => x.societa], ["Conto", (x) => x.conto], ["Tipo", (x) => x.tipo], ["Dal", (x) => d(x.dal)], ["Al", (x) => d(x.al)], ["File", (x) => x.nome_file], ["Link PDF", (x) => (x.drive_id ? pkUrlDrive(x.drive_id, true) : "non su Drive")]],
        azione: (x) => (x.drive_id ? el("a", { class: "btn small", href: pkUrlDrive(x.drive_id, true), target: "_blank", rel: "noopener" }, "Scarica") : etichettaGC("PDF non su Drive", "giallo")) },
      { k: "cassa", file: "02_prima_nota_cassa.csv", titolo: "Prima nota cassa", righe: cs.data || [], nota: "Corrispettivi in contanti, pagamenti in cassa e versamenti in banca, con il saldo progressivo.",
        col: [["Data", (x) => d(x.data)], ["Tipo", (x) => x.tipo], ["Fornitore", (x) => x.fornitore], ["Dettaglio", (x) => x.dettaglio], ["Entrata", (x) => Number(x.entrata) || ""], ["Uscita", (x) => Number(x.uscita) || ""], ["Saldo", (x) => Number(x.saldo)], ["Nota", (x) => x.nota]] },
      { k: "assegni", file: "03_assegni_con_fatture.csv", titolo: "Assegni con le fatture collegate", righe: as.data || [], nota: "Assegni emessi o addebitati nel mese, con le fatture che pagano.",
        col: [["Numero", (x) => x.numero], ["Emesso il", (x) => d(x.data_emissione)], ["Addebitato il", (x) => d(x.data_addebito)], ["Beneficiario", (x) => x.beneficiario || x.fornitore], ["Importo", (x) => Number(x.importo)], ["Fatture collegate", (x) => x.fatture], ["Stato in banca", (x) => x.stato_bancario], ["Causale", (x) => x.causale]] },
      { k: "bonifici", file: "04_bonifici_emessi.csv", titolo: "Bonifici emessi con beneficiario e causale", righe: bo.data || [], nota: "Dall'estratto conto BPM e dal resoconto SumUp. La causale è quella scritta nell'estratto; se manca, quella della ricevuta (con la fonte). Mai dedotta dal nome.",
        col: [["Data", (x) => d(x.data)], ["Conto", (x) => x.conto], ["Beneficiario", (x) => x.beneficiario], ["Importo", (x) => Number(x.importo)], ["Tipo", (x) => x.tipo], ["Causale", causaleBon], ["Fonte della causale", fonteCau], ["Riga dell'estratto", (x) => x.descrizione_estratto]],
        azione: (x) => (x.drive_id ? el("a", { class: "btn small sec", href: pkUrlDrive(x.drive_id, false), target: "_blank", rel: "noopener" }, "Ricevuta") : "") },
      { k: "estere", file: "05_fatture_estere.csv", titolo: "Fatture estere arrivate nel mese", righe: fe.data || [], nota: "Lette dalla posta elettronica (data della mail) o dal nome del file; la colonna «Come» dice quale.",
        col: [["Ricevuta il", (x) => d(x.data_ricezione)], ["Come", (x) => x.fonte_ricezione], ["Fornitore", (x) => x.fornitore], ["Paese", (x) => x.paese], ["Numero", (x) => x.numero], ["Data fattura", (x) => d(x.data)], ["Valuta", (x) => x.valuta], ["Totale", (x) => Number(x.totale)], ["Pagamento", (x) => x.pagamento]],
        azione: (x) => (x.drive_id ? el("a", { class: "btn small sec", href: pkUrlDrive(x.drive_id, false), target: "_blank", rel: "noopener" }, "Apri") : "") },
      { k: "ritenute", file: "06_ritenute_da_pagare.csv", titolo: "Ritenute del mese", righe: rf.data || [], nota: ritM
        ? "Dovuto nel modello o nel 770: " + euro(ritM.dovuto_f24) + " · " + ritM.esito
          + (ritM.versato_f24 != null ? " · importo con quietanza " + euro(ritM.versato_f24) : " · nessuna quietanza abbinata")
          + (ritM.scadenza ? " · scadenza " + d(ritM.scadenza) + " (" + ritM.fonte_scadenza + ")" : "")
        : "Nessuna ritenuta raggruppata nel mese di pagamento selezionato.",
        col: [["Fattura", (x) => x.numero], ["Data", (x) => d(x.data)], ["Fornitore", (x) => x.fornitore], ["Imponibile", (x) => Number(x.imponibile)], ["Ritenuta", (x) => Number(x.ritenuta)], ["Netto da pagare", (x) => Number(x.netto_da_pagare)], ["Pagata il", (x) => d(x.pagata_il)]] },
      { k: "f24", file: "07_f24_pagati.csv", titolo: "F24 pagati nel mese", righe: f2.data || [], nota: "Deleghe versate nel mese, con il PDF originale.",
        col: [["Versato il", (x) => d(x.data_versamento)], ["Protocollo", (x) => x.protocollo], ["Modello", (x) => x.modello], ["Saldo", (x) => Number(x.saldo)], ["Totale debito", (x) => Number(x.totale_debito)], ["Totale credito", (x) => Number(x.totale_credito)], ["Righe", (x) => x.righe], ["Link PDF", (x) => (x.drive_id ? pkUrlDrive(x.drive_id, true) : "")]],
        azione: (x) => (x.drive_id ? el("a", { class: "btn small", href: pkUrlDrive(x.drive_id, true), target: "_blank", rel: "noopener" }, "Scarica") : "") },
    ];
    $("pk-cifre").append(cifreGC(sezioni.map((z) => [z.titolo.split(" (")[0], String(z.righe.length)])));
    $("pk-zip").append(pulsanteGC("Scarica tutto (ZIP)", async (b) => {
      if (!window.JSZip) { avviso("Lettore ZIP non caricato: ricarica la pagina."); return; }
      b.disabled = true; try {
        const z = new window.JSZip();
        z.file("00_LEGGIMI.txt", "Pacchetto mensile " + nomeMese(da) + " - Ceraldi Group\r\nGenerato il " + new Date().toLocaleString("it-IT") + "\r\n\r\n" + sezioni.map((x) => x.file + ": " + x.titolo + " (" + x.righe.length + ")").join("\r\n") + "\r\n\r\nGli estratti e gli F24 sono PDF originali su Drive: i link sono nei file 01 e 07.\r\n");
        sezioni.forEach((x) => z.file(x.file, pkCsv(x.col, x.righe)));
        pkScarica("pacchetto_" + m + ".zip", await z.generateAsync({ type: "blob" }), "application/zip");
      } catch (e) { avviso("ZIP non creato: " + e.message); } b.disabled = false;
    }));
    corpo.replaceChildren();
    sezioni.forEach((z) => {
      const det = el("details", {}); det.open = z.righe.length > 0 && z.righe.length <= 40;
      det.append(el("summary", {}, el("b", {}, z.titolo), " · " + z.righe.length));
      det.append(el("p", { class: "muted" }, z.nota));
      det.append(el("div", { class: "row", style: "margin:4px 0" }, pulsanteGC("Scarica Excel (CSV)", () => pkScarica(z.file, pkCsv(z.col, z.righe)), "small sec")));
      if (!z.righe.length) det.append(el("p", { class: "muted" }, "Nessuna riga in questo mese."));
      else {
        const colonne = z.col.map((c) => ({ t: c[0], n: /^(Importo|Entrata|Uscita|Saldo|Totale|Ritenuta|Imponibile|Netto|Righe)/.test(c[0]), v: (x) => { const v = c[1](x); return typeof v === "number" ? euro(v) : v; } }));
        if (z.azione) colonne.push({ t: "", az: true, v: (x) => z.azione(x) });
        det.append(tabellaGC(colonne.filter((c) => c.t !== "Link PDF" && c.t !== "Riga dell'estratto" || c.az), z.righe.slice(0, 300)));
        if (z.righe.length > 300) det.append(el("p", { class: "muted" }, "Mostrate le prime 300 righe: il file Excel le contiene tutte."));
      }
      corpo.append(det);
    });
  }
  // ── Estratti (20/11/2026): vista estratti_documenti, per società e mese crescente, con PDF da scaricare ──
  async function caricaEstrattiTutti() {
    avviso("");
    const { data: d, error } = await tutteLePagine(() => db.from("estratti_documenti").select("*").order("societa").order("mese").order("al").order("gruppo").order("conto").order("tipo").order("documento_id"));
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    const righe = d || [], c = $("et-corpo"); c.replaceChildren();
    const senza = righe.filter((x) => !x.drive_id).length;
    c.append(cifreGC([["Estratti", String(righe.length)], ["Con PDF su Drive", String(righe.length - senza)], ["PDF non su Drive", String(senza)]]));
    // Genera estratto conto PayPal del mese, dai dati contabili (movimenti PayPal + fatture pagate associate): funzione paypal_estratto_mese
    const gen = el("details", { class: "card" }, el("summary", { style: "font-weight:700;cursor:pointer" }, "Genera estratto conto PayPal"),
      el("p", { class: "muted" }, "Sceglie un mese e crea un documento dai dati del gestionale: ogni pagamento PayPal con l'addebito sul conto BPM e la fattura pagata (o il motivo se non c'è). Si stampa o si salva in PDF."));
    const adesso = new Date(), meseSel = el("select", { id: "et-mese" });
    for (let a = adesso.getFullYear(), m = adesso.getMonth() + 1; a > 2023 || (a === 2023 && m >= 2); m--) { if (m === 0) { m = 12; a--; } meseSel.append(el("option", { value: a + "-" + String(m).padStart(2, "0") }, ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"][m - 1] + " " + a)); }
    const rigaGen = el("div", { class: "row" }, meseSel, pulsanteGC("Genera estratto conto PayPal", () => generaEstrattoPaypal(meseSel.value)));
    gen.append(rigaGen); c.append(gen);
    const soc = [...new Set(righe.map((x) => x.gruppo + "|" + x.societa))];
    const filtro = el("div", { class: "row" });
    const sel = el("select", {}, el("option", { value: "" }, "Tutte le società"), ...soc.map((k) => el("option", { value: k }, k.split("|")[1] === k.split("|")[0] ? k.split("|")[1] : k.split("|")[1] + " (" + k.split("|")[0] + ")")));
    const anno = el("select", {}, el("option", { value: "" }, "Tutti gli anni"), ...[...new Set(righe.map((x) => String(x.mese).slice(0, 4)))].sort().reverse().map((a) => el("option", { value: a }, a)));
    const soloSenza = el("label", {}, el("input", { type: "checkbox" }), " solo senza PDF");
    filtro.append(sel, anno, soloSenza); c.append(filtro);
    const lista = el("div"); c.append(lista);
    const url = (id, scarica) => scarica ? "https://drive.google.com/uc?export=download&id=" + encodeURIComponent(id) : "https://drive.google.com/file/d/" + encodeURIComponent(id) + "/view";
    function disegna() {
      lista.replaceChildren();
      const f = righe.filter((x) => (!sel.value || x.gruppo + "|" + x.societa === sel.value) && (!anno.value || String(x.mese).startsWith(anno.value)) && (!soloSenza.firstChild.checked || !x.drive_id));
      const per = new Map(); f.forEach((x) => { const k = x.gruppo + "|" + x.societa; if (!per.has(k)) per.set(k, []); per.get(k).push(x); });
      if (!per.size) { lista.append(el("p", { class: "muted" }, "Nessun estratto con questi filtri.")); return; }
      per.forEach((rr, k) => {
        const det = el("details", {}); if (sel.value || per.size === 1) det.open = true;
        det.append(el("summary", {}, el("b", {}, k.split("|")[1]), (k.split("|")[1] === k.split("|")[0] ? "" : " · " + k.split("|")[0]) + " · " + rr.length + " estratti" + (rr.some((x) => !x.drive_id) ? " · " + rr.filter((x) => !x.drive_id).length + " senza PDF" : "")));
        det.append(tabellaGC([
          { t: "Mese", forte: true, v: (x) => String(x.mese).slice(0, 7).split("-").reverse().join("/") },
          { t: "Periodo", v: (x) => data(x.dal) + " – " + data(x.al) },
          { t: "Documento", v: (x) => x.tipo + " · " + x.conto },
          { t: "Dati letti", v: (x) => x.dettaglio },
          { t: "PDF", az: true, v: (x) => x.drive_id
            ? el("span", {}, el("a", { class: "btn small", href: url(x.drive_id, true), target: "_blank", rel: "noopener" }, "Scarica"), " ", el("a", { class: "btn small sec", href: url(x.drive_id, false), target: "_blank", rel: "noopener" }, "Apri"))
            : etichettaGC("PDF non su Drive", "giallo") },
        ], rr));
        lista.append(det);
      });
    }
    [sel, anno, soloSenza].forEach((e) => e.addEventListener("change", disegna)); disegna();
  }

  // Documento «Estratto conto PayPal» del mese, dai dati contabili (20/11/2026): tutto arriva da paypal_estratto_documento(anno, mese)
  async function generaEstrattoPaypal(valore) {
    avviso("");
    const [anno, mese] = valore.split("-").map(Number);
    const w = window.open("", "_blank");
    const { data: doc, error } = await db.rpc("paypal_estratto_documento", { p_anno: anno, p_mese: mese });
    if (error) { if (w) w.close(); avviso("Lettura non riuscita: " + error.message); return; }
    const righe = (doc && doc.righe) || [], conto = (doc && doc.conto) || {}, uff = doc && doc.ufficiale;
    if (!righe.length) { if (w) w.close(); avviso("Nessun movimento PayPal in questo mese."); return; }
    const NOMI = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"];
    const h = (t) => String(t === null || t === undefined ? "" : t).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    const n2 = (v) => Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
    const dd = (iso) => (iso ? String(iso).slice(8, 10) + "/" + String(iso).slice(5, 7) + "/" + String(iso).slice(0, 4) : "");
    const TRASF = /^(non riconosciuto|codice T0403|Trasferimento)/i;
    const tipoEt = (t) => /^Bonifico bancario sul conto/i.test(t) ? "Caricamento dal conto BPM (Bonifico bancario sul conto PayPal)" : /^Conversione di valuta/i.test(t) ? "Conversione di valuta" : TRASF.test(t) ? "Trasferimento avviato dall'utente" : /^Versamento generico con carta/i.test(t) ? "Versamento generico con carta" : t;
    const fattTxt = (f) => "<b>" + h(f.fornitore) + "</b> n. " + h(f.numero) + " del " + dd(f.data) + ", totale " + n2(f.totale) + " " + h(f.valuta) + (f.estera ? " - fattura estera (" + h(f.iva) + "), inversione contabile" : "");
    const paid = [], senza = [], pagopaL = [], tot = {};
    const corpo = righe.map((x) => {
      const ff = x.fatture || [], imp = Number(x.importo), tar = Number(x.tariffa || 0);
      const t = tot[x.valuta] || (tot[x.valuta] = { inv: 0, ric: 0, trasfAdd: 0, dep: 0, tar: 0, trasf: 0 });
      if (/^Pagamento/i.test(x.tipo)) { if (imp < 0) t.inv += imp; else t.ric += imp; }
      else if (TRASF.test(x.tipo)) t.trasfAdd += imp;
      else if (/^(Bonifico bancario sul conto|Versamento generico con carta|Rimborso|Accredito)/i.test(x.tipo)) t.dep += imp;
      else if (/^Conversione/i.test(x.tipo)) t.trasf += imp;
      t.tar += tar;
      let fcol = ff.map(fattTxt).join("<br>");
      const pp = x.pagopa || [];
      if (ff.length) ff.forEach((f) => paid.push({ f, ora: x.ora, imp: n2(imp) + " " + x.valuta }));
      else if (pp.length) {
        fcol = "<b>Pagamento di verbale PagoPA</b> (non è una fattura): " + pp.map((g) => (g.verbale ? "verbale " + h(g.verbale) : h(g.oggetto || "ricevuta senza numero")) + (g.targa ? ", targa " + h(g.targa) : "") + (g.ente ? ", " + h(g.ente) : "") + (g.conducente ? ", conducente " + h(g.conducente) : "") + " (" + n2(g.importo) + " + " + n2(g.commissione) + " di commissione = " + n2(g.totale) + ")").join(" / ") + (pp.length > 1 ? "<br>Due ricevute con stesso importo e data: da abbinare." : "") + "<br>Ricevuta PagoPA già registrata.";
        pagopaL.push({ ora: x.ora, a: x.descrizione, imp: n2(imp) + " " + x.valuta, d: pp.map((g) => (g.verbale || g.oggetto || "senza numero") + (g.targa ? " " + g.targa : "") + (g.conducente ? " (" + g.conducente + ")" : "")).join(" / ") });
      }
      else if (x.senza_fattura) { fcol = /fattura/i.test(x.senza_fattura) ? h(x.senza_fattura.charAt(0).toUpperCase() + x.senza_fattura.slice(1)) : "Nessuna fattura: " + h(x.senza_fattura); senza.push({ ora: x.ora, a: x.descrizione, imp: n2(imp) + " " + x.valuta, m: x.senza_fattura }); }
      if (x.nota) fcol += (fcol ? "<br>" : "") + "<b>" + h(x.nota) + "</b>";
      const banca = x.banca_mov ? "BPM " + dd(x.banca_data) + ": " + n2(Math.abs(x.banca_importo)) + " (mov. " + x.banca_mov + ")" + ((x.banca_descr || "").match(/SDD CORE: (\S+)/) ? "<br>Mandato SDD " + h((x.banca_descr.match(/SDD CORE: (\S+)/) || [])[1]) : "") : "";
      return "<tr><td>" + h(x.ora) + "</td><td>" + h(tipoEt(x.tipo)) + "</td><td>" + (x.descrizione === tipoEt(x.tipo) ? "" : h(x.descrizione)) + (x.email ? "<br><small>" + h(x.email) + "</small>" : "") + "</td><td>" + h(x.valuta) + "</td><td class=n>" + n2(imp) + "</td><td class=n>" + n2(tar) + "</td><td class=n>" + n2(imp - tar) + "</td><td>" + h(x.transaction_id) + "</td><td>" + banca + "</td><td>" + fcol + "</td></tr>";
    }).join("");
    const valute = Object.keys(tot);
    const rigaAtt = (et, k) => "<tr><td>" + et + "</td>" + valute.map((v) => "<td class=n>" + n2(tot[v][k]) + "</td>").join("") + "</tr>";
    const sIni = uff ? n2(uff.saldo_iniziale) : null, sFin = uff ? n2(uff.saldo_finale) : null;
    const eur = tot.EUR ? (tot.EUR.inv + tot.EUR.ric + tot.EUR.trasfAdd + tot.EUR.dep + tot.EUR.trasf - tot.EUR.tar) : 0;
    const quadra = uff && righe.length === Number(uff.movimenti) && Math.abs(eur - (Number(uff.saldo_finale) - Number(uff.saldo_iniziale))) < 0.005;
    const riepAtt = '<table style="width:auto"><thead><tr><th>Riepilogo attività</th>' + valute.map((v) => "<th>" + h(v) + "</th>").join("") + "</tr></thead><tbody>"
      + "<tr><td>Saldo disponibile iniziale</td>" + valute.map((v) => "<td class=n>" + (uff && v === "EUR" ? sIni : "n.d.") + "</td>").join("") + "</tr>"
      + rigaAtt("Pagamenti ricevuti", "ric") + rigaAtt("Pagamenti inviati", "inv") + rigaAtt("Trasferimenti e addebiti", "trasfAdd") + rigaAtt("Depositi e accrediti", "dep") + rigaAtt("Tariffe", "tar") + rigaAtt("Trasferimenti (conversioni di valuta)", "trasf")
      + "<tr><td>Saldo disponibile finale</td>" + valute.map((v) => "<td class=n>" + (uff && v === "EUR" ? sFin : "n.d.") + "</td>").join("") + "</tr></tbody></table>";
    const paidRighe = paid.map((p) => "<tr><td>" + h(p.f.fornitore) + "</td><td>" + h(p.f.numero) + "</td><td>" + dd(p.f.data) + "</td><td class=n>" + n2(p.f.totale) + " " + h(p.f.valuta) + "</td><td>" + h(String(p.ora).slice(0, 10)) + "</td><td class=n>" + h(p.imp) + "</td></tr>").join("");
    const pagopaRighe = pagopaL.map((p2) => "<tr><td>" + h(String(p2.ora).slice(0, 10)) + "</td><td>" + h(p2.a) + "</td><td class=n>" + h(p2.imp) + "</td><td>" + h(p2.d) + "</td></tr>").join("");
    const senzaRighe = senza.map((s2) => "<tr><td>" + h(String(s2.ora).slice(0, 10)) + "</td><td>" + h(s2.a) + "</td><td class=n>" + h(s2.imp) + "</td><td>" + h(s2.m) + "</td></tr>").join("");
    const titolo = "Estratto conto PayPal - " + NOMI[mese - 1] + " " + anno;
    const rif = (e, v) => "<tr><th>" + e + "</th><td>" + v + "</td></tr>";
    const riferimenti = '<table class="rif" style="width:auto"><tbody>'
      + rif("Codice conto commerciante", h(conto.codice_conto_commerciante || "")) + rif("ID PayPal", h(conto.id_paypal || ""))
      + rif("Intestatario", h((conto.intestatario || "") + ", " + (conto.indirizzo || "")))
      + rif("Gestore", h((conto.gestore || "") + ", " + (conto.sede_gestore || "") + ". " + (conto.registro_imprese_gestore || "")))
      + rif("Addebito sul conto Banco BPM", doc.mandato_sdd ? "Mandato SEPA (SDD): " + h(doc.mandato_sdd) + " - PayPal Europe S.à r.l. et Cie, S.C.A." : "nessun addebito SDD nel mese")
      + rif("Periodo", "dal 01/" + String(mese).padStart(2, "0") + "/" + anno + " al " + new Date(anno, mese, 0).getDate() + "/" + String(mese).padStart(2, "0") + "/" + anno)
      + rif("Estratto ufficiale PayPal", uff ? h(uff.nome_file) + (uff.drive_id ? ' - <a href="https://drive.google.com/file/d/' + encodeURIComponent(uff.drive_id) + '/view">apri su Drive</a>' : "") + "<br>" + (quadra ? "<b>Coerente</b>: " + righe.length + " movimenti come nell'estratto ufficiale e saldo finale = saldo iniziale + movimenti." : "<b>ATTENZIONE: non coincide</b> con l'estratto ufficiale (movimenti " + righe.length + " contro " + uff.movimenti + "): da controllare.") : "non ancora caricato: i movimenti vengono dalle API PayPal")
      + "</tbody></table>";
    const html = '<!doctype html><html lang="it"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>' + h(titolo) + '</title><style>'
      + '@page{size:A4 landscape;margin:10mm}body{font-family:Arial,Helvetica,sans-serif;font-size:10.5px;color:#111;margin:12px}h1{font-size:18px;margin:0 0 4px}h3{font-size:13px;margin:14px 0 4px}p{margin:3px 0}small{color:#444}'
      + 'table{border-collapse:collapse;width:100%;margin:4px 0}th,td{border:1px solid #999;padding:3px 5px;vertical-align:top;text-align:left}th{background:#1f4e78;color:#fff}td.n{text-align:right;white-space:nowrap}'
      + '.rif th{background:#dde8f3;color:#111;white-space:nowrap}.verde th{background:#e2efda;color:#111}.giallo th{background:#fff2cc;color:#111}.az{margin:10px 0}.az button{font-size:16px;padding:10px 16px}@media print{.az{display:none}}</style></head><body>'
      + '<div class="az"><button onclick="window.print()">Stampa / Salva come PDF</button></div>'
      + '<h1>' + h(titolo) + ' con le fatture pagate</h1><p>Generato il ' + new Date().toLocaleDateString("it-IT") + ' dal gestionale ImpresaSemplice, dai dati contabili.</p>' + riferimenti
      + '<p>Non è il PDF ufficiale di PayPal: è l\'estratto fatto dai dati contabili del gestionale (movimenti PayPal, addebiti sul conto Banco BPM, fatture collegate). Per ogni pagamento si vede l\'addebito sul conto BPM e la fattura pagata; se non c\'è la fattura è scritto il motivo.</p>'
      + '<h3>Riepilogo</h3>' + riepAtt
      + '<h3>Cronologia transazioni</h3><table><thead><tr><th>Data e ora</th><th>Descrizione</th><th>Nome \\ Email</th><th>Val.</th><th>Lordo</th><th>Tariffa</th><th>Netto</th><th>ID PayPal</th><th>Addebito in banca (BPM)</th><th>Fattura pagata / nota</th></tr></thead><tbody>' + corpo + '</tbody></table>'
      + '<h3>Fatture pagate con PayPal in questo mese: ' + paid.length + '</h3>' + (paid.length ? '<table class="verde"><thead><tr><th>Fornitore</th><th>Numero</th><th>Data fattura</th><th>Totale fattura</th><th>Pagata il</th><th>Importo PayPal</th></tr></thead><tbody>' + paidRighe + '</tbody></table>' : '<p>Nessuna fattura collegata.</p>')
      + '<h3>Pagamenti di verbali e tributi PagoPA (ricevute già registrate): ' + pagopaL.length + '</h3>' + (pagopaL.length ? '<table class="verde"><thead><tr><th>Pagato il</th><th>Tramite</th><th>Importo</th><th>Verbale, targa e conducente</th></tr></thead><tbody>' + pagopaRighe + '</tbody></table>' : '<p>Nessuno.</p>')
      + '<h3>Pagamenti PayPal senza fattura collegata: ' + senza.length + '</h3>' + (senza.length ? '<table class="giallo"><thead><tr><th>Pagato il</th><th>A chi</th><th>Importo</th><th>Perché senza fattura</th></tr></thead><tbody>' + senzaRighe + '</tbody></table>' : '<p>Tutti i pagamenti hanno una fattura.</p>')
      + '<p><small>' + h((conto.gestore || "") + ", " + (conto.sede_gestore || "") + ". " + (conto.registro_imprese_gestore || "")) + '</small></p></body></html>';
    const url = URL.createObjectURL(new Blob([html], { type: "text/html;charset=utf-8" }));
    if (w) { w.location.href = url; avviso("Documento aperto in una nuova scheda: usa «Stampa / Salva come PDF»."); }
    else { const c = $("et-corpo"); c.prepend(el("p", {}, el("a", { class: "btn", href: url, target: "_blank", rel: "noopener" }, "Apri l'estratto di " + NOMI[mese - 1] + " " + anno))); avviso("Il browser ha bloccato la nuova scheda: tocca «Apri l'estratto»."); }
  }

  // ── Calendario e scadenze (20/11/2026): vista calendario_scadenze ──
  let caOrigine = "", caVecchie = false;
  async function caricaCalendario() {
    avviso(""); const r = await tutteLePagine(() => db.from("calendario_scadenze").select("*").order("scadenza").order("origine").order("titolo").order("importo").order("dettaglio"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const tutte = r.data || [], c = $("ca-corpo"); c.replaceChildren();
    const limite = new Date(oggiRoma() + "T12:00:00"); limite.setFullYear(limite.getFullYear() - 1); const limS = limite.toISOString().slice(0, 10);
    const filtrate = tutte.filter((x) => (!caOrigine || x.origine === caOrigine) && (caVecchie || x.scadenza >= limS));
    const nascoste = tutte.filter((x) => (!caOrigine || x.origine === caOrigine) && x.scadenza < limS).length;
    const sel = el("select", { "aria-label": "Fonte" }); [["", "Tutte le fonti"], ["Tributi", "Tributi"], ["Mutui", "Mutui"], ["INPS", "INPS"], ["Avvisi", "Avvisi"], ["Calendario fiscale", "Calendario fiscale"]].forEach(([v, t]) => sel.append(el("option", { value: v }, t))); sel.value = caOrigine;
    sel.addEventListener("change", () => { caOrigine = sel.value; caricaCalendario(); });
    const cb = el("input", { type: "checkbox", id: "ca-vecchie" }); cb.checked = caVecchie; cb.addEventListener("change", () => { caVecchie = cb.checked; caricaCalendario(); });
    c.append(el("div", { class: "row" }, sel, el("label", {}, cb, " Mostra anche le scadute da più di un anno" + (nascoste ? " (" + nascoste + ")" : ""))));
    const somma = (a) => a.reduce((t, x) => t + Number(x.importo || 0), 0), scad = filtrate.filter((x) => x.stato === "scaduta"), arr = filtrate.filter((x) => x.stato === "in arrivo"), entro30 = arr.filter((x) => x.giorni <= 30);
    c.append(cifreGC([["Scadute da verificare", String(scad.length) + " · " + euro(somma(scad))], ["In arrivo entro 30 giorni", String(entro30.length) + " · " + euro(somma(entro30))], ["In arrivo in tutto", String(arr.length) + " · " + euro(somma(arr))]]));
    const VAI = { tributi: "s5/tributi", mutui: "s4/beni", inps: "s6/inps", cartelle: "s5/avvisi" };
    const tab = (righe) => tabellaGC([
      { t: "Scadenza", forte: true, v: (x) => data(x.scadenza) }, { t: "Fonte", v: (x) => x.origine }, { t: "Che cosa", v: (x) => x.titolo },
      { t: "Importo", n: true, v: (x) => (x.importo === null ? "" : euro(x.importo)) },
      { t: "Quando", v: (x) => (x.giorni < 0 ? etichettaGC(Math.abs(x.giorni) + " giorni fa", x.giorni < -30 ? "rosso" : "giallo") : etichettaGC(x.giorni === 0 ? "oggi" : "tra " + x.giorni + " giorni", x.giorni <= 7 ? "giallo" : "info")) },
      { t: "Azione", az: true, v: (x) => (VAI[x.pagina] ? pulsanteGC("Apri ›", () => vaiA(VAI[x.pagina]), "btn small") : "") },
    ], righe, { classe: (x) => (x.stato === "scaduta" ? "giallo" : ""), dettaglio: (x, d) => { d.replaceChildren(el("p", {}, x.dettaglio || "Nessun dettaglio.")); } });
    c.append(el("h3", {}, "In arrivo"));
    c.append(arr.length ? tab(arr) : el("p", { class: "muted" }, "Nessuna scadenza in arrivo."));
    c.append(el("h3", {}, "Scadute da verificare"));
    c.append(scad.length ? tab([...scad].reverse()) : el("p", { class: "muted" }, "Nessuna scadenza passata da verificare."));
  }

  // ── Carte personali (20/11/2026): pagamenti con carte personali e rimborso agganciato alla Prima nota cassa ──
  async function caricaCartePers() {
    avviso("");
    const [pe, ri, rc] = await Promise.all([
      db.from("carte_personali_elenco").select("*").order("data", { ascending: false }).limit(1000),
      db.from("carte_personali_riepilogo").select("*"),
      db.from("carte_personali_rimborsi_cassa").select("*").order("data", { ascending: false }).limit(200)]);
    const err = pe.error || ri.error || rc.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    const ele = pe.data || [], rie = ri.data || [], cas = rc.data || [];
    const c = $("cp-corpo"); c.replaceChildren();
    const somma = (a, k) => a.reduce((t, x) => t + Number(x[k] || 0), 0);
    c.append(cifreGC([["Da rimborsare", euro(somma(rie, "da_rimborsare"))], ["Pagato con carte personali", euro(somma(rie, "pagato"))], ["Già rimborsato", euro(somma(rie, "rimborsato"))]]));
    if (rie.length) c.append(el("h3", {}, "Per persona"), tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.intestatario }, { t: "Pagamenti", n: true, v: (x) => x.n_pagamenti },
      { t: "Pagato", n: true, v: (x) => euro(x.pagato) }, { t: "Rimborsato", n: true, v: (x) => euro(x.rimborsato) }, { t: "Da rimborsare", n: true, v: (x) => el("b", {}, euro(x.da_rimborsare)) },
    ], rie, { classe: (x) => Number(x.da_rimborsare) > 0.004 ? "giallo" : "" }));
    const ST = { da_rimborsare: ["da rimborsare", "giallo"], rimborsato_in_parte: ["rimborsato in parte", "info"], rimborsato: ["rimborsato", "fatto"] };
    c.append(el("h3", {}, "Pagamenti con carta personale"));
    if (!ele.length) c.append(el("p", { class: "muted" }, "Nessun pagamento registrato."));
    else c.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) }, { t: "Persona", v: (x) => x.intestatario },
      { t: "Fattura", forte: true, v: (x) => (x.fornitore ? x.fornitore + " · " : "") + (x.fattura_numero || x.descrizione) },
      { t: "Importo", n: true, v: (x) => euro(x.importo) }, { t: "Rimborsato", n: true, v: (x) => euro(x.rimborsato) + (x.rimborsi ? " (" + x.rimborsi + ")" : "") },
      { t: "Da rimborsare", n: true, v: (x) => el("b", {}, euro(x.da_rimborsare)) },
      { t: "Stato", v: (x) => { const [t, k] = ST[x.stato] || [x.stato, "neutro"]; return etichettaGC(t, k); } },
    ], ele, { classe: (x) => x.stato === "da_rimborsare" ? "giallo" : "", dettaglio: (x, d) => { d.replaceChildren(el("p", {}, x.descrizione), el("p", { class: "muted" }, x.fonte || "")); } }));
    c.append(el("h3", {}, "Rimborsi in Prima nota cassa"));
    if (!cas.length) c.append(el("p", { class: "muted" }, "Nessuna uscita di cassa «rimborso carte personali». Registra il rimborso qui sotto: esce dalla cassa e si aggancia da solo."));
    else c.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) }, { t: "Uscita di cassa", n: true, v: (x) => euro(x.importo) }, { t: "Agganciato", n: true, v: (x) => euro(x.assegnato) },
      { t: "Da agganciare", n: true, v: (x) => euro(x.residuo) }, { t: "Nota", v: (x) => x.nota || "" },
    ], cas, { classe: (x) => Number(x.residuo) > 0.004 ? "giallo" : "" }));
    c.append(pulsanteGC("Aggancia ora i rimborsi", async () => { const r = await db.rpc("carte_personali_abbina_rimborsi"); if (r.error) { avviso(r.error.message); return; } avviso("Agganciati " + r.data + " rimborsi."); caricaCartePers(); }, "small sec"));
    // Registrare un rimborso: esce dalla cassa (dal contante prelevato) e si aggancia ai pagamenti
    const persone = [...new Set(rie.map((x) => x.intestatario))];
    const fr = el("div", { class: "row" });
    const sel = el("select", { "aria-label": "Persona" }); (persone.length ? persone : ["Valerio Ceraldi"]).forEach((p2) => sel.append(el("option", { value: p2 }, p2)));
    const fd = el("input", { type: "date", value: oggiRoma(), "aria-label": "Data" });
    const fi = el("input", { type: "text", inputmode: "decimal", placeholder: "Importo €", "aria-label": "Importo", value: somma(rie, "da_rimborsare") > 0 ? String(somma(rie, "da_rimborsare")).replace(".", ",") : "" });
    const fn2 = el("input", { type: "text", placeholder: "Nota (facoltativa)", "aria-label": "Nota" });
    fr.append(sel, fd, fi, fn2, pulsanteGC("Registra il rimborso dalla cassa", async () => {
      const imp = Number(fi.value.replace(",", ".")); if (!(imp > 0)) { avviso("Scrivi l'importo del rimborso."); return; }
      const r = await db.rpc("rimborso_carte_personali_registra", { p_intestatario: sel.value, p_data: fd.value, p_importo: imp, p_nota: fn2.value || null }); if (r.error) { avviso(r.error.message); return; }
      avviso("Rimborso registrato nella Prima nota cassa e agganciato ai pagamenti."); caricaCartePers();
    }, "btn small"));
    c.append(el("h3", {}, "Registra un rimborso"), el("p", { class: "muted" }, "L'importo esce dalla Prima nota cassa (contanti) con categoria «rimborso carte personali»."), fr);
    // Registrare un pagamento fatto con una carta personale
    const gr = el("div", { class: "row" });
    const gp = el("input", { type: "text", placeholder: "Persona", "aria-label": "Persona", value: persone[0] || "Valerio Ceraldi" });
    const gd = el("input", { type: "date", value: oggiRoma(), "aria-label": "Data del pagamento" });
    const gi = el("input", { type: "text", inputmode: "decimal", placeholder: "Importo €", "aria-label": "Importo pagato" });
    const gf = el("input", { type: "text", placeholder: "Numero fattura (facoltativo)", "aria-label": "Numero fattura" });
    const gn = el("input", { type: "text", placeholder: "Che cosa è stato pagato", "aria-label": "Descrizione" });
    gr.append(gp, gd, gi, gf, gn, pulsanteGC("Registra il pagamento", async () => {
      const imp = Number(gi.value.replace(",", ".")); if (!(imp > 0) || !gp.value.trim() || !gn.value.trim()) { avviso("Scrivi persona, importo e che cosa è stato pagato."); return; }
      let fid = null; const num = gf.value.trim();
      if (num) { const f = await db.from("fatture").select("id").eq("numero", num).eq("verso", "ricevuta").limit(3); if (f.error) { avviso(f.error.message); return; } if ((f.data || []).length !== 1) { avviso((f.data || []).length ? "Più fatture con questo numero: lascia vuoto il numero e scrivilo nella descrizione." : "Fattura non trovata: controlla il numero."); return; } fid = f.data[0].id; }
      const r = await db.rpc("carta_personale_registra", { p_intestatario: gp.value, p_fattura: fid, p_data: gd.value, p_importo: imp, p_descrizione: gn.value, p_fonte: "inserito nella pagina Carte personali" }); if (r.error) { avviso(r.error.message); return; }
      avviso("Pagamento registrato: la società deve rimborsare " + euro(imp) + "."); caricaCartePers();
    }, "btn small"));
    c.append(el("h3", {}, "Registra un pagamento con carta personale"), el("p", { class: "muted" }, "Con il numero di una fattura ricevuta, la fattura risulta pagata («pagata con carta personale»)."), gr);
  }

  // ── Vendite al banco: mandati − venduti = scarto ──
  let bvRicette = [];
  async function caricaBancoV() {
    avviso(""); if (!$("bv-data").value) $("bv-data").value = oggiRoma();
    const r = await db.from("ricette").select("id,nome,semilavorato,nascosta").order("nome").limit(800); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    bvRicette = (r.data || []).filter((x) => !x.semilavorato && !x.nascosta); const dl = $("bv-ricette"); dl.replaceChildren(); bvRicette.forEach((x) => dl.append(el("option", { value: x.nome }))); await disegnaBancoV();
  }
  async function disegnaBancoV() {
    const d = $("bv-data").value; const l = $("bv-lista"); l.replaceChildren(); if (!d) return;
    const r = await db.from("banco_giornata_elenco").select("*").eq("data", d).order("ricetta"); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const inv = await db.from("banco_invii").select("*").eq("data", d).is("annullato_il", null).order("id");
    if (!(r.data || []).length) l.append(el("p", { class: "muted" }, "Nessun invio al banco in questo giorno. Le produzioni «al banco» compaiono da sole; per il resto usa «Manda al banco»."));
    (r.data || []).forEach((x) => {
      const c = el("div", { class: "inv" + (x.chiuso ? "" : " giallo") }); c.append(el("span", { class: "f" }, x.ricetta), el("span", { class: "a" }, prNum(x.mandati) + " " + x.unita + " mandati"));
      if (x.chiuso) c.append(el("span", { class: "m", style: "grid-column:1/-1" }, "Venduti " + prNum(x.venduti) + " · scarto " + prNum(x.scarto) + " " + x.unita + (x.mandati > 0 ? " (" + Math.round((x.scarto / x.mandati) * 100) + "%)" : "") + (x.nota ? " · " + x.nota : "")));
      const q = el("input", { type: "text", inputmode: "decimal", value: x.chiuso ? prNum(x.venduti) : "", placeholder: "Venduti", "aria-label": "Venduti", style: "width:100px;min-height:40px" });
      const reg = async (n) => { const { data: j, error } = await db.rpc("banco_chiusura_registra", { p_data: d, p_ricetta: x.ricetta_id, p_unita: x.unita, p_venduti: n, p_nota: null }); if (error) { avviso(error.message); return; } avviso("Registrato: venduti " + prNum(j.venduti) + ", scarto " + prNum(j.scarto) + " " + x.unita + ".", true); await disegnaBancoV(); };
      const b = el("button", { type: "button", class: "small" }, x.chiuso ? "Correggi" : "Registra venduti"); b.addEventListener("click", () => { const n = Number(q.value.replace(",", ".")); if (q.value.trim() === "" || !(n >= 0)) { avviso("Scrivi quanti ne hai venduti."); return; } reg(n); });
      const t = el("button", { type: "button", class: "small sec" }, "Tutti venduti"); t.addEventListener("click", () => reg(Number(x.mandati)));
      c.append(el("div", { class: "row", style: "grid-column:1/-1;justify-content:flex-start;align-items:center" }, q, el("span", { class: "m" }, x.unita), b, t)); l.append(c);
    });
    (inv.data || []).forEach((x) => { const nm = (bvRicette.find((y) => y.id === x.ricetta_id) || { nome: "prodotto" }).nome; const c = el("div", { class: "m" }, "Passaggio manuale: " + nm + " · " + prNum(x.quantita) + " " + x.unita + " (" + x.origine + ") "); const a = el("button", { type: "button", class: "small sec" }, "Annulla"); a.addEventListener("click", async () => { const m = window.prompt("Perché annulli il passaggio?"); if (!m || !m.trim()) return; const { error } = await db.rpc("banco_invio_annulla", { p_id: x.id, p_motivo: m }); if (error) { avviso(error.message); return; } await disegnaBancoV(); }); c.append(a); l.append(c); });
  }
  $("bv-data").addEventListener("change", disegnaBancoV);
  $("bv-oggi").addEventListener("click", () => { $("bv-data").value = oggiRoma(); disegnaBancoV(); });
  $("bv-ieri").addEventListener("click", () => { const d = new Date(oggiRoma() + "T12:00:00"); d.setDate(d.getDate() - 1); $("bv-data").value = d.toISOString().slice(0, 10); disegnaBancoV(); });
  $("bv-manda").addEventListener("click", async () => {
    const x = bvRicette.find((y) => y.nome.toLowerCase() === $("bv-cerca").value.trim().toLowerCase()); const n = Number($("bv-q").value.replace(",", "."));
    if (!x) { avviso("Scegli il prodotto dall'elenco."); return; } if (!(n > 0)) { avviso("Scrivi la quantità."); return; }
    const { error } = await db.rpc("banco_invia", { p_ricetta: x.id, p_quantita: n, p_unita: $("bv-u").value, p_data: $("bv-data").value, p_origine: "riserve", p_chiave: crypto.randomUUID() });
    if (error) { avviso(error.message); return; } $("bv-cerca").value = ""; $("bv-q").value = ""; avviso("Mandato al banco.", true); await disegnaBancoV();
  });

  // ── Smaltimenti (spreco) con motivo ──
  const MOTIVI_SPRECO = { scadenza: "Scaduto", errore: "Errore di lavorazione", danno: "Danneggiato o rotto", qualita: "Qualità non buona", avanzo: "Avanzo non riutilizzabile", altro: "Altro (scrivi la nota)" };
  let smTimer = null;
  async function caricaSmaltimenti() {
    avviso(""); await cercaLottiSmaltimento(); await listaSmaltimenti();
  }
  async function cercaLottiSmaltimento() {
    const q = ricercaPulita($("sm-cerca")); const l = $("sm-lotti"); l.replaceChildren();
    if (q.length < 3) { l.append(el("p", { class: "muted" }, "Scrivi almeno 3 lettere per cercare nei lotti in magazzino.")); return; }
    const r = await db.from("magazzino_lotti").select("riga_id,descrizione,fornitore,numero,data_fattura,unita,giacenza").gt("giacenza", 0).ilike("descrizione", "%" + q.replace(/[%_]/g, "") + "%").order("data_fattura").limit(30);
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    if (!(r.data || []).length) { l.append(el("p", { class: "muted" }, "Nessun lotto con giacenza per questa ricerca. Il magazzino parte dalle fatture di settembre 2026.")); return; }
    l.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => x.descrizione },
      { t: "Fornitore", v: (x) => x.fornitore },
      { t: "Fattura", v: (x) => x.numero + " del " + data(x.data_fattura) },
      { t: "Giacenza", n: true, v: (x) => el("b", {}, prNum(x.giacenza) + " " + (x.unita || "")) },
      { t: "Azione", az: true, v: (x, apri) => pulsanteGC("Smaltisci", apri) },
    ], r.data, { dettaglio: (x, det) => {
      det.replaceChildren();
      const qn = el("input", { type: "text", inputmode: "decimal", value: prNum(x.giacenza), "aria-label": "Quantità da smaltire", style: "width:110px" });
      const mo = el("select", { "aria-label": "Motivo" }); mo.append(el("option", { value: "" }, "Motivo…")); Object.entries(MOTIVI_SPRECO).forEach(([k, v]) => mo.append(el("option", { value: k }, v)));
      const nota = el("input", { type: "text", placeholder: "Nota (obbligatoria con «Altro»)", autocomplete: "off", "aria-label": "Nota" });
      const ok = el("button", { type: "button", class: "small" }, "Registra lo smaltimento");
      ok.addEventListener("click", async () => {
        const n = Number(qn.value.replace(",", ".")); if (!(n > 0)) { avviso("Scrivi la quantità."); return; } if (!mo.value) { avviso("Scegli il motivo."); return; }
        ok.disabled = true; const { data: j, error } = await db.rpc("smaltimento_registra", { p_riga: x.riga_id, p_quantita: n, p_motivo: mo.value, p_nota: nota.value || null, p_chiave: crypto.randomUUID() }); ok.disabled = false;
        if (error) { avviso(error.message); return; }
        if (j.esito === "giacenza_insufficiente") { avviso("In magazzino ci sono solo " + prNum(j.disponibile) + " " + (j.unita || "") + " di questo lotto."); return; }
        avviso("Smaltimento registrato" + (j.valore !== null && j.valore !== undefined ? ": valore perso " + euro(j.valore) : "") + ".", true); await caricaSmaltimenti();
      });
            det.append(el("div", { class: "row", style: "align-items:center;margin-top:6px" }, qn, el("span", { class: "m" }, x.unita || "")), mo, nota, ok);
    } }));
  }
  async function listaSmaltimenti() {
    const r = await db.from("smaltimenti").select("*").order("id", { ascending: false }).limit(40); const l = $("sm-lista"); l.replaceChildren();
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    if (!(r.data || []).length) { l.append(el("p", { class: "muted" }, "Nessuno smaltimento registrato.")); return; }
    l.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => { const t = el("span", {}, x.descrizione); if (x.annullato_il) t.append(etichettaGC("Annullato", "giallo")); return t; } },
      { t: "Quantità", n: true, v: (x) => prNum(x.quantita) + " " + (x.unita || "") },
      { t: "Motivo", v: (x) => (MOTIVI_SPRECO[x.motivo] || x.motivo) + (x.nota ? " · " + x.nota : "") + (x.annullato_il ? " · ANNULLATO: " + x.annullato_motivo : "") },
      { t: "Quando e chi", v: (x) => new Date(x.creato_il).toLocaleString("it-IT") + " · " + (x.operatore || "") },
      { t: "Valore perso", n: true, v: (x) => x.valore === null ? "–" : el("b", {}, euro(x.valore)) },
      { t: "Azione", az: true, v: (x) => x.annullato_il ? "" : pulsanteGC("Annulla (torna in magazzino)", async () => { const m = window.prompt("Perché annulli lo smaltimento?"); if (!m || !m.trim()) return; const { error } = await db.rpc("smaltimento_annulla", { p_id: x.id, p_motivo: m }); if (error) { avviso(error.message); return; } await caricaSmaltimenti(); }, "small sec") },
    ], r.data, { classe: (x) => x.annullato_il ? "giallo" : "" }));
  }
  $("sm-cerca").addEventListener("input", () => { clearTimeout(smTimer); smTimer = setTimeout(cercaLottiSmaltimento, 350); });

  // ── Analitiche: solo con i dati che esistono (corrispettivi e righe di fattura) ──
  let anDati = null, anTab = "vendite", anPeriodo = "90";
  const MESI_IT = ["gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic"];
  const etMese = (m) => MESI_IT[Number(m.slice(5, 7)) - 1] + " " + m.slice(2, 4);
  // Ogni scheda legge solo le sue fonti, una volta sola (tappa 2, 23/11/2026): vendite = mesi; prezzi = prezzi; acquisti = articoli; spreco = spreco + banco.
  const AN_SERVE = { vendite: ["mesi"], prezzi: ["prezzi"], acquisti: ["articoli"], spreco: ["spreco", "banco"] };
  const AN_LEGGI = {
    mesi: async () => { const r = await db.from("analitiche_mesi").select("*").order("mese", { ascending: false }).limit(48); return { error: r.error, data: (r.data || []).filter((x) => x.mese >= "2025-01").sort((x, y) => (x.mese < y.mese ? -1 : 1)) }; },
    prezzi: () => tutteLePagine(() => db.from("analitiche_prezzi").select("*").order("fornitore").order("descrizione").order("unita")),
    articoli: () => tutteLePagine(() => db.from("analitiche_articoli").select("*").order("spesa", { ascending: false }).order("fornitore").order("descrizione")),
    spreco: () => tutteLePagine(() => db.from("smaltimenti").select("*").is("annullato_il", null).order("id")),
    banco: () => tutteLePagine(() => db.from("banco_vendite_elenco").select("*").order("data").order("ricetta_id")),
  };
  let anCaricati = new Set();
  async function anAssicura() {
    const mancano = (AN_SERVE[anTab] || []).filter((k) => !anCaricati.has(k));
    const r = await Promise.all(mancano.map((k) => AN_LEGGI[k]()));
    const er = r.find((x) => x.error); if (er) { avviso("Lettura non riuscita: " + er.error.message); return false; }
    mancano.forEach((k, n) => { anDati[k] = r[n].data || []; anCaricati.add(k); }); return true;
  }
  const anMostra = async () => { if (await anAssicura()) disegnaAnalitiche(); };
  async function caricaAnalitiche() {
    avviso(""); anDati = { mesi: [], prezzi: [], articoli: [], spreco: [], banco: [] }; anCaricati = new Set();
    await anMostra();
  }
  const barra = (v, max, col) => el("div", { style: "background:var(--line);border-radius:4px;height:14px;position:relative" }, el("div", { style: "background:" + col + ";height:100%;border-radius:4px;width:" + Math.max(0, Math.min(100, (Number(v) / (max || 1)) * 100)) + "%" }));
  function disegnaAnalitiche() {
    if (!anDati) return; $("an-tab").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.t === anTab));
    const c = $("an-corpo"); c.replaceChildren();
    if (anTab === "vendite") {
      const mesi = anDati.mesi.slice(-14); const max = Math.max(...mesi.map((x) => Math.max(Number(x.venduto_netto) || 0, Number(x.merce) || 0)), 1);
      c.append(el("p", { class: "muted" }, "Vendite al netto dell'IVA (dai corrispettivi) e acquisti di merce (righe di fattura dei fornitori «merce», IVA esclusa). Il rapporto è l'incidenza della merce sulle vendite: non è ancora il food cost, che richiede costo e vendite per ricetta."));
      const t = el("table"); t.append(el("tr", {}, ["Mese", "Vendite", "Acquisti merce", "Merce / vendite"].map((h, i) => el("th", i > 0 ? { class: "n" } : {}, h))));
      mesi.reverse().forEach((x) => {
        const inc = x.venduto_netto > 0 && x.merce ? Math.round((x.merce / x.venduto_netto) * 100) : null, parz = x.giorni !== null && x.giorni < 25 && x.mese !== "2025-02";
        t.append(el("tr", {}, el("td", { style: "min-width:110px" }, etMese(x.mese), parz ? el("span", { class: "tag giallo", title: "Pochi giorni di corrispettivi: mese incompleto?" }, x.giorni + " gg") : ""), el("td", { class: "n" }, x.venduto_netto === null ? "—" : euro(x.venduto_netto)), el("td", { class: "n" }, x.merce === null ? "—" : euro(x.merce)), el("td", { class: "n" }, inc === null ? "—" : inc + "%")));
        t.append(el("tr", {}, el("td", { colspan: 4, style: "padding-top:0" }, barra(x.venduto_netto, max, "var(--accent)"), el("div", { style: "height:3px" }), barra(x.merce, max, "#c98a2b"))));
      });
      c.append(el("div", { class: "tw ced-tw" }, t), el("p", { class: "muted" }, "Barra verde: vendite · barra arancione: acquisti di merce. Un mese con pochi giorni di corrispettivi è segnato: il dato può mancare."));
    } else if (anTab === "prezzi") {
      const pz = anDati.prezzi, vv = pz.map((x) => Number(x.variazione)).sort((a, b) => a - b), med = vv.length ? vv[Math.floor(vv.length / 2)] : null, media = vv.length ? vv.reduce((s, x) => s + x, 0) / vv.length : null;
      c.append(el("p", { class: "muted" }, "Articoli dei fornitori «merce» comprati almeno due volte negli ultimi 12 mesi con la stessa unità: primo prezzo contro ultimo prezzo."));
      c.append(el("div", { class: "kpis" }, el("div", {}, el("span", {}, "Articoli confrontati"), el("b", {}, String(pz.length))), el("div", {}, el("span", {}, "Variazione mediana"), el("b", {}, med === null ? "—" : med.toFixed(1) + "%")), el("div", {}, el("span", {}, "Variazione media"), el("b", {}, media === null ? "—" : media.toFixed(1) + "%")), el("div", {}, el("span", {}, "Aumentati / calati"), el("b", {}, pz.filter((x) => x.variazione > 0).length + " / " + pz.filter((x) => x.variazione < 0).length))));
      const lista = (titolo, righe) => { c.append(el("h3", { style: "margin:1rem 0 .3rem" }, titolo)); righe.forEach((x) => { const r = el("div", { class: "inv" + (Math.abs(x.variazione) > 100 ? " giallo" : "") }); r.append(el("span", { class: "f" }, x.descrizione), el("span", { class: "a" }, (x.variazione > 0 ? "+" : "") + x.variazione + "%")); r.append(el("span", { class: "m", style: "grid-column:1/-1" }, x.fornitore + " · " + euro(x.primo) + " → " + euro(x.ultimo) + (x.unita ? " / " + x.unita : "") + " · " + x.acquisti + " acquisti dal " + data(x.dal) + (Math.abs(x.variazione) > 100 ? " · controlla: può essere un cambio di formato" : ""))); c.append(r); }); };
      lista("I rincari più forti", [...pz].filter((x) => x.variazione > 0).sort((a, b) => b.variazione - a.variazione).slice(0, 15));
      lista("I cali più forti", [...pz].filter((x) => x.variazione < 0).sort((a, b) => a.variazione - b.variazione).slice(0, 8));
    } else if (anTab === "acquisti") {
      const tot = anDati.articoli.reduce((s, x) => s + Number(x.spesa || 0), 0), perForn = new Map(); anDati.articoli.forEach((x) => perForn.set(x.fornitore, (perForn.get(x.fornitore) || 0) + Number(x.spesa || 0)));
      const forn = [...perForn.entries()].sort((a, b) => b[1] - a[1]).slice(0, 12), maxF = forn[0] ? forn[0][1] : 1;
      c.append(el("p", { class: "muted" }, "Ultimi 12 mesi, fornitori «merce»: spesa totale " + euro(tot) + " (IVA esclusa)."));
      c.append(el("h3", { style: "margin:1rem 0 .3rem" }, "Spesa per fornitore")); forn.forEach(([n, v]) => { const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, n), el("span", { class: "a" }, euro(v)), el("div", { style: "grid-column:1/-1" }, barra(v, maxF, "var(--accent)"))); c.append(r); });
      c.append(el("h3", { style: "margin:1rem 0 .3rem" }, "Gli articoli su cui spendi di più")); anDati.articoli.slice(0, 20).forEach((x) => { const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, x.descrizione), el("span", { class: "a" }, euro(x.spesa))); r.append(el("span", { class: "m", style: "grid-column:1/-1" }, x.fornitore + " · " + x.acquisti + (x.acquisti === 1 ? " acquisto" : " acquisti") + " · ultimo " + data(x.ultimo_acquisto))); c.append(r); });
      c.append(el("p", { class: "muted" }, "La spesa per categoria arriverà quando il dizionario avrà le categorie dei prodotti (oggi sono associati pochissimi articoli)."));
    } else if (anTab === "spreco") {
      const sp = anDati.spreco; const tot = sp.reduce((x, y) => x + Number(y.valore || 0), 0);
      if (!sp.length) { c.append(el("div", { class: "msg" }, el("b", {}, "Nessuno smaltimento registrato. "), "Registrali in Lotti › Smaltimenti, con il motivo: qui compariranno incidenti, valore perso, prodotto più sprecato e cause.")); return; }
      const perMotivo = new Map(), perProd = new Map(); sp.forEach((x) => { const v = Number(x.valore || 0); perMotivo.set(x.motivo, (perMotivo.get(x.motivo) || { n: 0, v: 0 })); perMotivo.get(x.motivo).n++; perMotivo.get(x.motivo).v += v; perProd.set(x.descrizione, (perProd.get(x.descrizione) || { n: 0, v: 0 })); perProd.get(x.descrizione).n++; perProd.get(x.descrizione).v += v; });
      const prodotti = [...perProd.entries()].sort((a, b) => b[1].v - a[1].v), motivi = [...perMotivo.entries()].sort((a, b) => b[1].v - a[1].v);
      c.append(el("div", { class: "kpis" }, el("div", {}, el("span", {}, "Incidenti"), el("b", {}, String(sp.length))), el("div", {}, el("span", {}, "Valore perso"), el("b", {}, euro(tot))), el("div", {}, el("span", {}, "Più sprecato"), el("b", { style: "font-size:.95rem" }, prodotti[0] ? prodotti[0][0] : "–")), el("div", {}, el("span", {}, "Causa principale"), el("b", {}, motivi[0] ? MOTIVI_SPRECO[motivi[0][0]] || motivi[0][0] : "–"))));
      c.append(el("h3", { style: "margin:1rem 0 .3rem" }, "Per causa")); motivi.forEach(([k, x]) => { const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, MOTIVI_SPRECO[k] || k), el("span", { class: "a" }, euro(x.v)), el("span", { class: "m", style: "grid-column:1/-1" }, x.n + (x.n === 1 ? " incidente" : " incidenti")), el("div", { style: "grid-column:1/-1" }, barra(x.v, motivi[0][1].v || 1, "#b5472f"))); c.append(r); });
      c.append(el("h3", { style: "margin:1rem 0 .3rem" }, "Prodotti più sprecati")); prodotti.slice(0, 12).forEach(([k, x]) => { const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, k), el("span", { class: "a" }, euro(x.v)), el("span", { class: "m", style: "grid-column:1/-1" }, x.n + (x.n === 1 ? " incidente" : " incidenti"))); c.append(r); });
    } else {
      const sel = el("select", { "aria-label": "Periodo" }); [["30", "Ultimi 30 giorni"], ["90", "Ultimi 90 giorni"], ["365", "Ultimi 12 mesi"], ["0", "Tutto"]].forEach(([v, t]) => sel.append(el("option", { value: v }, t))); sel.value = anPeriodo; sel.addEventListener("change", () => { anPeriodo = sel.value; disegnaAnalitiche(); });
      const dal = anPeriodo === "0" ? "" : new Date(Date.now() - Number(anPeriodo) * 86400000).toISOString().slice(0, 10); const righe = (anDati.banco || []).filter((x) => !dal || x.data >= dal);
      c.append(el("p", { class: "muted" }, "Venduto = mandato al banco meno quanto avanza e si butta, come lo registri tu la sera o il giorno dopo (Lotti › Vendite al banco). Non viene dai corrispettivi."), sel);
      if (!righe.length) { c.append(el("div", { class: "msg" }, el("b", {}, "Ancora nessun dato. "), "Quando mandi i prodotti al banco e la sera scrivi quanti ne hai venduti, qui compaiono la classifica, lo scarto medio e le medie giornaliera e mensile.")); return; }
      const per = new Map(); righe.forEach((x) => { const k = x.ricetta_id + "|" + x.unita; if (!per.has(k)) per.set(k, { nome: x.ricetta, unita: x.unita, categoria: x.categoria, prezzo: x.prezzo_banco, mandati: 0, venduti: 0, scarto: 0, giorni: new Set(), mesi: new Set() }); const o = per.get(k); o.mandati += Number(x.mandati); o.venduti += Number(x.venduti); o.scarto += Number(x.scarto); o.giorni.add(x.data); o.mesi.add(x.data.slice(0, 7)); });
      const lista = [...per.values()].sort((a, b) => b.venduti - a.venduti), maxV = Math.max(...lista.map((x) => x.venduti), 1);
      const totM = lista.reduce((s2, x) => s2 + x.mandati, 0), totS = lista.reduce((s2, x) => s2 + x.scarto, 0);
      c.append(el("div", { class: "kpis" }, el("div", {}, el("span", {}, "Prodotti"), el("b", {}, String(lista.length))), el("div", {}, el("span", {}, "Scarto medio"), el("b", {}, totM > 0 ? Math.round((totS / totM) * 100) + "%" : "–")), el("div", {}, el("span", {}, "Più venduto"), el("b", { style: "font-size:.95rem" }, lista[0].nome)), el("div", {}, el("span", {}, "Più scartato (%)"), el("b", { style: "font-size:.95rem" }, [...lista].filter((x) => x.mandati >= 5).sort((a, b) => b.scarto / b.mandati - a.scarto / a.mandati)[0]?.nome || "–"))));
      c.append(el("h3", { style: "margin:1rem 0 .3rem" }, "Classifica dei più venduti"));
      lista.slice(0, 40).forEach((x, i) => { const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, (i + 1) + ". " + x.nome), el("span", { class: "a" }, prNum(x.venduti) + " " + x.unita));
        r.append(el("span", { class: "m", style: "grid-column:1/-1" }, "Scarto " + Math.round((x.scarto / x.mandati) * 100) + "% (" + prNum(x.scarto) + " su " + prNum(x.mandati) + ") · media al giorno " + prNum(Math.round((x.venduti / x.giorni.size) * 10) / 10) + " · media al mese " + prNum(Math.round((x.venduti / x.mesi.size) * 10) / 10) + " · " + x.giorni.size + (x.giorni.size === 1 ? " giorno" : " giorni") + " di dati"), el("div", { style: "grid-column:1/-1" }, barra(x.venduti, maxV, "var(--accent)"))); c.append(r); });
      const cat = new Map(); lista.filter((x) => x.unita === "pz" && x.prezzo).forEach((x) => { const o = cat.get(x.categoria) || { v: 0, ric: 0 }; o.v += x.venduti; o.ric += x.venduti * Number(x.prezzo); cat.set(x.categoria, o); });
      if (cat.size) { c.append(el("h3", { style: "margin:1rem 0 .3rem" }, "Ricavo stimato per categoria")); [...cat.entries()].sort((a, b) => b[1].ric - a[1].ric).forEach(([k, o]) => { const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, k), el("span", { class: "a" }, euro(o.ric)), el("span", { class: "m", style: "grid-column:1/-1" }, prNum(o.v) + " pezzi venduti × prezzo banco")); c.append(r); }); c.append(el("p", { class: "muted" }, "Il margine per categoria arriverà quando ogni ricetta avrà il costo: servono le associazioni del dizionario e le schede degli ingredienti. Per ora è il ricavo, non il margine.")); }
    }
  }
  $("an-tab").addEventListener("click", (e) => { const b = e.target.closest("button"); if (!b) return; anTab = b.dataset.t; anMostra(); });

  // ── Dipendenti e PIN, Lavagna del magazzino, Scorte minime ──
  const UM = { massa: [["g", 1], ["kg", 1000]], volume: [["ml", 1], ["l", 1000]], pezzi: [["pz", 1]] };
  // Mostra il PIN appena creato: una volta sola, poi non si rivede più.
  function mostraPin(nome, pin) {
    const n = $("dp-nuovo");
    n.replaceChildren(el("div", { class: "msg ok" }, "PIN di " + nome + ": ", el("b", { style: "font-size:1.4rem;letter-spacing:.2em" }, pin), " — comunicalo ora al dipendente: non si rivede più (si può solo generarne uno nuovo)."));
    n.scrollIntoView({ block: "center" });
  }
  // ── HR: Anagrafica dei collaboratori ──
  // Dati: vista anagrafica_collaboratori (letti da cedolini e comunicazioni obbligatorie; a mano solo dove scritto). Dato mancante = «—».
  const CONTRATTI_HR = ["tempo indeterminato", "tempo determinato", "apprendistato professionalizzante"];
  let hrDati = [], hrCed = new Map(), hrFiltro = "forza", hrAperta = null, hrNuovoAperto = false;
  const hrData = (d) => (d ? new Date(d + "T12:00:00").toLocaleDateString("it-IT") : "");
  const hrOggi = () => { const n = new Date(); return n.getFullYear() + "-" + String(n.getMonth() + 1).padStart(2, "0") + "-" + String(n.getDate()).padStart(2, "0"); };
  const hrEt = (testo, k) => el("span", { class: "hr-et " + k }, testo);
  async function caricaDipendenti() {
    avviso("");
    const [r, c] = await Promise.all([
      db.from("anagrafica_collaboratori").select("*").order("nominativo").limit(500),
      tutteLePagine(() => db.from("cedolini_elenco").select("dipendente_id,anno,mese,tipo").order("id")),
    ]);
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    hrDati = r.data || [];
    hrCed = new Map();
    (c.data || []).forEach((x) => {
      const k = String(x.dipendente_id || ""), o = hrCed.get(k) || { n: 0, ultimo: 0 };
      o.n++; if (x.tipo !== "tredicesima") o.ultimo = Math.max(o.ultimo, Number(x.anno) * 100 + Number(x.mese)); hrCed.set(k, o);
    });
    const dl = $("hr-ruoli"); dl.replaceChildren();
    [...new Set(hrDati.map((x) => x.ruolo).filter(Boolean))].sort().forEach((v) => dl.append(el("option", { value: v })));
    disegnaAnagrafica();
  }
  function disegnaAnagrafica() {
    const forza = hrDati.filter((x) => x.attivo).length, cess = hrDati.length - forza;
    const f = $("hr-filtro"); f.replaceChildren();
    [["forza", "In forza " + forza], ["cessati", "Cessati " + cess], ["tutti", "Tutti " + hrDati.length]].forEach(([k, t]) => {
      const b = el("button", { type: "button", class: k === hrFiltro ? "on" : "", "aria-pressed": k === hrFiltro ? "true" : "false" }, t);
      b.addEventListener("click", () => { hrFiltro = k; disegnaAnagrafica(); }); f.append(b);
    });
    const q = $("hr-cerca").value.trim().toLowerCase();
    const righe = hrDati.filter((x) => (hrFiltro === "tutti" || (hrFiltro === "forza") === !!x.attivo) && (!q || String(x.nominativo).toLowerCase().includes(q)));
    const senzaPin = hrDati.filter((x) => x.attivo && !x.pin_impostato).length;
    $("hr-tot").textContent = righe.length + (righe.length === 1 ? " persona" : " persone") + (hrFiltro !== "cessati" && senzaPin ? " · " + senzaPin + (senzaPin === 1 ? " in forza senza PIN" : " in forza senza PIN") : "");
    disegnaFormNuovo();
    const l = $("dp-lista"); l.replaceChildren();
    if (!hrDati.length) { l.append(el("p", { class: "muted" }, "Nessuna persona: l'anagrafica nasce dai cedolini.")); return; }
    if (!righe.length) { l.append(el("p", { class: "muted" }, "Nessuna persona con questi filtri.")); return; }
    righe.forEach((d) => l.append(schedaPersona(d)));
  }
  // Scelta a tocco tra valori (contratto): ritorna { nodo, valore() }
  function hrScelte(valori, iniziale) {
    let v = iniziale || ""; const w = el("div", { class: "hr-scelte", role: "group" });
    const tutte = ["", ...valori, ...(v && !valori.includes(v) ? [v] : [])];
    const bs = tutte.map((x) => { const b = el("button", { type: "button", "aria-pressed": "false" }, x || "Come nei documenti");
      b.addEventListener("click", () => { v = x; bs.forEach((y, i) => { const on = tutte[i] === v; y.classList.toggle("on", on); y.setAttribute("aria-pressed", on ? "true" : "false"); }); }); return b; });
    bs.forEach((b, i) => { if (tutte[i] === v) { b.classList.add("on"); b.setAttribute("aria-pressed", "true"); } w.append(b); });
    return { nodo: w, valore: () => v };
  }
  const hrCampo = (etichetta, input) => el("div", {}, el("label", {}, etichetta), input);
  function hrControllaCf(v) { const x = v.trim().toUpperCase(); if (x && !/^[A-Z0-9]{16}$/.test(x)) return "Il codice fiscale ha 16 caratteri (lettere e numeri)."; return ""; }
  function disegnaFormNuovo() {
    const box = $("hr-form-nuovo"); box.replaceChildren();
    if (!hrNuovoAperto) return;
    const nome = el("input", { type: "text", placeholder: "Cognome e nome", autocomplete: "off", "aria-label": "Cognome e nome" });
    const cf = el("input", { type: "text", placeholder: "Facoltativo", autocomplete: "off", maxlength: "16", "aria-label": "Codice fiscale" });
    const ruolo = el("input", { type: "text", placeholder: "Facoltativo", list: "hr-ruoli", autocomplete: "off", "aria-label": "Ruolo" });
    const ass = el("input", { type: "date", "aria-label": "Data di assunzione" });
    const sc = hrScelte(CONTRATTI_HR, "");
    const salva = el("button", { type: "button" }, "Salva e genera PIN"), annulla = el("button", { type: "button", class: "sec" }, "Annulla");
    annulla.addEventListener("click", () => { hrNuovoAperto = false; disegnaFormNuovo(); });
    salva.addEventListener("click", async () => {
      const n = nome.value.trim(); if (!n) { avviso("Scrivi cognome e nome."); return; }
      const e = hrControllaCf(cf.value); if (e) { avviso(e); return; }
      salva.disabled = true;
      const c = await db.rpc("dipendente_nuovo", { p_nominativo: n, p_codice_fiscale: cf.value, p_ruolo: ruolo.value, p_contratto: sc.valore(), p_assunzione: ass.value || null });
      if (c.error) { salva.disabled = false; avviso("Non salvata: " + c.error.message); return; }
      hrNuovoAperto = false;
      const g = await db.rpc("dipendente_pin_genera", { p_id: c.data });
      await caricaDipendenti();
      if (g.error) { avviso("Persona salvata, ma il PIN non è stato creato: " + g.error.message); return; }
      mostraPin(n.toUpperCase(), g.data);
    });
    box.append(el("div", { class: "hr-card hr-form" }, el("div", { class: "hr-nome" }, "Nuovo collaboratore"),
      hrCampo("Cognome e nome", nome), hrCampo("Codice fiscale", cf), hrCampo("Ruolo", ruolo), hrCampo("Contratto", sc.nodo), hrCampo("Data di assunzione", ass),
      el("div", { class: "hr-az" }, salva, annulla)));
  }
  function schedaPersona(d) {
    const c = el("div", { class: "hr-card" + (d.attivo ? "" : " cess") });
    c.append(el("div", { class: "hr-nome" }, d.nominativo));
    const periodo = [d.assunzione ? "dal " + hrData(d.assunzione) : "", !d.attivo && d.cessazione ? "al " + hrData(d.cessazione) : ""].filter(Boolean).join(" ");
    c.append(el("div", { class: "hr-sub" }, "Ruolo: ", el("span", { class: d.ruolo ? "" : "hr-vuoto" }, d.ruolo || "—"), periodo ? " · " + periodo : ""));
    const t = el("div", { class: "hr-tags" });
    t.append(d.contratto ? hrEt(d.contratto + (d.orario ? " · " + d.orario : ""), "in") : hrEt("Contratto: da leggere", "vu"));
    t.append(hrEt(d.attivo ? "In forza" : "Cessato", d.attivo ? "ok" : "gi"));
    t.append(hrEt(d.pin_impostato ? "PIN impostato" : "Senza PIN", d.pin_impostato ? "ok" : "gi"));
    if (d.contratto_scaduto_il) t.append(hrEt("Contratto scaduto il " + hrData(d.contratto_scaduto_il) + ": da verificare", "ne"));
    if (Number(d.unilav_da_vedere) > 0) t.append(hrEt("UNILAV nuova: guarda il fascicolo", "ne"));
    c.append(t);
    const apri = (modo) => { hrAperta = hrAperta && hrAperta.id === d.id && hrAperta.modo === modo ? null : { id: d.id, modo }; disegnaAnagrafica(); };
    const az = el("div", { class: "hr-az" });
    az.append(
      pulsanteGC("Apri fascicolo", () => apri("fascicolo"), ""),
      pulsanteGC("Modifica", () => apri("modifica"), "sec"),
      pulsanteGC(d.pin_impostato ? "Nuovo PIN" : "Genera PIN", async () => {
        if (d.pin_impostato && !confirm("Generare un nuovo PIN per " + d.nominativo + "? Il vecchio non funzionerà più.")) return;
        const { data: pin, error } = await db.rpc("dipendente_pin_genera", { p_id: d.id }); if (error) { avviso(error.message); return; }
        await caricaDipendenti(); mostraPin(d.nominativo, pin);
      }, "sec"),
      d.attivo ? pulsanteGC("Cessazione", () => apri("cessa"), "sec")
        : pulsanteGC("Riattiva", async () => {
          if (!confirm("Rimettere " + d.nominativo + " tra le persone in forza?")) return;
          const { error } = await db.rpc("dipendente_riattiva", { p_id: d.id }); if (error) { avviso(error.message); return; }
          hrFiltro = "forza"; await caricaDipendenti();
        }, "sec"));
    c.append(az);
    if (hrAperta && hrAperta.id === d.id) c.append(anPannello(d, hrAperta.modo));
    return c;
  }
  // Rapporto di lavoro (0573): comunicazioni UNILAV lette dal contenuto + periodi documentati (es. tirocinio). Si aggiorna da solo quando arriva una nuova comunicazione.
  function anRapporto(d) {
    const box = el("div", { class: "hr-rapporto" }, el("h4", { style: "margin:.6rem 0 .2rem" }, "Rapporto di lavoro (comunicazioni UNILAV)"), el("p", { class: "muted" }, "Carico…"));
    db.rpc("dipendente_rapporto", { p_id: d.id }).then(({ data: ev, error }) => {
      box.replaceChildren(box.firstChild);
      if (error) { box.append(el("p", { class: "muted" }, "Non letto: " + error.message)); return; }
      if (!(ev || []).length) { box.append(el("p", { class: "muted" }, "Nessuna comunicazione UNILAV letta per questa persona.")); return; }
      const dt = (x) => (x ? hrData(String(x).slice(0, 10)) : "—"), qual = (x) => String(x || "").replace(/^[0-9.]+\s*-\s*/, "");
      const tipi = { assunzione: "Assunzione", proroga: "Proroga", trasformazione: "Trasformazione", cessazione: "Cessazione", tirocinio: "Tirocinio", "dimissioni (PEC)": "Dimissioni (PEC)" };
      let nuove = false;
      box.append(tabellaGC([
        { t: "Tipo", forte: true, v: (x) => (tipi[x.tipo] || x.tipo) + (x.nuova ? " · NUOVA" : "") },
        { t: "Dal", v: (x) => dt(x.dal) }, { t: "Al", v: (x) => (x.tipo === "cessazione" || x.tipo === "trasformazione" ? "il " + dt(x.data_evento) : dt(x.al)) },
        { t: "Contratto", v: (x) => (x.tipologia || "") + (x.orario ? " · " + x.orario : "") },
        { t: "Mansione", v: (x) => qual(x.qualifica) + (x.promotore ? " (promotore " + x.promotore + ")" : "") },
        { t: "Fonte", v: (x) => (x.fonte === "UNILAV" ? "UNILAV del " + dt(x.inviata_il) : "periodo documentato") },
      ], ev.map((x) => { if (x.nuova) nuove = true; return x; })));
      if (nuove) box.append(el("div", { class: "hr-az" }, pulsanteGC("Segna come vista", async () => { const r = await db.rpc("dipendente_unilav_visto", { p_id: d.id }); if (r.error) { avviso(r.error.message); return; } hrAperta = null; await caricaDipendenti(); }, "sec")));
      box.append(el("p", { class: "muted" }, "Questa scheda e il portale del dipendente (scheda «Il mio lavoro») mostrano lo stesso storico. Il contratto sopra segue l'ultima comunicazione arrivata."));
    });
    return box;
  }
  function anPannello(d, modo) {
    const box = el("div", { class: "hr-det hr-form" });
    const chiudi = () => { hrAperta = null; disegnaAnagrafica(); };
    const vuoto = () => el("span", { class: "hr-vuoto" }, "—");
    if (modo === "fascicolo") {
      const ced = hrCed.get(String(d.id));
      const dl = el("dl");
      const riga = (a, b) => dl.append(el("dt", {}, a), el("dd", {}, b || vuoto()));
      riga("Codice fiscale", d.codice_fiscale);
      riga("Assunzione", hrData(d.assunzione));
      if (!d.attivo) riga("Cessazione", hrData(d.cessazione));
      riga("Contratto", d.contratto ? d.contratto + (d.contratto_fonte ? " (" + d.contratto_fonte + ")" : "") : "");
      riga("Orario", d.orario);
      riga("Cedolini letti", ced ? ced.n + (ced.ultimo ? ", ultimo mensile " + String(ced.ultimo % 100).padStart(2, "0") + "/" + Math.floor(ced.ultimo / 100) : "") : "");
      box.append(dl, anRapporto(d), el("div", { class: "hr-az" },
        pulsanteGC("Cedolini e netti", () => vaiA("s12/cedolini"), ""), pulsanteGC("Documenti personali", () => { dcScelta = d.id; vaiA("s11/documenti-personali"); }, "sec"), pulsanteGC("Chiudi", chiudi, "sec")));
    } else if (modo === "modifica") {
      const ruolo = el("input", { type: "text", list: "hr-ruoli", autocomplete: "off", value: d.ruolo || "", "aria-label": "Ruolo" });
      const cf = el("input", { type: "text", autocomplete: "off", maxlength: "16", value: d.codice_fiscale || "", "aria-label": "Codice fiscale" });
      const ass = el("input", { type: "date", value: d.assunzione || "", "aria-label": "Data di assunzione" });
      const manuale = d.contratto && d.contratto_fonte && !d.contratto_fonte.startsWith("comunicazione");
      const sc = hrScelte(CONTRATTI_HR, manuale ? d.contratto : "");
      const salva = el("button", { type: "button" }, "Salva"), annulla = el("button", { type: "button", class: "sec" }, "Annulla");
      annulla.addEventListener("click", chiudi);
      salva.addEventListener("click", async () => {
        const e = hrControllaCf(cf.value); if (e) { avviso(e); return; }
        salva.disabled = true;
        const { error } = await db.rpc("dipendente_anagrafica_salva", { p_id: d.id, p_ruolo: ruolo.value, p_contratto: sc.valore(), p_assunzione: ass.value || null, p_codice_fiscale: cf.value });
        if (error) { salva.disabled = false; avviso("Non salvata: " + error.message); return; }
        hrAperta = null; await caricaDipendenti();
      });
      box.append(hrCampo("Ruolo", ruolo), hrCampo("Contratto", sc.nodo), hrCampo("Data di assunzione", ass), hrCampo("Codice fiscale", cf), el("div", { class: "hr-az" }, salva, annulla));
    } else if (modo === "cessa") {
      const giorno = el("input", { type: "date", value: hrOggi(), "aria-label": "Ultimo giorno di rapporto" });
      const conf = el("button", { type: "button" }, "Conferma cessazione"), annulla = el("button", { type: "button", class: "sec" }, "Annulla");
      annulla.addEventListener("click", chiudi);
      conf.addEventListener("click", async () => {
        if (!giorno.value) { avviso("Scrivi l'ultimo giorno di rapporto."); return; }
        conf.disabled = true;
        const { error } = await db.rpc("dipendente_cessa", { p_id: d.id, p_data: giorno.value });
        if (error) { conf.disabled = false; avviso("Non salvata: " + error.message); return; }
        hrAperta = null; await caricaDipendenti();
      });
      box.append(hrCampo("Ultimo giorno di rapporto", giorno), el("div", { class: "hr-az" }, conf, annulla));
    }
    return box;
  }
  $("hr-cerca").addEventListener("input", disegnaAnagrafica);
  $("hr-nuovo").addEventListener("click", () => { hrNuovoAperto = !hrNuovoAperto; disegnaFormNuovo(); if (hrNuovoAperto) $("hr-form-nuovo").scrollIntoView({ block: "nearest" }); });
  // ── HR: Fascicolo paghe ──
  // Un solo calcolo: tutte le viste leggono le stesse due liste (vista paghe_cedolini e vista paghe_pagamenti) con gli stessi filtri.
  const FP_VISTE = [["saldi", "Saldi dipendenti"], ["partitario", "Partitario mensile"], ["cedolini", "Cedolini"], ["pagamenti", "Pagamenti effettuati"], ["cercare", "Documenti da cercare"], ["chiarire", "Bonifici da chiarire"]];
  let fpCed = [], fpPag = [], fpVista = "saldi", fpEsclusi = false, fpLimite = 150;
  const fpYm = (x) => x.anno + "-" + String(x.mese).padStart(2, "0");
  const fpTipo = (x) => (x.tipo_cedolino === "tredicesima" ? "13ª" : x.tipo_cedolino === "quattordicesima" ? "14ª" : "mensile");
  const fpTondo = (v) => Math.round(v * 100) / 100;
  const fpSomma = (arr, k) => fpTondo(arr.reduce((t, x) => t + Number(x[k] || 0), 0));
  const fpLink = (id, testo) => el("a", { class: "btn small sec", target: "_blank", rel: "noopener", href: "https://drive.google.com/file/d/" + encodeURIComponent(id) + "/view" }, testo);
  // La persona si sceglie e si confronta per id (dipendente_id, albero delle relazioni); il nome serve solo per scriverlo. Se l'id manca (nome non ancora legato) si usa il nome come ripiego.
  const fpKey = (x) => (x.dipendente_id ? String(x.dipendente_id) : "n:" + x.dipendente);
  let fpNomi = new Map();
  const fpFiltri = () => ({ dip: $("fp-dip").value, dal: $("fp-dal").value, al: $("fp-al").value, peri: $("fp-peri").checked });
  const fpDentro = (ym, f) => (!f.dal || ym >= f.dal) && (!f.al || ym <= f.al);
  const FP_REGISTRO = "2018-01"; // i bonifici sono registrati dal 2018: prima non si può dire se un cedolino è stato pagato
  const fpNotaPrima = (box, prima) => { if (prima.length) box.append(el("p", { class: "muted" }, prima.length + (prima.length === 1 ? " cedolino prima del 2018 (" : " cedolini prima del 2018 (") + euro(fpSomma(prima, "dovuto")) + ") non hanno bonifici registrati: non entrano nel residuo. Si vedono in «Cedolini» e in «Cedolini e bonifici».")); };
  const fpCedF = (f) => fpCed.filter((x) => (!f.dip || fpKey(x) === f.dip) && (!f.peri || x.nel_perimetro !== false) && fpDentro(fpYm(x), f));
  const fpPagF = (f, quali) => fpPag.filter((x) => (!f.dip || fpKey(x) === f.dip) && (!f.peri || x.nel_perimetro !== false) && fpDentro(String(x.data).slice(0, 7), f) && (quali === "tutti" || (quali === "esclusi") === !!x.escluso));
  let fpNat = new Map(), fpDaAss = [], fpAnag = [], fpEventi = [];
  const FP_NATURE = [["stipendio", "Stipendio"], ["acconto", "Acconto"], ["saldo", "Saldo"], ["TFR", "TFR"], ["tredicesima", "Tredicesima"], ["rimborso", "Rimborso"], ["altro", "Altro"]];
  const fpNaturaEt = (x) => { const n = fpNat.get(x.partitario_id); const nat = n ? n.natura : null; const t = nat && nat !== "da confermare" ? (FP_NATURE.find((q) => q[0] === nat) || [0, nat])[1] : "Da confermare";
    if (!nat || nat === "da confermare") return el("span", { class: "hr-vuoto" }, "—");
    const e = etichettaGC(t, nat === "acconto" ? "info" : "fatto"); if (n && n.fonte) e.title = "Natura: " + n.fonte; return e; };
  // Il titolare dichiara la natura di un bonifico (acconto, saldo, TFR…): si salva sul partitario, non si inventa.
  // Ogni scheda legge solo ciò che le serve (tappa 2, 23/11/2026). Sempre: cedolini e pagamenti (due viste). A richiesta, una volta sola:
  // natura dei bonifici (schede Pagamenti e Bonifici da chiarire), bonifici da associare e persone (Bonifici da chiarire), persone e rapporto di lavoro (Partitario di una persona).
  let fpExtra = {};
  async function fpAssicura() {
    const f = fpFiltri(), serve = [];
    if (["pagamenti", "chiarire"].includes(fpVista) && !fpExtra.natura) serve.push("natura");
    if (fpVista === "chiarire" && !fpExtra.daass) serve.push("daass");
    if ((fpVista === "chiarire" || (fpVista === "partitario" && f.dip)) && !fpExtra.persone) serve.push("persone");
    if (fpVista === "partitario" && f.dip && !fpExtra.eventi) serve.push("eventi");
    await Promise.all(serve.map(async (k) => {
      if (k === "natura") { // natura di ogni bonifico (0578): dichiarata dal titolare, letta dalla causale del documento, o ricavata dall'abbinamento al cedolino
        const r = await tutteLePagine(() => db.from("partitario_pagamenti_natura").select("*").order("partitario_id")); fpNat = new Map((r.data || []).map((x) => [x.partitario_id, x])); if (!r.error) fpExtra.natura = true;
      } else if (k === "daass") {
        const r = await db.from("bonifici_dipendenti_da_associare").select("*").order("data", { ascending: false }).limit(300); fpDaAss = r.data || []; if (!r.error) fpExtra.daass = true;
      } else if (k === "persone") {
        const r = await db.from("anagrafica_collaboratori").select("id,nominativo,attivo,codice_fiscale").order("nominativo").limit(500); fpAnag = (r.data || []).map((x) => ({ id: String(x.id), nominativo: x.nominativo, cf: x.codice_fiscale })); if (!r.error) fpExtra.persone = true;
      } else if (k === "eventi") {
        const r = await tutteLePagine(() => db.from("rapporto_eventi").select("*").order("documento_id")); fpEventi = r.error ? [] : (r.data || []); if (!r.error) fpExtra.eventi = true;
      }
    }));
  }
  // Ridisegna dopo aver caricato (se serve) i dati della scheda scelta.
  const fpMostra = async () => { await fpAssicura(); disegnaFascPaghe(); };
  async function caricaFascPaghe() {
    avviso(""); fpExtra = {};
    const [a, b] = await Promise.all([
      tutteLePagine(() => db.from("paghe_cedolini").select("*").order("anno").order("mese").order("partitario_id")),
      tutteLePagine(() => db.from("paghe_pagamenti").select("*").order("data").order("partitario_id")),
    ]);
    if (a.error || b.error) { avviso("Lettura non riuscita: " + (a.error || b.error).message); return; }
    fpCed = a.data; fpPag = b.data;
    const sel = $("fp-dip"), prima = sel.value; sel.replaceChildren(el("option", { value: "" }, "Tutte le persone"));
    fpNomi = new Map(); [...fpCed, ...fpPag].forEach((x) => { if (!fpNomi.has(fpKey(x))) fpNomi.set(fpKey(x), x.dipendente); });
    [...fpNomi.entries()].sort((a, b) => (a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : 0)).forEach(([k, n]) => sel.append(el("option", { value: k }, n)));
    if (prima && [...sel.options].some((o) => o.value === prima)) sel.value = prima;
    await fpMostra();
  }
  function disegnaFascPaghe() {
    const t = $("fp-tabs"); t.replaceChildren();
    FP_VISTE.forEach(([k, nome]) => { const b = el("button", { type: "button", class: k === fpVista ? "on" : "" }, nome); b.addEventListener("click", () => { fpVista = k; fpLimite = 150; fpMostra(); }); t.append(b); });
    const f = fpFiltri(), box = $("fp-corpo"); box.replaceChildren(); $("fp-cifre").replaceChildren();
    ({ saldi: fpSaldi, partitario: fpPartitario, cedolini: fpCedolini, pagamenti: fpPagamenti, cercare: fpCercare, chiarire: fpChiarire })[fpVista](f, box);
  }
  const fpApri = (chiave, vista) => { $("fp-dip").value = chiave; fpVista = vista; fpLimite = 150; fpMostra(); window.scrollTo({ top: 0 }); };
  // tabella con «Mostra altri» quando le righe sono tante
  function fpTabella(colonne, righe, opz = {}) {
    const w = el("div", {}); const mostra = righe.slice(0, fpLimite);
    w.append(tabellaGC(colonne, mostra, opz));
    if (righe.length > mostra.length) { const b = el("button", { type: "button", class: "sec fp-b" }, "Mostra altri (" + (righe.length - mostra.length) + ")"); b.addEventListener("click", () => { fpLimite += 150; disegnaFascPaghe(); }); w.append(b); }
    return w;
  }
  // Il saldo non si scrive mai con il segno meno: «Da pagare X» se resta da dare, «Pagato in più X» se si è dato troppo, «Pareggio» se torna (titolare 23/11/2026).
  const fpTestoSaldo = (r) => (r > 0.5 ? "Da pagare " + euro(r) : r < -0.5 ? "Pagato in più " + euro(-r) : "Pareggio");
  const fpEtichettaResiduo = (r) => (r > 0.5 ? etichettaGC("Da pagare " + euro(r), "giallo") : r < -0.5 ? etichettaGC("Pagato in più " + euro(-r), "info") : etichettaGC("Pareggio", "fatto"));

  function fpSaldi(f, box) {
    const tutti = fpCedF(f), ced = tutti.filter((x) => fpYm(x) >= FP_REGISTRO), pag = fpPagF(f, "stipendi"), esc = fpPagF(f, "esclusi");
    fpNotaPrima(box, tutti.filter((x) => fpYm(x) < FP_REGISTRO));
    box.append(el("p", { class: "muted" }, "Il saldo è per persona, su tutta la posizione: cedolini (con le quote di 13ª e 14ª già dentro) meno tutti i bonifici associati dal cognome o dal riferimento bancario. Un bonifico non deve essere uguale a un cedolino: può essere un acconto di qualunque importo."));
    const chiavi = [...new Set([...ced.map(fpKey), ...pag.map(fpKey)])].sort((a, b) => ((fpNomi.get(a) || "") < (fpNomi.get(b) || "") ? -1 : 1));
    const righe = chiavi.map((k) => { const c = ced.filter((x) => fpKey(x) === k), p = pag.filter((x) => fpKey(x) === k); const dov = fpSomma(c, "dovuto"), pg = fpSomma(p, "importo");
      return { k, n: fpNomi.get(k) || "", nc: c.length, dov, pg, res: fpTondo(dov - pg), conf: p.filter((x) => x.certezza === "da confermare").length, esc: esc.filter((x) => fpKey(x) === k).length }; });
    $("fp-cifre").append(cifreGC([["Dovuto", euro(fpSomma(righe, "dov"))], ["Pagato", euro(fpSomma(righe, "pg"))], ["Saldo", fpTestoSaldo(fpSomma(righe, "res"))]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Niente nel periodo scelto.")); return; }
    box.append(fpTabella([
      { t: "Persona", forte: true, v: (x) => x.n },
      { t: "Cedolini", n: true, v: (x) => x.nc },
      { t: "Dovuto", n: true, v: (x) => euro(x.dov) },
      { t: "Pagato", n: true, v: (x) => euro(x.pg) },
      { t: "Residuo", v: (x) => fpEtichettaResiduo(x.res) },
      { t: "Da verificare", v: (x) => { const w = el("span", {}); if (x.conf) w.append(etichettaGC(x.conf + (x.conf === 1 ? " bonifico da confermare" : " bonifici da confermare"), "giallo")); if (x.esc) w.append(etichettaGC(x.esc + (x.esc === 1 ? " non stipendio escluso" : " non stipendi esclusi"), "neutro")); return w.childNodes.length ? w : "—"; } },
      { t: "Scheda", az: true, v: (x) => pulsanteGC("Partitario", () => fpApri(x.k, "partitario"), "small sec") },
    ], righe, { clic: (x) => fpApri(x.k, "partitario") }));
  }

  function fpPartitario(f, box) {
    if (!f.dip) {
      box.append(el("p", { class: "muted" }, "Scegli una persona per vedere la scheda mese per mese."));
      const chiavi = [...new Set(fpCedF(f).map(fpKey))].sort((a, b) => ((fpNomi.get(a) || "") < (fpNomi.get(b) || "") ? -1 : 1)); const w = el("div", { class: "row" });
      chiavi.forEach((k) => w.append(pulsanteGC(fpNomi.get(k) || "", () => fpApri(k, "partitario"), "sec")));
      box.append(w); return;
    }
    const tutti = fpCedF(f), ced = tutti.filter((x) => fpYm(x) >= FP_REGISTRO), pag = fpPagF(f, "stipendi"), mesi = new Map();
    fpNotaPrima(box, tutti.filter((x) => fpYm(x) < FP_REGISTRO));
    const get = (ym) => { if (!mesi.has(ym)) mesi.set(ym, { ym, c: [], p: [] }); return mesi.get(ym); };
    ced.forEach((x) => get(fpYm(x)).c.push(x)); pag.forEach((x) => get(String(x.data).slice(0, 7)).p.push(x));
    // Rapporto di lavoro (rapporto_eventi: UNILAV, dimissioni, risoluzioni): i mesi in forza senza cedolino sono «manca», quelli fuori rapporto «non in forza». Non si chiede al titolare: lo dicono i documenti.
    const persona = fpAnag.find((x) => x.id === f.dip), periodi = persona && persona.cf ? periodiRapporto(persona.cf, fpEventi, fpCed.filter((x) => fpKey(x) === f.dip).map((x) => Number(x.anno) * 12 + Number(x.mese))) : [];
    const dentroRapporto = (ym) => { const [a, m] = ym.split("-").map(Number), ini = ym + "-01", fin = ym + "-" + String(new Date(a, m, 0).getDate()).padStart(2, "0"); return periodi.some((q) => q.inizio <= fin && (!q.fine || q.fine >= ini)); };
    if (periodi.length && mesi.size) {
      const yms = [...mesi.keys()].sort(); let [ya, ma] = yms[0].split("-").map(Number); const [yz, mz] = yms[yms.length - 1].split("-").map(Number);
      while (ya * 12 + ma <= yz * 12 + mz) { const ym = ya + "-" + String(ma).padStart(2, "0"); if (dentroRapporto(ym) && cedolinoDovuto(ya, ma) && !(mesi.has(ym) && mesi.get(ym).c.length)) get(ym).manca = true; ma++; if (ma > 12) { ma = 1; ya++; } }
      mesi.forEach((m) => { if (!m.c.length && !m.manca && !dentroRapporto(m.ym)) m.fuori = true; });
    }
    if (periodi.length) box.append(el("p", { class: "muted" }, "In forza: " + periodi.map((q) => "dal " + data(q.inizio) + (q.fine ? " al " + data(q.fine) + (q.tipoFine && FINE_TIPO[q.tipoFine] ? " (" + FINE_TIPO[q.tipoFine].toLowerCase() + ")" : "") : " (in corso)")).join(" · ")));
    const ord = [...mesi.values()].sort((a, b) => (a.ym < b.ym ? -1 : 1)); let cum = 0;
    ord.forEach((m) => { m.dov = fpSomma(m.c, "dovuto"); m.pg = fpSomma(m.p, "importo"); cum = fpTondo(cum + m.dov - m.pg); m.cum = cum; });
    $("fp-cifre").append(cifreGC([["Dovuto", euro(fpSomma(ord, "dov"))], ["Pagato", euro(fpSomma(ord, "pg"))], ["Saldo", fpTestoSaldo(cum)]]));
    if (!ord.length) { box.append(el("p", { class: "muted" }, "Niente nel periodo scelto.")); return; }
    box.append(fpTabella([
      { t: "Mese", forte: true, v: (m) => nomeMese(m.ym + "-01") },
      { t: "Cedolino (dovuto)", n: true, v: (m) => (m.c.length ? euro(m.dov) : m.manca ? etichettaGC("manca", "giallo") : m.fuori ? etichettaGC("non in forza", "neutro") : "—") },
      { t: "Pagato", n: true, v: (m) => (m.p.length ? euro(m.pg) : "—") },
      { t: "Residuo da pagare", v: (m) => fpEtichettaResiduo(m.cum) },
    ], ord.slice().reverse(), { dettaglio: (m, td) => {
      td.replaceChildren(); const d = el("div", { class: "fp-dett" });
      m.c.forEach((x) => d.append(el("p", {}, "Cedolino " + fpTipo(x) + ": netto " + euro(x.netto) + (Number(x.recupero_acconto) ? " + acconto trattenuto " + euro(x.recupero_acconto) : "") + " = dovuto " + euro(x.dovuto) + " ", x.drive_id ? fpLink(x.drive_id, "Apri cedolino") : etichettaGC("PDF non trovato", "giallo"))));
      m.p.forEach((x) => d.append(el("p", {}, data(String(x.data).slice(0, 10)) + ": bonifico " + euro(x.importo) + " — " + fpEstremi(x) + " ", fpProva(x))));
      if (!m.c.length) d.append(el("p", { class: "muted" }, m.manca ? "In forza in questo mese: il cedolino è da richiedere." : m.fuori ? "Non in forza in questo mese: nessun cedolino dovuto." : "Nessun cedolino in questo mese."));
      td.append(d); } }));
  }

  function fpCedolini(f, box) {
    const ced = fpCedF(f).slice().sort((a, b) => (fpYm(a) < fpYm(b) ? 1 : fpYm(a) > fpYm(b) ? -1 : a.dipendente < b.dipendente ? -1 : 1));
    $("fp-cifre").append(cifreGC([["Cedolini", String(ced.length)], ["Dovuto", euro(fpSomma(ced, "dovuto"))]]));
    if (!ced.length) { box.append(el("p", { class: "muted" }, "Nessun cedolino nel periodo scelto.")); return; }
    box.append(fpTabella([
      { t: "Competenza", forte: true, v: (x) => nomeMese(fpYm(x) + "-01") + (fpTipo(x) === "mensile" ? "" : " · " + fpTipo(x)) },
      ...(f.dip ? [] : [{ t: "Persona", v: (x) => x.dipendente }]),
      { t: "Netto", n: true, v: (x) => euro(x.netto) },
      { t: "Acconto trattenuto", n: true, v: (x) => (Number(x.recupero_acconto) ? euro(x.recupero_acconto) : "—") },
      { t: "Dovuto", n: true, v: (x) => euro(x.dovuto) },
      { t: "Originale", az: true, v: (x) => (x.drive_id ? fpLink(x.drive_id, "Apri cedolino") : etichettaGC("PDF non trovato", "giallo")) },
    ], ced));
  }

  const fpEstremi = (x) => [x.riferimento, x.causale, x.mov_descrizione ? String(x.mov_descrizione).slice(0, 90) : null, !x.riferimento && !x.causale && !x.mov_descrizione ? x.fonti : null].filter(Boolean).join(" · ") || "—";
  function fpProva(x) {
    if (x.prova_drive_id) return fpLink(x.prova_drive_id, x.prova_tipo === "ricevuta del bonifico" ? "Apri ricevuta" : "Apri estratto");
    if (x.fonti) return etichettaGC("Fonte: " + String(x.fonti).slice(0, 60), "info");
    return etichettaGC("Prova mancante", "giallo");
  }
  async function fpScrivi(fn, args) {
    const { error } = await db.rpc(fn, args); if (error) { avviso("Non salvato: " + error.message); return; }
    await caricaFascPaghe();
  }
  function fpAzioni(x) {
    const w = el("span", {});
    if (x.certezza === "da confermare" && !x.escluso) w.append(pulsanteGC("È giusto", () => { if (confirm("Confermi che questo bonifico di " + euro(x.importo) + " è lo stipendio di " + x.dipendente + "?")) fpScrivi("pagamento_stipendio_conferma", { p_id: x.partitario_id }); }, "small"), " ");
    if (x.escluso) w.append(pulsanteGC("Rimetti negli stipendi", () => { if (confirm("Rimettere questo pagamento di " + euro(x.importo) + " tra gli stipendi di " + x.dipendente + "?")) fpScrivi("pagamento_stipendio_stato", { p_id: x.partitario_id, p_escluso: false, p_motivo: null }); }, "small sec"));
    else w.append(pulsanteGC("Non è stipendio", () => { const m = prompt("Perché non è stipendio? (per esempio: prestito, utili)", "prestito"); if (m === null) return; fpScrivi("pagamento_stipendio_stato", { p_id: x.partitario_id, p_escluso: true, p_motivo: m }); }, "small sec"));
    return w;
  }
  const fpColonnePag = (conPersona) => [
    { t: "Data", forte: true, v: (x) => data(String(x.data).slice(0, 10)) },
    ...(conPersona ? [{ t: "Persona", v: (x) => x.dipendente }] : []),
    { t: "Importo", n: true, v: (x) => euro(x.importo) },
    { t: "Estremi", v: (x) => fpEstremi(x) },
    { t: "Prova del pagamento", v: (x) => fpProva(x) },
    { t: "Natura", v: (x) => (x.escluso ? etichettaGC("Non stipendio: " + String(x.motivo_esclusione || "").slice(0, 70), "rosso") : fpNaturaEt(x)) },
    { t: "Azioni", az: true, v: (x) => fpAzioni(x) },
  ];
  function fpPagamenti(f, box) {
    const lista = fpPagF(f, fpEsclusi ? "tutti" : "stipendi").slice().sort((a, b) => (a.data < b.data ? 1 : a.data > b.data ? -1 : 0));
    const stip = lista.filter((x) => !x.escluso);
    $("fp-cifre").append(cifreGC([["Bonifici stipendio", String(stip.length)], ["Importo", euro(fpSomma(stip, "importo"))]]));
    const lab = el("label", { style: "display:flex;align-items:center;gap:8px;margin:6px 0;font-size:1rem" }), cb = el("input", { type: "checkbox", style: "width:auto;min-height:0" });
    cb.checked = fpEsclusi; cb.addEventListener("change", () => { fpEsclusi = cb.checked; fpLimite = 150; disegnaFascPaghe(); });
    lab.append(cb, "Mostra anche i non stipendi (prestiti, utili, conciliazioni)"); box.append(lab);
    if (!lista.length) { box.append(el("p", { class: "muted" }, "Nessun pagamento nel periodo scelto.")); return; }
    box.append(fpTabella(fpColonnePag(!f.dip), lista, { classe: (x) => (x.escluso ? "giallo" : "") }));
  }

  function fpCercare(f, box) {
    const senza = fpPagF(f, "stipendi").filter((x) => !x.prova_drive_id && !x.fonti).sort((a, b) => (a.data < b.data ? 1 : -1));
    const soloFonte = fpPagF(f, "stipendi").filter((x) => !x.prova_drive_id && x.fonti).length;
    const senzaPdf = fpCedF(f).filter((x) => !x.drive_id);
    $("fp-cifre").append(cifreGC([["Prove di pagamento mancanti", String(senza.length)], ["Cedolini senza PDF", String(senzaPdf.length)]]));
    if (soloFonte) box.append(el("p", { class: "muted" }, soloFonte + (soloFonte === 1 ? " pagamento ha" : " pagamenti hanno") + " una fonte scritta (per esempio il resoconto SumUp) ma non un file su Drive: non " + (soloFonte === 1 ? "è contato" : "sono contati") + " qui."));
    if (!senza.length && !senzaPdf.length) { box.append(el("p", { class: "muted" }, "Niente da cercare nel periodo scelto.")); return; }
    const righe = [...senzaPdf.map((x) => ({ p: x.dipendente, cosa: "PDF del cedolino " + fpTipo(x) + " di " + nomeMese(fpYm(x) + "-01"), dett: "Netto " + euro(x.netto), ord: fpYm(x) + "-31" })),
      ...senza.map((x) => ({ p: x.dipendente, cosa: "Prova del bonifico (ricevuta o estratto conto)", dett: data(String(x.data).slice(0, 10)) + " · " + euro(x.importo), ord: String(x.data).slice(0, 10) }))].sort((a, b) => (a.ord < b.ord ? 1 : -1));
    box.append(fpTabella([{ t: "Persona", forte: true, v: (x) => x.p }, { t: "Cosa manca", v: (x) => x.cosa }, { t: "Dettaglio", v: (x) => x.dett }], righe));
  }

  function fpChiarire(f, box) {
    const dubbi = fpPagF(f, "stipendi").filter((x) => x.certezza === "da confermare");
    const grandi = fpPagF(f, "esclusi").filter((x) => /da confermare/i.test(x.motivo_esclusione || ""));
    const lista = [...new Set([...dubbi, ...grandi])].sort((a, b) => (a.data < b.data ? 1 : a.data > b.data ? -1 : 0));
    $("fp-cifre").append(cifreGC([["Da chiarire", String(lista.length)], ["Importo", euro(fpSomma(lista, "importo"))], ["Bonifici da associare", String(fpDaAss.length)]]));
    // Bonifici in uscita che nominano una persona ma non sono nel partitario: si associano alla persona, con la natura (0578). Niente si scrive da solo.
    if (fpDaAss.length) {
      box.append(el("h3", { style: "margin:.4rem 0" }, "Bonifici a persone non ancora nel partitario"),
        el("p", { class: "muted" }, "Come si lega una fattura a un bonifico, qui si lega un bonifico a una persona: scegli la persona (il cognome è sempre nella causale). Il bonifico entra come pagamento sulla posizione della persona, senza abbinarlo a un cedolino."));
      box.append(tabellaGC([
        { t: "Data", forte: true, v: (x) => data(String(x.data).slice(0, 10)) }, { t: "Importo", n: true, v: (x) => euro(x.importo) }, { t: "Dalla banca", v: (x) => x.descrizione },
        { t: "Associa a", az: true, v: (x) => { const pers = el("select", { "aria-label": "Persona" }, ...fpAnag.map((n) => el("option", { value: n.id }, n.nominativo))); const cand = fpAnag.find((n) => String(n.nominativo).toUpperCase() === String(x.candidato || "").toUpperCase()); if (cand) pers.value = cand.id; return el("span", { style: "display:flex;gap:6px;align-items:center;flex-wrap:wrap" }, el("span", { class: "muted" }, x.n_candidati > 1 ? x.n_candidati + " persone con questo cognome" : ""), pers,
            pulsanteGC("Associa", async (b) => { b.disabled = true; const r = await db.rpc("partitario_associa_bonifico", { p_movimento: x.movimento_id, p_dipendente_id: pers.value, p_natura: null });
              if (r.error) { avviso("Non associato: " + r.error.message); b.disabled = false; return; } avviso("Bonifico associato a " + (fpNomi.get(pers.value) || pers.selectedOptions[0].textContent) + ".", true); await caricaFascPaghe(); }, "small")); } },
      ], fpDaAss));
      box.append(el("h3", { style: "margin:.8rem 0 .4rem" }, "Pagamenti da chiarire (di quale persona sono)"));
    }
    if (!lista.length) { box.append(el("p", { class: "muted" }, "Nessun bonifico da chiarire nel periodo scelto.")); return; }
    box.append(fpTabella([...fpColonnePag(!f.dip).filter((c) => c.t !== "Cedolino collegato")], lista, { classe: (x) => (x.escluso ? "giallo" : "") }));
  }
  $("fp-dip").addEventListener("change", () => { fpLimite = 150; fpMostra(); });
  $("fp-peri").addEventListener("change", () => { fpLimite = 150; disegnaFascPaghe(); });
  $("fp-dal").addEventListener("change", () => { fpLimite = 150; disegnaFascPaghe(); }); $("fp-al").addEventListener("change", () => { fpLimite = 150; disegnaFascPaghe(); });
  $("fp-azzera").addEventListener("click", () => { $("fp-dal").value = ""; $("fp-al").value = ""; $("fp-dip").value = ""; $("fp-peri").checked = false; fpLimite = 150; disegnaFascPaghe(); });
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
        { t: "Originale", az: true, v: (x) => (x.drive_id ? fpLink(x.drive_id, "Apri originale") : etichettaGC("Non su Drive", "giallo")) },
      ], lista.slice(0, dcLimite)));
      if (lista.length > dcLimite) { const b = el("button", { type: "button", class: "sec fp-b" }, "Mostra altri (" + (lista.length - dcLimite) + ")"); b.addEventListener("click", () => { dcLimite += 100; dcAperti.add(g); disegnaDocPers(); }); d.append(b); }
      box.append(d);
    });
  }
  $("dc-persona").addEventListener("change", caricaDocPersona); $("dc-cerca").addEventListener("input", disegnaDocPers);
  // ── HR: Foglio presenze ──
  // Foglio del titolare (tabella presenze, scritta con presenza_imposta) e stampe di controllo dello studio paghe (presenze_consulente_ultimo, lette dai PDF).
  const HP_VOCI = [["presente", "P"], ["assente", "A"], ["ferie", "F"], ["permesso", "Pe"], ["permesso non retribuito", "PnR"], ["malattia", "M"], ["ROL", "ROL"], ["chiuso", "Ch"], ["riposo settimanale", "Ri"], ["festività non lavorata", "Fn"], ["assenza ingiustificata", "Ai"]];
  const HP_VISTE = [["foglio", "Foglio"], ["studio", "Foglio dello studio"], ["confronto", "Confronto"], ["malattie", "Malattie del mese"], ["permessi", "Permessi del mese"], ["saldi", "Ferie e permessi"], ["invii", "Invii al consulente"], ["codici", "Codici dello studio"]];
  const HP_G = ["D", "L", "M", "M", "G", "V", "S"];
  let hpVista = "foglio", hpPers = [], hpMie = new Map(), hpStu = new Map(), hpCodici = [], hpInvii = [], hpSel = null, hpTutti = false;
  const hpIdx = (v) => HP_VOCI.findIndex((x) => x[0] === v);
  const hpMese = () => { const v = $("hp-mese").value; return /^\d{4}-\d{2}$/.test(v) ? v : hrOggi().slice(0, 7); };
  const hpGiorni = (m) => new Date(Number(m.slice(0, 4)), Number(m.slice(5, 7)), 0).getDate();
  const hpData = (m, g) => m + "-" + String(g).padStart(2, "0");
  const hpOre = (o) => (o ? String(o).replace(/,00$/, "").replace(/,(\d)0$/, ",$1") : "");
  async function caricaHrPresenze() {
    avviso("");
    if (!$("hp-mese").value) $("hp-mese").value = hrOggi().slice(0, 7);
    const m = hpMese(), da = m + "-01", a = hpData(m, hpGiorni(m));
    const [pe, mi, st, co, iv] = await Promise.all([
      db.from("anagrafica_collaboratori").select("id,nominativo,attivo,assunzione,cessazione").order("nominativo").limit(500),
      tutteLePagine(() => db.from("presenze").select("dipendente_id,data,voce,nota").gte("data", da).lte("data", a).order("data").order("id")),
      tutteLePagine(() => db.from("presenze_consulente_ultimo").select("*").gte("data", da).lte("data", a).order("data").order("dipendente_id")),
      db.from("presenze_codici").select("*").order("codice"),
      db.from("presenze_invii").select("*").order("inviato_il", { ascending: false }).limit(60),
    ]);
    const err = pe.error || mi.error || st.error || co.error || iv.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    hpMie = new Map((mi.data || []).filter((x) => x.voce).map((x) => [x.dipendente_id + "|" + x.data, x]));
    hpStu = new Map((st.data || []).map((x) => [x.dipendente_id + "|" + x.data, x]));
    hpCodici = co.data || []; hpInvii = iv.data || [];
    const conDati = new Set([...hpMie.keys(), ...hpStu.keys()].map((k) => k.split("|")[0]));
    hpPers = (pe.data || []).filter((x) => conDati.has(x.id) || ((!x.assunzione || x.assunzione <= a) && (x.attivo || !x.cessazione || x.cessazione >= da)));
    hpPers.sort((x, y) => (x.attivo === y.attivo ? (x.nominativo < y.nominativo ? -1 : 1) : x.attivo ? -1 : 1));
    disegnaHrPresenze();
  }
  function disegnaHrPresenze() {
    const t = $("hp-tabs"); t.replaceChildren();
    HP_VISTE.forEach(([k, n]) => { const b = el("button", { type: "button", class: k === hpVista ? "on" : "" }, n); b.addEventListener("click", () => { hpVista = k; hpSel = null; disegnaHrPresenze(); }); t.append(b); });
    $("hp-ed").replaceChildren(); const box = $("hp-corpo"); box.replaceChildren();
    ({ foglio: hpFoglio, studio: hpStudio, confronto: hpConfronto, malattie: hpMalattie, permessi: hpPermessi, saldi: hpSaldi, invii: hpInviiVista, codici: hpCodiciVista })[hpVista](hpMese(), box);
  }
  function hpLegenda() { const l = el("div", { class: "hp-leg" }); HP_VOCI.forEach(([v, c], i) => l.append(el("span", { class: "hp-v" + i }, c + " = " + v))); const d = el("details", { style: "margin:6px 0" }, el("summary", { style: "min-height:44px;display:flex;align-items:center;font-weight:700;cursor:pointer" }, "Che cosa significano le sigle"), l); return d; }
  function hpGriglia(m, cella, intestaPersona) {
    const n = hpGiorni(m), w = el("div", { class: "hp-gw" }), tb = el("table", { class: "hp-grid" });
    const h = el("tr", {}, el("th", { class: "hp-n" }, "Persona"));
    for (let g = 1; g <= n; g++) { const wd = new Date(Number(m.slice(0, 4)), Number(m.slice(5, 7)) - 1, g).getDay(); h.append(el("th", {}, String(g), el("br"), HP_G[wd])); }
    tb.append(el("thead", {}, h)); const body = el("tbody", {});
    hpPers.forEach((p) => { const r = el("tr", {}, el("td", { class: "hp-n" }, intestaPersona ? intestaPersona(p) : p.nominativo));
      for (let g = 1; g <= n; g++) { const wd = new Date(Number(m.slice(0, 4)), Number(m.slice(5, 7)) - 1, g).getDay(); r.append(el("td", wd === 0 ? { class: "hp-fine" } : {}, cella(p, hpData(m, g)))); }
      body.append(r); });
    tb.append(body); w.append(tb); return w;
  }
  function hpFoglio(m, box) {
    box.append(hpLegenda());
    if (!hpPers.length) { box.append(el("p", { class: "muted" }, "Nessuna persona in questo mese.")); return; }
    box.append(hpGriglia(m, (p, d) => {
      const x = hpMie.get(p.id + "|" + d), i = x ? hpIdx(x.voce) : -1;
      const b = el("button", { type: "button", class: "hp-c" + (i >= 0 ? " hp-v" + i : "") + (hpSel && hpSel.dip === p.id && hpSel.data === d ? " sel" : ""), "aria-label": p.nominativo + " " + d + (x ? " " + x.voce : " vuoto"), title: x && x.nota ? x.nota : "" }, i >= 0 ? HP_VOCI[i][1] : "");
      b.addEventListener("click", () => { hpSel = { dip: p.id, data: d, nome: p.nominativo }; disegnaHrPresenze(); hpEditor(); });
      return b; }));
    if (hpSel) hpEditor();
  }
  function hpEditor() {
    const box = $("hp-ed"); box.replaceChildren(); if (!hpSel) return;
    const x = hpMie.get(hpSel.dip + "|" + hpSel.data); let voce = x ? x.voce : "";
    const nota = el("input", { type: "text", placeholder: "Nota (facoltativa)", value: x && x.nota ? x.nota : "", "aria-label": "Nota" });
    const fino = el("input", { type: "date", value: hpSel.data, min: hpSel.data, "aria-label": "Fino al giorno" });
    const vv = el("div", { class: "hp-vv" }), bt = [];
    const agg = () => bt.forEach((b) => b.classList.toggle("on", b.dataset.v === voce));
    HP_VOCI.forEach(([v, c], i) => { const b = el("button", { type: "button", "data-v": v, class: "hp-v" + i }, c + " · " + v); b.addEventListener("click", () => { voce = v; agg(); }); bt.push(b); vv.append(b); });
    const vuota = el("button", { type: "button", "data-v": "", class: "sec" }, "Svuota la cella"); vuota.addEventListener("click", () => { voce = ""; agg(); }); bt.push(vuota); vv.append(vuota); agg();
    const salva = el("button", { type: "button" }, "Salva"), annulla = el("button", { type: "button", class: "sec" }, "Annulla");
    annulla.addEventListener("click", () => { hpSel = null; disegnaHrPresenze(); });
    salva.addEventListener("click", async () => {
      salva.disabled = true; let er;
      if (fino.value && fino.value > hpSel.data) { const r = await db.rpc("presenza_imposta_periodo", { p_dip: hpSel.dip, p_dal: hpSel.data, p_al: fino.value, p_voce: voce }); er = r.error; }
      else { const r = await db.rpc("presenza_imposta", { p_dip: hpSel.dip, p_data: hpSel.data, p_voce: voce, p_nota: nota.value }); er = r.error; }
      if (er) { salva.disabled = false; avviso("Non salvato: " + er.message); return; }
      hpSel = null; await caricaHrPresenze();
    });
    box.append(el("div", { class: "hp-ed" }, el("b", {}, hpSel.nome + " · " + hrData(hpSel.data)), vv,
      el("div", { class: "hp-forma" }, el("label", {}, "Stessa voce fino al giorno (facoltativo)"), fino, el("label", {}, "Nota"), nota),
      el("div", { class: "row", style: "margin-top:10px" }, salva, annulla)));
    box.scrollIntoView({ block: "nearest" });
  }
  // cella dello studio: codice se c'è, altrimenti le ore lavorate
  const hpSigla = (x) => (x ? (x.codice || hpOre(x.ore) || "·") : "");
  function hpStudio(m, box) {
    const conStudio = hpPers.filter((p) => [...hpStu.keys()].some((k) => k.startsWith(p.id + "|")));
    $("hp-ed").replaceChildren();
    if (!conStudio.length) { box.append(el("p", { class: "muted" }, "Per questo mese non ci sono stampe di controllo dello studio paghe.")); return; }
    box.append(el("p", { class: "muted" }, "Come scritto nelle stampe di controllo dello studio: il codice del giustificativo (per esempio FE, RL) oppure le ore lavorate. Tocca una cella per aprire il PDF originale."));
    const salvo = hpPers; hpPers = conStudio;
    box.append(hpGriglia(m, (p, d) => { const x = hpStu.get(p.id + "|" + d), b = el("button", { type: "button", class: "hp-c" + (x && x.codice ? " hp-v2" : ""), title: x ? x.riga : "" }, hpSigla(x));
      if (x && x.drive_id) b.addEventListener("click", () => window.open("https://drive.google.com/file/d/" + encodeURIComponent(x.drive_id) + "/view", "_blank", "noopener")); else b.disabled = true; return b; }));
    hpPers = salvo;
  }
  function hpConfronto(m, box) {
    const mappa = new Map(hpCodici.map((c) => [c.codice, c])), n = hpGiorni(m), righe = [], cont = { uguali: 0, diversi: 0, soloTuo: 0, soloStudio: 0, daSpiegare: 0, senzaVoce: 0 };
    hpPers.forEach((p) => { for (let g = 1; g <= n; g++) { const d = hpData(m, g), o = hpMie.get(p.id + "|" + d), s = hpStu.get(p.id + "|" + d); if (!o && !s) continue;
      const sv = s ? (s.codice ? (mappa.get(s.codice) || {}).voce || null : "presente") : null; let esito, tipo;
      if (o && !s) { esito = "Solo nel tuo foglio"; tipo = "soloTuo"; } else if (!o && s) { esito = "Solo nello studio"; tipo = "soloStudio"; }
      else if (s.codice && !sv) { const k = mappa.get(s.codice); if (k && k.certo) { esito = "Codice dello studio senza voce corrispondente (" + (k.descrizione || s.codice) + ")"; tipo = "senzaVoce"; } else { esito = "Codice dello studio non ancora spiegato"; tipo = "daSpiegare"; } } else if (sv === o.voce) { esito = "Uguale"; tipo = "uguali"; } else { esito = "Diverso"; tipo = "diversi"; }
      cont[tipo]++; if (tipo !== "uguali" && (tipo !== "soloStudio" || hpTutti)) righe.push({ p: p.nominativo, d, o: o ? o.voce : "", s: s ? [s.codice, hpOre(s.ore)].filter(Boolean).join(" ") : "", sv, esito, tipo, drive: s ? s.drive_id : null }); } });
    box.append(cifreGC([["Uguali", String(cont.uguali)], ["Diversi", String(cont.diversi)], ["Solo nel tuo foglio", String(cont.soloTuo)], ["Solo nello studio", String(cont.soloStudio)], ["Codici senza voce", String(cont.senzaVoce + cont.daSpiegare)]]));
    if (cont.daSpiegare) box.append(el("div", { class: "msg" }, "Alcuni codici dello studio non hanno ancora un significato: scrivilo nella scheda «Codici dello studio»."));
    const lab = el("label", { style: "display:flex;align-items:center;gap:8px;margin:6px 0;font-size:1rem" }), cb = el("input", { type: "checkbox", style: "width:auto;min-height:0" });
    cb.checked = hpTutti; cb.addEventListener("change", () => { hpTutti = cb.checked; disegnaHrPresenze(); }); lab.append(cb, "Mostra anche i giorni presenti solo nello studio"); box.append(lab);
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Niente da confrontare in questo mese con questi filtri.")); return; }
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.p }, { t: "Giorno", v: (x) => hrData(x.d) },
      { t: "Il tuo foglio", v: (x) => x.o || "—" }, { t: "Studio", v: (x) => x.s ? x.s + (x.sv && x.sv !== "presente" ? " (" + x.sv + ")" : "") : "—" },
      { t: "Esito", v: (x) => etichettaGC(x.esito, x.tipo === "diversi" ? "rosso" : x.tipo === "daSpiegare" ? "giallo" : "info") },
      { t: "Originale", az: true, v: (x) => (x.drive ? fpLink(x.drive, "Apri stampa") : "") },
    ], righe));
  }
  function hpMalattie(m, box) {
    const per = new Map();
    hpMie.forEach((x, k) => { if (x.voce === "malattia") { const id = k.split("|")[0]; if (!per.has(id)) per.set(id, []); per.get(id).push(x.data); } });
    const nomi = new Map(hpPers.map((p) => [p.id, p.nominativo])), righe = [...per.entries()].map(([id, g]) => ({ p: nomi.get(id) || id, n: g.length, g: g.sort() })).sort((a, b) => (a.p < b.p ? -1 : 1));
    box.append(cifreGC([["Persone con malattia", String(righe.length)], ["Giorni di malattia", String(righe.reduce((t, x) => t + x.n, 0))]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessun giorno di malattia nel foglio di questo mese.")); return; }
    box.append(tabellaGC([{ t: "Persona", forte: true, v: (x) => x.p }, { t: "Giorni", n: true, v: (x) => x.n }, { t: "Quali", v: (x) => x.g.map((d) => Number(d.slice(8))).join(", ") }], righe));
  }
  function hpRiepilogo(m) {
    const nomi = new Map(hpPers.map((p) => [p.id, p.nominativo])), per = new Map();
    hpMie.forEach((x, k) => { if (!x.voce || x.voce === "presente") return; const id = k.split("|")[0]; if (!per.has(id)) per.set(id, new Map()); const mm = per.get(id); if (!mm.has(x.voce)) mm.set(x.voce, []); mm.get(x.voce).push(Number(x.data.slice(8))); });
    if (!per.size) return "";
    const righe = ["Presenze " + nomeMese(m + "-01") + " - Ceraldi Group", ""];
    [...per.entries()].sort((a, b) => ((nomi.get(a[0]) || "") < (nomi.get(b[0]) || "") ? -1 : 1)).forEach(([id, mm]) => { righe.push(nomi.get(id) || id); mm.forEach((g, v) => righe.push("  " + v + ": " + g.sort((a, b) => a - b).join(", "))); });
    return righe.join("\n");
  }
  // Permessi del mese (0583): il sistema propone 6 ore a settimana per persona (si può cambiare per persona); il foglio non si segna inviato se mancano.
  const hpNum = (x) => (x === null || x === undefined ? "—" : String(Math.round(Number(x) * 100) / 100).replace(".", ","));
  const hpNumIn = (v) => Number(String(v).replace(",", "."));
  async function hpPermessi(m, box) {
    if (m < "2026-11") { box.append(el("p", { class: "muted" }, "I permessi del mese si registrano da novembre 2026. Per i mesi prima valgono i cedolini.")); return; }
    box.append(el("p", { class: "muted" }, "Carico i permessi…"));
    const pr = await db.rpc("permessi_proponi", { p_mese: m + "-01" });
    if (pr.error) { box.replaceChildren(); avviso("Proposta non riuscita: " + pr.error.message); return; }
    const { data: righe, error } = await db.from("permessi_mensili_elenco").select("*").eq("mese", m + "-01").order("nominativo");
    box.replaceChildren(); if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    const daConf = (righe || []).filter((x) => x.ore_confermate === null || x.ore_confermate === undefined).length;
    box.append(el("p", { class: "muted" }, "Ogni mese il sistema propone per ogni persona 6 ore a settimana di permesso (puoi cambiarle per persona). Il foglio di " + nomeMese(m + "-01") + " non si segna inviato finché tutti i permessi non sono confermati."));
    box.append(cifreGC([["Persone", String((righe || []).length)], ["Da confermare", String(daConf)]]));
    if (daConf) box.append(pulsanteGC("Conferma tutti come proposti", async (b) => { b.disabled = true; const r = await db.rpc("permessi_conferma_mese", { p_mese: m + "-01" }); if (r.error) { avviso("Non confermato: " + r.error.message); b.disabled = false; return; } avviso("Permessi confermati.", true); disegnaHrPresenze(); }));
    const num = (v, step) => { const i = el("input", { type: "number", step: step || "0.5", min: "0", style: "width:90px" }); i.value = v; return i; };
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.nominativo },
      { t: "Ore a settimana", az: true, v: (x) => { const i = num(x.ore_settimana); return el("span", { style: "display:flex;gap:6px;align-items:center" }, i, pulsanteGC("Salva", async (b) => { b.disabled = true; const r = await db.rpc("permessi_regola_imposta", { p_dipendente: x.dipendente_id, p_ore_settimana: hpNumIn(i.value) }); if (r.error) { avviso("Non salvato: " + r.error.message); b.disabled = false; return; } avviso("Ore a settimana salvate.", true); disegnaHrPresenze(); }, "small sec")); } },
      { t: "Ore del mese", az: true, v: (x) => { const i = num(x.ore_confermate ?? x.ore_proposte); return el("span", { style: "display:flex;gap:6px;align-items:center" }, i, pulsanteGC("Conferma", async (b) => { b.disabled = true; const r = await db.rpc("permessi_imposta", { p_dipendente: x.dipendente_id, p_mese: m + "-01", p_ore: hpNumIn(i.value) }); if (r.error) { avviso("Non confermato: " + r.error.message); b.disabled = false; return; } avviso("Permessi confermati.", true); disegnaHrPresenze(); }, "small")); } },
      { t: "Stato", v: (x) => etichettaGC(x.ore_confermate === null || x.ore_confermate === undefined ? "Da confermare" : "Confermato (" + hpNum(x.ore_confermate) + " h)", x.ore_confermate === null || x.ore_confermate === undefined ? "giallo" : "fatto") },
    ], righe || []));
  }
  // Ferie e permessi: saldo dell'ultimo cedolino (riquadro «Ratei») meno quello che si registra dopo. Il cedolino successivo riparte da zero.
  async function hpSaldi(m, box) {
    box.append(el("p", { class: "muted" }, "Carico i saldi…"));
    const { data: righe, error } = await db.from("ferie_permessi_saldi").select("*").order("nominativo");
    box.replaceChildren(); if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    box.append(el("p", { class: "muted" }, "Ferie (giorni) e permessi (ore) si leggono solo dal cedolino. Dopo l'ultimo cedolino si tolgono le ferie segnate nel foglio presenze e i permessi confermati. Quando arriva il cedolino nuovo, il conteggio riparte da quello."));
    const ora = (saldo, tolti) => (saldo === null || saldo === undefined ? "—" : hpNum(Number(saldo) - Number(tolti || 0)));
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.nominativo },
      { t: "Ultimo cedolino", v: (x) => (x.anno ? nomeMese(x.anno + "-" + String(x.mese).padStart(2, "0") + "-01") : "nessuno") },
      { t: "Ferie nel cedolino (gg)", n: true, v: (x) => hpNum(x.ferie_saldo_gg) },
      { t: "Ferie godute dopo", n: true, v: (x) => (x.ferie_saldo_gg === null || x.ferie_saldo_gg === undefined ? "—" : hpNum(x.ferie_godute_dopo)) },
      { t: "Ferie ora (gg)", n: true, forte: true, v: (x) => ora(x.ferie_saldo_gg, x.ferie_godute_dopo) },
      { t: "Permessi nel cedolino (ore)", n: true, v: (x) => hpNum(x.permessi_saldo_ore) },
      { t: "Permessi confermati dopo", n: true, v: (x) => (x.permessi_saldo_ore === null || x.permessi_saldo_ore === undefined ? "—" : hpNum(x.permessi_confermati_dopo)) },
      { t: "Permessi ora (ore)", n: true, forte: true, v: (x) => ora(x.permessi_saldo_ore, x.permessi_confermati_dopo) },
    ], righe || []));
    if ((righe || []).some((x) => x.ferie_saldo_gg === null || x.ferie_saldo_gg === undefined)) box.append(el("p", { class: "muted" }, "«—» = il cedolino non ha il riquadro dei ratei (per esempio i soci o chi è appena entrato)."));
  }
  function hpInviiVista(m, box) {
    const testo = el("textarea", { "aria-label": "Riepilogo da inviare" }); testo.value = hpRiepilogo(m);
    const canale = el("select", { "aria-label": "Come lo mandi" }, ...["email", "WhatsApp", "di persona", "altro"].map((c) => el("option", { value: c }, c)));
    const copia = el("button", { type: "button", class: "sec" }, "Copia il riepilogo"), segna = el("button", { type: "button" }, "Segna come inviato");
    copia.addEventListener("click", async () => { try { await navigator.clipboard.writeText(testo.value); avviso(""); copia.textContent = "Copiato"; } catch { testo.select(); avviso("Copia non riuscita: seleziona il testo e copialo a mano."); } });
    segna.addEventListener("click", async () => {
      if (!confirm("Segnare il foglio di " + nomeMese(m + "-01") + " come inviato al consulente?")) return;
      const r = await db.rpc("presenze_invio_registra", { p_mese: m + "-01", p_canale: canale.value, p_nota: null }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrPresenze();
    });
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, "Riepilogo di " + nomeMese(m + "-01")), el("p", { class: "muted" }, testo.value ? "Solo le voci diverse da «presente»: ferie, malattie, permessi… Il sistema non spedisce nulla: copia il testo e mandalo, poi segna l'invio." : "Il foglio di questo mese non ha ancora voci: niente da inviare."),
      testo, el("label", {}, "Come lo mandi"), canale, el("div", { class: "row", style: "margin-top:10px" }, copia, segna)));
    box.append(el("h2", {}, "Invii già fatti"));
    if (!hpInvii.length) { box.append(el("p", { class: "muted" }, "Nessun invio registrato.")); return; }
    box.append(tabellaGC([{ t: "Mese", forte: true, v: (x) => nomeMese(String(x.mese).slice(0, 7) + "-01") }, { t: "Inviato il", v: (x) => new Date(x.inviato_il).toLocaleString("it-IT", { day: "2-digit", month: "2-digit", year: "numeric", hour: "2-digit", minute: "2-digit" }) }, { t: "Come", v: (x) => x.canale || "—" }], hpInvii));
  }
  function hpCodiciVista(m, box) {
    box.append(el("p", { class: "muted" }, "I codici che lo studio paghe scrive nelle stampe di controllo. Il significato è la legenda stampata in fondo ai cedolini dello studio; il Confronto lo usa. Se un codice non ha ancora un significato, scegli tu la voce e tocca «Conferma»."));
    box.append(tabellaGC([
      { t: "Codice", forte: true, v: (c) => c.codice },
      { t: "Scritto nei cedolini", v: (c) => c.descrizione || "—" },
      { t: "Voce del foglio", v: (c) => { const sel = el("select", { "aria-label": "Voce per il codice " + c.codice }, el("option", { value: "" }, c.certo ? "Nessuna voce corrispondente" : "Non so"), ...HP_VOCI.map(([v]) => el("option", { value: v }, v))); sel.value = c.voce || ""; sel.dataset.codice = c.codice; return sel; } },
      { t: "Stato", v: (c) => (c.certo ? etichettaGC("Dai cedolini", "fatto") : c.voce ? etichettaGC("Probabile", "giallo") : etichettaGC("Da spiegare", "giallo")) },
      { t: "Azione", az: true, v: (c) => pulsanteGC("Conferma", async (b) => { const sel = b.closest("tr").querySelector("select"); if (!sel.value && !c.certo) { avviso("Scegli prima che cosa significa il codice " + c.codice + "."); return; } const r = await db.rpc("presenza_codice_imposta", { p_codice: c.codice, p_voce: sel.value, p_certo: true }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrPresenze(); }, "small sec") },
    ], hpCodici));
  }
  $("hp-mese").addEventListener("change", () => { hpSel = null; caricaHrPresenze(); });
  const hpSposta = (d) => { const [a, mm] = hpMese().split("-").map(Number), n = new Date(a, mm - 1 + d, 1); $("hp-mese").value = n.getFullYear() + "-" + String(n.getMonth() + 1).padStart(2, "0"); hpSel = null; caricaHrPresenze(); };
  $("hp-prec").addEventListener("click", () => hpSposta(-1)); $("hp-succ").addEventListener("click", () => hpSposta(1));

  // ── HR: Turni ──
  // Turni decisi dal titolare (tabelle turni_tipi e turni): una cella per persona e giorno, con l'eventuale sostituzione.
  const HT_VISTE = [["settimana", "Settimana"], ["tipi", "Turni configurati"]];
  let htVista = "settimana", htPers = [], htTipi = [], htTurni = new Map(), htPres = new Map(), htSel = null;
  const htIso = (d) => d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
  const htLunedi = (iso) => { const d = new Date(iso + "T12:00:00"); d.setDate(d.getDate() - ((d.getDay() + 6) % 7)); return htIso(d); };
  const htPiu = (iso, n) => { const d = new Date(iso + "T12:00:00"); d.setDate(d.getDate() + n); return htIso(d); };
  const htOra = (o) => (o ? String(o).slice(0, 5) : "");
  async function caricaHrTurni() {
    avviso("");
    if (!$("ht-sett").value) $("ht-sett").value = htLunedi(hrOggi());
    const l = htLunedi($("ht-sett").value), f = htPiu(l, 6); $("ht-sett").value = l;
    const [pe, ti, tu, pr] = await Promise.all([
      db.from("anagrafica_collaboratori").select("id,nominativo,attivo").order("nominativo").limit(500),
      db.from("turni_tipi").select("*").order("inizio", { nullsFirst: false }).order("nome"),
      tutteLePagine(() => db.from("turni").select("*").gte("data", l).lte("data", f).order("data").order("id")),
      tutteLePagine(() => db.from("presenze").select("dipendente_id,data,voce").gte("data", l).lte("data", f).order("data").order("id")),
    ]);
    const err = pe.error || ti.error || tu.error || pr.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    const conTurno = new Set((tu.data || []).map((x) => x.dipendente_id));
    htPers = (pe.data || []).filter((x) => x.attivo || conTurno.has(x.id)); htTipi = ti.data || [];
    htTurni = new Map((tu.data || []).map((x) => [x.dipendente_id + "|" + x.data, x]));
    htPres = new Map((pr.data || []).filter((x) => x.voce && x.voce !== "presente").map((x) => [x.dipendente_id + "|" + x.data, x.voce]));
    disegnaHrTurni();
  }
  function disegnaHrTurni() {
    const t = $("ht-tabs"); t.replaceChildren();
    HT_VISTE.forEach(([k, n]) => { const b = el("button", { type: "button", class: k === htVista ? "on" : "" }, n); b.addEventListener("click", () => { htVista = k; htSel = null; disegnaHrTurni(); }); t.append(b); });
    $("ht-ed").replaceChildren(); const box = $("ht-corpo"); box.replaceChildren();
    if (htVista === "tipi") htTipiVista(box); else htSettimana(box);
  }
  const htNome = (id) => { const x = htPers.find((p) => p.id === id); return x ? x.nominativo : ""; };
  function htSettimana(box) {
    const l = $("ht-sett").value, giorni = Array.from({ length: 7 }, (_, i) => htPiu(l, i));
    const tipi = new Map(htTipi.map((x) => [x.id, x]));
    // «Genera settimana»
    const da = el("input", { type: "date", value: htPiu(l, -7), "aria-label": "Copia i turni dalla settimana che inizia il" }), gen = el("button", { type: "button" }, "Genera settimana");
    gen.addEventListener("click", async () => {
      const dal = htLunedi(da.value || htPiu(l, -7)); gen.disabled = true;
      const an = await db.rpc("turni_genera_settimana", { p_da: dal, p_a: l, p_anteprima: true }); gen.disabled = false;
      if (an.error) { avviso("Non riuscito: " + an.error.message); return; }
      if (!an.data) { avviso("Nella settimana del " + hrData(dal) + " non c'è nessun turno da copiare (o i giorni sono già compilati)."); return; }
      if (!confirm("Copio " + an.data + " turni dalla settimana del " + hrData(dal) + " in quella del " + hrData(l) + "? I giorni già compilati non cambiano.")) return;
      const r = await db.rpc("turni_genera_settimana", { p_da: dal, p_a: l, p_anteprima: false }); if (r.error) { avviso("Non riuscito: " + r.error.message); return; }
      await caricaHrTurni();
    });
    box.append(el("div", { class: "hp-barra" }, el("div", {}, el("label", {}, "Copia i turni dalla settimana del"), da), gen));
    if (!htTipi.filter((x) => x.attivo).length) box.append(el("div", { class: "msg" }, "Non c'è ancora nessun turno configurato: vai in «Turni configurati» e creane uno (per esempio Mattina 06:00-14:00)."));
    if (!htPers.length) { box.append(el("p", { class: "muted" }, "Nessuna persona in forza.")); return; }
    const w = el("div", { class: "hp-gw" }), tb = el("table", { class: "hp-grid" }), h = el("tr", {}, el("th", { class: "hp-n" }, "Persona"));
    giorni.forEach((g, i) => h.append(el("th", { style: "min-width:96px" }, ["Lun", "Mar", "Mer", "Gio", "Ven", "Sab", "Dom"][i], el("br"), hrData(g).slice(0, 5))));
    tb.append(el("thead", {}, h)); const body = el("tbody", {});
    htPers.forEach((p) => { const r = el("tr", {}, el("td", { class: "hp-n" }, p.nominativo));
      giorni.forEach((g) => { const x = htTurni.get(p.id + "|" + g), ti = x && x.tipo_id ? tipi.get(x.tipo_id) : null, ass = htPres.get(p.id + "|" + g);
        const b = el("button", { type: "button", class: "hp-c" + (ti ? " hp-v3" : "") + (htSel && htSel.dip === p.id && htSel.data === g ? " sel" : ""), style: "font-size:.85rem;line-height:1.15", "aria-label": p.nominativo + " " + g },
          ti ? ti.nome : "", ti && ti.inizio ? el("br") : null, ti && ti.inizio ? htOra(ti.inizio) + "-" + htOra(ti.fine) : null, x && x.sostituisce_id ? el("br") : null, x && x.sostituisce_id ? "per " + htNome(x.sostituisce_id).split(" ")[0] : null, ass ? el("br") : null, ass ? "(" + ass + ")" : null);
        b.addEventListener("click", () => { htSel = { dip: p.id, data: g, nome: p.nominativo }; disegnaHrTurni(); htEditor(); }); r.append(el("td", {}, b)); });
      body.append(r); });
    tb.append(body); w.append(tb); box.append(w);
    if (htSel) htEditor();
  }
  function htEditor() {
    const box = $("ht-ed"); box.replaceChildren(); if (!htSel) return;
    const x = htTurni.get(htSel.dip + "|" + htSel.data); let tipo = x && x.tipo_id ? x.tipo_id : "";
    const sost = el("select", { "aria-label": "Sostituisce" }, el("option", { value: "" }, "Nessuno"), ...htPers.filter((p) => p.id !== htSel.dip).map((p) => el("option", { value: p.id }, p.nominativo))); sost.value = x && x.sostituisce_id ? x.sostituisce_id : "";
    const vv = el("div", { class: "hp-vv" }), bt = [], agg = () => bt.forEach((b) => b.classList.toggle("on", b.dataset.v === tipo));
    htTipi.filter((t) => t.attivo || t.id === tipo).forEach((t) => { const b = el("button", { type: "button", "data-v": t.id }, t.nome + (t.inizio ? " " + htOra(t.inizio) + "-" + htOra(t.fine) : "")); b.addEventListener("click", () => { tipo = t.id; agg(); }); bt.push(b); vv.append(b); });
    const nessuno = el("button", { type: "button", "data-v": "", class: "sec" }, "Nessun turno"); nessuno.addEventListener("click", () => { tipo = ""; agg(); }); bt.push(nessuno); vv.append(nessuno); agg();
    const salva = el("button", { type: "button" }, "Salva"), annulla = el("button", { type: "button", class: "sec" }, "Annulla");
    annulla.addEventListener("click", () => { htSel = null; disegnaHrTurni(); });
    salva.addEventListener("click", async () => {
      salva.disabled = true; const r = await db.rpc("turno_imposta", { p_dip: htSel.dip, p_data: htSel.data, p_tipo: tipo || null, p_sostituisce: tipo ? (sost.value || null) : null, p_nota: null });
      if (r.error) { salva.disabled = false; avviso("Non salvato: " + r.error.message); return; } htSel = null; await caricaHrTurni();
    });
    box.append(el("div", { class: "hp-ed" }, el("b", {}, htSel.nome + " · " + hrData(htSel.data)), vv, el("div", { class: "hp-forma" }, el("label", {}, "Sostituisce (facoltativo)"), sost), el("div", { class: "row", style: "margin-top:10px" }, salva, annulla)));
    box.scrollIntoView({ block: "nearest" });
  }
  function htTipiVista(box) {
    const nome = el("input", { type: "text", placeholder: "Per esempio Mattina", autocomplete: "off", "aria-label": "Nome del turno" }), ini = el("input", { type: "time", "aria-label": "Inizio" }), fin = el("input", { type: "time", "aria-label": "Fine" });
    const nuovo = el("button", { type: "button" }, "Aggiungi turno");
    nuovo.addEventListener("click", async () => { const r = await db.rpc("turno_tipo_salva", { p_id: null, p_nome: nome.value, p_inizio: ini.value || null, p_fine: fin.value || null, p_attivo: true }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrTurni(); });
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, "Nuovo turno"), el("label", {}, "Nome"), nome, el("div", { class: "hp-barra" }, el("div", {}, el("label", {}, "Inizio"), ini), el("div", {}, el("label", {}, "Fine"), fin)), el("div", { class: "row", style: "margin-top:8px" }, nuovo)));
    if (!htTipi.length) { box.append(el("p", { class: "muted" }, "Nessun turno ancora: scrivi il primo qui sopra.")); return; }
    box.append(tabellaGC([
      { t: "Turno", forte: true, v: (t) => t.nome }, { t: "Orario", v: (t) => (t.inizio ? htOra(t.inizio) + " - " + htOra(t.fine) : "—") },
      { t: "Stato", v: (t) => etichettaGC(t.attivo ? "In uso" : "Non in uso", t.attivo ? "fatto" : "giallo") },
      { t: "Azione", az: true, v: (t) => pulsanteGC(t.attivo ? "Metti non in uso" : "Rimetti in uso", async () => { const r = await db.rpc("turno_tipo_salva", { p_id: t.id, p_nome: t.nome, p_inizio: t.inizio, p_fine: t.fine, p_attivo: !t.attivo }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrTurni(); }, "small sec") },
    ], htTipi));
  }
  $("ht-sett").addEventListener("change", () => { htSel = null; caricaHrTurni(); });
  const htSposta = (n) => { $("ht-sett").value = htPiu(htLunedi($("ht-sett").value || hrOggi()), n); htSel = null; caricaHrTurni(); };
  $("ht-prec").addEventListener("click", () => htSposta(-7)); $("ht-succ").addEventListener("click", () => htSposta(7));
  // ── HR: Ferie e permessi ──
  const HF_TIPI = ["ferie", "permesso", "permesso non retribuito", "ROL", "malattia"];
  const HF_VISTE = [["calendario", "Calendario"], ["richieste", "Richieste"], ["nuova", "Nuova richiesta"], ["anno", "Riepilogo anno"]];
  let hfVista = "calendario", hfPers = [], hfRich = [], hfPres = new Map(), hfSoloAttesa = true, hfAnno = null;
  const hfMese = () => { const v = $("hf-mese").value; return /^\d{4}-\d{2}$/.test(v) ? v : hrOggi().slice(0, 7); };
  const hfGiorniTra = (dal, al) => Math.round((new Date(al + "T12:00:00") - new Date(dal + "T12:00:00")) / 86400000) + 1;
  async function caricaHrFerie() {
    avviso("");
    if (!$("hf-mese").value) $("hf-mese").value = hrOggi().slice(0, 7);
    const m = hfMese(), da = m + "-01", a = hpData(m, hpGiorni(m));
    const [pe, ri, pr] = await Promise.all([
      db.from("anagrafica_collaboratori").select("id,nominativo,attivo").order("nominativo").limit(500),
      db.from("richieste_assenza").select("*").order("creata_il", { ascending: false }).limit(400),
      tutteLePagine(() => db.from("presenze").select("dipendente_id,data,voce").gte("data", da).lte("data", a).order("data").order("id")),
    ]);
    const err = pe.error || ri.error || pr.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    hfPers = (pe.data || []).filter((x) => x.attivo); hfRich = ri.data || [];
    hfPres = new Map((pr.data || []).filter((x) => x.voce && x.voce !== "presente").map((x) => [x.dipendente_id + "|" + x.data, x.voce]));
    disegnaHrFerie();
  }
  function disegnaHrFerie() {
    const t = $("hf-tabs"); t.replaceChildren();
    HF_VISTE.forEach(([k, n]) => { const attesa = k === "richieste" ? hfRich.filter((x) => x.stato === "in attesa").length : 0; const b = el("button", { type: "button", class: k === hfVista ? "on" : "" }, n + (attesa ? " (" + attesa + ")" : "")); b.addEventListener("click", () => { hfVista = k; disegnaHrFerie(); }); t.append(b); });
    $("hf-barra").hidden = hfVista !== "calendario";
    const box = $("hf-corpo"); box.replaceChildren();
    ({ calendario: hfCalendario, richieste: hfRichieste, nuova: hfNuova, anno: hfAnnoVista })[hfVista](box);
  }
  const hfNome = (id) => { const x = hfPers.find((p) => p.id === id) || {}; return x.nominativo || "—"; };
  function hfCalendario(box) {
    const m = hfMese(), n = hpGiorni(m);
    const attesa = hfRich.filter((x) => x.stato === "in attesa");
    box.append(hpLegenda(), el("p", { class: "muted" }, "Il «?» è una richiesta ancora da approvare."));
    if (!hfPers.length) { box.append(el("p", { class: "muted" }, "Nessuna persona in forza.")); return; }
    const salvo = hpPers; hpPers = hfPers;
    box.append(hpGriglia(m, (p, d) => {
      const v = hfPres.get(p.id + "|" + d), i = v ? hpIdx(v) : -1, inAttesa = attesa.find((x) => x.dipendente_id === p.id && x.dal <= d && x.al >= d);
      const b = el("button", { type: "button", class: "hp-c" + (i >= 0 ? " hp-v" + i : ""), style: inAttesa && i < 0 ? "border:2px dashed var(--warn)" : "", disabled: "" }, i >= 0 ? HP_VOCI[i][1] : inAttesa ? "?" : "");
      b.title = inAttesa ? "richiesta in attesa: " + inAttesa.tipo : v || ""; return b; }));
    hpPers = salvo;
  }
  function hfRichieste(box) {
    const lab = el("label", { style: "display:flex;align-items:center;gap:8px;margin:6px 0;font-size:1rem" }), cb = el("input", { type: "checkbox", style: "width:auto;min-height:0" });
    cb.checked = hfSoloAttesa; cb.addEventListener("change", () => { hfSoloAttesa = cb.checked; disegnaHrFerie(); }); lab.append(cb, "Solo le richieste in attesa"); box.append(lab);
    const lista = hfRich.filter((x) => !hfSoloAttesa || x.stato === "in attesa");
    if (!lista.length) { box.append(el("p", { class: "muted" }, hfSoloAttesa ? "Nessuna richiesta in attesa." : "Nessuna richiesta.")); return; }
    const scrivi = async (fn, args) => { const r = await db.rpc(fn, args); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrFerie(); };
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => hfNome(x.dipendente_id) },
      { t: "Tipo", v: (x) => x.tipo + (x.ore ? " · " + x.ore + " h" : "") },
      { t: "Periodo", v: (x) => (x.dal === x.al ? hrData(x.dal) : hrData(x.dal) + " - " + hrData(x.al)) + " (" + hfGiorniTra(x.dal, x.al) + (hfGiorniTra(x.dal, x.al) === 1 ? " giorno)" : " giorni)") },
      { t: "Motivo", v: (x) => x.motivo || "—" },
      { t: "Stato", v: (x) => etichettaGC(x.stato, x.stato === "approvata" ? "fatto" : x.stato === "in attesa" ? "giallo" : "neutro") },
      { t: "Azioni", az: true, v: (x) => { const w = el("span", {}); if (x.stato !== "in attesa") return x.nota_decisione ? el("span", { class: "muted" }, x.nota_decisione) : w;
        w.append(pulsanteGC("Approva", () => { if (confirm("Approvi " + x.tipo + " di " + hfNome(x.dipendente_id) + " dal " + hrData(x.dal) + " al " + hrData(x.al) + "? I giorni si scrivono anche nel Foglio presenze.")) scrivi("richiesta_assenza_decidi", { p_id: x.id, p_approva: true, p_nota: null }); }, "small"), " ",
          pulsanteGC("Rifiuta", () => { const n = prompt("Perché la rifiuti? (facoltativo)", ""); if (n === null) return; scrivi("richiesta_assenza_decidi", { p_id: x.id, p_approva: false, p_nota: n }); }, "small sec"), " ",
          pulsanteGC("Annulla", () => { if (confirm("Annullare questa richiesta?")) scrivi("richiesta_assenza_annulla", { p_id: x.id }); }, "small sec")); return w; } },
    ], lista));
  }
  function hfNuova(box) {
    let tipo = "ferie";
    const pers = el("select", { "aria-label": "Persona" }, el("option", { value: "" }, "Scegli una persona"), ...hfPers.map((p) => el("option", { value: p.id }, p.nominativo)));
    const dal = el("input", { type: "date", value: hrOggi(), "aria-label": "Dal" }), al = el("input", { type: "date", value: hrOggi(), "aria-label": "Al" });
    const ore = el("input", { type: "text", inputmode: "decimal", placeholder: "Per esempio 2,5", autocomplete: "off", "aria-label": "Ore" }), motivo = el("input", { type: "text", placeholder: "Facoltativo", autocomplete: "off", "aria-label": "Motivo" });
    const appr = el("input", { type: "checkbox", style: "width:auto;min-height:0" }), giorni = el("p", { class: "muted" });
    const oreBox = el("div", {}, el("label", {}, "Ore (facoltativo, per i permessi)"), ore);
    const vv = el("div", { class: "hp-vv" }), bt = [];
    const agg = () => { bt.forEach((b) => b.classList.toggle("on", b.dataset.v === tipo)); oreBox.hidden = !(tipo === "permesso" || tipo === "permesso non retribuito" || tipo === "ROL"); };
    const calc = () => { giorni.textContent = dal.value && al.value && al.value >= dal.value ? "Giorni: " + hfGiorniTra(dal.value, al.value) : "Controlla le date."; };
    HF_TIPI.forEach((t) => { const b = el("button", { type: "button", "data-v": t, class: "hp-v" + hpIdx(t) }, t); b.addEventListener("click", () => { tipo = t; agg(); }); bt.push(b); vv.append(b); });
    dal.addEventListener("change", () => { if (al.value < dal.value) al.value = dal.value; calc(); }); al.addEventListener("change", calc); agg(); calc();
    const salva = el("button", { type: "button" }, "Salva la richiesta");
    salva.addEventListener("click", async () => {
      if (!pers.value) { avviso("Scegli la persona."); return; } if (!dal.value || !al.value || al.value < dal.value) { avviso("Controlla le date."); return; }
      const h = ore.value.trim() ? Number(ore.value.replace(",", ".")) : null; if (h !== null && !(h > 0 && h <= 24)) { avviso("Le ore non sono valide."); return; }
      if (appr.checked && !confirm("La richiesta si approva subito e i giorni si scrivono nel Foglio presenze. Continuo?")) return;
      salva.disabled = true; const r = await db.rpc("richiesta_assenza_crea", { p_dip: pers.value, p_tipo: tipo, p_dal: dal.value, p_al: al.value, p_ore: h, p_motivo: motivo.value, p_approva: appr.checked });
      if (r.error) { salva.disabled = false; avviso("Non salvata: " + r.error.message); return; } hfVista = "richieste"; hfSoloAttesa = !appr.checked; await caricaHrFerie();
    });
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, "Nuova richiesta"), el("label", {}, "Persona"), pers, el("label", {}, "Che cosa"), vv,
      el("div", { class: "hp-barra" }, el("div", {}, el("label", {}, "Dal"), dal), el("div", {}, el("label", {}, "Al"), al)), giorni, oreBox, el("label", {}, "Motivo"), motivo,
      el("label", { style: "display:flex;align-items:center;gap:8px;margin-top:10px" }, appr, "Già approvata: scrivila subito nel Foglio presenze"), el("div", { class: "row", style: "margin-top:10px" }, salva)));
  }
  async function hfAnnoVista(box) {
    const anno = hfAnno || Number(hrOggi().slice(0, 4)); hfAnno = anno;
    const inp = el("input", { type: "text", inputmode: "numeric", value: String(anno), maxlength: "4", "aria-label": "Anno", style: "max-width:120px" });
    inp.addEventListener("change", () => { const v = Number(inp.value); if (v >= 2000 && v <= 2100) { hfAnno = v; disegnaHrFerie(); } });
    box.append(el("div", { class: "hp-barra" }, el("div", { style: "flex:0 0 140px" }, el("label", {}, "Anno"), inp)));
    const voci = ["ferie", "malattia", "assente", "chiuso", "permesso", "permesso non retribuito", "ROL", "assenza ingiustificata"];
    const q = await tutteLePagine(() => db.from("presenze").select("dipendente_id,data,voce").gte("data", anno + "-01-01").lte("data", anno + "-12-31").in("voce", voci).order("data").order("id"));
    if (q.error) { avviso("Lettura non riuscita: " + q.error.message); return; }
    const per = new Map(); q.data.forEach((x) => { if (!per.has(x.dipendente_id)) per.set(x.dipendente_id, {}); const o = per.get(x.dipendente_id); o[x.voce] = (o[x.voce] || 0) + 1; });
    const righe = [...per.entries()].map(([id, o]) => ({ nome: hfNome(id), o })).sort((a, b) => (a.nome < b.nome ? -1 : 1));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nel Foglio presenze del " + anno + " non ci sono ancora ferie, malattie o permessi.")); return; }
    box.append(tabellaGC([{ t: "Persona", forte: true, v: (x) => x.nome }, ...voci.map((v) => ({ t: v === "permesso non retribuito" ? "Perm. non retr." : v === "assenza ingiustificata" ? "Ass. ingiust." : v, n: true, v: (x) => x.o[v] || "—" }))], righe));
  }
  $("hf-mese").addEventListener("change", caricaHrFerie);
  const hfSposta = (d) => { const [a, mm] = hfMese().split("-").map(Number), n = new Date(a, mm - 1 + d, 1); $("hf-mese").value = n.getFullYear() + "-" + String(n.getMonth() + 1).padStart(2, "0"); caricaHrFerie(); };
  $("hf-prec").addEventListener("click", () => hfSposta(-1)); $("hf-succ").addEventListener("click", () => hfSposta(1));

  // ── HR: Timbrature ──
  const HB_VISTE = [["giorno", "Timbrature del giorno"], ["mese", "Ore del mese"], ["nuova", "Nuova timbratura"], ["sedi", "Sedi"]];
  let hbVista = "giorno", hbPers = [], hbSedi = [], hbTimb = [], hbSedeMod = null;
  const hbGiorno = () => { const v = $("hb-giorno").value; return /^\d{4}-\d{2}-\d{2}$/.test(v) ? v : hrOggi(); };
  const hbOraTxt = (iso) => new Date(iso).toLocaleTimeString("it-IT", { hour: "2-digit", minute: "2-digit" });
  const hbFmt = (min) => Math.floor(min / 60) + " h " + String(min % 60).padStart(2, "0") + " min";
  function hbCalcola(ev) {
    let tot = 0, aperto = null, inc = 0;
    ev.forEach((e) => { const t = new Date(e.momento).getTime(); if (e.tipo === "entrata") { if (aperto !== null) inc++; aperto = t; } else if (aperto !== null) { tot += t - aperto; aperto = null; } else inc++; });
    if (aperto !== null) inc++; return { min: Math.round(tot / 60000), inc };
  }
  async function caricaHrTimb() {
    avviso("");
    if (!$("hb-giorno").value) $("hb-giorno").value = hrOggi();
    const g = hbGiorno(), m = g.slice(0, 7);
    const da = hbVista === "mese" ? new Date(m + "-01T00:00:00") : new Date(g + "T00:00:00"), a = hbVista === "mese" ? new Date(Number(m.slice(0, 4)), Number(m.slice(5, 7)), 1) : new Date(da.getTime() + 86400000);
    const [pe, se, ti] = await Promise.all([
      db.from("anagrafica_collaboratori").select("id,nominativo,attivo").order("nominativo").limit(500),
      db.from("sedi").select("*").order("nome"),
      tutteLePagine(() => db.from("timbrature").select("*").eq("annullata", false).gte("momento", da.toISOString()).lt("momento", a.toISOString()).order("momento").order("id")),
    ]);
    const err = pe.error || se.error || ti.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    hbPers = pe.data || []; hbSedi = se.data || []; hbTimb = ti.data || [];
    disegnaHrTimb();
  }
  function disegnaHrTimb() {
    const t = $("hb-tabs"); t.replaceChildren();
    HB_VISTE.forEach(([k, n]) => { const b = el("button", { type: "button", class: k === hbVista ? "on" : "" }, n); b.addEventListener("click", () => { const rico = (k === "mese") !== (hbVista === "mese"); hbVista = k; if (rico) caricaHrTimb(); else disegnaHrTimb(); }); t.append(b); });
    const box = $("hb-corpo"); box.replaceChildren();
    ({ giorno: hbGiornoVista, mese: hbMeseVista, nuova: hbNuova, sedi: hbSediVista })[hbVista](box);
  }
  const hbNome = (id) => { const x = hbPers.find((p) => p.id === id) || {}; return x.nominativo || "—"; };
  function hbGruppi() { const per = new Map(); hbTimb.forEach((x) => { if (!per.has(x.dipendente_id)) per.set(x.dipendente_id, []); per.get(x.dipendente_id).push(x); }); return per; }
  function hbGiornoVista(box) {
    const per = hbGruppi(), righe = [...per.entries()].map(([id, ev]) => ({ id, nome: hbNome(id), ev, ...hbCalcola(ev) })).sort((a, b) => (a.nome < b.nome ? -1 : 1));
    box.append(cifreGC([["Persone che hanno timbrato", String(righe.length)], ["Fuori raggio", String(hbTimb.filter((x) => x.fuori_raggio).length)]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessuna timbratura in questo giorno.")); return; }
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.nome },
      { t: "Timbrature", v: (x) => x.ev.map((e) => hbOraTxt(e.momento) + (e.tipo === "entrata" ? " ▶" : " ■")).join("  ") },
      { t: "Ore", v: (x) => hbFmt(x.min) },
      { t: "Esito", v: (x) => { const w = el("span", {}); if (x.inc) w.append(etichettaGC("Incompleta", "giallo")); if (x.ev.some((e) => e.fuori_raggio)) w.append(etichettaGC("Fuori raggio", "rosso")); return w.childNodes.length ? w : etichettaGC("A posto", "fatto"); } },
    ], righe, { dettaglio: (x, td) => {
      td.replaceChildren(); const d = el("div", { class: "fp-dett" });
      x.ev.forEach((e) => { const sede = hbSedi.find((s) => s.id === e.sede_id);
        d.append(el("p", {}, hbOraTxt(e.momento) + " · " + e.tipo + (sede ? " · " + sede.nome : "") + (e.distanza_m !== null && e.distanza_m !== undefined ? " · a " + e.distanza_m + " m" : "") + " · " + e.fonte + (e.nota ? " · " + e.nota : "") + " ", e.fuori_raggio ? etichettaGC("Fuori raggio", "rosso") : null, " ",
          pulsanteGC("Annulla", async () => { const n = prompt("Perché annulli questa timbratura?", ""); if (n === null) return; const r = await db.rpc("timbratura_annulla", { p_id: e.id, p_nota: n }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrTimb(); }, "small sec"))); });
      td.append(d); } }));
  }
  function hbMeseVista(box) {
    const m = hbGiorno().slice(0, 7), per = new Map();
    hbTimb.forEach((x) => { const id = x.dipendente_id, g = new Date(x.momento); const k = g.getFullYear() + "-" + String(g.getMonth() + 1).padStart(2, "0") + "-" + String(g.getDate()).padStart(2, "0"); if (!per.has(id)) per.set(id, new Map()); const gg = per.get(id); if (!gg.has(k)) gg.set(k, []); gg.get(k).push(x); });
    const righe = [...per.entries()].map(([id, gg]) => { let min = 0, inc = 0; gg.forEach((ev) => { const c = hbCalcola(ev); min += c.min; inc += c.inc; }); return { nome: hbNome(id), giorni: gg.size, min, inc }; }).sort((a, b) => (a.nome < b.nome ? -1 : 1));
    box.append(el("h2", {}, "Ore di " + nomeMese(m + "-01")), cifreGC([["Ore totali", hbFmt(righe.reduce((t, x) => t + x.min, 0))], ["Persone", String(righe.length)]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessuna timbratura in questo mese.")); return; }
    box.append(tabellaGC([{ t: "Persona", forte: true, v: (x) => x.nome }, { t: "Giorni", n: true, v: (x) => x.giorni }, { t: "Ore", n: true, v: (x) => hbFmt(x.min) }, { t: "Da controllare", v: (x) => (x.inc ? etichettaGC(x.inc + " incomplete", "giallo") : "—") }], righe));
  }
  function hbPosizione(lat, lon, stato) {
    const b = el("button", { type: "button", class: "sec" }, "Usa la mia posizione");
    b.addEventListener("click", () => { if (!navigator.geolocation) { avviso("Questo telefono non dà la posizione."); return; } stato.textContent = "Cerco la posizione…";
      navigator.geolocation.getCurrentPosition((p) => { lat.value = p.coords.latitude.toFixed(6); lon.value = p.coords.longitude.toFixed(6); stato.textContent = "Posizione presa (precisione circa " + Math.round(p.coords.accuracy) + " m)."; }, () => { stato.textContent = "Posizione non disponibile: scrivi le coordinate a mano."; }, { enableHighAccuracy: true, timeout: 15000 }); });
    return b;
  }
  const hbNum = (v) => (String(v).trim() ? Number(String(v).replace(",", ".")) : null);
  function hbNuova(box) {
    let tipo = "entrata";
    const pers = el("select", { "aria-label": "Persona" }, el("option", { value: "" }, "Scegli una persona"), ...hbPers.filter((p) => p.attivo).map((p) => el("option", { value: p.id }, p.nominativo)));
    const adesso = new Date(); const ora = adesso.getFullYear() + "-" + String(adesso.getMonth() + 1).padStart(2, "0") + "-" + String(adesso.getDate()).padStart(2, "0") + "T" + String(adesso.getHours()).padStart(2, "0") + ":" + String(adesso.getMinutes()).padStart(2, "0");
    const quando = el("input", { type: "datetime-local", value: ora, "aria-label": "Quando" }), nota = el("input", { type: "text", placeholder: "Per esempio: ha dimenticato di timbrare", autocomplete: "off", "aria-label": "Nota" });
    const sede = el("select", { "aria-label": "Sede" }, el("option", { value: "" }, "Nessuna sede"), ...hbSedi.filter((x) => x.attiva).map((x) => el("option", { value: x.id }, x.nome)));
    const lat = el("input", { type: "text", inputmode: "decimal", placeholder: "Latitudine", "aria-label": "Latitudine" }), lon = el("input", { type: "text", inputmode: "decimal", placeholder: "Longitudine", "aria-label": "Longitudine" }), st = el("p", { class: "muted" });
    const vv = el("div", { class: "hp-vv" }), bt = [], agg = () => bt.forEach((b) => b.classList.toggle("on", b.dataset.v === tipo));
    ["entrata", "uscita"].forEach((t) => { const b = el("button", { type: "button", "data-v": t }, t); b.addEventListener("click", () => { tipo = t; agg(); }); bt.push(b); vv.append(b); }); agg();
    const salva = el("button", { type: "button" }, "Salva la timbratura");
    salva.addEventListener("click", async () => {
      if (!pers.value) { avviso("Scegli la persona."); return; } if (!quando.value) { avviso("Scegli giorno e ora."); return; }
      salva.disabled = true; const r = await db.rpc("timbratura_registra", { p_dip: pers.value, p_momento: new Date(quando.value).toISOString(), p_tipo: tipo, p_nota: nota.value, p_sede: sede.value || null, p_lat: hbNum(lat.value), p_lon: hbNum(lon.value) });
      if (r.error) { salva.disabled = false; avviso("Non salvata: " + r.error.message); return; } $("hb-giorno").value = quando.value.slice(0, 10); hbVista = "giorno"; await caricaHrTimb();
    });
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, "Nuova timbratura (correzione del titolare)"), el("label", {}, "Persona"), pers, el("label", {}, "Che cosa"), vv, el("label", {}, "Giorno e ora"), quando,
      el("label", {}, "Sede (facoltativa)"), sede, el("label", {}, "Posizione (facoltativa: serve per la distanza dalla sede)"), el("div", { class: "hp-barra" }, el("div", {}, lat), el("div", {}, lon)), hbPosizione(lat, lon, st), st, el("label", {}, "Nota"), nota, el("div", { class: "row", style: "margin-top:10px" }, salva)));
  }
  function hbSediVista(box) {
    const m = hbSedeMod, nome = el("input", { type: "text", value: m ? m.nome : "", placeholder: "Per esempio Laboratorio", autocomplete: "off", "aria-label": "Nome della sede" }),
      lat = el("input", { type: "text", inputmode: "decimal", value: m && m.lat !== null ? String(m.lat) : "", placeholder: "Latitudine", "aria-label": "Latitudine" }), lon = el("input", { type: "text", inputmode: "decimal", value: m && m.lon !== null ? String(m.lon) : "", placeholder: "Longitudine", "aria-label": "Longitudine" }),
      raggio = el("input", { type: "text", inputmode: "numeric", value: m && m.raggio_m ? String(m.raggio_m) : "", placeholder: "Metri, per esempio 100", "aria-label": "Raggio ammesso in metri" }), st = el("p", { class: "muted" });
    const salva = el("button", { type: "button" }, m ? "Salva le modifiche" : "Aggiungi la sede");
    salva.addEventListener("click", async () => {
      const r = hbNum(raggio.value); if (r !== null && !(r >= 10 && r <= 5000)) { avviso("Il raggio va da 10 a 5000 metri."); return; }
      const x = await db.rpc("sede_salva", { p_id: m ? m.id : null, p_nome: nome.value, p_lat: hbNum(lat.value), p_lon: hbNum(lon.value), p_raggio: r, p_attiva: m ? m.attiva : true });
      if (x.error) { avviso("Non salvata: " + x.error.message); return; } hbSedeMod = null; await caricaHrTimb();
    });
    const form = el("div", { class: "hp-forma card" }, el("b", {}, m ? "Modifica la sede" : "Nuova sede"), el("label", {}, "Nome"), nome, el("div", { class: "hp-barra" }, el("div", {}, el("label", {}, "Latitudine"), lat), el("div", {}, el("label", {}, "Longitudine"), lon)), hbPosizione(lat, lon, st), st,
      el("label", {}, "Raggio ammesso (metri)"), raggio, el("div", { class: "row", style: "margin-top:10px" }, salva));
    if (m) { const an = el("button", { type: "button", class: "sec" }, "Lascia stare"); an.addEventListener("click", () => { hbSedeMod = null; disegnaHrTimb(); }); form.lastChild.append(an); }
    box.append(form);
    if (!hbSedi.length) { box.append(el("p", { class: "muted" }, "Nessuna sede: scrivi la prima. Stai nel posto di lavoro e tocca «Usa la mia posizione».")); return; }
    box.append(tabellaGC([
      { t: "Sede", forte: true, v: (x) => x.nome }, { t: "Posizione", v: (x) => (x.lat !== null && x.lon !== null ? x.lat + ", " + x.lon : "—") }, { t: "Raggio", n: true, v: (x) => (x.raggio_m ? x.raggio_m + " m" : "—") },
      { t: "Stato", v: (x) => etichettaGC(x.attiva ? "In uso" : "Non in uso", x.attiva ? "fatto" : "giallo") },
      { t: "Azioni", az: true, v: (x) => { const w = el("span", {}); w.append(pulsanteGC("Modifica", () => { hbSedeMod = x; disegnaHrTimb(); }, "small"), " ", pulsanteGC(x.attiva ? "Metti non in uso" : "Rimetti in uso", async () => { const r = await db.rpc("sede_salva", { p_id: x.id, p_nome: x.nome, p_lat: x.lat, p_lon: x.lon, p_raggio: x.raggio_m, p_attiva: !x.attiva }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrTimb(); }, "small sec")); return w; } },
    ], hbSedi));
  }
  $("hb-giorno").addEventListener("change", caricaHrTimb);
  const hbSposta = (n) => { const d = new Date(hbGiorno() + "T12:00:00"); d.setDate(d.getDate() + n); $("hb-giorno").value = d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0"); caricaHrTimb(); };
  $("hb-prec").addEventListener("click", () => hbSposta(-1)); $("hb-succ").addEventListener("click", () => hbSposta(1));

  // ── HR: Missioni ──
  let hmPers = [], hmLista = [], hmSoloAperte = true, hmMod = null;
  async function caricaHrMiss() {
    avviso("");
    const [pe, mi] = await Promise.all([db.from("anagrafica_collaboratori").select("id,nominativo,attivo").order("nominativo").limit(500), db.from("missioni").select("*").order("dal", { ascending: false }).order("id", { ascending: false }).limit(500)]);
    const err = pe.error || mi.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    hmPers = pe.data || []; hmLista = mi.data || []; disegnaHrMiss();
  }
  const hmNome = (id) => { const x = hmPers.find((p) => p.id === id) || {}; return x.nominativo || "—"; };
  function disegnaHrMiss() {
    const box = $("hm-corpo"); box.replaceChildren(); const m = hmMod;
    const pers = el("select", { "aria-label": "Persona" }, el("option", { value: "" }, "Scegli una persona"), ...hmPers.filter((p) => p.attivo || (m && m.dipendente_id === p.id)).map((p) => el("option", { value: p.id }, p.nominativo))); pers.value = m ? m.dipendente_id : "";
    const dove = el("input", { type: "text", value: m ? m.destinazione : "", placeholder: "Per esempio Roma, fiera", autocomplete: "off", "aria-label": "Dove" }), motivo = el("input", { type: "text", value: m && m.motivo ? m.motivo : "", placeholder: "Facoltativo", autocomplete: "off", "aria-label": "Motivo" });
    const dal = el("input", { type: "date", value: m ? m.dal : hrOggi(), "aria-label": "Dal" }), al = el("input", { type: "date", value: m ? m.al : hrOggi(), "aria-label": "Al" });
    const spese = el("input", { type: "text", inputmode: "decimal", value: m && m.spese !== null ? String(m.spese).replace(".", ",") : "", placeholder: "Euro, facoltativo", autocomplete: "off", "aria-label": "Spese" }), nota = el("input", { type: "text", value: m && m.nota ? m.nota : "", placeholder: "Facoltativa", autocomplete: "off", "aria-label": "Nota" });
    dal.addEventListener("change", () => { if (al.value < dal.value) al.value = dal.value; });
    const salva = el("button", { type: "button" }, m ? "Salva le modifiche" : "Salva la missione");
    salva.addEventListener("click", async () => {
      if (!pers.value) { avviso("Scegli la persona."); return; } if (!dove.value.trim()) { avviso("Scrivi dove va."); return; } if (!dal.value || !al.value || al.value < dal.value) { avviso("Controlla le date."); return; }
      const sp = spese.value.trim() ? Number(spese.value.replace(",", ".")) : null; if (sp !== null && !(sp >= 0)) { avviso("Le spese non sono valide."); return; }
      salva.disabled = true; const r = await db.rpc("missione_salva", { p_id: m ? m.id : null, p_dip: pers.value, p_dal: dal.value, p_al: al.value, p_destinazione: dove.value, p_motivo: motivo.value, p_spese: sp, p_nota: nota.value });
      if (r.error) { salva.disabled = false; avviso("Non salvata: " + r.error.message); return; } hmMod = null; await caricaHrMiss();
    });
    const riga = el("div", { class: "row", style: "margin-top:10px" }, salva); if (m) { const an = el("button", { type: "button", class: "sec" }, "Lascia stare"); an.addEventListener("click", () => { hmMod = null; disegnaHrMiss(); }); riga.append(an); }
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, m ? "Modifica la missione" : "Nuova missione"), el("label", {}, "Persona"), pers, el("label", {}, "Dove"), dove,
      el("div", { class: "hp-barra" }, el("div", {}, el("label", {}, "Dal"), dal), el("div", {}, el("label", {}, "Al"), al)), el("label", {}, "Motivo"), motivo, el("label", {}, "Spese (euro)"), spese, el("label", {}, "Nota"), nota, riga));
    const lab = el("label", { style: "display:flex;align-items:center;gap:8px;margin:6px 0;font-size:1rem" }), cb = el("input", { type: "checkbox", style: "width:auto;min-height:0" });
    cb.checked = hmSoloAperte; cb.addEventListener("change", () => { hmSoloAperte = cb.checked; disegnaHrMiss(); }); lab.append(cb, "Solo le missioni programmate"); box.append(lab);
    const lista = hmLista.filter((x) => !hmSoloAperte || x.stato === "programmata");
    if (!lista.length) { box.append(el("p", { class: "muted" }, hmSoloAperte ? "Nessuna missione programmata." : "Nessuna missione.")); return; }
    const stato = async (x, s) => { const r = await db.rpc("missione_stato", { p_id: x.id, p_stato: s }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrMiss(); };
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => hmNome(x.dipendente_id) }, { t: "Dove", v: (x) => x.destinazione }, { t: "Periodo", v: (x) => (x.dal === x.al ? hrData(x.dal) : hrData(x.dal) + " - " + hrData(x.al)) },
      { t: "Motivo", v: (x) => x.motivo || "—" }, { t: "Spese", n: true, v: (x) => (x.spese !== null && x.spese !== undefined ? euro(x.spese) : "—") },
      { t: "Stato", v: (x) => etichettaGC(x.stato, x.stato === "conclusa" ? "fatto" : x.stato === "programmata" ? "info" : "neutro") },
      { t: "Azioni", az: true, v: (x) => { const w = el("span", {}); w.append(pulsanteGC("Modifica", () => { hmMod = x; disegnaHrMiss(); window.scrollTo({ top: 0 }); }, "small sec"));
        if (x.stato === "programmata") w.append(" ", pulsanteGC("Conclusa", () => stato(x, "conclusa"), "small"), " ", pulsanteGC("Annulla", () => { if (confirm("Annullare questa missione?")) stato(x, "annullata"); }, "small sec")); return w; } },
    ], lista));
  }
  // ── HR: 13ª e 14ª, TFR, Calcola F24 ──
  // Dati letti dai cedolini dello studio (tabella cedolini_voci, migrazione 0371): importi stampati, mai calcolati a mano.
  let cvRighe = null, cvNomi = new Map();
  async function cvCarica() {
    if (cvRighe) return true;
    const q = await tutteLePagine(() => db.from("cedolini_voci_elenco").select("*").order("anno").order("mese").order("nominativo").order("cedolino_id"));
    if (q.error) { avviso("Lettura non riuscita: " + q.error.message); return false; }
    // la persona si legge per id (dipendente_id): il nome si scrive dall'Anagrafica, non dal testo del cedolino (che in 125 casi manca)
    const an = await db.from("anagrafica_collaboratori").select("id,nominativo").limit(500), nomiAn = new Map((an.data || []).map((x) => [String(x.id), x.nominativo]));
    cvRighe = q.data; cvRighe.forEach((x) => { x.chiave = x.dipendente_id ? String(x.dipendente_id) : "n:" + (x.nominativo || ""); x.persona = nomiAn.get(String(x.dipendente_id)) || x.nominativo || "—"; });
    cvNomi = new Map(cvRighe.map((x) => [x.chiave, x.persona])); return true;
  }
  const cvNome = (k) => cvNomi.get(k) || "—", cvPerNome = (a, b) => (cvNome(a) < cvNome(b) ? -1 : cvNome(a) > cvNome(b) ? 1 : 0);
  const cvImp = (v) => (v === null || v === undefined ? "—" : euro(v));
  const cvMese = (r) => String(r.mese).padStart(2, "0") + "/" + r.anno;
  const cvApri = (r) => (r.drive_id ? fpLink(r.drive_id, "Apri cedolino") : "");
  // 13ª e 14ª
  async function caricaHrMens() {
    avviso(""); if (!(await cvCarica())) return;
    const anni = [...new Set(cvRighe.map((x) => x.anno))].sort((a, b) => b - a), sa = $("mn-anno"), pa = sa.value;
    sa.replaceChildren(...anni.map((a) => el("option", { value: String(a) }, String(a)))); if (pa && anni.map(String).includes(pa)) sa.value = pa;
    const sp = $("mn-persona"), pp = sp.value; sp.replaceChildren(el("option", { value: "" }, "Tutte le persone"), ...[...new Set(cvRighe.map((x) => x.chiave))].sort(cvPerNome).map((k) => el("option", { value: k }, cvNome(k)))); sp.value = pp;
    disegnaHrMens();
  }
  function disegnaHrMens() {
    const anno = Number($("mn-anno").value), pers = $("mn-persona").value, box = $("mn-corpo"); box.replaceChildren(); $("mn-cifre").replaceChildren();
    const righe = cvRighe.filter((x) => x.anno === anno && (!pers || x.chiave === pers));
    const per = new Map(); righe.forEach((x) => { if (!per.has(x.chiave)) per.set(x.chiave, []); per.get(x.chiave).push(x); });
    const lista = [...per.entries()].map(([k, r]) => ({ n: cvNome(k), r, t13: r.reduce((t, x) => t + Number(x.rateo_13 || 0), 0), t14: r.reduce((t, x) => t + Number(x.rateo_14 || 0), 0), ced13: r.filter((x) => x.tipo === "tredicesima") })).filter((x) => x.t13 || x.t14 || x.ced13.length).sort((a, b) => (a.n < b.n ? -1 : 1));
    $("mn-cifre").append(cifreGC([["13ª nel " + anno, euro(lista.reduce((t, x) => t + x.t13, 0))], ["14ª nel " + anno, euro(lista.reduce((t, x) => t + x.t14, 0))]]));
    if (!lista.length) { box.append(el("p", { class: "muted" }, "Nei cedolini del " + anno + " non ci sono voci di 13ª o 14ª.")); return; }
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.n },
      { t: "13ª", n: true, v: (x) => (x.t13 ? euro(x.t13) : "—") },
      { t: "14ª", n: true, v: (x) => (x.t14 ? euro(x.t14) : "—") },
      { t: "Mesi con la voce", v: (x) => x.r.filter((m) => m.rateo_13 || m.rateo_14).map((m) => String(m.mese).padStart(2, "0")).join(", ") || "—" },
    ], lista, { dettaglio: (x, td) => { td.replaceChildren(); const d = el("div", { class: "fp-dett" });
      x.r.filter((m) => m.rateo_13 || m.rateo_14 || m.tipo === "tredicesima").forEach((m) => d.append(el("p", {}, cvMese(m) + (m.tipo === "tredicesima" ? " · cedolino di tredicesima: netto " + cvImp(m.netto) : ": 13ª " + cvImp(m.rateo_13) + " · 14ª " + cvImp(m.rateo_14)) + " ", cvApri(m))));
      td.append(d); } }));
  }
  $("mn-anno").addEventListener("change", disegnaHrMens); $("mn-persona").addEventListener("change", disegnaHrMens);

  // TFR
  const TF_VISTE = [["situazione", "Situazione"], ["acconti", "Acconti già dati"], ["simulazione", "Simulazione"]];
  let tfVista = "situazione", tfPers = "", tfCed = "";
  const tfMaturato = (r) => Number(r.tfr_fondo || 0) + Number(r.tfr_rivalutazione || 0) - Number(r.tfr_imp_rival || 0) + Number(r.tfr_quota_anno || 0) - Number(r.tfr_anticipi || 0);
  async function caricaHrTfr() { avviso(""); if (!(await cvCarica())) return; disegnaHrTfr(); }
  function disegnaHrTfr() {
    const t = $("tf-tabs"); t.replaceChildren();
    TF_VISTE.forEach(([k, n]) => { const b = el("button", { type: "button", class: k === tfVista ? "on" : "" }, n); b.addEventListener("click", () => { tfVista = k; disegnaHrTfr(); }); t.append(b); });
    const box = $("tf-corpo"); box.replaceChildren();
    ({ situazione: tfSituazione, acconti: tfAcconti, simulazione: tfSimulazione })[tfVista](box);
  }
  const tfPerPersona = () => { const per = new Map(); cvRighe.forEach((x) => { if (!per.has(x.chiave)) per.set(x.chiave, []); per.get(x.chiave).push(x); }); return per; };
  function tfSituazione(box) {
    const righe = [...tfPerPersona().entries()].map(([k, r]) => { const n = cvNome(k); const ok = r.filter((x) => x.tfr_fondo !== null); const u = ok.length ? ok[ok.length - 1] : null, g = r.filter((x) => x.tfr_grezzo).pop(); return { n, u, g, ultimo: r[r.length - 1] }; }).filter((x) => x.u || x.g).sort((a, b) => (a.n < b.n ? -1 : 1));
    box.append(cifreGC([["Persone con il TFR letto", String(righe.filter((x) => x.u).length)], ["Maturato stimato (somma)", euro(righe.reduce((t, x) => t + (x.u ? tfMaturato(x.u) : 0), 0))]]));
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.n },
      { t: "Letto sul cedolino di", v: (x) => (x.u ? cvMese(x.u) : "—") },
      { t: "Fondo 31/12", n: true, v: (x) => (x.u ? cvImp(x.u.tfr_fondo) : "—") },
      { t: "Rivalutazione", n: true, v: (x) => (x.u ? cvImp(x.u.tfr_rivalutazione) : "—") },
      { t: "Imposta riv.", n: true, v: (x) => (x.u ? cvImp(x.u.tfr_imp_rival) : "—") },
      { t: "Quota anno", n: true, v: (x) => (x.u ? cvImp(x.u.tfr_quota_anno) : "—") },
      { t: "Anticipi", n: true, v: (x) => (x.u ? cvImp(x.u.tfr_anticipi) : "—") },
      { t: "Maturato (stima)", n: true, v: (x) => (x.u ? el("b", {}, euro(tfMaturato(x.u))) : x.g ? etichettaGC("Non leggibile con sicurezza", "giallo") : "—") },
      { t: "Originale", az: true, v: (x) => (x.u ? cvApri(x.u) : x.g ? cvApri(x.ultimo) : "") },
    ], righe, { dettaglio: (x, td) => { td.replaceChildren(); const d = el("div", { class: "fp-dett" });
      if (!x.u && x.g) d.append(el("p", {}, "Importo del TFR non letto (nuovo assunto: nel cedolino ci sono meno di quattro numeri). Non serve: conta l'importo netto del cedolino, che è letto per tutti. Numeri visti: " + x.g.tfr_grezzo + "."));
      else d.append(el("p", {}, "Retribuzione utile per il TFR nel mese: " + cvImp(x.u.retr_utile_tfr) + "."));
      td.append(d); } }));
    box.append(el("p", { class: "muted" }, "Il blocco T.F.R. dei cedolini è stato controllato sul PDF (colonne: F.do 31/12, Rivalutaz., Imp.rival., Quota anno, TFR a fondi, Anticipi)."));
  }
  function tfAcconti(box) {
    const righe = []; tfPerPersona().forEach((r, k) => { const n = cvNome(k); const anni = new Map(); r.filter((x) => x.tfr_anticipi !== null).forEach((x) => { if (!anni.has(x.anno)) anni.set(x.anno, { n, anno: x.anno, importo: Number(x.tfr_anticipi), da: x }); anni.get(x.anno).importo = Number(x.tfr_anticipi); }); anni.forEach((o) => righe.push(o)); });
    righe.sort((a, b) => b.anno - a.anno || (a.n < b.n ? -1 : 1));
    box.append(cifreGC([["Anticipi registrati", String(righe.length)], ["Importo", euro(righe.reduce((t, x) => t + x.importo, 0))]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nei cedolini letti non risultano anticipi sul TFR.")); return; }
    box.append(tabellaGC([{ t: "Persona", forte: true, v: (x) => x.n }, { t: "Anno", n: true, v: (x) => x.anno }, { t: "Dal cedolino di", v: (x) => cvMese(x.da) }, { t: "Anticipi nell'anno", n: true, v: (x) => euro(x.importo) }, { t: "Originale", az: true, v: (x) => cvApri(x.da) }], righe));
  }
  function tfSimulazione(box) {
    const per = tfPerPersona(), nomi = [...per.keys()].sort(cvPerNome);
    const sp = el("select", { "aria-label": "Persona" }, el("option", { value: "" }, "Scegli una persona"), ...nomi.map((k) => el("option", { value: k }, cvNome(k)))); sp.value = tfPers;
    box.append(el("div", { class: "fp-filtri" }, el("div", {}, el("label", {}, "Persona"), sp)));
    const out = el("div", {}); box.append(out);
    const disegna = () => { out.replaceChildren(); tfPers = sp.value; if (!tfPers) { out.append(el("p", { class: "muted" }, "Scegli una persona: la simulazione parte dal suo ultimo cedolino e si può rifare su un mese passato.")); return; }
      const ok = per.get(tfPers).filter((x) => x.tfr_fondo !== null); if (!ok.length) { out.append(el("p", { class: "muted" }, "Per questa persona il TFR non è leggibile con sicurezza dai cedolini (vedi «Situazione»).")); return; }
      const sc = el("select", { "aria-label": "Mese del cedolino" }, ...ok.slice().reverse().map((x) => el("option", { value: x.cedolino_id }, cvMese(x)))); if (tfCed && ok.some((x) => x.cedolino_id === tfCed)) sc.value = tfCed; tfCed = sc.value;
      const r = ok.find((x) => x.cedolino_id === sc.value), restano = 12 - r.mese, mensile = r.retr_utile_tfr ? Number(r.retr_utile_tfr) / 13.5 : null;
      sc.addEventListener("change", () => { tfCed = sc.value; disegna(); });
      out.append(el("div", { class: "fp-filtri" }, el("div", {}, el("label", {}, "Situazione al cedolino di"), sc)));
      out.append(cifreGC([["Maturato a " + cvMese(r) + " (stima)", euro(tfMaturato(r))]]));
      out.append(tabellaGC([{ t: "Voce", forte: true, v: (x) => x[0] }, { t: "Importo", n: true, v: (x) => x[1] }], [["Fondo al 31/12 dell'anno prima", cvImp(r.tfr_fondo)], ["+ Rivalutazione", cvImp(r.tfr_rivalutazione)], ["− Imposta sulla rivalutazione", cvImp(r.tfr_imp_rival)], ["+ Quota dell'anno fino a questo mese", cvImp(r.tfr_quota_anno)], ["− Anticipi già dati", cvImp(r.tfr_anticipi)], ["= Maturato (stima)", euro(tfMaturato(r))]]));
      if (mensile !== null && restano > 0) out.append(el("div", { class: "msg ok" }, "Se il rapporto continua fino al 31/12/" + r.anno + ": circa " + euro(tfMaturato(r) + restano * mensile) + " (quota mensile circa " + euro(mensile) + " = retribuzione utile " + cvImp(r.retr_utile_tfr) + " ÷ 13,5, per " + restano + " mesi; senza altra rivalutazione)."));
      out.append(el("p", { class: "muted" }, "È una stima per orientarsi: la cifra vera la calcola il consulente alla cessazione.")); };
    sp.addEventListener("change", () => { tfCed = ""; disegna(); }); disegna();
  }

  // Calcola F24
  const XF_CODICI = [["1001", "Ritenute IRPEF"], ["1075", "Imposta sostitutiva"], ["3802", "Addizionale regionale"], ["3848", "Add. comunale (saldo)"], ["3847", "Add. comunale (acconto)"]];
  let xfVista = "confronto", xfStime = [], xfModelli = [];
  const xfMese = () => { const v = $("xf-mese").value; if (/^\d{4}-\d{2}$/.test(v)) return v; const d = new Date(); d.setDate(1); d.setMonth(d.getMonth() - 1); return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0"); };
  async function caricaHrF24() {
    avviso(""); if (!(await cvCarica())) return; if (!$("xf-mese").value) $("xf-mese").value = xfMese();
    const m = xfMese(), anno = Number(m.slice(0, 4)), mese = Number(m.slice(5, 7)), s = new Date(anno, mese, 1), ms = s.getFullYear() + "-" + String(s.getMonth() + 1).padStart(2, "0") + "-01";
    const [st, mo] = await Promise.all([db.from("calcola_f24_stime").select("*").eq("anno", anno).eq("mese", mese), db.from("calcola_f24_modelli").select("*").eq("mese_scadenza", ms)]);
    const err = st.error || mo.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    xfStime = st.data || []; xfModelli = mo.data || []; disegnaHrF24();
  }
  function disegnaHrF24() {
    const t = $("xf-tabs"); t.replaceChildren();
    [["confronto", "Stima e confronto"], ["persone", "Dettaglio per persona"]].forEach(([k, n]) => { const b = el("button", { type: "button", class: k === xfVista ? "on" : "" }, n); b.addEventListener("click", () => { xfVista = k; disegnaHrF24(); }); t.append(b); });
    const box = $("xf-corpo"); box.replaceChildren(); $("xf-cifre").replaceChildren();
    if (xfVista === "persone") xfPersone(box); else xfConfronto(box);
  }
  function xfConfronto(box) {
    const m = xfMese(), stime = new Map(xfStime.map((x) => [x.codice, x])), mod = new Map(xfModelli.map((x) => [x.codice, x]));
    const righe = XF_CODICI.map(([c, d]) => { const s = stime.get(c), f = mod.get(c), si = s && s.importo !== null ? Number(s.importo) : 0, fi = f ? Number(f.importo) : null; let esito, tipo;
      if (!f) { esito = si ? "F24 del consulente non ancora in archivio" : "—"; tipo = si ? "giallo" : "neutro"; } else if (Math.abs(si - fi) < 0.005) { esito = "Uguale"; tipo = "fatto"; }
      else if ((f.importi_modelli || []).some((v) => Math.abs(Number(v) - si) < 0.005)) { esito = "Uguale a un altro modello (il più recente è " + euro(fi) + ")"; tipo = "info"; }
      else { esito = "Differenza di " + euro(si - fi); tipo = "rosso"; }
      return { c, d, si, f, fi, esito, tipo, persone: s ? s.persone : 0 }; }).filter((x) => x.si || x.f);
    const tot = righe.reduce((a, x) => a + x.si, 0), totF = righe.reduce((a, x) => a + (x.fi || 0), 0);
    $("xf-cifre").append(cifreGC([["Stima di " + nomeMese(m + "-01"), euro(tot)], ["F24 del consulente", righe.some((x) => x.f) ? euro(totF) : "non in archivio"]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Per questo mese non ci sono ritenute lette dai cedolini.")); return; }
    box.append(tabellaGC([
      { t: "Voce", forte: true, v: (x) => x.c + " · " + x.d },
      { t: "Stima dai cedolini", n: true, v: (x) => euro(x.si) + (x.persone ? " (" + x.persone + " pers.)" : "") },
      { t: "F24 del consulente", n: true, v: (x) => (x.f ? euro(x.fi) + " · scade " + hrData(String(x.f.scadenza).slice(0, 10)) : "—") },
      { t: "Esito", v: (x) => etichettaGC(x.esito, x.tipo) },
      { t: "Originale", az: true, v: (x) => (x.f && x.f.drive_id ? fpLink(x.f.drive_id, "Apri F24") : "") },
    ], righe));
    const inps = stime.get("INPS lavoratore"); if (inps && inps.importo) box.append(el("p", { class: "muted" }, "Contributi INPS a carico dei lavoratori nei cedolini del mese (IVS e FIS): " + euro(inps.importo) + ". Il DM10 comprende anche la quota dell'azienda: lo calcola il consulente."));
    box.append(el("p", { class: "muted" }, "Nei mesi in cui qualcuno cessa possono esserci conguagli (addizionali, ritenute) che il consulente mette nell'F24 e che qui non si leggono: la differenza si vede nel «Dettaglio per persona»."));
  }
  function xfPersone(box) {
    const m = xfMese(), anno = Number(m.slice(0, 4)), mese = Number(m.slice(5, 7));
    const righe = cvRighe.filter((x) => x.anno === anno && x.mese === mese && x.tipo === "mensile").map((x) => ({ x, irpef: Number(x.ritenute_irpef || 0) + Number(x.ritenute_tass_aut || 0) })).sort((a, b) => (a.x.persona < b.x.persona ? -1 : 1));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessun cedolino letto in questo mese.")); return; }
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (r) => r.x.persona }, { t: "1001", n: true, v: (r) => cvImp(r.irpef) }, { t: "1075", n: true, v: (r) => cvImp(r.x.imposta_sost) },
      { t: "3802", n: true, v: (r) => cvImp(r.x.add_regionale) }, { t: "3848", n: true, v: (r) => cvImp(r.x.add_comunale) }, { t: "3847", n: true, v: (r) => cvImp(r.x.acconto_add_comunale) },
      { t: "INPS lavoratore", n: true, v: (r) => cvImp(Number(r.x.contributo_ivs || 0) + Number(r.x.fis || 0)) }, { t: "Cedolino", az: true, v: (r) => cvApri(r.x) },
    ], righe));
  }
  $("xf-mese").addEventListener("change", caricaHrF24);
  const xfSposta = (d) => { const [a, mm] = xfMese().split("-").map(Number), n = new Date(a, mm - 1 + d, 1); $("xf-mese").value = n.getFullYear() + "-" + String(n.getMonth() + 1).padStart(2, "0"); caricaHrF24(); };
  $("xf-prec").addEventListener("click", () => xfSposta(-1)); $("xf-succ").addEventListener("click", () => xfSposta(1));
  // ── HR: Assunzione e contratti ──
  // Dati: vista rapporti_dettaglio (cedolino più recente e contratto archiviato), modelli: tabella contratti_modelli (testo dei contratti del titolare, migrazione 0373).
  const CT_VISTE = [["rapporti", "Rapporti"], ["genera", "Genera contratto"], ["modelli", "Modelli"]];
  let ctVista = "rapporti", ctRap = [], ctAna = new Map(), ctModelli = [], ctForm = {};
  /* PAGINE DELLO SCHELETRO COLLEGATE AL DATABASE NUOVO (19/11/2026): IVA, INPS, Verbali dei noleggi, PayPal, Soci */
  const skFiltro = (...campi) => {
    const griglia = el("div", { class: "fp-filtri" }, ...campi.map(([etichetta, ctl]) => el("div", {}, el("label", {}, etichetta), ctl)));
    // telefono: i filtri stanno in un riquadro chiuso (regola dello spazio, 21/11/2026)
    if (window.innerWidth <= 900 && campi.length > 1) return el("details", { class: "card filtri-tel", style: "margin:6px 0" }, el("summary", { style: "font-weight:700;cursor:pointer" }, "Filtri"), griglia);
    return griglia;
  };
  const skOpzioni = (valori, tutti) => [el("option", { value: "" }, tutti), ...valori.map((v) => el("option", { value: v }, v))];
  const skOriginale = (r, testo = "Apri originale") => (r.drive_id ? fpLink(r.drive_id, testo) : "");
  const skTabs = (idTabs, viste, corrente, imposta, ridisegna) => { const t = $(idTabs); t.replaceChildren(); viste.forEach(([k, n]) => { const b = el("button", { type: "button", class: k === corrente ? "on" : "" }, n); b.addEventListener("click", () => { imposta(k); ridisegna(); }); t.append(b); }); };

  // IVA
  const IV_VISTE = [["mesi", "Mesi (LIPE)"], ["credito", "Credito per anno"]];
  let ivVista = "mesi", ivAnno = "", ivLipe = [], ivVers = [], ivCatena = [];
  const IV_L = lettureLazy({ mesi: ["lipe", "vers"], credito: ["catena"] }, {
    lipe: () => db.from("lipe_periodi").select("*").order("anno", { ascending: false }).order("mese", { ascending: false }).limit(500),
    vers: () => db.from("iva_liquidazioni_versamenti").select("*").limit(500),
    catena: () => db.from("iva_credito_catena").select("*").order("periodo_imposta").limit(100),
  }, { lipe: (d) => { ivLipe = d; }, vers: (d) => { ivVers = d; }, catena: (d) => { ivCatena = d; } });
  const ivMostra = async () => { if (await IV_L.assicura(ivVista)) disegnaIva(); };
  async function caricaIva() { avviso(""); IV_L.azzera(); ivLipe = []; ivVers = []; ivCatena = []; await ivMostra(); }
  function disegnaIva() {
    skTabs("iv-tabs", IV_VISTE, ivVista, (k) => { ivVista = k; }, ivMostra);
    const box = $("iv-corpo"); box.replaceChildren(); (ivVista === "mesi" ? ivMesi : ivCredito)(box);
  }
  const ivMeseNome = (x) => MESI[x.mese - 1] + " " + x.anno;
  function ivMesi(box) {
    const anni = [...new Set(ivLipe.map((x) => String(x.anno)))].sort().reverse(); if (!ivAnno || !anni.includes(ivAnno)) ivAnno = anni[0] || "";
    const sa = el("select", { "aria-label": "Anno" }, ...anni.map((a) => el("option", { value: a }, a))); sa.value = ivAnno;
    const righe = ivLipe.filter((x) => String(x.anno) === ivAnno).sort((a, b) => a.mese - b.mese);
    const ver = (x) => ivVers.find((y) => y.anno === x.anno && y.mese === x.mese) || {};
    const ultimo = righe[righe.length - 1];
    box.append(skFiltro(["Anno", sa]));
    sa.addEventListener("change", () => { ivAnno = sa.value; disegnaIva(); });
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessuna LIPE letta per questo anno.")); return; }
    box.append(cifreGC([["Ultimo mese letto", ivMeseNome(ultimo)], ["Credito residuo calcolato", euro(ultimo.credito_residuo_calcolato)], ["IVA da versare calcolata", euro(ultimo.da_versare_calcolato)], ["Mesi con versioni discordanti", String(righe.filter((x) => x.discordanti).length)]]));
    box.append(tabellaGC([
      { t: "Mese", forte: true, v: (x) => ivMeseNome(x) },
      { t: "IVA esigibile", n: true, v: (x) => euro(x.vp4_iva_esigibile) },
      { t: "IVA detratta", n: true, v: (x) => euro(x.vp5_iva_detratta) },
      { t: "Importo VP14", n: true, v: (x) => euro(x.vp14_iva_da_versare_o_credito) },
      { t: "Segno", v: (x) => { const e = x.esito_segno || ""; return e.startsWith("a credito") ? etichettaGC("a credito", "fatto") : e.startsWith("a debito") ? etichettaGC("da versare", "rosso") : etichettaGC((x.segno === "a credito" ? "a credito" : "da versare") + " (non verificato)", "giallo"); } },
      { t: "Esito", v: (x) => { const e = x.esito_segno || ""; return etichettaGC(e.startsWith("incerto") ? "incerto" : e ? "verificato" : "non verificato", e.startsWith("incerto") ? "giallo" : e ? "fatto" : "neutro"); } },
      { t: "F24 di versamento", v: (x) => (ver(x).f24_data ? data(ver(x).f24_data) + " · " + euro(ver(x).f24_importo) : "nessuno in archivio") },
    ], righe, { dettaglio: (x, td) => { td.replaceChildren(); const d = el("div", { class: "fp-dett" }); const v = ver(x);
      d.append(el("p", {}, "Operazioni attive (VP2) " + euro(x.vp2_operazioni_attive) + " · passive (VP3) " + euro(x.vp3_operazioni_passive) + " · IVA dovuta o a credito del mese (VP6) " + euro(x.vp6_iva_dovuta_o_credito) + "."));
      if (x.esito_segno) d.append(el("p", {}, x.esito_segno + ".")); if (v.lipe_data_invio) d.append(el("p", {}, "LIPE inviata il " + data(v.lipe_data_invio) + (x.versioni > 1 ? " (" + x.versioni + " versioni in archivio" + (x.discordanti ? ", discordanti" : "") + ")" : "") + "."));
      if (v.nota) d.append(el("p", {}, v.nota)); td.append(d); } }));
  }
  function ivCredito(box) {
    box.append(el("p", { class: "muted" }, "Il credito IVA anno per anno, dalle dichiarazioni annuali: il credito che arriva dall'anno prima (VL8), quello usato in F24 (codice 6099) e quello che resta (VX2). Dove il PDF non si legge, le cifre restano vuote."));
    box.append(tabellaGC([
      { t: "Anno d'imposta", forte: true, v: (x) => x.periodo_imposta },
      { t: "Stato", v: (x) => etichettaGC(x.stato, x.stato === "valida" ? "fatto" : x.stato === "sostituita" ? "neutro" : "giallo") },
      { t: "Credito dall'anno prima", n: true, v: (x) => (x.vl8_credito_anno_precedente === null ? "—" : euro(x.vl8_credito_anno_precedente)) },
      { t: "IVA a debito", n: true, v: (x) => (x.vl1_iva_debito === null ? "—" : euro(x.vl1_iva_debito)) },
      { t: "IVA detraibile", n: true, v: (x) => (x.vl2_iva_detraibile === null ? "—" : euro(x.vl2_iva_detraibile)) },
      { t: "Credito che resta (VX2)", n: true, v: (x) => (x.vx2_credito_risultante === null ? "—" : euro(x.vx2_credito_risultante)) },
      { t: "Usato in F24 (6099)", n: true, v: (x) => (x.f24_6099_compensato === null ? "—" : euro(x.f24_6099_compensato)) },
      { t: "Differenza", n: true, v: (x) => { const d = x.differenza_f24_credito === null ? null : Number(x.differenza_f24_credito); return d === null ? "—" : d === 0 ? "nessuna" : etichettaGC(euro(d), "giallo"); } },
    ], ivCatena, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.nota || "Nessuna nota."), x.identificativo ? el("p", { class: "muted" }, "Trasmissione " + x.identificativo + (x.data_invio ? " del " + data(x.data_invio) : "") + ".") : "")); } }));
  }

  // INPS
  // Letture per scheda (tappa 2, 24/11/2026): ogni scheda legge solo le sue fonti, una volta sola.
  // serve = scheda → chiavi; leggi = chiave → lettura; metti = chiave → funzione che salva i dati nella pagina.
  function lettureLazy(serve, leggi, metti) {
    const fatti = new Set();
    return {
      azzera() { fatti.clear(); },
      async assicura(vista, extra) {
        const chiavi = [...new Set([...(serve[vista] || []), ...(extra || [])])].filter((k) => !fatti.has(k));
        const r = await Promise.all(chiavi.map((k) => leggi[k]()));
        const err = r.find((x) => x.error); if (err) { avviso("Lettura non riuscita: " + err.error.message); return false; }
        chiavi.forEach((k, n) => { metti[k](r[n].data || []); fatti.add(k); }); return true;
      },
    };
  }
  const IP_VISTE = [["versato", "Versato per anno"], ["dilazioni", "Dilazioni"], ["diffide", "Diffide e inviti"], ["tutte", "Tutte le comunicazioni"]];
  let ipVista = "versato", ipRiep = [], ipDocF24 = [], ipCom = [], ipTipo = "", ipCerca = "", ipDil = [], ipRate = [];
  const IP_DILIGENTI = ["diffida INPS", "invito a regolarizzare (regolarità contributiva)", "comunicazione di pagamento su avviso di addebito", "nota di rettifica denuncia mensile (DM10)", "assegno ordinario FIS: reiezione"];
  const IP_L = lettureLazy({ versato: ["riep", "f24"], dilazioni: ["dil", "rate"], diffide: ["com"], tutte: ["com"] }, {
    riep: () => db.from("inps_f24_riepilogo_annuo").select("*").order("anno", { ascending: false }).limit(200),
    f24: () => db.from("inps_f24_documenti_elenco").select("*").limit(200),
    com: () => tutteLePagine(() => db.from("inps_comunicazioni_elenco").select("*").order("data_documento", { ascending: false, nullsFirst: false })),
    dil: () => db.from("inps_dilazioni_elenco").select("*").order("data_domanda", { ascending: false }).limit(100),
    rate: () => db.from("inps_dilazioni_rate_stato").select("*").order("scadenza").limit(500),
  }, { riep: (d) => { ipRiep = d; }, f24: (d) => { ipDocF24 = d; }, com: (d) => { ipCom = d; }, dil: (d) => { ipDil = d; }, rate: (d) => { ipRate = d; } });
  const ipMostra = async () => { if (await IP_L.assicura(ipVista)) disegnaInps(); };
  async function caricaInps() {
    avviso(""); IP_L.azzera(); ipRiep = []; ipDocF24 = []; ipCom = []; ipDil = []; ipRate = [];
    const kp = chiavePratica("inps");
    if (kp) { if (await IP_L.assicura(ipVista, ["dil", "rate", "com"])) ipPratica(kp); } else await ipMostra();
  }
  function ipPratica(k) {
    const att = { chiave: k };
    if (ipDil.some((x) => corrispondePratica(x, att))) ipVista = "dilazioni";
    else if (ipCom.some((x) => corrispondePratica(x, att))) { ipVista = "tutte"; ipTipo = ""; ipCerca = k; }
    else { disegnaInps(); nessunaPratica(k); return; }
    if (!conPratica(att, disegnaInps)) { ipCerca = ""; disegnaInps(); nessunaPratica(k); }
  }
  function disegnaInps() { skTabs("ip-tabs", IP_VISTE, ipVista, (k) => { ipVista = k; }, ipMostra); const box = $("ip-corpo"); box.replaceChildren(); ({ versato: ipVersato, dilazioni: ipDilazioni, diffide: ipDiffide, tutte: ipTutte })[ipVista](box); }
  function ipDilazioni(box) {
    const acc = ipDil.filter((x) => x.esito !== "domanda"), oggi = hrOggi(), mancano = ipRate.filter((x) => !x.pagata_il && x.scadenza < oggi).length;
    box.append(cifreGC([["Dilazioni lette", String(ipDil.length)], ["Rate nei piani", String(ipRate.length)], ["Rate scadute senza F24 trovato", String(mancano)]]));
    if (!ipDil.length) { box.append(el("p", { class: "muted" }, "Nessuna dilazione letta.")); return; }
    box.append(el("p", { class: "muted" }, "Domande di rateazione dei contributi INPS, lettere di accoglimento col piano delle rate e revoche. Ogni rata è cercata tra gli F24 dell'azienda (sezione INPS, causale RC01, stesso importo, vicino alla scadenza): «F24 non trovato» non vuol dire non pagata, vuol dire che non c'è un F24 con quell'importo. Tocca una riga per vedere le rate."));
    const esito = (x) => (x.esito === "accolta" ? etichettaGC("accolta", "fatto") : x.esito === "revocata" ? etichettaGC("revocata il " + data(x.data_revoca), "rosso") : etichettaGC("solo domanda", "giallo"));
    box.append(tabellaGC([
      { t: "Domanda del", forte: true, v: (x) => (x.data_domanda ? data(x.data_domanda) : "") }, { t: "Esito", v: esito },
      { t: "Totale debito", n: true, v: (x) => (x.totale_debito == null ? (x.importo_domanda == null ? "" : euro(x.importo_domanda) + " (domanda)") : euro(x.totale_debito)) },
      { t: "Rate", n: true, v: (x) => (x.rate_nel_piano || x.rate_richieste || "") }, { t: "Tasso", n: true, v: (x) => (x.tasso == null ? "" : String(x.tasso).replace(".", ",") + " %") },
      { t: "Originali", az: true, v: (x) => el("span", {}, skOriginale({ drive_id: x.drive_domanda }, "Domanda"), " ", skOriginale({ drive_id: x.drive_accoglimento }, "Piano"), " ", skOriginale({ drive_id: x.drive_revoca }, "Revoca")) },
    ], ipDil, { dettaglio: (x, td) => { td.replaceChildren(); const r = ipRate.filter((y) => y.protocollo === x.protocollo);
      td.append(el("div", { class: "fp-dett" }, el("p", { class: "muted" }, "Protocollo " + x.protocollo + (x.sanzioni_civili != null ? " · contributi " + euro(x.contributi) + ", sanzioni " + euro(x.sanzioni_civili) + (x.interessi != null ? ", interessi " + euro(x.interessi) : "") : "")),
        r.length ? tabellaGC([{ t: "Rata", v: (y) => y.n }, { t: "Scadenza", v: (y) => data(y.scadenza) }, { t: "Totale", n: true, v: (y) => euro(y.totale) }, { t: "Capitale", n: true, v: (y) => euro(y.quota_capitale) }, { t: "Interessi", n: true, v: (y) => euro(y.quota_interessi) }, { t: "F24", v: (y) => (y.pagata_il ? etichettaGC("versato il " + data(y.pagata_il), "fatto") : y.scadenza < hrOggi() ? etichettaGC("F24 non trovato", "giallo") : etichettaGC("da scadere", "neutro")) }], r) : el("p", { class: "muted" }, x.esito === "domanda" ? "C'è solo la domanda: la lettera di accoglimento con il piano non è tra i documenti." : "Piano non letto con sicurezza.") ));
    } }));
  }
  function ipVersato(box) {
    const tot = ipRiep.reduce((t, x) => t + Number(x.importo_pagato || 0), 0);
    box.append(cifreGC([["Versato in totale (cassetto)", euro(tot)], ["Anni letti", String(ipRiep.length)]]));
    if (!ipRiep.length) { box.append(el("p", { class: "muted" }, "Nessun riepilogo annuo letto.")); return; }
    const doc = (x) => ipDocF24.find((d) => d.documento_id === x.documento_id) || {};
    box.append(tabellaGC([
      { t: "Anno", forte: true, v: (x) => x.anno },
      { t: "Gestione", v: (x) => x.gestione || "" },
      { t: "Matricola", v: (x) => x.matricola || "" },
      { t: "Versato", n: true, v: (x) => euro(x.importo_pagato) },
      { t: "Originale", az: true, v: (x) => skOriginale(doc(x), "Apri elenco F24") },
    ], ipRiep));
    box.append(el("p", { class: "muted" }, "Cifre del riepilogo annuo F24 del cassetto previdenziale INPS: sono i versamenti dell'azienda per anno, non quanto era dovuto."));
  }
  function ipRigheCom(box, righe) {
    box.append(tabellaGC([
      { t: "Data", v: (x) => (x.data_documento ? data(x.data_documento) : "") },
      { t: "Tipo", forte: true, v: (x) => x.sottotipo },
      { t: "Oggetto", v: (x) => x.oggetto || x.periodo || "" },
      { t: "Importo", n: true, v: (x) => (x.importo === null ? "" : euro(x.importo)) },
      { t: "Scadenza", v: (x) => (x.scadenza ? data(x.scadenza) : "") },
      { t: "Esito", v: (x) => x.esito || x.stato || "" },
      { t: "Originale", az: true, v: (x) => skOriginale(x) },
    ], righe, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [x.protocollo ? "Protocollo " + x.protocollo : "", x.numero ? "numero " + x.numero : "", x.canale ? "canale " + x.canale : ""].filter(Boolean).join(" · ") || "Nessun altro dato letto."), x.note ? el("p", {}, x.note) : "")); } }));
  }
  function ipDiffide(box) {
    const righe = ipCom.filter((x) => IP_DILIGENTI.includes(x.sottotipo));
    box.append(cifreGC([["Comunicazioni da guardare", String(righe.length)], ["Importi indicati", euro(righe.reduce((t, x) => t + Number(x.importo || 0), 0))]]));
    box.append(el("p", { class: "muted" }, "Diffide, inviti a regolarizzare la posizione contributiva, avvisi di addebito, note di rettifica DM10 e reiezioni FIS. Ogni riga apre il documento."));
    ipRigheCom(box, righe);
  }
  function ipTutte(box) {
    const tipi = [...new Set(ipCom.map((x) => x.sottotipo))].sort(), st = el("select", { "aria-label": "Tipo" }, ...skOpzioni(tipi, "Tutti i tipi")), ce = el("input", { type: "search", placeholder: "Cerca nell'oggetto", autocomplete: "off", "aria-label": "Cerca" });
    st.value = ipTipo; ce.value = ipCerca; box.append(skFiltro(["Tipo", st], ["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { ipTipo = st.value; ipCerca = ce.value; out.replaceChildren(); const q = ipCerca.trim().toLowerCase(); const r = ipCom.filter((x) => (!ipTipo || x.sottotipo === ipTipo) && (!q || ((x.oggetto || "") + " " + (x.periodo || "") + " " + (x.protocollo || "")).toLowerCase().includes(q)));
      out.append(el("p", { class: "muted" }, r.length + " comunicazioni" + (r.length > 300 ? " (le prime 300)" : ""))); ipRigheCom(out, r.slice(0, 300)); };
    st.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }

  // VERBALI DEI NOLEGGI

  let vbRighe = [], vbVecchi = [], vbRicevute = [], vbPecSospese = [], vbFiltro = "", vbCerca = "";
  const vbLink = (n) => "#/s8/verbali-dei-noleggi/" + encodeURIComponent(n);
  const vbProve = (x) => Array.isArray(x.prove_pagamento) ? x.prove_pagamento : [];
  const vbAssegnati = (x) => Array.isArray(x.assegnati) ? x.assegnati : [];
  const vbPagato = (x) => x.saldo_5gg === true || x.saldo_60gg === true;
  function vbStato(x) {
    if (x.saldo_5gg === true) return "Pagato entro 5 giorni";
    if (x.saldo_60gg === true) return "Pagato entro 60 giorni";
    if (x.alert_5_giorni === true) return "Controlla nei primi 5 giorni";
    return vbProve(x).length ? "Importo e termine da verificare" : "Prova di pagamento da trovare";
  }
  async function caricaVerbali() {
    avviso(""); $("vb-corpo").textContent = "Carico verbali e ricevute…";
    const [r, v, p, pec] = await Promise.all([
      tutteLePagine(() => db.from("verbali_adempimenti_operativo").select("*").order("data_violazione", { ascending: false, nullsFirst: false }).order("numero")),
      tutteLePagine(() => db.from("verbali_altri").select("*").order("numero")),
      tutteLePagine(() => db.from("verbali_ricevute_operativo").select("*").order("data_pagamento", { ascending: false, nullsFirst: false }).order("documento_id")),
      tutteLePagine(() => db.from("verbali_pec_adempimenti").select("*").is("numero_collegato", null).in("stato", ["consegnata", "protocollata"]).order("data", { ascending: false }).order("message_id")),
    ]);
    const errore = r.error || v.error || p.error || pec.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); $("vb-corpo").textContent = ""; return; }
    vbRighe = r.data || []; vbRicevute = p.data || []; vbPecSospese = pec.data || [];
    const letti = new Set(vbRighe.map((x) => String(x.numero)));
    vbVecchi = (v.data || []).filter((x) => !letti.has(String(x.numero)));
    const k = chiavePratica("verbali-dei-noleggi");
    if (!k) { vbFiltro = ""; vbCerca = ""; disegnaVerbali(); return; }
    const att = { chiave: k, trova: (x) => String(x.numero || "").toLowerCase() === k.toLowerCase() };
    vbFiltro = ""; vbCerca = k;
    if (!conPratica(att, disegnaVerbali)) { vbCerca = ""; disegnaVerbali(); nessunaPratica(k); }
  }
  const VB_PUNTI = {
    protocollata: "Protocollata dall’ente", consegnata: "PEC consegnata", accettata: "Accettata dal gestore PEC, consegna da verificare",
    ricevuta_da_trovare: "Obbligo citato nel verbale. Ricevuta da trovare", obbligo_da_verificare: "Obbligo e comunicazione da verificare",
  };
  function vbApriPec(id, label) {
    if (typeof id !== "string" || !/^<[^<>\s]+@[^<>\s]+>$/.test(id)) return "";
    return el("a", { class: "btn small sec", target: "_blank", rel: "noopener",
      href: "https://mail.google.com/mail/u/?authuser=ceraldigroupsrl%40gmail.com#search/" + encodeURIComponent("rfc822msgid:" + id.slice(1, -1)) }, label);
  }
  function vbTrattenuta(x) {
    if (x.stato_trattenuta === "riscontro_cedolino") return el("span", {}, "Riferimento trovato nel cedolino. ",
      skOriginale({ drive_id: x.prova_cedolino_drive }, "Apri cedolino"));
    if (x.stato_trattenuta === "proposta") {
      const domanda = x.stato_promemoria === "chiuso" ? "Promemoria chiuso" : "Domanda al titolare" + (x.promemoria_id ? " n. " + x.promemoria_id : "");
      const link = el("a", { href: "#/s9/controlli-e-consulente" }, domanda);
      link.addEventListener("click", () => { coVista = "domande"; });
      return el("span", {}, link, " · " + x.cedolini_controllati + " cedolini controllati");
    }
    if (x.stato_trattenuta === "conducente_discordante") return "Conducente dichiarato diverso dall’assegnatario. Verifica prima della trattenuta.";
    if (x.stato_trattenuta === "veicolo_personale") return "Veicolo personale";
    if (x.stato_trattenuta === "cedolini_da_trovare") return "Cedolini del periodo da trovare";
    if (x.stato_trattenuta === "conducente_da_verificare") return "Conducente da verificare nell’anagrafica paghe";
    return "Pagamento da verificare";
  }
  function vbDettaglio(x) {
    const assegnati = vbAssegnati(x);
    return el("div", { class: "fp-dett" },
      el("p", {}, [x.ente, x.articolo ? "Articolo " + x.articolo : "", x.data_notifica ? "Notificato il " + data(x.data_notifica) : "Data di notifica da trovare"].filter(Boolean).join(" · ")),
      el("p", {}, "Assegnazione alla data · ", x.conducente || (assegnati.length > 1 ? "Assegnazioni sovrapposte: " + assegnati.join(", ") : "Assegnazione da verificare"),
        x.targa ? el("a", { class: "btn small sec", href: "#/s8/auto-e-conducenti/" + encodeURIComponent(x.targa) }, "Assegnazioni " + x.targa) : ""),
      x.conducente_dichiarato ? el("p", {}, "Conducente dichiarato nel modulo firmato · " + x.conducente_dichiarato,
        x.data_dichiarazione_conducente ? " · " + data(x.data_dichiarazione_conducente) + " " : " ",
        skOriginale(x, "Apri modulo e verbale")) : "",
      el("p", {}, "Pagamento · " + vbStato(x), x.importo_5gg != null ? " · importo a 5 giorni " + euro(x.importo_5gg) : "",
        x.importo_60gg != null ? " · importo a 60 giorni " + euro(x.importo_60gg) : ""),
      vbProve(x).length ? el("ul", {}, ...vbProve(x).map((p) => el("li", {}, data(p.data) + " · " + euro(p.importo) + " ", skOriginale(p, "Apri prova di pagamento")))) : "",
      el("p", {}, "Sanzione accessoria · " + (x.sanzione_riferimento ? "Riferimento da verificare nel verbale" : "Da verificare nel verbale")),
      x.sanzione_riferimento ? el("blockquote", {}, x.sanzione_riferimento) : "",
      el("p", {}, "Comunicazione punti · " + (VB_PUNTI[x.stato_punti] || VB_PUNTI.obbligo_da_verificare),
        x.punti_data ? " · " + data(x.punti_data) + " " : " ", vbApriPec(x.punti_message_id, "Apri evidenza PEC")),
      el("p", {}, "Trattenuta in busta · ", vbTrattenuta(x))
    );
  }
  function vbRaggruppaRicevute(righe) {
    const gruppi = new Map();
    for (const x of righe) {
      const codice = String(x.codice_avviso || "").replace(/\s/g, "");
      const chiave = /^\d{15,25}$/.test(codice) ? "avviso:" + codice : "documento:" + x.documento_id;
      if (!gruppi.has(chiave)) gruppi.set(chiave, []);
      gruppi.get(chiave).push(x);
    }
    return [...gruppi.values()].map((fonti) => {
      const eseguite = fonti.filter((x) => /^eseguit[oa]$/i.test(x.esito || ""));
      const scelta = eseguite[0] || fonti[0];
      const importi = new Set(eseguite.map((x) => x.importo_totale).filter((v) => v != null).map(Number));
      return { ...scelta, fontiRicevute: fonti, discordanti: importi.size > 1 };
    });
  }
  function disegnaVerbali() {
    const box = $("vb-corpo"); box.replaceChildren();
    const filtri = {
      urgente: ["Controllo nei primi 5 giorni", (x) => x.alert_5_giorni === true],
      pagato: ["Pagamento documentato nei termini", vbPagato],
      senza: ["Prova di pagamento da trovare", (x) => !vbProve(x).length],
      trattenuta: ["Domande sulla trattenuta", (x) => x.stato_trattenuta === "proposta" && x.stato_promemoria === "aperto"],
      punti: ["Comunicazione punti da verificare", (x) => x.stato_punti === "ricevuta_da_trovare" || x.stato_punti === "accettata"],
    };
    const se = el("select", { "aria-label": "Controllo" }, el("option", { value: "" }, "Tutti i controlli"),
      ...Object.entries(filtri).map(([k,[nome]]) => el("option", { value: k }, nome)));
    const ce = el("input", { type: "search", placeholder: "Numero, targa o conducente", autocomplete: "off", "aria-label": "Cerca" });
    se.value = vbFiltro; ce.value = vbCerca; box.append(skFiltro(["Controllo", se], ["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => {
      vbFiltro = se.value; vbCerca = ce.value; out.replaceChildren();
      const q = vbCerca.trim().toLowerCase(), trova = (...v) => v.join(" ").toLowerCase().includes(q);
      const cerca = vbRighe.filter((x) => trova(x.numero, x.targa, x.conducente, x.conducente_dichiarato));
      const r = filtri[vbFiltro] ? cerca.filter(filtri[vbFiltro][1]) : cerca;
      out.append(cifreGC([["Verbali", String(cerca.length)],
        ...["urgente", "senza", "trattenuta"].map((k) => [filtri[k][0], String(cerca.filter(filtri[k][1]).length)])]));
      out.append(tabellaGC([
        { t: "Verbale", forte: true, v: (x) => x.numero },
        { t: "Targa", v: (x) => x.targa || "" },
        { t: "Violazione", v: (x) => x.data_violazione ? data(x.data_violazione) : "" },
        { t: "Conducente", v: (x) => x.conducente_dichiarato || x.conducente || (vbAssegnati(x).length > 1 ? "Assegnazioni sovrapposte" : "Da verificare") },
        { t: "Pagamento", v: (x) => etichettaGC(vbStato(x), vbPagato(x) ? "fatto" : x.alert_5_giorni === true ? "rosso" : "giallo") },
        { t: "Documenti", az: true, v: (x, mostra) => el("div", {}, skOriginale(x, "Apri verbale"), pulsanteGC("Verifiche", mostra, "ghost")) },
      ], r, { dettaglio: (x, td) => td.replaceChildren(vbDettaglio(x)) }));
      if (vbFiltro) return;
      const pecSospese = vbPecSospese.filter((x) => trova(x.numero_citato, x.oggetto));
      if (pecSospese.length) {
        out.append(el("h3", {}, "PEC punti da collegare al verbale (" + pecSospese.length + ")"),
          tabellaGC([
            { t: "Data", v: (x) => x.data ? data(x.data) : "" },
            { t: "Numero citato", forte: true, v: (x) => x.numero_citato || "Da identificare" },
            { t: "Oggetto", v: (x) => x.oggetto },
            { t: "Evidenza", az: true, v: (x) => vbApriPec(x.message_id, "Apri ricevuta PEC") },
          ], pecSospese));
      }
      const altri = vbVecchi.filter((x) => trova(x.numero, x.targa, x.driver_nel_file));
      if (altri.length) {
        out.append(el("h3", {}, "Verbali senza originale collegato (" + altri.length + ")"));
        out.append(tabellaGC([
          { t: "Verbale", forte: true, v: (x) => x.numero },
          { t: "Targa", v: (x) => x.targa || "" },
          { t: "Infrazione", v: (x) => x.data_infrazione ? data(x.data_infrazione) : "" },
          { t: "Fonte", v: (x) => x.prova || (x.nel_vecchio_gestionale ? "Vecchio gestionale" : "Documento collegato") },
        ], altri, { dettaglio: (x, td) => td.replaceChildren(el("div", { class: "fp-dett" }, el("p", {}, x.situazione || "Originale da trovare"), el("p", {}, x.documenti || ""))) }));
      }
      const ricevute = vbRicevute.filter((x) => trova(x.numero_verbale, x.targa, x.codice_avviso, x.oggetto));
      if (ricevute.length) {
        const gruppi = vbRaggruppaRicevute(ricevute);
        out.append(el("h3", {}, "Pagamenti e ricevute delle sanzioni stradali (" + gruppi.length + ")"));
        out.append(tabellaGC([
          { t: "Data", v: (x) => x.data_pagamento ? data(x.data_pagamento) : "" },
          { t: "Importo", n: true, v: (x) => x.discordanti || x.importo_totale == null ? "" : euro(x.importo_totale) },
          { t: "Esito della ricevuta", v: (x) => x.discordanti ? "Importi discordanti" : x.esito || "Da verificare" },
          { t: "Verbale", v: (x) => x.numero_verbale ? el("a", { href: vbLink(x.numero_verbale) }, x.numero_verbale) : "Da collegare" },
          { t: "Ricevute", az: true, v: (x, mostra) => x.fontiRicevute.length > 1
            ? pulsanteGC("Documenti (" + x.fontiRicevute.length + ")", mostra, "ghost")
            : skOriginale(x, "Apri ricevuta") },
        ], gruppi, { dettaglio: (x, td) => td.replaceChildren(el("ul", {}, ...x.fontiRicevute.map((p) =>
          el("li", {}, [p.data_pagamento ? data(p.data_pagamento) : "", p.esito, p.importo_totale == null ? "" : euro(p.importo_totale)].filter(Boolean).join(" · "), " ", skOriginale(p, "Apri ricevuta"))
        ))) }));
      }
    };
    se.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }

  // PayPal: il versamento sul conto e il pagamento al fornitore hanno identificativi propri.
  let ppRighe = [], ppAnno = "2026", ppTipo = "", ppStato = "", ppCerca = "";
  const ppStati = { S: "Completata", P: "In sospeso", D: "Negata", V: "Stornata" };
  const ppEsito = (x) => ppStati[x.stato] || x.stato || "Stato API non disponibile";
  function ppImporto(importo, valuta) {
    if (importo == null || importo === "" || !Number.isFinite(Number(importo))) return "Non disponibile";
    const numero = Number(importo).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
    return numero + (valuta ? " " + valuta : "");
  }
  function ppUnisci(movimenti, osservazioni, fatture, banche, riscontri) {
    const perId = new Map(movimenti.map((x) => [x.transaction_id, x]));
    const osservati = new Set();
    const refs = (x) => x.info || {};
    const riga = (obs, libro) => {
      const info = refs(obs);
      const x = { ...libro, ...obs };
      x.codice_evento ||= info.transaction_event_code;
      x.stato ||= info.transaction_status;
      x.paypal_reference_id = info.paypal_reference_id;
      x.bank_reference_id = info.bank_reference_id;
      x.invoice_id = info.invoice_id;
      x.contabile = Boolean(libro) && (!x.stato || x.stato === "S") && obs.incide_saldo !== false;
      const id = x.transaction_id;
      const ris = riscontri.filter((r) => r.pagamento_id === id && r.valuta_pagamento === x.valuta && x.lordo != null && Number(r.importo_pagamento) === Number(x.lordo) && (!x.stato || x.stato === "S"));
      x.provviste = ris;
      x.storico_fondi = libro?.finanziamento_id;
      x.storico_banca = libro?.movimento_banca_id;
      x.finanziamento = [...new Set(ris.map((r) => r.mezzo).filter(Boolean))].join(", ");
      x.finanziamento_id = [...new Set(ris.map((r) => r.finanziamento_id).filter(Boolean))].join(", ");
      x.banche = [...new Set(ris.map((r) => r.movimento_id).filter(Boolean))].map((i) => banche.get(i) || { id: i });
      x.fatture = libro ? fatture.filter((f) => f.paypal_id === id) : [];
      x.fonte = [libro?.fonte, obs.aggiornato_api && "Reporting API"].filter(Boolean).join(" · ");
      return x;
    };
    const candidati = new Map();
    for (const obs of osservazioni) {
      const k = JSON.stringify([obs.transaction_id, obs.valuta, obs.lordo]);
      candidati.set(k, (candidati.get(k) || 0) + 1);
    }
    const out = osservazioni.map((obs) => {
      const libro = perId.get(obs.transaction_id);
      const stesso = libro && libro.valuta === obs.valuta &&
        (refs(libro).transaction_event_code === obs.codice_evento ||
         (!refs(libro).transaction_event_code && candidati.get(JSON.stringify([obs.transaction_id, obs.valuta, obs.lordo])) === 1)) &&
        Number(libro.lordo) === Number(obs.lordo);
      if (stesso) osservati.add(libro.transaction_id);
      return riga(obs, stesso ? libro : null);
    });
    for (const libro of movimenti) if (!osservati.has(libro.transaction_id)) out.push(riga(libro, libro));
    return out.sort((a, b) => String(b.data).localeCompare(String(a.data)) || a.transaction_id.localeCompare(b.transaction_id));
  }
  async function caricaPaypal() {
    avviso("");
    const box = $("pay-corpo");
    box.replaceChildren(el("p", { class: "muted" }, "Carico i movimenti PayPal…"));
    try {
      const leggi = async (tabella, colonne, ordine) => {
        const r = await tutteLePagine(() => ordine(db.from(tabella).select(colonne)));
        if (r.error) throw new Error(tabella + ": " + r.error.message);
        return r.data || [];
      };
      const [movimenti, elementi, osservazioni, fatture, riscontri] = await Promise.all([
        leggi("paypal_movimenti", "transaction_id,data,tipo,controparte,email,valuta,lordo,tariffa,netto,fonte,documento_id,movimento_banca_id,finanziamento,finanziamento_id,info:dati_api->transaction_info", (q) => q.order("transaction_id")),
        leggi("paypal_elenco", "transaction_id,drive_id", (q) => q.order("transaction_id")),
        leggi("paypal_api_osservazioni", "transaction_id,codice_evento,valuta,stato,aggiornato_api,data,lordo,tariffa,netto,tipo,controparte,email,info:dati_api->transaction_info,incide_saldo", (q) => q.order("transaction_id").order("codice_evento").order("valuta")),
        leggi("fatture_estere_elenco", "paypal_id,documento_id,fornitore,numero,data,drive_id", (q) => q.order("documento_id")),
        leggi("paypal_riscontri_certi", "pagamento_id,finanziamento_id,movimento_id,mezzo,valuta_pagamento,valuta_fondi,importo_pagamento,importo_fondi,data_fondi", (q) => q.order("pagamento_id").order("finanziamento_id").order("movimento_id"))
      ]);
      const originali = new Map(elementi.map((x) => [x.transaction_id, x.drive_id]));
      const ids = [...new Set(riscontri.map((x) => x.movimento_id).filter(Boolean))];
      const banche = new Map();
      for (let i = 0; i < ids.length; i += 80) {
        const righe = await leggi("movimenti_banca", "id,estratto_id,data_contabile,importo", (q) => q.in("id", ids.slice(i, i + 80)).order("id"));
        const estratti = [...new Set(righe.map((x) => x.estratto_id).filter(Boolean))];
        const documenti = estratti.length ? await leggi("estratti_elenco", "id,drive_id", (q) => q.in("id", estratti).order("id")) : [];
        const drive = new Map(documenti.map((x) => [x.id, x.drive_id]));
        for (const x of righe) banche.set(x.id, { ...x, drive_id: drive.get(x.estratto_id) });
      }
      ppRighe = ppUnisci(movimenti.map((x) => ({ ...x, drive_id: originali.get(x.transaction_id) })), osservazioni, fatture, banche, riscontri);
      disegnaPaypal();
    } catch (err) {
      ppRighe = [];
      box.replaceChildren(el("p", { class: "msg" }, "Lettura PayPal non riuscita: " + err.message));
    }
  }
  function ppDettaglio(x, td) {
    const d = el("div", { class: "fp-dett" });
    const riga = (titolo, valore) => {
      if (valore !== null && valore !== undefined && valore !== "") d.append(el("p", {}, el("b", {}, titolo + " · "), valore));
    };
    riga("Transazione PayPal", x.transaction_id);
    riga("Stato API", x.stato ? ppEsito(x) + " (" + x.stato + ")" : ppEsito(x));
    riga("Tipo", x.tipo);
    riga("Codice evento", x.codice_evento);
    riga("Riferimento PayPal", x.paypal_reference_id);
    riga("Riferimento banca PayPal", x.bank_reference_id);
    riga("Riferimento fattura comunicato a PayPal", x.invoice_id);
    riga("Controparte", [x.controparte, x.email].filter(Boolean).join(" · "));
    riga("Lordo", ppImporto(x.lordo, x.valuta));
    riga("Tariffa", ppImporto(x.tariffa, x.valuta));
    riga("Netto", ppImporto(x.netto, x.valuta));
    for (const f of x.provviste) riga("Provvista documentata", [
      f.finanziamento_id, f.mezzo, ppImporto(f.importo_fondi, f.valuta_fondi), f.data_fondi && data(f.data_fondi)
    ].filter(Boolean).join(" · "));
    if (!x.provviste.length) riga("Provvista", "Collegamento da verificare");
    for (const b of x.banche) {
      riga("Movimento bancario", [b.id, b.data_contabile && data(b.data_contabile), b.importo != null && euro(b.importo)].filter(Boolean).join(" · "));
      if (b.drive_id) d.append(fpLink(b.drive_id, "Apri estratto bancario"));
    }
    if (!x.banche.length) riga("Movimento bancario", "Riscontro bancario da verificare");
    if (x.storico_fondi && !x.finanziamento_id.split(", ").includes(x.storico_fondi))
      riga("Provvista storica da verificare", x.storico_fondi);
    if (x.storico_banca && !x.banche.some((b) => b.id === x.storico_banca))
      riga("Movimento bancario storico da verificare", x.storico_banca);
    riga("Fonte PayPal", x.fonte);
    if (x.drive_id) d.append(fpLink(x.drive_id, "Apri estratto PayPal"));
    for (const f of x.fatture || []) {
      riga("Fattura collegata", [f.fornitore, f.numero, f.data && data(f.data)].filter(Boolean).join(" · "));
      if (f.drive_id) d.append(fpLink(f.drive_id, "Apri fattura " + (f.numero || "")));
      else if (f.documento_id) riga("Documento in archivio", f.documento_id);
    }
    if (!(x.fatture || []).length) riga("Fattura collegata", "Nessun collegamento documentato in questa vista");
    td.replaceChildren(d);
  }
  function disegnaPaypal() {
    const box = $("pay-corpo"); box.replaceChildren();
    const anni = [...new Set(["2026", ...ppRighe.map((x) => String(x.data || "").slice(0, 4)).filter(Boolean)])].sort().reverse();
    const tipi = [...new Set(ppRighe.map((x) => x.tipo).filter(Boolean))].sort();
    const stati = [...new Set(ppRighe.map(ppEsito))].sort();
    const sa = el("select", { "aria-label": "Anno" }, ...skOpzioni(anni, "Tutti gli anni"));
    const st = el("select", { "aria-label": "Tipo" }, ...skOpzioni(tipi, "Tutti i tipi"));
    const se = el("select", { "aria-label": "Stato" }, ...skOpzioni(stati, "Tutti gli stati"));
    const ce = el("input", { type: "search", placeholder: "ID, riferimento, fattura o controparte", autocomplete: "off", "aria-label": "Ricerca PayPal" });
    sa.value = ppAnno; st.value = ppTipo; se.value = ppStato; ce.value = ppCerca;
    const out = el("div", {});
    box.append(skFiltro(["Anno", sa], ["Tipo", st], ["Stato", se], ["Cerca", ce]), out);
    const tabella = (righe) => tabellaGC([
      { t: "Data", v: (x) => x.data ? data(x.data) : "Non disponibile" },
      { t: "Transazione", forte: true, v: (x) => x.transaction_id },
      { t: "Controparte", v: (x) => x.controparte || x.email || "–" },
      { t: "Tipo", v: (x) => x.tipo || x.codice_evento || "Da verificare" },
      { t: "Stato", v: (x) => etichettaGC(ppEsito(x), x.stato === "S" ? "fatto" : x.stato === "P" ? "giallo" : "neutro") },
      { t: "Netto", n: true, v: (x) => ppImporto(x.netto, x.valuta) },
    ], righe, { dettaglio: ppDettaglio });
    const vai = () => {
      ppAnno = sa.value; ppTipo = st.value; ppStato = se.value; ppCerca = ce.value;
      const q = ppCerca.trim().toLowerCase();
      const r = ppRighe.filter((x) => {
        if ((ppAnno && !String(x.data || "").startsWith(ppAnno)) || (ppTipo && x.tipo !== ppTipo) || (ppStato && ppEsito(x) !== ppStato)) return false;
        if (!q) return true;
        const riferimenti = [x.transaction_id, x.paypal_reference_id, x.bank_reference_id, x.invoice_id, x.finanziamento_id, x.storico_fondi, x.storico_banca,
          ...x.banche.flatMap((b) => [b.id, b.estratto_id]), x.codice_evento, x.controparte, x.email, ...(x.fatture || []).flatMap((f) => [f.numero, f.documento_id])];
        return riferimenti.some((v) => v != null && String(v).toLowerCase().includes(q));
      });
      out.replaceChildren();
      if (!r.length) { out.append(el("p", { class: "muted" }, "Nessun movimento PayPal con questi filtri.")); return; }
      const pendenti = r.filter((x) => x.stato === "P");
      const altri = r.filter((x) => x.stato !== "P");
      out.append(cifreGC([["Righe trovate", String(r.length)], ["In sospeso", String(pendenti.length)]]));
      const contabili = r.filter((x) => x.contabile);
      for (const valuta of new Set(contabili.map((x) => x.valuta))) {
        const gruppo = contabili.filter((x) => x.valuta === valuta);
        const somma = (campo, scegli) => gruppo.every((x) => x[campo] != null)
          ? ppImporto(gruppo.reduce((tot, x) => tot + scegli(Number(x[campo])), 0), valuta) : "Dato parziale";
        out.append(el("h3", {}, "Movimenti del conto · " + (valuta || "Valuta da verificare")), cifreGC([
          ["Entrate nette", somma("netto", (v) => Math.max(v, 0))],
          ["Uscite nette", somma("netto", (v) => Math.min(v, 0))],
          ["Tariffe", somma("tariffa", (v) => v)]
        ]));
      }
      if (pendenti.length) out.append(el("h3", {}, "Transazioni in sospeso"), tabella(pendenti));
      if (altri.length) out.append(el("h3", {}, "Altri movimenti PayPal"), tabella(altri));
    };
    [sa, st, se].forEach((s) => s.addEventListener("change", vai));
    ce.addEventListener("input", vai); vai();
  }

  // SOCI (dividendi, finanziamenti, prestiti)
  const SO_VISTE = [["movimenti", "Movimenti dei soci"], ["finanziamenti", "Finanziamenti e rimborsi"]];
  let soVista = "movimenti", soMov = [], soFin = [];
  const SO_NOMI = { distribuzione_utili: "Distribuzione di utili", finanziamento_socio: "Finanziamento dal socio", prestito_personale: "Prestito personale al socio", rimborso_finanziamento: "Rimborso del finanziamento", rimborso_prestito: "Rimborso del prestito" };
  const SO_L = lettureLazy({ movimenti: ["mov"], finanziamenti: ["fin"] }, {
    mov: () => db.from("movimenti_soci").select("*").order("data", { ascending: false, nullsFirst: false }).limit(1000),
    fin: () => db.from("finanziamenti_soci").select("*").order("data", { ascending: false }).limit(1000),
  }, { mov: (d) => { soMov = d; }, fin: (d) => { soFin = d; } });
  const soMostra = async () => { if (await SO_L.assicura(soVista)) disegnaSoci(); };
  async function caricaSoci() { avviso(""); SO_L.azzera(); soMov = []; soFin = []; await soMostra(); }
  function disegnaSoci() { skTabs("so-tabs", SO_VISTE, soVista, (k) => { soVista = k; }, soMostra); const box = $("so-corpo"); box.replaceChildren(); (soVista === "movimenti" ? soMovimenti : soFinanziamenti)(box); }
  function soMovimenti(box) {
    const per = new Map(); soMov.forEach((x) => { const k = x.socio + "|" + x.categoria; per.set(k, (per.get(k) || 0) + Number(x.importo || 0)); });
    box.append(cifreGC([["Utili distribuiti", euro(soMov.filter((x) => x.categoria === "distribuzione_utili").reduce((t, x) => t + Number(x.importo), 0))], ["Finanziamenti dai soci", euro(soMov.filter((x) => x.categoria === "finanziamento_socio").reduce((t, x) => t + Number(x.importo), 0))], ["Prestiti personali ai soci", euro(soMov.filter((x) => x.categoria === "prestito_personale").reduce((t, x) => t + Number(x.importo), 0))]]));
    box.append(tabellaGC([
      { t: "Data", v: (x) => (x.data ? data(x.data) : "senza data") },
      { t: "Socio", forte: true, v: (x) => x.socio },
      { t: "Cosa", v: (x) => SO_NOMI[x.categoria] || x.categoria },
      { t: "Causale", v: (x) => x.causale || "" },
      { t: "Importo", n: true, v: (x) => euro(x.importo) },
    ], soMov, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [x.periodo ? "Periodo " + x.periodo : "", x.fonte ? "fonte: " + x.fonte : "", x.nota || ""].filter(Boolean).join(" · ") || "Nessun altro dato."))); } }));
    box.append(el("p", { class: "muted" }, "Dove la data non è stata trovata nel documento il movimento è mostrato «senza data»: non ne ho scritta una."));
  }
  function soFinanziamenti(box) {
    const soci = [...new Set(soFin.map((x) => x.socio))].sort();
    box.append(tabellaGC([
      { t: "Socio", forte: true, v: (s) => s },
      { t: "Versato alla società", n: true, v: (s) => euro(soFin.filter((x) => x.socio === s && x.direzione === "finanziamento_da_socio").reduce((t, x) => t + Number(x.importo), 0)) },
      { t: "Restituito", n: true, v: (s) => euro(soFin.filter((x) => x.socio === s && x.direzione === "rimborso_a_socio").reduce((t, x) => t + Number(x.importo), 0)) },
      { t: "Ancora da restituire", n: true, v: (s) => el("b", {}, euro(soFin.filter((x) => x.socio === s).reduce((t, x) => t + (x.direzione === "finanziamento_da_socio" ? 1 : -1) * Number(x.importo), 0))) },
    ], soci));
    box.append(el("h3", {}, "Movimenti"));
    box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) },
      { t: "Socio", forte: true, v: (x) => x.socio },
      { t: "Direzione", v: (x) => (x.direzione === "finanziamento_da_socio" ? "dal socio alla società" : "dalla società al socio") },
      { t: "Importo", n: true, v: (x) => euro(x.importo) },
      { t: "Riferimento", v: (x) => x.riferimento || "" },
    ], soFin));
  }

  /* AVVISI E CARTELLE (19/11/2026): riscossione, atti pagati con F24, tributi locali */
  const AV_VISTE = [["riscossione", "Cartelle e avvisi"], ["rateizzi", "Rateizzi"], ["atti", "Atti pagati con F24"], ["locali", "Tributi locali"]];
  let avVista = "riscossione", avRis = [], avAtti = [], avLoc = [], avRz = [], avRate = [], avFam = "", avTipo = "", avCerca = "", avAnno = "";
  const avNome = (s) => (s || "senza tipo").replace(/_/g, " ");

  const AV_DOCUMENTI_PORTALE = {
    dettaglio_cartella: "Dettaglio della cartella",
    situazione_debitoria_portale: "Situazione debitoria",
    dettaglio_importi_portale: "Dettaglio degli importi",
  };
  const avDaPortale = (tipo) => Object.hasOwn(AV_DOCUMENTI_PORTALE, tipo);
  const avDocumenti = (x) => Array.isArray(x.documentiCartella) ? x.documentiCartella : [x];
  const avNumeroCartella = (numero) => {
    const cifre = String(numero || "").trim().replace(/[ .\/-]/g, "");
    return /^\d{20}$/.test(cifre) ? cifre : "";
  };
  const avDataAtto = (x) => x.sottotipo === "cartella_pagamento" ? x.data_notifica || x.data_atto : x.data_atto || x.data_notifica;
  const avApriDocumento = (x) => skOriginale(x, x.sottotipo === "cartella_pagamento" ? "Apri cartella" : avDaPortale(x.sottotipo) ? "Apri dettaglio scaricato" : "Apri documento");

  function avRaggruppaCartelle(righe) {
    const cartelle = new Map(), altri = [];
    for (const x of righe) {
      const numero = avNumeroCartella(x.numero_atto);
      if (!numero || (x.sottotipo !== "cartella_pagamento" && !avDaPortale(x.sottotipo))) {
        altri.push(x);
        continue;
      }
      if (!cartelle.has(numero)) cartelle.set(numero, []);
      cartelle.get(numero).push(x);
    }
    for (const [numero, documenti] of cartelle) {
      const intestatari = new Set(documenti.map((x) => x.codice_fiscale?.trim().toUpperCase()).filter(Boolean));
      if (intestatari.size > 1) {
        altri.push(...documenti);
        continue;
      }
      const atti = documenti.filter((x) => x.sottotipo === "cartella_pagamento");
      const principale = atti.find((x) => x.drive_id && x.completo) || atti.find((x) => x.drive_id) || atti[0] || documenti[0];
      const notifiche = new Set(documenti.map((x) => x.data_notifica).filter(Boolean));
      const notifica = principale.data_notifica || (notifiche.size === 1 ? [...notifiche][0] : null);
      altri.push({ ...principale, numero_atto: numero, data_notifica: notifica, documentiCartella: documenti });
    }
    return altri.sort((a, b) => (avDataAtto(b) || "").localeCompare(avDataAtto(a) || ""));
  }

  let avLegami = [], avLettere = [], avVersamenti = [], avScadenzeF24 = [], avDebiti = [], avStrada = new Set();
  const avHref = (id) => "#/s5/avvisi/" + encodeURIComponent(id);
  const avLettereDi = (protocollo) => avLettere.filter((x) => x.protocollo === protocollo);
  function avDocumentiPiano(protocollo) {
    const fonti = avLettereDi(protocollo);
    return el("div", {}, ...fonti.map((x) => skOriginale(x, fonti.length === 1 ? "Lettera di accoglimento" : "Lettera" + (x.importo_lettera ? " · " + euro(String(x.importo_lettera).replace(",", ".")) : ""))));
  }
  function avDebitiPiano(protocollo) {
    return el("div", {}, ...avLegami.filter((x) => x.protocollo === protocollo).map((x) =>
      el("p", {}, avRis.some((r) => r.numero_atto === x.numero_cartella) ? el("a", { href: avHref(x.numero_cartella) }, x.numero_cartella) : x.numero_cartella + " · originale da trovare",
        x.importo_cartella != null ? " · importo originario " + euro(x.importo_cartella) : "")
    ));
  }
  function avControlloCartella(x) {
    const raw = String(x.numero_atto || "").replace(/[ .\/-]/g, "");
    const numero = avNumeroCartella(raw) || (/^\d{17}$/.test(raw) ? raw + "000" : "");
    if (!numero || (!["cartella_pagamento", "avviso_addebito_inps", "scheda_avviso_cartella_inps"].includes(x.sottotipo) && !avDaPortale(x.sottotipo))) return "";
    const debito = avDebiti.find((d) => d.numero_cartella === numero);
    const legami = avLegami.filter((l) => l.numero_cartella === numero);
    return el("div", {},
      debito?.residuo_portale != null && debito.data_portale ? el("p", {}, "Residuo da prospetto · " + euro(debito.residuo_portale) + " al " + data(debito.data_portale)) : "",
      legami.length ? el("ul", {}, ...legami.map((l) => {
        const piano = avRz.find((p) => p.protocollo === l.protocollo);
        return el("li", {}, el("a", { href: avHref(l.protocollo) }, "Piano " + l.protocollo),
          piano ? " · " + piano.n_rate + " rate previste · " + piano.rate_pagate + " con prova collegata" : " · prospetto da verificare");
      })) : el("p", {}, debito?.rateizzata === true ? "Il portale indica una rateizzazione. Piano da collegare." : "Nessun piano di rate collegato.")
    );
  }
  const AV_L = lettureLazy({
    riscossione: ["ris", "legami", "debiti", "rz"], rateizzi: ["rz", "rate", "lettere", "legami", "ris"],
    atti: ["atti", "versamenti", "scadenzeF24", "ris"], locali: ["loc", "strada"],
  }, {
    ris: () => tutteLePagine(() => db.from("riscossione_elenco").select("*").order("data_atto", { ascending: false, nullsFirst: false }).order("documento_id")),
    atti: () => tutteLePagine(() => db.from("atti_riscossione").select("*").order("primo_versamento").order("codice_atto")),
    loc: () => tutteLePagine(() => db.from("tributi_locali_elenco").select("*").order("data_atto", { ascending: false, nullsFirst: false }).order("documento_id")),
    rz: () => tutteLePagine(() => db.from("riscossione_rateizzi_elenco").select("*").order("prima_scadenza", { ascending: false }).order("protocollo")),
    rate: () => tutteLePagine(() => db.from("riscossione_rate_stato").select("*").order("protocollo").order("n")),
    legami: () => tutteLePagine(() => db.from("riscossione_legami_cartella_operativo").select("*").order("protocollo").order("numero_cartella")),
    lettere: () => tutteLePagine(() => db.from("riscossione_lettere_operativo").select("*").order("protocollo").order("documento_id")),
    versamenti: () => tutteLePagine(() => db.from("riscossione_versamenti_operativo").select("*").order("codice_atto").order("data_versamento").order("documento_id")),
    scadenzeF24: () => tutteLePagine(() => db.from("riscossione_scadenze_f24_operativo").select("*").order("codice_atto").order("n")),
    debiti: () => tutteLePagine(() => db.from("cartelle_stato").select("numero_cartella,residuo_portale,data_portale,rateizzata").order("numero_cartella")),
    strada: () => tutteLePagine(() => db.from("verbali_ricevute_operativo").select("documento_id").order("documento_id")),
  }, {
    ris: (d) => { avRis = avRaggruppaCartelle(d.filter((x) => x.sottotipo !== "rateizzazione_accoglimento")); }, atti: (d) => { avAtti = d; }, loc: (d) => { avLoc = d; },
    rz: (d) => { avRz = d; }, rate: (d) => { avRate = d; }, legami: (d) => { avLegami = d; },
    lettere: (d) => { avLettere = d; }, versamenti: (d) => { avVersamenti = d; }, debiti: (d) => { avDebiti = d; },
    scadenzeF24: (d) => { avScadenzeF24 = d; },
    strada: (d) => { avStrada = new Set(d.filter((x) => x.documento_id).map((x) => x.documento_id)); },
  });
  const avMostra = async () => { if (await AV_L.assicura(avVista)) disegnaCartelle(); };
  async function caricaCartelle() {
    avviso(""); AV_L.azzera(); avRis = []; avAtti = []; avLoc = []; avRz = []; avRate = [];
    avLegami = []; avLettere = []; avVersamenti = []; avScadenzeF24 = []; avDebiti = []; avStrada = new Set();
    const kp = chiavePratica("avvisi");
    if (kp) { if (await AV_L.assicura(avVista, ["rz", "rate", "ris", "atti", "legami", "lettere", "versamenti", "scadenzeF24", "debiti"])) avPratica(kp); } else await avMostra();
  }
  // #/s5/avvisi/<codice>: rateizzazione (protocollo o cartella), cartella o avviso (numero atto, codice rateizzazione), atto pagato con F24 (codice atto)
  function avPratica(k) {
    const numero = avNumeroCartella(k);
    const stessaCartella = (x) => Array.isArray(x.documentiCartella) && x.numero_atto === numero;
    const esatta = numero && avRis.some(stessaCartella);
    const att = { chiave: k };
    const stessaPratica = (x) => avDocumenti(x).some((d) => corrispondePratica(d, att));
    if (!esatta && (avRz.some((x) => x.protocollo === k) || avLettere.some((x) => x.protocollo === k))) avVista = "rateizzi";
    else if (esatta) { avVista = "riscossione"; avFam = ""; avTipo = ""; avAnno = ""; avCerca = k; }
    else if (avAtti.some((x) => x.codice_atto === k)) avVista = "atti";
    else if (avRz.some((x) => corrispondePratica(x, att))) avVista = "rateizzi";
    else if (avRis.some(stessaPratica)) { avVista = "riscossione"; avFam = ""; avTipo = ""; avAnno = ""; avCerca = k; }
    else { disegnaCartelle(); nessunaPratica(k); return; }
    const pratica = avVista === "riscossione" ? { ...att, trova: esatta ? stessaCartella : stessaPratica } : att;
    if (!conPratica(pratica, disegnaCartelle)) { avCerca = ""; disegnaCartelle(); nessunaPratica(k); }
  }
  function disegnaCartelle() { skTabs("av-tabs", AV_VISTE, avVista, (k) => { avVista = k; avFam = ""; avTipo = ""; avCerca = ""; avAnno = ""; }, avMostra); const box = $("av-corpo"); box.replaceChildren(); ({ riscossione: avRiscossione, rateizzi: avRateizzi, atti: avAttiF24, locali: avLocali })[avVista](box); }
  function avRiscossione(box) {
    const documenti = avRis.flatMap(avDocumenti);
    const fam = [...new Set(documenti.map((x) => x.famiglia))].sort(), sf = el("select", { "aria-label": "Famiglia" }, ...skOpzioni(fam, "Tutte le famiglie")), st = el("select", { "aria-label": "Tipo di documento" }), ce = el("input", { type: "search", placeholder: "Numero atto o intestatario", autocomplete: "off", "aria-label": "Cerca" });
    const riempiTipi = () => { const tipi = [...new Set(documenti.filter((x) => !sf.value || x.famiglia === sf.value).map((x) => x.sottotipo))].sort(); st.replaceChildren(el("option", { value: "" }, "Tutti i tipi"), ...tipi.map((t) => el("option", { value: t || "" }, avNome(t)))); if (tipi.includes(avTipo)) st.value = avTipo; else avTipo = ""; };
    sf.value = avFam; riempiTipi(); box.append(skFiltro(["Famiglia", sf], ["Tipo", st], ["Cerca", ce])); ce.value = avCerca;
    const out = el("div", {}); box.append(out);
    const vai = () => { avFam = sf.value; avTipo = st.value; avCerca = ce.value; out.replaceChildren(); const q = avCerca.trim().toLowerCase();
      const numero = avNumeroCartella(q);
      const r = avRis.filter((x) => avDocumenti(x).some((d) =>
        (!avFam || d.famiglia === avFam) && (!avTipo || d.sottotipo === avTipo) &&
        (!q || (numero && x.numero_atto === numero) || [d.numero_atto, d.intestatario, d.codice_rateizzazione].join(" ").toLowerCase().includes(q))
      ));
      const conScad = r.filter((x) => x.scadenza && x.scadenza >= new Date().toISOString().slice(0, 10));
      out.append(cifreGC([["Pratiche e documenti", String(r.length)], ["Con scadenza futura", String(conScad.length)], ["Da completare (dati mancanti)", String(r.filter((x) => !x.completo).length)]]));
      if (r.length > 300) out.append(el("p", { class: "muted" }, "Mostro le prime 300 righe. Restringi la ricerca con i filtri."));
      out.append(tabellaGC([
        { t: "Data / notifica", v: (x) => avDataAtto(x) ? data(avDataAtto(x)) : "" },
        { t: "Tipo", forte: true, v: (x) => avNome(x.sottotipo) },
        { t: "Numero atto", v: (x) => x.numero_atto || "" },
        { t: "Importo", n: true, v: (x) => (x.importo_totale === null ? "" : euro(x.importo_totale)) },
        { t: "Residuo", n: true, v: (x) => (x.importo_residuo === null ? "" : euro(x.importo_residuo)) },
        { t: "Scadenza", v: (x) => (x.scadenza ? data(x.scadenza) : "") },
        { t: "Lettura", v: (x) => (x.completo ? "" : etichettaGC("incompleta", "giallo")) },
        { t: "Documenti", az: true, v: (x, mostra) => el("div", {},
          avApriDocumento(x),
          avDocumenti(x).length > 1 ? pulsanteGC("Tutti (" + avDocumenti(x).length + ")", mostra, "ghost") : "",
        ) },
      ], r.slice(0, 300), { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" },
        el("p", {}, [x.famiglia, x.ente_emittente ? "emesso da " + x.ente_emittente : "", x.ente_creditore ? "creditore " + x.ente_creditore : "", x.anno ? "anno " + x.anno : ""].filter(Boolean).join(" · ")),
        el("p", {}, [x.intestatario ? "Intestatario " + x.intestatario : "", x.codice_rateizzazione ? "rateizzazione " + x.codice_rateizzazione : "", x.numero_rate ? x.numero_rate + " rate" : "", x.data_notifica ? "notificato il " + data(x.data_notifica) : ""].filter(Boolean).join(" · ") || "Nessun altro dato letto."),
        x.campi_mancanti && x.campi_mancanti.length ? el("p", { class: "muted" }, "Dati non trovati nel documento: " + x.campi_mancanti.join(", ") + ".") : "", x.note_lettura ? el("p", { class: "muted" }, x.note_lettura) : "",
        avControlloCartella(x),
        avDocumenti(x).length > 1 ? el("ul", {}, ...avDocumenti(x).map((d) =>
          el("li", {}, (AV_DOCUMENTI_PORTALE[d.sottotipo] || avNome(d.sottotipo)) + (avDataAtto(d) ? " · " + data(avDataAtto(d)) : "") + " ", avApriDocumento(d))
        )) : "")); } }));
    };
    sf.addEventListener("change", () => { avTipo = ""; riempiTipi(); vai(); }); st.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }
  // RATEIZZI DELLA RISCOSSIONE (22/11/2026): piano rata per rata, letto dalla lettera di accoglimento
  function avRateizzi(box) {
    const scadute = avRz.reduce((t, x) => t + Number(x.rate_scadute_da_associare || 0), 0), pagate = avRz.reduce((t, x) => t + Number(x.rate_pagate || 0), 0);
    box.append(cifreGC([["Piani letti", String(avRz.length)], ["Rate pagate collegate", String(pagate)], ["Rate scadute senza pagamento collegato", String(scadute)]]));
    box.append(el("p", { class: "muted" }, "Le rate si leggono dalla lettera di accoglimento (Equitalia / Agenzia delle entrate-Riscossione). Una rata diventa «pagata» solo dopo aver visto il pagamento: movimento di banca, F24 o ricevuta del bollettino. Il piano non si carica se le cifre non quadrano."));
    const daVerificare = [...new Set(avLettere.map((x) => x.protocollo))].filter((p) => p && !avRz.some((x) => x.protocollo === p));
    if (daVerificare.length) {
      box.append(el("h3", {}, "Prospetti da verificare"), tabellaGC([
        { t: "Protocollo", forte: true, v: (x) => x.protocollo },
        { t: "Cartelle", v: (x) => avDebitiPiano(x.protocollo) },
        { t: "Lettere", az: true, v: (x) => avDocumentiPiano(x.protocollo) },
        { t: "Controllo", v: (x) => avLettereDi(x.protocollo).length > 1 ? "Versioni diverse da confrontare" : "Importi delle rate da verificare" },
      ], daVerificare.map((protocollo) => ({ protocollo }))));
    }
    if (!avRz.length) return;
    box.append(tabellaGC([
      { t: "Protocollo", forte: true, v: (x) => x.protocollo },
      { t: "Istanza del", v: (x) => (x.data_istanza ? data(x.data_istanza) : "") },
      { t: "Cartelle collegate", v: (x) => avDebitiPiano(x.protocollo) },
      { t: "Importo rateizzato", n: true, v: (x) => euro(x.importo_rateizzato) },
      { t: "Rate", n: true, v: (x) => x.n_rate + " (" + data(x.prima_scadenza) + " – " + data(x.ultima_scadenza) + ")" },
      { t: "Pagamenti collegati", v: (x) => etichettaGC(x.rate_pagate + " di " + x.n_rate, x.rate_pagate >= x.n_rate ? "fatto" : x.rate_scadute_da_associare ? "giallo" : "neutro") },
      { t: "Lettera", az: true, v: (x) => avDocumentiPiano(x.protocollo) },
    ], avRz, { dettaglio: (x, td) => { td.replaceChildren(); const rr = avRate.filter((y) => y.protocollo === x.protocollo), out = el("div", {});
      const pannello = el("div", {}), pagBox = el("div", {}), f24Prot = {};
      // rate pagate: data, importo e F24 collegato (solo lettura); se non c'è nulla lo dice
      const disegnaPagate = () => { pagBox.replaceChildren(); const pg = avRate.filter((y) => y.protocollo === x.protocollo && y.stato === "pagata");
        if (!pg.length) { pagBox.append(el("p", { class: "muted" }, "Rate pagate: nessun pagamento di rata collegato.")); return; }
        pagBox.append(el("p", {}, "Rate pagate: " + pg.length + " di " + x.n_rate));
        pagBox.append(tabellaGC([{ t: "Rata", v: (y) => y.n }, { t: "Pagata il", v: (y) => (y.pagata_il ? data(y.pagata_il) : "") }, { t: "Importo pagato", n: true, v: (y) => (y.importo_pagato === null || y.importo_pagato === undefined ? "" : euro(y.importo_pagato)) },
          { t: "Come", v: (y) => ({ banca: "banca", f24: "F24", bollettino: "bollettino", cassa: "cassa" }[y.via] || y.via || "") }, { t: "F24 collegato", v: (y) => (y.f24_id ? (f24Prot[y.f24_id] || "collegato") : "") }], pg)); };
      const leggiF24 = async () => { const ids = [...new Set(avRate.filter((y) => y.protocollo === x.protocollo && y.f24_id).map((y) => y.f24_id))]; if (ids.length) { const r = await db.from("f24_elenco").select("id,protocollo,data_versamento").in("id", ids); (r.data || []).forEach((f) => { f24Prot[f.id] = (f.protocollo || "F24") + (f.data_versamento ? " del " + data(f.data_versamento) : ""); }); } disegnaPagate(); };
      td.append(el("div", { class: "fp-dett" }, el("p", { class: "muted" }, "Totale delle rate " + euro(x.totale_piano) + ": comprende gli interessi di dilazione, che si sommano all'importo rateizzato di " + euro(x.importo_rateizzato) + "."), pagBox, out, pannello));
      const via = { banca: "banca", f24: "F24", bollettino: "bollettino", cassa: "cassa", altro: "altro" };
      const disegna = () => { out.replaceChildren(); out.append(tabellaGC([
        { t: "Rata", v: (y) => y.n }, { t: "Scadenza", v: (y) => data(y.scadenza) },
        { t: "Capitale e compensi", n: true, v: (y) => euro(Number(y.quota_capitale) + Number(y.quota_compensi) + Number(y.quota_mora)) },
        { t: "Interessi", n: true, v: (y) => euro(y.quota_interessi) }, { t: "Importo", n: true, v: (y) => euro(y.importo) },
        { t: "Pagamento", v: (y) => (y.stato === "pagata" ? etichettaGC("pagata " + (y.pagata_il ? data(y.pagata_il) : "") + " (" + (via[y.via] || "") + ")", "fatto") : etichettaGC(y.scaduta_senza_pagamento ? "da collegare" : "non ancora scaduta", y.scaduta_senza_pagamento ? "giallo" : "neutro")) },
        { t: "", az: true, v: (y) => { const b = el("button", { type: "button", class: "ghost" }, y.stato === "pagata" ? "Scollega" : "Collega"); b.addEventListener("click", () => (y.stato === "pagata" ? scollega(y) : apri(y))); return b; } },
      ], rr)); };
      const ricarica = async () => { const r = await db.from("riscossione_rate_stato").select("*").eq("protocollo", x.protocollo).order("n"); if (r.error) { avviso(r.error.message); return; }
        avRate = avRate.filter((y) => y.protocollo !== x.protocollo).concat(r.data || []).sort((a, b) => (a.protocollo === b.protocollo ? a.n - b.n : a.protocollo < b.protocollo ? -1 : 1)); pannello.replaceChildren(); disegna(); leggiF24(); };
      const scollega = async (y) => { const r = await db.rpc("riscossione_scollega_rata", { p_protocollo: y.protocollo, p_n: y.n }); if (r.error) { avviso(r.error.message); return; } await ricarica(); };
      const collega = async (y, vi, quando, importo, mov, f24, ric, nota) => { const r = await db.rpc("riscossione_collega_rata", { p_protocollo: y.protocollo, p_n: y.n, p_via: vi, p_pagata_il: quando, p_importo: importo, p_movimento: mov, p_f24: f24, p_ricevuta: ric, p_nota: nota || null }); if (r.error) { avviso(r.error.message); return; } await ricarica(); };
      const apri = async (y) => {
        pannello.replaceChildren(el("p", { class: "muted" }, "Cerco pagamenti con lo stesso importo (" + euro(y.importo) + ") vicino alla scadenza…"));
        const c = await db.rpc("riscossione_rata_candidati", { p_protocollo: y.protocollo, p_n: y.n }); if (c.error) { avviso(c.error.message); return; }
        const cand = c.data || [];
        pannello.replaceChildren(el("p", {}, "Rata " + y.n + " del " + data(y.scadenza) + ", " + euro(y.importo) + ". " + (cand.length ? "Pagamenti con lo stesso importo: guardali prima di collegare." : "Nessun pagamento con lo stesso importo in banca, F24 o ricevute. Se l'hai pagata con un bollettino, collega a mano dopo aver visto la ricevuta.")));
        if (cand.length) pannello.append(tabellaGC([{ t: "Fonte", v: (z) => z.fonte }, { t: "Data", v: (z) => (z.data ? data(z.data) : "") }, { t: "Importo", n: true, v: (z) => euro(z.importo) }, { t: "Descrizione", v: (z) => z.testo || "" },
          { t: "", az: true, v: (z) => { const b = el("button", { type: "button" }, "Collega"); b.addEventListener("click", () => collega(y, z.fonte === "banca" ? "banca" : z.fonte === "F24" ? "f24" : "bollettino", z.data, z.importo, z.fonte === "banca" ? Number(z.riferimento) : null, z.fonte === "F24" ? z.riferimento : null, z.fonte === "ricevuta" ? z.riferimento : null, null)); return b; } }], cand));
        const sv = el("select", { "aria-label": "Come è stata pagata" }, ...Object.entries(via).map(([k, n]) => el("option", { value: k }, n))), dd = el("input", { type: "date", "aria-label": "Data del pagamento" }), im = el("input", { type: "number", step: "0.01", value: y.importo, "aria-label": "Importo pagato" }), nt = el("input", { type: "text", placeholder: "Nota (per esempio numero del bollettino)", "aria-label": "Nota" });
        const ok = el("button", { type: "button" }, "Collega a mano"); ok.addEventListener("click", () => { if (!dd.value) { avviso("Scrivi la data del pagamento letta nel documento."); return; } collega(y, sv.value, dd.value, Number(im.value), null, null, null, nt.value); });
        pannello.append(el("details", {}, el("summary", {}, "Collega a mano (dopo aver visto la ricevuta)"), skFiltro(["Come", sv], ["Data", dd], ["Importo", im], ["Nota", nt]), ok));
      };
      disegna(); leggiF24();
    } }));
  }
  function avAttiF24(box) {
    box.append(cifreGC([["Atti con versamenti", String(avAtti.length)], ["Imposta pagata (cod. 9001)", euro(avAtti.reduce((t, x) => t + Number(x.imposta_9001 || 0), 0))], ["Sanzioni e interessi (9002)", euro(avAtti.reduce((t, x) => t + Number(x.sanzioni_interessi_9002 || 0), 0))], ["Da confermare", String(avAtti.filter((x) => x.da_confermare).length)]]));
    box.append(el("p", { class: "muted" }, "Pagamenti in F24 con codice atto (tributi 9001 e 9002): avvisi bonari, comunicazioni 36-bis, piani di rateazione. «Da confermare» = il codice atto è nei versamenti ma non ancora collegato a un avviso letto; «da associare» = manca l'avviso originale."));
    if (!avAtti.length) { box.append(el("p", { class: "muted" }, "Nessun atto letto.")); return; }
    box.append(tabellaGC([
      { t: "Codice atto", forte: true, v: (x) => x.codice_atto },
      { t: "Anno d'imposta", n: true, v: (x) => x.anno_imposta },
      { t: "F24", n: true, v: (x) => x.n_f24 },
      { t: "Primo versamento", v: (x) => (x.primo_versamento ? data(x.primo_versamento) : "") },
      { t: "Ultimo", v: (x) => (x.ultimo_versamento ? data(x.ultimo_versamento) : "") },
      { t: "Imposta (9001)", n: true, v: (x) => euro(x.imposta_9001) },
      { t: "Sanz. e int. (9002)", n: true, v: (x) => (x.sanzioni_interessi_9002 === null ? "" : euro(x.sanzioni_interessi_9002)) },
      { t: "Origine e versamenti", v: (x, mostra) => pulsanteGC("Verifiche", mostra, "ghost") },

    ], avAtti, { dettaglio: (x, td) => {
      const debiti = avRis.filter((d) => d.numero_atto === x.codice_atto && ["comunicazione_irregolarita","comunicazione_54bis_iva"].includes(d.sottotipo));
      const scadenze = avScadenzeF24.filter((r) => r.codice_atto === x.codice_atto);
      const perData = new Map();
      for (const v of avVersamenti.filter((r) => r.codice_atto === x.codice_atto)) {
        if (!perData.has(v.data_versamento)) perData.set(v.data_versamento, []);
        perData.get(v.data_versamento).push(v);
      }
      td.replaceChildren(el("div", { class: "fp-dett" },
        x.evidenza ? el("p", {}, x.evidenza) : "",
        debiti.length ? el("div", {}, ...debiti.map((d) => el("p", {}, "Avviso di origine ",
          skOriginale(d, "Apri avviso dell’Agenzia"), d.importo_totale == null ? "" : " · importo originario " + euro(d.importo_totale)
        ))) : el("p", {}, "Avviso di origine da collegare al codice atto."),
        scadenze.length ? el("div", {}, el("h3", {}, "Scadenze dal prospetto"),
          skOriginale({ drive_id: scadenze[0].piano_drive_id }, "Apri prospetto delle rate"),
          tabellaGC([
            { t: "Rata", v: (r) => r.n },
            { t: "Scadenza", v: (r) => data(r.scadenza) },
            { t: "Capitale", n: true, v: (r) => euro(r.capitale) },
            { t: "Interessi", n: true, v: (r) => euro(r.interessi) },
            { t: "Versamento corrispondente", v: (r) => r.data_versamento ? data(r.data_versamento) : "Prova da trovare" },
            { t: "Fonte", az: true, v: (r) => skOriginale(r, "Apri fonte F24") },
          ], scadenze)
        ) : el("p", {}, "Prospetto delle scadenze da trovare."),
        perData.size ? el("div", {}, el("h3", {}, "Versamenti e quietanze collegati"),
          el("ul", {}, ...[...perData].map(([giorno, prove]) => el("li", {},
            giorno ? data(giorno) : "Data da verificare",
            el("ul", {}, ...prove.map((p) => el("li", {},
              [p.fonte, p.imposta_9001 == null ? "" : "9001 " + euro(p.imposta_9001), p.sanzioni_9002 == null ? "" : "9002 " + euro(p.sanzioni_9002)].filter(Boolean).join(" · "), " ",
              skOriginale(p, "Apri fonte F24")
            )))
          )))) : el("p", {}, "Fonti dei versamenti da trovare.")
      ));
    } }));
  }
  function avLocali(box) {
    const fiscali = avLoc.filter((x) => !avStrada.has(x.documento_id));
    const fam = [...new Set(fiscali.map((x) => x.famiglia))].sort(), anni = [...new Set(fiscali.map((x) => x.anno).filter(Boolean))].sort().reverse().map(String);
    const sf = el("select", { "aria-label": "Famiglia" }, ...skOpzioni(fam, "Tutte le famiglie")), sa = el("select", { "aria-label": "Anno" }, ...skOpzioni(anni, "Tutti gli anni")), ce = el("input", { type: "search", placeholder: "Oggetto, numero o codice avviso", autocomplete: "off", "aria-label": "Cerca" });
    sf.value = avFam; sa.value = avAnno; ce.value = avCerca; box.append(skFiltro(["Famiglia", sf], ["Anno", sa], ["Cerca", ce]));
    const out = el("div", {});
    if (avStrada.size) box.append(el("p", {}, el("a", { href: "#/s8/verbali-dei-noleggi" }, "Vai alle ricevute delle sanzioni stradali")));
    box.append(out);
    const vai = () => { avFam = sf.value; avAnno = sa.value; avCerca = ce.value; out.replaceChildren(); const q = avCerca.trim().toLowerCase();
      const r = fiscali.filter((x) => (!avFam || x.famiglia === avFam) && (!avAnno || String(x.anno) === avAnno) && (!q || ((x.oggetto || "") + " " + (x.numero_atto || "") + " " + (x.codice_avviso || "")).toLowerCase().includes(q)));
      out.append(cifreGC([["Documenti letti", String(r.length)], ["Importo dei documenti con cifra", euro(r.reduce((t, x) => t + Number(x.importo_totale || 0), 0))], ["Da completare", String(r.filter((x) => !x.completo).length)]]));
      out.append(el("p", { class: "muted" }, r.length > 300 ? "Mostro i primi 300 documenti: restringi con i filtri." : "Tutti i documenti scelti."));
      out.append(tabellaGC([
        { t: "Data", v: (x) => { const d = x.data_pagamento || x.data_atto || x.scadenza; return d ? data(d) : ""; } },
        { t: "Documento", forte: true, v: (x) => avNome(x.sottotipo) },
        { t: "Tributo", v: (x) => x.tributo || "" },
        { t: "Anno", n: true, v: (x) => x.anno || "" },
        { t: "Importo", n: true, v: (x) => (x.importo_totale === null ? "" : euro(x.importo_totale)) },
        { t: "Esito", v: (x) => x.esito || "" },
        { t: "Originale", az: true, v: (x) => skOriginale(x) },
      ], r.slice(0, 300), { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [x.famiglia, x.ente_creditore ? "ente " + x.ente_creditore : "", x.oggetto || "", x.numero_atto ? "atto " + x.numero_atto : "", x.codice_avviso ? "codice avviso " + x.codice_avviso : "", x.intestatario ? "intestatario " + x.intestatario : ""].filter(Boolean).join(" · ")),
        x.scadenza ? el("p", {}, "Scadenza " + data(x.scadenza) + (x.importo_commissioni ? " · commissioni " + euro(x.importo_commissioni) : "") + ".") : "", x.note_lettura ? el("p", { class: "muted" }, x.note_lettura) : "")); } })); };
    sf.addEventListener("change", vai); sa.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }

  /* RICONCILIAZIONE: STIPENDI E DOCUMENTI (19/11/2026) */
  const RS_VISTE = [["anni", "Quadro per anno"], ["chiarire", "Pagamenti da chiarire"], ["escluse", "Escluse"]];
  let rsVista = "anni", rsCed = [], rsPag = [], rsAnno = "";
  const RS_L = lettureLazy({ anni: ["ced", "pag"], chiarire: ["pag"], escluse: ["pag"] }, {
    ced: () => tutteLePagine(() => db.from("paghe_cedolini").select("dipendente,anno,mese,dovuto,tipo_cedolino,drive_id").order("anno").order("mese").order("dipendente")),
    pag: () => tutteLePagine(() => db.from("paghe_pagamenti").select("*").order("data", { ascending: false }).order("partitario_id")),
  }, { ced: (d) => { rsCed = d; }, pag: (d) => { rsPag = d; } });
  const rsMostra = async () => { if (await RS_L.assicura(rsVista)) disegnaRiconcStip(); };
  async function caricaRiconcStip() { avviso(""); RS_L.azzera(); rsCed = []; rsPag = []; await rsMostra(); }
  function disegnaRiconcStip() { skTabs("rs-tabs", RS_VISTE, rsVista, (k) => { rsVista = k; rsAnno = ""; }, rsMostra); const box = $("rs-corpo"); box.replaceChildren(); ({ anni: rsAnni, chiarire: rsChiarire, escluse: rsEscluse })[rsVista](box); }
  const rsAttivi = () => rsPag.filter((x) => !x.escluso);
  function rsAnni(box) {
    const anni = [...new Set([...rsCed.map((x) => x.anno), ...rsAttivi().map((x) => Number(x.data.slice(0, 4)))])].sort((a, b) => b - a);
    const righe = anni.map((a) => { const ced = rsCed.filter((x) => x.anno === a), pag = rsAttivi().filter((x) => x.data.startsWith(String(a)));
      return { anno: a, cedolini: ced.length, dovuto: ced.reduce((t, x) => t + Number(x.dovuto || 0), 0), pagamenti: pag.length, pagato: pag.reduce((t, x) => t + Number(x.importo || 0), 0), senzaMov: pag.filter((x) => !x.movimento_id).length, daConf: pag.filter((x) => x.certezza !== "certo").length }; });
    const tot = (f) => righe.reduce((t, x) => t + x[f], 0);
    box.append(cifreGC([["Pagamenti con bonifico in banca", String(rsAttivi().filter((x) => x.movimento_id).length)], ["Senza movimento in banca", String(rsAttivi().filter((x) => !x.movimento_id).length)], ["Da confermare", String(rsAttivi().filter((x) => x.certezza !== "certo").length)], ["Escluse dal calcolo", String(rsPag.filter((x) => x.escluso).length)]]));
    box.append(tabellaGC([
      { t: "Anno", forte: true, v: (x) => x.anno }, { t: "Cedolini", n: true, v: (x) => x.cedolini }, { t: "Dovuto", n: true, v: (x) => euro(x.dovuto) }, { t: "Pagamenti", n: true, v: (x) => x.pagamenti }, { t: "Pagato", n: true, v: (x) => euro(x.pagato) },
      { t: "Senza banca", n: true, v: (x) => (x.senzaMov ? etichettaGC(String(x.senzaMov), "giallo") : "0") }, { t: "Da confermare", n: true, v: (x) => (x.daConf ? etichettaGC(String(x.daConf), "giallo") : "0") },
    ], righe));
    box.append(el("p", { class: "muted" }, "Totale dovuto " + euro(tot("dovuto")) + " · pagato " + euro(tot("pagato")) + ". Dovuto e pagato di un anno non si sottraggono: acconti, 13ª e 14ª, TFR, prestiti e pagamenti fatti in anni diversi li spostano. Il saldo vero, persona per persona, è nel Fascicolo paghe."));
    box.append(el("div", { class: "row" }, pulsanteGC("Apri il Fascicolo paghe ›", () => vaiA("s12/fascicolo-paghe"), "btn small")));
  }
  function rsRighePag(box, righe) {
    box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) }, { t: "Persona", forte: true, v: (x) => x.dipendente }, { t: "Importo", n: true, v: (x) => euro(x.importo) }, { t: "Causale", v: (x) => x.causale || "" },
      { t: "Prova", v: (x) => (x.movimento_id ? etichettaGC("bonifico in banca", "fatto") : x.prova_tipo ? etichettaGC(avNome(x.prova_tipo), "info") : etichettaGC("nessuna", "giallo")) },
      { t: "Certezza", v: (x) => (x.certezza === "certo" ? "certo" : etichettaGC(x.certezza || "da confermare", "giallo")) },
      { t: "Originale", az: true, v: (x) => (x.prova_drive_id ? fpLink(x.prova_drive_id, "Apri prova") : "") },
    ], righe, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [x.riferimento ? "Riferimento " + x.riferimento : "", x.mov_descrizione ? "movimento: " + x.mov_descrizione : "", x.fonti ? "fonti: " + x.fonti : ""].filter(Boolean).join(" · ") || "Nessun altro dato."), x.nota ? el("p", {}, x.nota) : "", x.motivo_esclusione ? el("p", {}, "Esclusa perché: " + x.motivo_esclusione) : "")); } }));
  }
  function rsChiarire(box) {
    const r = rsAttivi().filter((x) => !x.movimento_id || x.certezza !== "certo");
    box.append(cifreGC([["Pagamenti da chiarire", String(r.length)], ["Importo", euro(r.reduce((t, x) => t + Number(x.importo || 0), 0))], ["Senza movimento in banca", String(r.filter((x) => !x.movimento_id).length)], ["Da confermare", String(r.filter((x) => x.certezza !== "certo").length)]]));
    box.append(el("p", { class: "muted" }, "Pagamenti degli stipendi che non hanno un bonifico trovato in banca, oppure che aspettano la tua conferma. Il pagamento è comunque nel partitario: qui vedi con quale prova. Le domande aperte sono nei promemoria."));
    if (!r.length) { box.append(el("p", { class: "muted" }, "Tutti i pagamenti hanno il bonifico in banca e sono certi.")); return; }
    rsRighePag(box, r);
  }
  function rsEscluse(box) {
    const r = rsPag.filter((x) => x.escluso);
    box.append(cifreGC([["Pagamenti esclusi", String(r.length)], ["Importo", euro(r.reduce((t, x) => t + Number(x.importo || 0), 0))]]));
    box.append(el("p", { class: "muted" }, "Pagamenti presenti nei documenti ma lasciati fuori dal calcolo del dovuto, ognuno con il motivo (per esempio un bonifico poi riassegnato a un'altra persona)."));
    if (!r.length) { box.append(el("p", { class: "muted" }, "Nessun pagamento escluso.")); return; }
    rsRighePag(box, r);
  }

  const RD_VISTE = [["collegamenti", "Collegamenti"], ["attesi", "Documenti attesi"], ["ricevute", "Ricevute senza movimento"]];
  let rdVista = "collegamenti", rdColl = [], rdAttese = [], rdRic = [], rdEsito = "", rdFam = "", rdAnno = "";
  const RD_L = lettureLazy({ collegamenti: ["coll"], attesi: ["att"], ricevute: ["ric"] }, {
    coll: () => db.from("collegamenti_riepilogo").select("*").order("n", { ascending: false }).limit(200),
    att: () => db.from("attese_documentali_elenco").select("*").order("famiglia").order("periodo").limit(500),
    ric: () => tutteLePagine(() => db.from("bonifici_elenco").select("*").eq("sottotipo", "ricevuta_bonifico_banco_bpm").eq("trovato_in_banca", false).order("data_operazione", { ascending: false, nullsFirst: false }).order("documento_id")),
  }, { coll: (d) => { rdColl = d; }, att: (d) => { rdAttese = d; }, ric: (d) => { rdRic = d; } });
  const rdMostra = async () => { if (await RD_L.assicura(rdVista)) disegnaRiconcDoc(); };
  async function caricaRiconcDoc() { avviso(""); RD_L.azzera(); rdColl = []; rdAttese = []; rdRic = []; await rdMostra(); }
  function disegnaRiconcDoc() { skTabs("rd-tabs", RD_VISTE, rdVista, (k) => { rdVista = k; rdEsito = ""; rdFam = ""; rdAnno = ""; }, rdMostra); const box = $("rd-corpo"); box.replaceChildren(); ({ collegamenti: rdCollegamenti, attesi: rdAttesi, ricevute: rdRicevute })[rdVista](box); }
  const RD_TIPI = { movimento: "movimento bancario", documento: "documento", fattura: "fattura", prima_nota: "prima nota", f24: "F24", avviso: "avviso", ravvedimento: "ravvedimento", fascicolo_credito: "fascicolo del credito" };
  function rdCollegamenti(box) {
    const tot = rdColl.reduce((t, x) => t + Number(x.n), 0);
    box.append(cifreGC([["Collegamenti in totale", num(tot)], ["Tipi di collegamento", String(rdColl.length)]]));
    box.append(tabellaGC([
      { t: "Da", v: (x) => RD_TIPI[x.da_tipo] || x.da_tipo }, { t: "A", v: (x) => RD_TIPI[x.a_tipo] || x.a_tipo }, { t: "Relazione", forte: true, v: (x) => x.relazione }, { t: "Collegamenti", n: true, v: (x) => num(x.n) },
    ], rdColl));
    box.append(el("p", { class: "muted" }, "Ogni collegamento unisce due cose già lette dai documenti: per esempio un movimento della banca e la sua ricevuta di bonifico."));
  }
  const RD_ESITI = { candidato: ["trovato un candidato", "info"], non_trovato: ["non trovato", "rosso"], da_chiedere: ["da chiedere", "giallo"] };
  function rdAttesi(box) {
    const fam = [...new Set(rdAttese.map((x) => x.famiglia))].sort(), se = el("select", { "aria-label": "Esito" }, el("option", { value: "" }, "Tutti gli esiti"), ...Object.entries(RD_ESITI).map(([k, v]) => el("option", { value: k }, v[0]))), sf = el("select", { "aria-label": "Famiglia" }, ...skOpzioni(fam, "Tutte le famiglie"));
    se.value = rdEsito; sf.value = rdFam; box.append(skFiltro(["Esito", se], ["Famiglia", sf]));
    const out = el("div", {}); box.append(out);
    const vai = () => { rdEsito = se.value; rdFam = sf.value; out.replaceChildren(); const r = rdAttese.filter((x) => (!rdEsito || x.esito === rdEsito) && (!rdFam || x.famiglia === rdFam));
      out.append(cifreGC([["Documenti attesi", String(r.length)], ["Non trovati", String(r.filter((x) => x.esito === "non_trovato").length)], ["Da chiedere", String(r.filter((x) => x.esito === "da_chiedere").length)], ["Con un candidato", String(r.filter((x) => x.esito === "candidato").length)]]));
      out.append(tabellaGC([
        { t: "Famiglia", forte: true, v: (x) => avNome(x.famiglia) }, { t: "Periodo", v: (x) => x.periodo || "" }, { t: "Che cosa manca", v: (x) => x.attesa || "" },
        { t: "Esito", v: (x) => { const e = RD_ESITI[x.esito] || [x.esito || "", "neutro"]; return etichettaGC(e[0], e[1]); } },
        { t: "Candidati", az: true, v: (x) => { const b = el("span", { class: "row" }); lista(x.drive_ids).slice(0, 3).forEach((d, i) => b.append(fpLink(d, "Apri " + (i + 1)))); return b; } },
      ], r, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.note || "Nessuna nota."), lista(x.drive_ids).length > 3 ? el("p", { class: "muted" }, "Candidati in tutto: " + lista(x.drive_ids).length + ".") : "")); } })); };
    se.addEventListener("change", vai); sf.addEventListener("change", vai); vai();
  }
  function rdRicevute(box) {
    const anni = [...new Set(rdRic.map((x) => (x.data_operazione || "").slice(0, 4)).filter(Boolean))].sort().reverse(), sa = el("select", { "aria-label": "Anno" }, ...skOpzioni(anni, "Tutti gli anni")); sa.value = rdAnno; box.append(skFiltro(["Anno", sa]));
    const out = el("div", {}); box.append(out);
    const vai = () => { rdAnno = sa.value; out.replaceChildren(); const r = rdRic.filter((x) => !rdAnno || (x.data_operazione || "").startsWith(rdAnno));
      out.append(cifreGC([["Ricevute senza movimento", String(r.length)], ["Importo", euro(r.reduce((t, x) => t + Number(x.importo || 0), 0))]]));
      out.append(el("p", { class: "muted" }, "Ricevute di bonifico Banco BPM il cui codice MB non compare tra i movimenti dell'estratto conto: quasi sempre manca l'estratto di quel periodo. " + (r.length > 300 ? "Mostro le prime 300." : "")));
      out.append(tabellaGC([{ t: "Data", v: (x) => (x.data_operazione ? data(x.data_operazione) : "") }, { t: "Controparte", forte: true, v: (x) => x.controparte || "" }, { t: "Causale", v: (x) => x.causale || "" }, { t: "Importo", n: true, v: (x) => (x.importo === null ? "" : (x.direzione === "uscita" ? "−" : "") + euro(x.importo)) }, { t: "Rif.", v: (x) => x.riferimento || "" }, { t: "Originale", az: true, v: (x) => skOriginale(x, "Apri ricevuta") }], r.slice(0, 300))); };
    sa.addEventListener("change", vai); vai();
  }

  /* CATALOGHI FORNITORI (19/11/2026) */
  let cgForn = [], cgScelto = null, cgArt = [], cgSoloMerce = true, cgCercaF = "", cgStato = "", cgCercaA = "", cgSoloPrezzo = false;
  async function caricaCataloghi() {
    avviso(""); const r = await tutteLePagine(() => db.from("cataloghi_fornitori_riepilogo").select("*").order("denominazione"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } cgForn = r.data || []; cgScelto = null; disegnaCataloghi();
  }
  function disegnaCataloghi() { const box = $("cg-corpo"); box.replaceChildren(); (cgScelto ? cgCatalogo : cgFornitori)(box); }
  function cgFornitori(box) {
    const solo = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:6px", id: "cg-merce" }); solo.checked = cgSoloMerce;
    const ce = el("input", { type: "search", placeholder: "Cerca un fornitore", autocomplete: "off", "aria-label": "Cerca un fornitore" }); ce.value = cgCercaF;
    box.append(el("label", { style: "display:flex;align-items:center;margin:4px 0 8px", title: "Esclude bollette e servizi" }, solo, "Solo fornitori di merce"), skFiltro(["Cerca", ce]), pulsanteGC("Confronto prezzi ›", () => vaiA("s14/comparatore"), "btn small"));
    const out = el("div", {}); box.append(out);
    const vai = () => { cgSoloMerce = solo.checked; cgCercaF = ce.value; out.replaceChildren(); const q = cgCercaF.trim().toLowerCase();
      const r = cgForn.filter((x) => (!cgSoloMerce || x.stato_fornitore === "merce") && (!q || (x.denominazione || "").toLowerCase().includes(q))).sort((a, b) => b.articoli - a.articoli);
      out.append(cifreGC([["Fornitori", String(r.length)], ["Articoli", num(r.reduce((t, x) => t + Number(x.articoli), 0))], ["Associati a un nome nostro", num(r.reduce((t, x) => t + Number(x.associati), 0))], ["Da associare", num(r.reduce((t, x) => t + Number(x.da_associare), 0))]]));
      out.append(tabellaGC([
        { t: "Fornitore", forte: true, v: (x) => (x.denominazione || "").replace(/^"|"$/g, "") }, { t: "Articoli", n: true, v: (x) => num(x.articoli) }, { t: "Associati", n: true, v: (x) => num(x.associati) }, { t: "Da associare", n: true, v: (x) => num(x.da_associare) },
        { t: "Listino", v: (x) => (Number(x.righe_listino) ? etichettaGC(x.righe_listino + " righe", "fatto") : "") }, { t: "Ultimo acquisto", v: (x) => (x.ultima_data ? data(x.ultima_data) : "") },
        { t: "Azione", az: true, v: (x) => pulsanteGC("Apri il catalogo ›", () => { cgScelto = x; cgArt = []; cgStato = ""; cgCercaA = ""; cgSoloPrezzo = false; caricaCatalogoForn(); }, "btn small") },
      ], r.slice(0, 200), { clic: (x) => { cgScelto = x; cgArt = []; cgStato = ""; cgCercaA = ""; cgSoloPrezzo = false; caricaCatalogoForn(); } }));
      if (r.length > 200) out.append(el("p", { class: "muted" }, "Mostro i primi 200 fornitori: restringi con la ricerca.")); };
    solo.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }
  async function caricaCatalogoForn() {
    avviso(""); const box = $("cg-corpo"); box.replaceChildren(el("p", { class: "muted" }, "Carico il catalogo…"));
    const r = await tutteLePagine(() => db.from("cataloghi_fornitori_articoli").select("*").eq("soggetto_id", cgScelto.soggetto_id).order("descrizione").order("id"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); cgScelto = null; disegnaCataloghi(); return; } cgArt = r.data || []; disegnaCataloghi();
  }
  const cgDiff = (x) => { if (x.prezzo_confronto == null || x.prezzo_listino_base == null) return null; if (!x.unita_confronto || x.unita_confronto !== x.unita_listino_base) return null; const l = Number(x.prezzo_listino_base); return l > 0 ? (Number(x.prezzo_confronto) - l) / l * 100 : null; };
  function cgCatalogo(box) {
    const f = cgScelto; const indietro = el("button", { type: "button", class: "sec" }, "← Tutti i fornitori"); indietro.addEventListener("click", () => { cgScelto = null; disegnaCataloghi(); });
    box.append(el("div", { class: "row" }, indietro), el("h3", {}, (f.denominazione || "").replace(/^"|"$/g, "")));
    const ss = el("select", { "aria-label": "Stato" }, el("option", { value: "" }, "Tutti gli articoli"), el("option", { value: "associato" }, "Associati"), el("option", { value: "da_associare" }, "Da associare"), el("option", { value: "escluso" }, "Esclusi")), ce = el("input", { type: "search", placeholder: "Cerca un articolo", autocomplete: "off", "aria-label": "Cerca un articolo" });
    const sp = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:6px" }); sp.checked = cgSoloPrezzo; ss.value = cgStato; ce.value = cgCercaA;
    box.append(skFiltro(["Stato", ss], ["Cerca", ce]), el("label", { style: "display:flex;align-items:center;margin:4px 0 8px" }, sp, "Solo articoli con un prezzo pagato"));
    const out = el("div", {}); box.append(out);
    const vai = () => { cgStato = ss.value; cgCercaA = ce.value; cgSoloPrezzo = sp.checked; out.replaceChildren(); const q = cgCercaA.trim().toLowerCase();
      const r = cgArt.filter((x) => (!cgStato || x.stato === cgStato) && (!cgSoloPrezzo || x.prezzo_unitario != null) && (!q || ((x.descrizione || "") + " " + (x.nome_nostro || "")).toLowerCase().includes(q)));
      out.append(cifreGC([["Articoli", String(r.length)], ["Con prezzo pagato", String(r.filter((x) => x.prezzo_unitario != null).length)], ["Con prezzo di listino", String(r.filter((x) => x.prezzo_listino != null).length)], ["Da associare", String(r.filter((x) => x.stato === "da_associare").length)]]));
      out.append(el("p", { class: "muted" }, r.length > 300 ? "Mostro i primi 300 articoli: restringi con i filtri." : "Tutti gli articoli scelti."));
      out.append(tabellaGC([
        { t: "Articolo", forte: true, v: (x) => x.descrizione },
        { t: "Ultimo prezzo", n: true, v: (x) => (x.prezzo_unitario == null ? "—" : euro(x.prezzo_unitario) + (x.unita_prezzo ? " / " + x.unita_prezzo : "")) },
        { t: "Del", v: (x) => (x.data_prezzo ? data(x.data_prezzo) : "") },
        { t: "Listino", n: true, v: (x) => (x.prezzo_listino == null ? "" : euro(x.prezzo_listino) + (x.unita_listino ? " / " + x.unita_listino : "")) },
        { t: "Pagato vs listino", n: true, v: (x) => { const d = cgDiff(x); return d == null ? "" : etichettaGC((d > 0 ? "+" : "") + d.toLocaleString("it-IT", { maximumFractionDigits: 1 }) + " %", d > 2 ? "rosso" : d < -2 ? "fatto" : "neutro"); } },
        { t: "Nome nostro", v: (x) => (x.nome_nostro ? x.nome_nostro : x.stato === "escluso" ? etichettaGC("escluso", "neutro") : etichettaGC("da associare", "giallo")) },
        { t: "Acquistato", n: true, v: (x) => (x.righe ? x.righe + " volte" : "") },
      ], r.slice(0, 300), { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [x.fattura ? "Ultima fattura " + x.fattura : "", x.prima_data ? "primo acquisto " + data(x.prima_data) : "", x.ultima_data ? "ultimo " + data(x.ultima_data) : "", x.unita_misura ? "unità " + x.unita_misura : ""].filter(Boolean).join(" · ") || "Nessun altro dato."),
        x.prezzo_confronto != null ? el("p", {}, "Prezzo per confronto: " + euro(x.prezzo_confronto) + (x.unita_confronto ? " / " + x.unita_confronto : "") + (x.prezzo_listino_base != null ? " · listino " + euro(x.prezzo_listino_base) + (x.unita_listino_base ? " / " + x.unita_listino_base : "") + (x.data_listino ? " del " + data(x.data_listino) : "") : "") + ".") : "")); } })); };
    ss.addEventListener("change", vai); sp.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }

  /* ORDINI DEL LOCALE (19/11/2026): funzioni già nel database (ordine_crea, ordine_stato, ordine_pagamento) */
  const OL_VISTE = [["aperti", "Da fare"], ["pronto", "Pronti"], ["completato", "Completati"], ["annullato", "Annullati"]];
  const OL_METODI = [["contanti", "Contanti"], ["pos", "POS"], ["satispay", "Satispay"], ["paypal", "PayPal"], ["altro", "Altro"]];
  let olVista = "aperti", olGiorno = "", olOrdini = [], olRighe = new Map(), olProd = [], olSale = [], olForm = null;
  async function caricaOrdiniLocale() {
    avviso(""); if (!olGiorno) olGiorno = hrOggi(); $("ol-giorno").value = olGiorno;
    const [o, p, s] = await Promise.all([db.from("menu_ordini").select("*").eq("giorno", olGiorno).order("numero_giorno", { ascending: true }).limit(500), tutteLePagine(() => db.from("menu_vetrina").select("id,nome,categoria,prezzo_banco,prezzo_tavolo,visibilita").neq("visibilita", "nascosto").order("nome").order("id")), db.from("menu_sale").select("*").order("nome")]);
    const err = o.error || p.error || s.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    olOrdini = o.data || []; olProd = p.data || []; olSale = s.data || []; olRighe = new Map();
    if (olOrdini.length) { const r = await db.from("menu_ordini_righe").select("*").in("ordine_id", olOrdini.map((x) => x.id)).order("id"); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } (r.data || []).forEach((x) => { if (!olRighe.has(x.ordine_id)) olRighe.set(x.ordine_id, []); olRighe.get(x.ordine_id).push(x); }); }
    disegnaOrdiniLocale();
  }
  $("ol-giorno").addEventListener("change", () => { olGiorno = $("ol-giorno").value || hrOggi(); caricaOrdiniLocale(); });
  const olSposta = (d) => { const x = new Date(olGiorno + "T12:00:00"); x.setDate(x.getDate() + d); olGiorno = x.getFullYear() + "-" + String(x.getMonth() + 1).padStart(2, "0") + "-" + String(x.getDate()).padStart(2, "0"); caricaOrdiniLocale(); };
  $("ol-prec").addEventListener("click", () => olSposta(-1)); $("ol-succ").addEventListener("click", () => olSposta(1));
  const olIn = (x, v) => (v === "aperti" ? x.stato === "nuovo" || x.stato === "in_corso" : x.stato === v);
  function disegnaOrdiniLocale() {
    const t = $("ol-tabs"); t.replaceChildren();
    OL_VISTE.forEach(([k, n]) => { const c = olOrdini.filter((x) => olIn(x, k)).length; const b = el("button", { type: "button", class: k === olVista ? "on" : "" }, n + " (" + c + ")"); b.addEventListener("click", () => { olVista = k; disegnaOrdiniLocale(); }); t.append(b); });
    const box = $("ol-corpo"); box.replaceChildren();
    const nuovo = el("button", { type: "button" }, olForm ? "Chiudi il nuovo ordine" : "+ Nuovo ordine"); nuovo.addEventListener("click", () => { olForm = olForm ? null : { sala: "", tavolo: "", coperti: "", cliente: "", nota: "", righe: new Map(), pagato: false, metodo: "contanti", cerca: "", req: (window.crypto && crypto.randomUUID) ? crypto.randomUUID() : null }; disegnaOrdiniLocale(); });
    box.append(el("div", { class: "row" }, nuovo)); if (olForm) olFormDisegna(box);
    const aperti = olOrdini.filter((x) => x.stato === "nuovo" || x.stato === "in_corso"), incassato = olOrdini.filter((x) => x.pagato && x.stato !== "annullato").reduce((s, x) => s + Number(x.totale || 0), 0);
    box.append(cifreGC([["Ordini del giorno", String(olOrdini.length)], ["Da fare", String(aperti.length)], ["Incassato", euro(incassato)], ["Da incassare", euro(olOrdini.filter((x) => !x.pagato && x.stato !== "annullato").reduce((s, x) => s + Number(x.totale || 0), 0))]]));
    const r = olOrdini.filter((x) => olIn(x, olVista)); if (olVista !== "aperti") r.reverse();
    if (!r.length) { box.append(el("p", { class: "muted" }, olOrdini.length ? "Nessun ordine in questa vista." : "Nessun ordine in questo giorno.")); return; }
    box.append(tabellaGC([
      { t: "N.", forte: true, v: (x) => "#" + x.numero_giorno }, { t: "Ora", v: (x) => new Date(x.creato_il).toLocaleTimeString("it-IT", { hour: "2-digit", minute: "2-digit" }) },
      { t: "Dove", v: (x) => olDove(x) },
      { t: "Cosa", v: (x) => (olRighe.get(x.id) || []).map((y) => y.quantita + "× " + y.nome).join(", ") },
      { t: "Totale", n: true, v: (x) => euro(x.totale) },
      { t: "Pagamento", v: (x) => (x.stato === "annullato" ? "" : x.pagato ? etichettaGC("pagato · " + (x.metodo_pagamento || ""), "fatto") : etichettaGC("da pagare", "giallo")) },
      { t: "Stato", v: (x) => etichettaGC(olNomeStato(x.stato), x.stato === "annullato" ? "rosso" : x.stato === "completato" ? "fatto" : x.stato === "pronto" ? "info" : "giallo") },
      { t: "Azioni", az: true, v: (x) => olAzioni(x) },
    ], r, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, ...(olRighe.get(x.id) || []).map((y) => el("p", {}, y.quantita + " × " + y.nome + " · " + euro(y.prezzo) + (y.nota ? " · " + y.nota : ""))), x.nota ? el("p", {}, "Nota: " + x.nota) : "", x.annullato_motivo ? el("p", {}, "Annullato: " + x.annullato_motivo) : "", el("p", { class: "muted" }, "Fonte: " + (x.fonte === "cliente" ? "cliente" : "cassa") + (x.coperti ? " · coperti " + x.coperti : "")))); } }));
  }
  const olNomeStato = (s) => ({ nuovo: "nuovo", in_corso: "in preparazione", pronto: "pronto", completato: "consegnato", annullato: "annullato" })[s] || s;
  const olDove = (x) => { const sala = olSale.find((s) => s.id === x.sala_id); return (sala ? sala.nome : "Banco") + (x.tavolo ? " · tavolo " + x.tavolo : "") + (x.cliente ? " · " + x.cliente : ""); };
  async function olCambia(o, stato, motivo) { const r = await db.rpc("ordine_stato", { p_id: o.id, p_stato: stato, p_motivo: motivo || null }); if (r.error) { avviso("Non cambiato: " + r.error.message); return; } await caricaOrdiniLocale(); }
  function olAzioni(o) {
    const w = el("div", { class: "row", style: "justify-content:flex-start" });
    if (o.stato === "nuovo") w.append(pulsanteGC("Inizia", () => olCambia(o, "in_corso"), "btn small"));
    if (o.stato === "nuovo" || o.stato === "in_corso") w.append(pulsanteGC("Pronto", () => olCambia(o, "pronto"), "btn small"));
    if (o.stato === "pronto") w.append(pulsanteGC("Consegnato", () => olCambia(o, "completato"), "btn small"));
    if (o.stato !== "annullato" && !o.pagato) {
      const m = el("select", { "aria-label": "Come ha pagato", style: "min-height:40px" }, ...OL_METODI.map(([k, n]) => el("option", { value: k }, n)));
      w.append(m, pulsanteGC("Pagato", async () => { const r = await db.rpc("ordine_pagamento", { p_id: o.id, p_pagato: true, p_metodo: m.value }); if (r.error) { avviso("Non registrato: " + r.error.message); return; } await caricaOrdiniLocale(); }, "btn small"));
    }
    if (o.stato !== "annullato" && o.stato !== "completato") w.append(pulsanteGC("Annulla", () => { const motivo = window.prompt("Perché annulli l'ordine n. " + o.numero_giorno + "?"); if (!motivo || !motivo.trim()) return; olCambia(o, "annullato", motivo); }, "sec small"));
    return w;
  }
  function olPrezzo(p, sala) { return sala ? p.prezzo_tavolo : p.prezzo_banco; }
  function olFormDisegna(box) {
    const f = olForm, sale = olSale.filter((s) => s.ordini_abilitati), salaSel = sale.find((s) => s.id === f.sala) || null;
    const sel = el("select", { "aria-label": "Dove" }, el("option", { value: "" }, "Banco"), ...sale.map((s) => el("option", { value: s.id }, s.nome))); sel.value = f.sala;
    const tav = el("input", { type: "text", value: f.tavolo, maxlength: "20", autocomplete: "off", "aria-label": "Tavolo" }), cop = el("input", { type: "text", inputmode: "numeric", value: f.coperti, autocomplete: "off", "aria-label": "Coperti" }), cli = el("input", { type: "text", value: f.cliente, maxlength: "60", autocomplete: "off", "aria-label": "Nome del cliente" }), nota = el("input", { type: "text", value: f.nota, maxlength: "200", autocomplete: "off", "aria-label": "Nota" });
    sel.addEventListener("change", () => { f.sala = sel.value; disegnaOrdiniLocale(); });
    [[tav, "tavolo"], [cop, "coperti"], [cli, "cliente"], [nota, "nota"]].forEach(([c, k]) => c.addEventListener("input", () => { f[k] = c.value; riepilogo(); }));
    const dove = el("div", { class: "fp-filtri" }, el("div", {}, el("label", {}, "Dove"), sel), ...(salaSel ? [el("div", {}, el("label", {}, "Tavolo"), tav), el("div", {}, el("label", {}, "Coperti"), cop)] : []), el("div", {}, el("label", {}, "Cliente (facoltativo)"), cli), el("div", {}, el("label", {}, "Nota (facoltativa)"), nota));
    const cer = el("input", { type: "search", placeholder: "Cerca un prodotto", value: f.cerca, autocomplete: "off", "aria-label": "Cerca un prodotto" });
    const rie = el("div", { class: "card" }), lista = el("div", {});
    const totale = () => { let t = 0; f.righe.forEach((q, id) => { const p = olProd.find((x) => x.id === id); const pr = p ? olPrezzo(p, salaSel) : null; if (pr != null) t += Number(pr) * q; }); if (salaSel && salaSel.coperto_attivo && Number(f.coperti) > 0 && Number(salaSel.coperto_importo) > 0) t += Number(salaSel.coperto_importo) * Number(f.coperti); return t; };
    function riepilogo() { rie.replaceChildren(); const righe = [...f.righe.entries()].filter(([, q]) => q > 0);
      rie.append(el("b", {}, righe.length ? "Nell'ordine: " + righe.length + " prodotti · totale " + euro(totale()) : "Nell'ordine: ancora niente"), ...righe.map(([id, q]) => { const p = olProd.find((x) => x.id === id); return el("p", { class: "muted", style: "margin:2px 0" }, q + " × " + (p ? p.nome : "prodotto") + " · " + euro(Number(olPrezzo(p || {}, salaSel) || 0) * q)); })); }
    function prodotti() { lista.replaceChildren(); const q = cer.value.trim().toLowerCase(); f.cerca = cer.value;
      const r = olProd.filter((p) => !q || (p.nome || "").toLowerCase().includes(q) || (p.categoria || "").toLowerCase().includes(q)).slice(0, 40);
      if (!r.length) { lista.append(el("p", { class: "muted" }, "Nessun prodotto trovato.")); return; }
      r.forEach((p) => { const pr = olPrezzo(p, salaSel), bloccato = p.visibilita === "esaurito" || pr == null, qta = f.righe.get(p.id) || 0;
        const val = el("b", { style: "min-width:28px;text-align:center" }, String(qta)), meno = el("button", { type: "button", class: "sec", "aria-label": "Una in meno", style: "min-height:44px;min-width:44px" }, "−"), piu = el("button", { type: "button", "aria-label": "Una in più", style: "min-height:44px;min-width:44px" }, "+");
        if (bloccato) { meno.disabled = true; piu.disabled = true; }
        meno.addEventListener("click", () => { const n = Math.max(0, (f.righe.get(p.id) || 0) - 1); if (n) f.righe.set(p.id, n); else f.righe.delete(p.id); val.textContent = String(n); riepilogo(); });
        piu.addEventListener("click", () => { const n = (f.righe.get(p.id) || 0) + 1; f.righe.set(p.id, n); val.textContent = String(n); riepilogo(); });
        lista.append(el("div", { class: "inv", style: "grid-template-columns:1fr auto;align-items:center" }, el("div", {}, el("b", {}, p.nome), el("div", { class: "muted" }, (p.categoria || "") + " · " + (pr == null ? "senza prezzo " + (salaSel ? "tavolo" : "banco") : euro(pr)) + (p.visibilita === "esaurito" ? " · esaurito" : ""))), el("div", { class: "row", style: "gap:6px;flex-wrap:nowrap" }, meno, val, piu))); }); }
    cer.addEventListener("input", prodotti);
    const pag = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:6px" }); pag.checked = f.pagato;
    const met = el("select", { "aria-label": "Come ha pagato" }, ...OL_METODI.map(([k, n]) => el("option", { value: k }, n))); met.value = f.metodo; met.disabled = !f.pagato;
    pag.addEventListener("change", () => { f.pagato = pag.checked; met.disabled = !pag.checked; }); met.addEventListener("change", () => { f.metodo = met.value; });
    const crea = el("button", { type: "button" }, "Crea l'ordine");
    crea.addEventListener("click", async () => {
      const righe = [...f.righe.entries()].filter(([, q]) => q > 0).map(([id, q]) => ({ prodotto_id: id, quantita: q })); if (!righe.length) { avviso("Aggiungi almeno un prodotto."); return; }
      if (!confirm("Creare l'ordine da " + euro(totale()) + (salaSel ? " per " + salaSel.nome + (f.tavolo ? ", tavolo " + f.tavolo : "") : " al banco") + (f.pagato ? ", già pagato" : "") + "?")) return;
      crea.disabled = true; const r = await db.rpc("ordine_crea", { p_righe: righe, p_sala: f.sala || null, p_tavolo: f.tavolo || null, p_cliente: f.cliente || null, p_nota: f.nota || null, p_coperti: Number(f.coperti) > 0 ? Number(f.coperti) : null, p_pagato: f.pagato, p_metodo: f.pagato ? f.metodo : null, p_request: f.req, p_fonte: "cassa" });
      if (r.error) { crea.disabled = false; avviso("Non creato: " + r.error.message); return; }
      olForm = null; olGiorno = hrOggi(); await caricaOrdiniLocale(); avviso("Ordine n. " + (r.data && r.data.numero_giorno ? r.data.numero_giorno : "") + " creato" + (r.data && r.data.gia_creato ? " (era già stato creato)" : "") + ".");
    });
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, "Nuovo ordine alla cassa"), dove, el("label", {}, "Prodotti"), cer, lista, rie, el("label", { style: "display:flex;align-items:center;margin:8px 0" }, pag, "Ha già pagato"), el("div", { class: "fp-filtri" }, el("div", {}, el("label", {}, "Come ha pagato"), met)), el("div", { class: "row", style: "margin-top:10px" }, crea)));
    prodotti(); riepilogo();
  }

  /* BILANCIO E PIANO DEI CONTI (19/11/2026): stampe «BILANCIO 4 SEZIONI» dello studio */
  const BL_VISTE = [["patrimoniale", "Stato patrimoniale"], ["economico", "Conto economico"], ["confronto", "Confronto tra anni"], ["depositati", "Bilanci depositati"]];
  const blLatoNome = (sez, lato) => (sez === "patrimoniale" ? (lato === "sx" ? "Attività" : "Passività") : (lato === "sx" ? "Costi" : "Ricavi"));
  const blPeriodo = (b) => "Esercizio " + b.esercizio + " · al " + data(b.periodo_al) + (b.periodo_al && !b.periodo_al.endsWith("-12-31") ? " (parziale)" : "") + " · stampa " + (b.data_stampa ? data(b.data_stampa) : "senza data");
  let blVista = "patrimoniale", blDocs = [], blDoc = "", blRighe = new Map(), blLiv = 1, blConf = null;
  async function caricaBilancio() {
    avviso(""); const r = await db.from("bilanci_4sezioni_elenco").select("*").order("periodo_al", { ascending: false }).order("data_stampa", { ascending: false }).limit(50);
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } blDocs = r.data || []; blConf = null;
    const ok = blDocs.filter((x) => x.quadra); if (!ok.find((x) => x.documento_id === blDoc)) blDoc = ok.length ? ok[0].documento_id : "";
    await caricaBilancioDoc();
  }
  async function caricaBilancioDoc() {
    if (blDoc && !blRighe.has(blDoc)) { const r = await tutteLePagine(() => db.from("bilancio_conti").select("*").eq("documento_id", blDoc).order("riga").order("lato")); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } blRighe.set(blDoc, r.data || []); }
    disegnaBilancio();
  }
  function disegnaBilancio() {
    const sc = $("bl-scelta"); sc.replaceChildren(); const ok = blDocs.filter((x) => x.quadra), no = blDocs.filter((x) => !x.quadra);
    if (blVista === "depositati") { skTabs("bl-tabs", BL_VISTE, blVista, (k) => { blVista = k; }, disegnaBilancio); const bx = $("bl-corpo"); bx.replaceChildren(); blDepositati(bx); return; }
    if (!ok.length) { sc.append(el("p", { class: "muted" }, "Nessuna stampa del bilancio è stata letta con sicurezza.")); $("bl-tabs").replaceChildren(); $("bl-corpo").replaceChildren(); return; }
    const sel = el("select", { "aria-label": "Quale stampa" }, ...ok.map((x) => el("option", { value: x.documento_id }, blPeriodo(x)))); sel.value = blDoc; sel.addEventListener("change", () => { blDoc = sel.value; caricaBilancioDoc(); });
    sc.append(skFiltro(["Stampa dello studio", sel]));
    skTabs("bl-tabs", BL_VISTE, blVista, (k) => { blVista = k; }, disegnaBilancio);
    const box = $("bl-corpo"); box.replaceChildren();
    const b = blDocs.find((x) => x.documento_id === blDoc); if (blVista === "confronto") blConfronto(box); else blSezione(box, b);
    if (no.length) { box.append(el("h3", {}, "Stampe non lette")); box.append(el("p", { class: "muted" }, "Queste stampe non quadrano con i loro totali: non ho salvato nessuna riga per non mostrare cifre sbagliate."));
      box.append(tabellaGC([{ t: "Stampa", forte: true, v: (x) => (x.esercizio ? "Esercizio " + x.esercizio : "Senza esercizio") + (x.periodo_al ? " · al " + data(x.periodo_al) : "") }, { t: "Stampata il", v: (x) => (x.data_stampa ? data(x.data_stampa) : "") }, { t: "Esito", v: (x) => etichettaGC("non letta", "giallo") }, { t: "Originale", az: true, v: (x) => skOriginale(x, "Apri la stampa") }], no)); }
  }
  function blSezione(box, b) {
    const eco = blVista === "economico", righe = (blRighe.get(blDoc) || []).filter((x) => x.sezione === blVista);
    const l1 = el("select", { "aria-label": "Quanto dettaglio" }, el("option", { value: "1" }, "Conti principali"), el("option", { value: "2" }, "Fino ai gruppi"), el("option", { value: "9" }, "Tutti i conti")); l1.value = String(blLiv); l1.addEventListener("change", () => { blLiv = Number(l1.value); disegnaBilancio(); });
    box.append(skFiltro(["Dettaglio", l1]));
    if (b.esercizio <= 2019) box.append(el("p", { class: "muted" }, "Questa stampa usa l'impianto dei conti precedente (fino al 2019): i codici non sono confrontabili con quelli dal 2021."));
    box.append(cifreGC(eco ? [["Totale costi", euro(b.tot_costi)], ["Totale ricavi", euro(b.tot_ricavi)], ["Utile del periodo", euro(b.utile)]] : [["Totale attività", euro(b.tot_attivita)], ["Totale passività", euro(b.tot_passivita)], ["Utile del periodo", euro(b.utile)]]));
    box.append(el("p", { class: "muted" }, "Quadra con i totali stampati nel documento" + (b.drive_id ? "." : ".") + " "), el("div", { class: "row" }, skOriginale(b, "Apri la stampa dello studio")));
    ["sx", "dx"].forEach((lato) => { const r = righe.filter((x) => x.lato === lato && x.livello <= blLiv); box.append(el("h3", {}, blLatoNome(blVista, lato) + " (" + r.length + " conti)"));
      box.append(tabellaGC([{ t: "Codice", v: (x) => x.codice }, { t: "Conto", forte: true, v: (x) => el("span", { style: "padding-left:" + (x.livello - 1) * 14 + "px" }, x.descrizione) }, { t: "Saldo", n: true, v: (x) => (x.livello === 1 ? el("b", {}, euro(x.saldo_finale)) : euro(x.saldo_finale)) }], r, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, "Saldo non rettificato " + euro(x.saldo_non_rettificato) + (x.rettifiche != null ? " · rettifiche " + euro(x.rettifiche) : "") + " · saldo finale " + euro(x.saldo_finale) + "."))); } })); });
  }
  async function blConfronto(box) {
    const out = el("div", {}); box.append(out);
    const anni = blDocs.filter((x) => x.quadra && x.esercizio >= 2021 && x.periodo_al && x.periodo_al.endsWith("-12-31")).sort((a, z) => (a.periodo_al < z.periodo_al ? -1 : 1));
    if (anni.length < 2) { out.append(el("p", { class: "muted" }, "Servono almeno due esercizi completi letti per il confronto.")); return; }
    if (!blConf) { out.append(el("p", { class: "muted" }, "Carico il confronto…")); const r = await tutteLePagine(() => db.from("bilancio_conti").select("documento_id,sezione,lato,codice,livello,descrizione,saldo_finale").in("documento_id", anni.map((x) => x.documento_id)).eq("livello", 1).order("sezione").order("lato").order("codice")); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } blConf = r.data || []; if (blVista !== "confronto") return; out.replaceChildren(); }
    const chiavi = new Map(); blConf.forEach((x) => { const k = x.sezione + "|" + x.lato + "|" + x.codice; if (!chiavi.has(k)) chiavi.set(k, { sezione: x.sezione, lato: x.lato, codice: x.codice, descrizione: x.descrizione, per: new Map() }); chiavi.get(k).per.set(x.documento_id, x.saldo_finale); });
    const righe = [...chiavi.values()].sort((a, z) => (a.sezione + a.lato + a.codice < z.sezione + z.lato + z.codice ? -1 : 1));
    out.append(el("p", { class: "muted" }, "Conti principali negli esercizi completi (al 31/12) dal 2021, con lo stesso impianto dei conti (le stampe 2017 e 2019 usano altri codici e non sono messe a confronto). Una cella vuota vuol dire che il conto non compare in quell'anno. Il codice può cambiare significato tra un anno e l'altro: controlla sempre il nome."));
    out.append(tabellaGC([{ t: "Dove", v: (x) => blLatoNome(x.sezione, x.lato) }, { t: "Conto", forte: true, v: (x) => x.codice + " " + x.descrizione }, ...anni.map((a) => ({ t: String(a.esercizio), n: true, v: (x) => (x.per.has(a.documento_id) ? euro(x.per.get(a.documento_id)) : "") }))], righe));
  }

  /* Bilanci depositati in Camera di Commercio (letti dai PDF e dai file XBRL), messi a confronto con le stampe dello studio */
  let blDep = null, blDepScelto = "", blDepVoci = new Map();
  async function blDepositati(box) {
    const out = el("div", {}); box.append(out);
    if (!blDep) { out.append(el("p", { class: "muted" }, "Carico i bilanci depositati…")); const r = await db.from("bilanci_depositati_elenco").select("*").order("data_chiusura", { ascending: false }).order("letto_il", { ascending: false }).limit(100); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } blDep = r.data || []; }
    out.replaceChildren();
    const ok = blDep.filter((x) => x.quadra), unici = new Map(); ok.forEach((x) => { if (!unici.has(x.data_chiusura)) unici.set(x.data_chiusura, x); });
    const doc = [...unici.values()]; if (!doc.length) { out.append(el("p", { class: "muted" }, "Nessun bilancio depositato è stato letto con sicurezza.")); return; }
    /* un valore per anno: vale quello del bilancio di quell'anno; se manca, quello dell'anno precedente stampato nel bilancio dell'anno dopo */
    const anni = new Map(); doc.forEach((x) => { anni.set(x.data_chiusura, { al: x.data_chiusura, attivo: x.tot_attivo, utile: x.utile, fonte: "bilancio dell'anno", x }); });
    doc.forEach((x) => { if (x.data_precedente && !anni.has(x.data_precedente)) anni.set(x.data_precedente, { al: x.data_precedente, attivo: x.tot_attivo_prec, utile: x.utile_prec, fonte: "colonna anno precedente di " + x.data_chiusura.slice(0, 4), x }); });
    const serie = [...anni.values()].sort((a, z) => (a.al < z.al ? 1 : -1));
    out.append(cifreGC([["Anni letti", String(serie.length)], ["Da", serie[serie.length - 1].al.slice(0, 4)], ["A", serie[0].al.slice(0, 4)]]));
    out.append(el("p", { class: "muted" }, "Sono i bilanci depositati al Registro Imprese. Importi in euro interi, come nel deposito. Ogni lettura è accettata solo se attivo e passivo coincidono e le sezioni A, B, C, D sommano al totale attivo. Se lo stesso anno è depositato più volte, mostro una sola copia."));
    out.append(el("h3", {}, "Anno per anno"));
    const studio = new Map(blDocs.filter((x) => x.quadra && x.periodo_al && x.periodo_al.endsWith("-12-31")).map((x) => [x.periodo_al, x]));
    out.append(tabellaGC([{ t: "Anno", forte: true, v: (x) => x.al.slice(0, 4) }, { t: "Totale attivo", n: true, v: (x) => (x.attivo == null ? "" : euro(x.attivo)) }, { t: "Utile", n: true, v: (x) => (x.utile == null ? "" : euro(x.utile)) },
      { t: "Utile nella stampa dello studio", n: true, v: (x) => (studio.has(x.al) ? euro(studio.get(x.al).utile) : "") },
      { t: "Differenza", n: true, v: (x) => { const st = studio.get(x.al); if (!st || x.utile == null || st.utile == null) return ""; const d = Number(x.utile) - Number(st.utile); return Math.abs(d) <= 1 ? etichettaGC("uguale", "fatto") : etichettaGC(euro(d), "giallo"); } },
      { t: "Dove l'ho letto", v: (x) => x.fonte }], serie));
    out.append(el("p", { class: "muted" }, "Il confronto con lo studio c'è solo per gli anni di cui ho letto la stampa completa (al 31/12). Una differenza non dice chi ha ragione: dice solo dove guardare."));
    const sel = el("select", { "aria-label": "Quale bilancio" }, ...doc.map((x) => el("option", { value: x.documento_id }, "Esercizio " + x.data_chiusura.slice(0, 4) + " · al " + data(x.data_chiusura)))); if (!doc.find((x) => x.documento_id === blDepScelto)) blDepScelto = doc[0].documento_id; sel.value = blDepScelto;
    const dett = el("div", {}); sel.addEventListener("change", () => { blDepScelto = sel.value; mostra(); });
    out.append(el("h3", {}, "Le voci di un bilancio"), skFiltro(["Bilancio depositato", sel]), dett);
    async function mostra() {
      dett.replaceChildren(); const d = doc.find((x) => x.documento_id === blDepScelto); if (!d) return;
      if (!blDepVoci.has(d.documento_id)) { dett.append(el("p", { class: "muted" }, "Carico le voci…")); const r = await tutteLePagine(() => db.from("bilancio_depositato_voci").select("*").eq("documento_id", d.documento_id).eq("attiva", true).order("sezione").order("riga")); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } blDepVoci.set(d.documento_id, r.data || []); dett.replaceChildren(); }
      const v = blDepVoci.get(d.documento_id), an1 = d.data_chiusura.slice(0, 4), an0 = d.data_precedente ? d.data_precedente.slice(0, 4) : "anno prima";
      dett.append(skOriginale(d, "Apri il bilancio depositato") || "");
      [["patrimoniale", "Stato patrimoniale"], ["economico", "Conto economico"]].forEach(([sez, nome]) => { const r = v.filter((x) => x.sezione === sez); dett.append(el("h3", {}, nome));
        if (!r.length) { dett.append(el("p", { class: "muted" }, "Nessuna voce salvata.")); return; }
        dett.append(tabellaGC([{ t: "Voce", forte: true, v: (x) => (x.titolo ? el("b", {}, x.etichetta) : x.etichetta) }, { t: an1, n: true, v: (x) => (x.importo == null ? "" : euro(x.importo)) }, { t: an0, n: true, v: (x) => (x.importo_prec == null ? "" : euro(x.importo_prec)) }], r)); });
      if (d.note && d.note.includes("XBRL")) dett.append(el("p", { class: "muted" }, "Questo bilancio è nel file ufficiale XBRL: mostro i totali e le voci principali, non ogni riga."));
    }
    mostra();
  }

  let pcRighe = [], pcSez = "", pcLiv = "2", pcCerca = "", pcImp = "attuale";
  async function caricaPianoConti() {
    avviso(""); const r = await tutteLePagine(() => db.from("piano_dei_conti_elenco").select("*").order("sezione", { ascending: false }).order("codice").order("lato"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } pcRighe = r.data || []; disegnaPianoConti();
  }
  function disegnaPianoConti() {
    const box = $("pc-corpo"); box.replaceChildren();
    const si = el("select", { "aria-label": "Impianto dei conti" }, el("option", { value: "attuale" }, "Impianto attuale (dal 2021)"), el("option", { value: "precedente" }, "Impianto precedente (2017–2019)")); si.value = pcImp;
    const ss = el("select", { "aria-label": "Quale parte" }, el("option", { value: "" }, "Stato patrimoniale e conto economico"), el("option", { value: "patrimoniale" }, "Solo stato patrimoniale"), el("option", { value: "economico" }, "Solo conto economico")), sl = el("select", { "aria-label": "Quanto dettaglio" }, el("option", { value: "1" }, "Conti principali"), el("option", { value: "2" }, "Fino ai gruppi"), el("option", { value: "9" }, "Tutti i conti")), ce = el("input", { type: "search", placeholder: "Codice o nome del conto", autocomplete: "off", "aria-label": "Cerca un conto" });
    ss.value = pcSez; sl.value = pcLiv; ce.value = pcCerca; box.append(skFiltro(["Impianto", si], ["Parte", ss], ["Dettaglio", sl], ["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { pcImp = si.value; pcSez = ss.value; pcLiv = sl.value; pcCerca = ce.value; out.replaceChildren(); const q = pcCerca.trim().toLowerCase(); const base = pcRighe.filter((x) => x.impianto === pcImp);
      const r = base.filter((x) => (!pcSez || x.sezione === pcSez) && x.livello <= Number(pcLiv) && (!q || (x.codice + " " + x.descrizione).toLowerCase().includes(q)));
      out.append(cifreGC([["Conti in elenco", String(base.length)], ["Conti principali", String(base.filter((x) => x.livello === 1).length)], ["Mostrati", String(r.length)]]));
      out.append(el("p", { class: "muted" }, pcImp === "attuale" ? "Impianto usato dallo studio dal 2021 (letto dalle stampe 2021, 2022, 2023, 2024 e 2025)." : "Impianto usato fino al 2019 (letto dalle stampe 2017 e 2019): i codici hanno un altro significato rispetto a quelli di oggi, per esempio 31 era «Disponibilità liquide»."));
      out.append(tabellaGC([
        { t: "Codice", v: (x) => x.codice }, { t: "Conto", forte: true, v: (x) => el("span", { style: "padding-left:" + (x.livello - 1) * 14 + "px" }, x.descrizione) },
        { t: "Dove", v: (x) => blLatoNome(x.sezione, x.lato) }, { t: "Ultimo saldo", n: true, v: (x) => euro(x.ultimo_saldo) },
        { t: "Al", v: (x) => (x.ultimo_periodo ? data(x.ultimo_periodo) : "") }, { t: "Anni", v: (x) => (x.anni || []).join(", ") },
      ], r.slice(0, 400)));
      if (r.length > 400) out.append(el("p", { class: "muted" }, "Mostro i primi 400 conti: restringi con la ricerca.")); };
    si.addEventListener("change", vai); ss.addEventListener("change", vai); sl.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }

  /* ARCHIVIO SALARI E CONTROLLI (19/11/2026): 13 schede del menu su un solo pannello */
  const HC_VISTE = [["pannello", "Pannello"], ["diagnostica", "Diagnostica"], ["impostazioni", "Impostazioni"], ["riepilogo", "Riepilogo salari"], ["controllare", "Da controllare"], ["documenti", "Documenti azienda"], ["estratti", "Estratti"], ["finanziari", "Rapporti finanziari"], ["consulente", "Consulente"], ["pagamenti", "Pagamenti"], ["prove", "Prove bancarie"], ["acquisizioni", "Acquisizioni"]];
  const HC_MAP = { "pannello-hr": "pannello", "diagnostica-hr": "diagnostica", "impostazioni-hr": "impostazioni", "riepilogo-salari": "riepilogo", "da-controllare": "controllare", "documenti-azienda": "documenti", "verifica-estratti": "estratti", "rapporti-finanziari": "finanziari", "consulente": "consulente", "riconciliazione-pagamenti": "pagamenti", "prove-bancarie": "prove", "acquisizioni-bancarie": "acquisizioni", "riconciliazione-estratti": "estratti" };
  let hcVista = "pannello", hcD = null, hcCerca = "", hcAnno = "";
  // Ogni scheda legge solo le sue fonti (tappa 2, 23/11/2026), una volta sola: prima erano 15 letture all'apertura, con cedolini e pagamenti interi.
  const HC_SERVE = { pannello: ["pers", "ced", "pag", "rich", "miss", "sedi", "docs"], diagnostica: ["pers", "ced", "pag", "rich", "sedi"], impostazioni: ["pers", "sedi", "turni", "codici"], riepilogo: ["ced", "pag"], controllare: ["ced", "pag"], documenti: ["docs"], estratti: ["conti", "pag"], finanziari: ["pers", "rec", "soci"], consulente: ["cons", "inv"], pagamenti: ["pag"], prove: ["pag"], acquisizioni: ["acq"] };
  const HC_LEGGI = {
    pers: () => db.from("anagrafica_collaboratori").select("*").order("nominativo").limit(500),
    ced: () => tutteLePagine(() => db.from("paghe_cedolini").select("dipendente,dipendente_id,anno,mese,dovuto,tipo_cedolino,drive_id").order("anno").order("mese").order("dipendente")),
    pag: () => tutteLePagine(() => db.from("paghe_pagamenti").select("*").order("data", { ascending: false }).order("partitario_id")),
    rich: () => db.from("richieste_assenza").select("id,dipendente_id,stato,creata_il").eq("stato", "in attesa").limit(500),
    miss: () => db.from("missioni").select("id,stato,dal").eq("stato", "programmata").limit(500),
    sedi: () => db.from("sedi").select("*").order("nome").limit(100),
    turni: () => db.from("turni_tipi").select("*").order("nome").limit(100),
    codici: () => db.from("presenze_codici").select("*").limit(100),
    docs: () => tutteLePagine(() => db.from("documenti_senza_persona").select("documento_id,categoria,anno_riferimento,drive_id,creato_il").order("categoria").order("documento_id")),
    soci: () => db.from("movimenti_soci").select("socio,categoria,data,importo,causale").in("categoria", ["prestito_personale", "rimborso_prestito"]).limit(500),
    rec: () => db.from("recuperi_acconto_cedolino").select("*").order("anno").order("mese").limit(500),
    inv: () => db.from("presenze_invii").select("*").order("mese", { ascending: false }).limit(100),
    cons: () => tutteLePagine(() => db.from("presenze_consulente_ultimo").select("dipendente_id,data,documento_id,drive_id").order("data")),
    conti: () => db.from("conti_riepilogo").select("*").limit(100),
    acq: () => tutteLePagine(() => db.from("bonifici_elenco").select("sottotipo,gruppo,data_operazione,importo,direzione,drive_id,documento_id").eq("gruppo", "Stipendi: distinte ed esiti").order("data_operazione", { ascending: false, nullsFirst: false })),
  };
  let hcCaricati = new Set();
  async function hcAssicura() {
    const mancano = (HC_SERVE[hcVista] || []).filter((k) => !hcCaricati.has(k));
    const r = await Promise.all(mancano.map((k) => HC_LEGGI[k]()));
    const err = r.find((x) => x.error); if (err) { avviso("Lettura non riuscita: " + err.error.message); return false; }
    mancano.forEach((k, n) => { hcD[k] = r[n].data || []; hcCaricati.add(k); }); return true;
  }
  const hcMostra = async () => { if (await hcAssicura()) disegnaHrControlli(); };
  async function caricaHrControlli() {
    avviso(""); hcVista = HC_MAP[ricorda("scheda_s22")] || "pannello"; hcCerca = ""; hcAnno = "";
    hcD = { pers: [], ced: [], pag: [], rich: [], miss: [], sedi: [], turni: [], codici: [], docs: [], soci: [], rec: [], inv: [], cons: [], conti: [], acq: [] }; hcCaricati = new Set();
    await hcMostra();
  }
  function disegnaHrControlli() { skTabs("hc-tabs", HC_VISTE, hcVista, (k) => { hcVista = k; hcCerca = ""; hcAnno = ""; }, hcMostra); const box = $("hc-corpo"); box.replaceChildren(); ({ pannello: hcPannello, diagnostica: hcDiagnostica, impostazioni: hcImpostazioni, riepilogo: hcRiepilogo, controllare: hcControllare, documenti: hcDocumenti, estratti: hcEstratti, finanziari: hcFinanziari, consulente: hcConsulente, pagamenti: hcPagamenti, prove: hcProve, acquisizioni: hcAcquisizioni })[hcVista](box); }
  const hcAttivi = () => hcD.pers.filter((x) => x.attivo), hcAttivi_ = hcAttivi;
  const hcPagAttivi = () => hcD.pag.filter((x) => !x.escluso), hcDaChiarire = () => hcPagAttivi().filter((x) => !x.movimento_id || x.certezza !== "certo");
  const hcDoppi = () => { const m = new Map(); hcD.ced.filter((x) => x.tipo_cedolino === "mensile").forEach((x) => { const k = (x.dipendente_id || x.dipendente) + "|" + x.anno + "|" + x.mese; if (!m.has(k)) m.set(k, []); m.get(k).push(x); }); return [...m.values()].filter((v) => v.length > 1); };
  const hcLink = (testo, h) => pulsanteGC(testo, () => vaiA(h), "sec small");
  function hcPannello(box) {
    const at = hcAttivi(), oggi = hrOggi(), dc = hcDaChiarire();
    box.append(cifreGC([["Collaboratori attivi", String(at.length)], ["Senza PIN per il portale", String(at.filter((x) => !x.pin_impostato).length)], ["Richieste di assenza in attesa", String(hcD.rich.length)], ["Missioni programmate", String(hcD.miss.length)]]));
    const voci = [
      ["Pagamenti degli stipendi da chiarire", dc.length, "s3/riconc-stipendi", dc.length ? "giallo" : "fatto"], ["Cedolini mensili doppi (stesso mese, stessa persona)", hcDoppi().length, "s12/fascicolo-paghe", hcDoppi().length ? "rosso" : "fatto"],
      ["Contratti scaduti", at.filter((x) => x.contratto_scaduto_il).length, "s11/contratti", at.some((x) => x.contratto_scaduto_il) ? "giallo" : "fatto"], ["Richieste di assenza da decidere", hcD.rich.length, "s11/ferie", hcD.rich.length ? "giallo" : "fatto"],
      ["Documenti del personale senza persona", hcD.docs.length, "s22/documenti-azienda", hcD.docs.length ? "giallo" : "fatto"], ["Sedi senza posizione (per le timbrature)", hcD.sedi.filter((x) => x.lat == null || x.lon == null).length + (hcD.sedi.length ? 0 : 1), "s11/timbrature", hcD.sedi.some((x) => x.lat != null && x.lon != null) ? "fatto" : "giallo"]];
    box.append(el("h3", {}, "Da guardare"));
    box.append(tabellaGC([{ t: "Cosa", forte: true, v: (x) => x[0] }, { t: "Quanti", n: true, v: (x) => etichettaGC(String(x[1]), x[3]) }, { t: "Azione", az: true, v: (x) => hcLink("Apri ›", x[2]) }], voci));
    box.append(el("p", { class: "muted" }, "Oggi è " + data(oggi) + ". Ultimo cedolino letto: " + (hcD.ced.length ? (() => { const u = hcD.ced[hcD.ced.length - 1]; return MESI[u.mese - 1] + " " + u.anno; })() : "nessuno") + "."));
  }
  function hcDiagnostica(box) {
    const at = hcAttivi(), orfani = [...new Set(hcD.ced.filter((x) => !x.dipendente_id).map((x) => x.dipendente))];
    const treMesi = new Date(); treMesi.setMonth(treMesi.getMonth() - 3); const lim = treMesi.toISOString().slice(0, 10);
    const sette = new Date(); sette.setDate(sette.getDate() - 7);
    const ctrl = [
      ["Attivi senza codice fiscale", at.filter((x) => !x.codice_fiscale).map((x) => x.nominativo)], ["Attivi senza PIN", at.filter((x) => !x.pin_impostato).map((x) => x.nominativo)],
      ["Attivi senza cedolino negli ultimi 3 mesi", at.filter((x) => !x.ultimo_cedolino || x.ultimo_cedolino < lim).map((x) => x.nominativo)], ["Contratti scaduti", at.filter((x) => x.contratto_scaduto_il).map((x) => x.nominativo + " (dal " + data(x.contratto_scaduto_il) + ")")],
      ["Nomi dei cedolini senza persona in Anagrafica", orfani], ["Cedolini mensili doppi", hcDoppi().map((v) => v[0].dipendente + " " + v[0].mese + "/" + v[0].anno)],
      ["Pagamenti senza bonifico e senza prova", hcPagAttivi().filter((x) => !x.movimento_id && !x.prova_drive_id).map((x) => x.dipendente + " " + data(x.data) + " " + euro(x.importo))],
      ["Richieste di assenza in attesa da più di 7 giorni", hcD.rich.filter((x) => new Date(x.creata_il) < sette).map((x) => "richiesta n. " + x.id)], ["Sedi senza posizione", hcD.sedi.filter((x) => x.lat == null).map((x) => x.nome)]];
    box.append(tabellaGC([{ t: "Controllo", forte: true, v: (x) => x[0] }, { t: "Problemi", n: true, v: (x) => etichettaGC(x[1].length ? String(x[1].length) : "nessuno", x[1].length ? "giallo" : "fatto") }],
      ctrl, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x[1].length ? x[1].slice(0, 40).join(" · ") + (x[1].length > 40 ? " …" : "") : "Tutto a posto."))); } }));
  }
  function hcImpostazioni(box) {
    const voceImp = (titolo, lista, tabella, vuoto, link) => { if (lista.length) box.append(el("h3", {}, titolo), tabella(), el("div", { class: "row" }, link)); else box.append(el("div", { class: "row", style: "align-items:center" }, el("b", {}, titolo), el("span", { class: "muted" }, vuoto), link)); };
    voceImp("Sedi per le timbrature", hcD.sedi, () => tabellaGC([{ t: "Sede", forte: true, v: (x) => x.nome }, { t: "Posizione", v: (x) => (x.lat != null ? x.lat + ", " + x.lon : etichettaGC("manca", "giallo")) }, { t: "Raggio", n: true, v: (x) => (x.raggio_m ? x.raggio_m + " m" : "") }, { t: "Stato", v: (x) => (x.attiva ? "attiva" : "non attiva") }], hcD.sedi), "Nessuna sede impostata.", hcLink("Imposta le sedi ›", "s11/timbrature"));
    voceImp("Tipi di turno", hcD.turni, () => tabellaGC([{ t: "Turno", forte: true, v: (x) => x.nome }, { t: "Orario", v: (x) => String(x.inizio).slice(0, 5) + "–" + String(x.fine).slice(0, 5) }, { t: "Stato", v: (x) => (x.attivo ? "attivo" : "non attivo") }], hcD.turni), "Nessun tipo di turno creato.", hcLink("Crea i turni ›", "s11/turni"));
    box.append(el("div", { class: "row", style: "align-items:center" }, el("b", {}, "Accesso al portale"), el("span", { class: "muted" }, hcAttivi().filter((x) => x.pin_impostato).length + " attivi su " + hcAttivi().length + " hanno il PIN."), hcLink("PIN in Anagrafica ›", "s11/anagrafica"), hcLink("Portale ›", "s13/portale-collaboratori")));
    box.append(el("h3", {}, "Codici delle presenze")); box.append(tabellaGC([{ t: "Codice", forte: true, v: (x) => x.codice }, { t: "Significato", v: (x) => x.voce || "" }, { t: "Certezza", v: (x) => (x.certo ? "certo" : etichettaGC("da confermare", "giallo")) }], hcD.codici));
    box.append(el("p", { class: "muted" }, "Come è impostato il personale. Qui si guarda soltanto: ogni voce si cambia nella sua pagina."));
  }
  function hcRiepilogo(box) {
    const per = new Map(); const dai = (x) => { const n = x.dipendente_id || x.dipendente; if (!per.has(n)) per.set(n, { n: x.dipendente, ced: 0, dovuto: 0, pag: 0, pagato: 0, ultimoC: null, ultimoP: null }); return per.get(n); };
    hcD.ced.forEach((x) => { const o = dai(x); o.ced++; o.dovuto += Number(x.dovuto || 0); const k = x.anno * 100 + x.mese; if (!o.ultimoC || k > o.ultimoC) o.ultimoC = k; });
    hcPagAttivi().forEach((x) => { const o = dai(x); o.pag++; o.pagato += Number(x.importo || 0); if (!o.ultimoP || x.data > o.ultimoP) o.ultimoP = x.data; });
    const r = [...per.values()].sort((a, b) => (a.n < b.n ? -1 : 1)); const tot = (f) => r.reduce((t, x) => t + x[f], 0);
    box.append(cifreGC([["Persone", String(r.length)], ["Cedolini letti", String(tot("ced"))], ["Dovuto (cedolini)", euro(tot("dovuto"))], ["Pagato", euro(tot("pagato"))]]));
    box.append(tabellaGC([{ t: "Persona", forte: true, v: (x) => x.n }, { t: "Cedolini", n: true, v: (x) => x.ced }, { t: "Dovuto", n: true, v: (x) => euro(x.dovuto) }, { t: "Pagamenti", n: true, v: (x) => x.pag }, { t: "Pagato", n: true, v: (x) => euro(x.pagato) },
      { t: "Ultimo cedolino", v: (x) => (x.ultimoC ? MESI[(x.ultimoC % 100) - 1] + " " + Math.floor(x.ultimoC / 100) : "") }, { t: "Ultimo pagamento", v: (x) => (x.ultimoP ? data(x.ultimoP) : "") }], r));
    box.append(el("p", { class: "muted" }, "Dovuto e pagato non si sottraggono: acconti, 13ª e 14ª, TFR e prestiti li spostano. Il saldo vero è nel Fascicolo paghe."), el("div", { class: "row" }, hcLink("Fascicolo paghe ›", "s12/fascicolo-paghe")));
  }
  function hcControllare(box) {
    const dc = hcDaChiarire(), dop = hcDoppi(), es = hcD.pag.filter((x) => x.escluso);
    box.append(cifreGC([["Pagamenti da chiarire", String(dc.length)], ["Cedolini doppi", String(dop.length)], ["Pagamenti esclusi", String(es.length)]]));
    box.append(el("h3", {}, "Pagamenti da chiarire")); box.append(dc.length ? hcTabPag(dc.slice(0, 200)) : el("p", { class: "muted" }, "Nessuno."));
    box.append(el("h3", {}, "Cedolini mensili doppi")); box.append(dop.length ? tabellaGC([{ t: "Persona", forte: true, v: (v) => v[0].dipendente }, { t: "Mese", v: (v) => MESI[v[0].mese - 1] + " " + v[0].anno }, { t: "Cedolini", n: true, v: (v) => v.length }, { t: "Importi", v: (v) => v.map((x) => euro(x.dovuto)).join(" · ") }, { t: "Originali", az: true, v: (v) => { const b = el("span", { class: "row" }); v.forEach((x, i) => { if (x.drive_id) b.append(fpLink(x.drive_id, "Apri " + (i + 1))); }); return b; } }], dop) : el("p", { class: "muted" }, "Nessun cedolino doppio."));
    box.append(el("h3", {}, "Pagamenti esclusi dal calcolo")); box.append(es.length ? hcTabPag(es) : el("p", { class: "muted" }, "Nessuno."));
  }
  function hcTabPag(righe) {
    return tabellaGC([{ t: "Data", v: (x) => data(x.data) }, { t: "Persona", forte: true, v: (x) => x.dipendente }, { t: "Importo", n: true, v: (x) => euro(x.importo) }, { t: "Causale", v: (x) => x.causale || "" },
      { t: "Prova", v: (x) => (x.movimento_id ? etichettaGC("bonifico in banca", "fatto") : x.prova_tipo ? etichettaGC(avNome(x.prova_tipo), "info") : etichettaGC("nessuna", "giallo")) }, { t: "Certezza", v: (x) => (x.certezza === "certo" ? "certo" : etichettaGC(x.certezza || "da confermare", "giallo")) },
      { t: "Originale", az: true, v: (x) => (x.prova_drive_id ? fpLink(x.prova_drive_id, "Apri prova") : "") }], righe, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [x.riferimento ? "Riferimento " + x.riferimento : "", x.mov_descrizione ? "movimento: " + x.mov_descrizione : "", x.fonti ? "fonti: " + x.fonti : ""].filter(Boolean).join(" · ") || "Nessun altro dato."), x.nota ? el("p", {}, x.nota) : "", x.motivo_esclusione ? el("p", {}, "Esclusa perché: " + x.motivo_esclusione) : "")); } });
  }
  function hcDocumenti(box) {
    const g = new Map(); hcD.docs.forEach((x) => { if (!g.has(x.categoria)) g.set(x.categoria, []); g.get(x.categoria).push(x); }); const r = [...g.entries()].sort((a, b) => b[1].length - a[1].length);
    box.append(cifreGC([["Documenti senza persona", String(hcD.docs.length)], ["Categorie", String(r.length)]]));
    box.append(el("p", { class: "muted" }, "Documenti del personale che riguardano la società e non una persona (prospetti, fogli presenze, elenchi): nel testo non c'è un codice fiscale di un solo collaboratore. Si riconoscono dal contenuto, non dal nome del file."));
    box.append(tabellaGC([{ t: "Categoria", forte: true, v: (x) => x[0] }, { t: "Documenti", n: true, v: (x) => x[1].length }, { t: "Anni", v: (x) => [...new Set(x[1].map((d) => d.anno_riferimento).filter(Boolean))].sort().join(", ") }],
      r, { dettaglio: (x, td) => { td.replaceChildren(); const w = el("div", { class: "fp-dett row", style: "flex-wrap:wrap;gap:6px" }); x[1].slice(0, 30).forEach((d, i) => { if (d.drive_id) w.append(fpLink(d.drive_id, "Apri " + (i + 1) + (d.anno_riferimento ? " (" + d.anno_riferimento + ")" : ""))); }); if (x[1].length > 30) w.append(el("span", { class: "muted" }, "… e altri " + (x[1].length - 30))); td.append(w); } }));
  }
  function hcEstratti(box) {
    const m = new Map(); hcPagAttivi().forEach((x) => { const k = x.data.slice(0, 7); if (!m.has(k)) m.set(k, { k, n: 0, banca: 0, importo: 0, bancaImp: 0 }); const o = m.get(k); o.n++; o.importo += Number(x.importo || 0); if (x.movimento_id) { o.banca++; o.bancaImp += Number(x.importo || 0); } });
    const r = [...m.values()].sort((a, b) => (a.k < b.k ? 1 : -1));
    box.append(cifreGC([["Pagamenti con bonifico trovato in banca", String(hcPagAttivi().filter((x) => x.movimento_id).length)], ["Senza movimento in banca", String(hcPagAttivi().filter((x) => !x.movimento_id).length)], ["Mesi con pagamenti", String(r.length)]]));
    box.append(el("h3", {}, "Mese per mese"));
    box.append(tabellaGC([{ t: "Mese", forte: true, v: (x) => nomeMese(x.k + "-01") }, { t: "Pagamenti", n: true, v: (x) => x.n }, { t: "In banca", n: true, v: (x) => x.banca }, { t: "Senza banca", n: true, v: (x) => (x.n - x.banca ? etichettaGC(String(x.n - x.banca), "giallo") : "0") }, { t: "Importo", n: true, v: (x) => euro(x.importo) }, { t: "Di cui trovato in banca", n: true, v: (x) => euro(x.bancaImp) }], r));
    box.append(el("h3", {}, "Estratti conto letti")); box.append(hcD.conti.length ? tabellaGC([{ t: "Banca", forte: true, v: (x) => x.banca }, { t: "Dal", v: (x) => (x.dal ? data(x.dal) : "") }, { t: "Al", v: (x) => (x.al ? data(x.al) : "") }, { t: "Movimenti", n: true, v: (x) => num(x.movimenti) }, { t: "Salti di saldo", n: true, v: (x) => (x.salti_di_saldo > 0 ? etichettaGC(String(x.salti_di_saldo), "giallo") : "0") }], hcD.conti) : el("p", { class: "muted" }, "Nessun conto."));
    box.append(el("p", { class: "muted" }, "Un mese con pagamenti «senza banca» di solito vuol dire che manca l'estratto conto di quel periodo o che il pagamento è stato fatto in altro modo (la prova è nella scheda Pagamenti)."));
  }
  function hcFinanziari(box) {
    const per = new Map(); hcD.soci.forEach((x) => { if (!per.has(x.socio)) per.set(x.socio, { s: x.socio, prest: 0, rimb: 0 }); const o = per.get(x.socio); if (x.categoria === "prestito_personale") o.prest += Number(x.importo || 0); else o.rimb += Number(x.importo || 0); });
    const r = [...per.values()];
    box.append(el("p", { class: "muted" }, "«Prestito» = somma anticipata dalla società a una persona. Il rimborso è quanto è tornato (bonifici, trattenute, compensazione con il TFR). Se il rimborsato supera il prestato, la differenza è negativa: può dipendere da rimborsi di più prestiti o da movimenti non ancora distinti (da controllare sui documenti)."));
    box.append(r.length ? tabellaGC([{ t: "Persona", forte: true, v: (x) => x.s }, { t: "Prestato", n: true, v: (x) => euro(x.prest) }, { t: "Rimborsato", n: true, v: (x) => euro(x.rimb) }, { t: "Prestato meno rimborsato", n: true, v: (x) => el("b", {}, euro(x.prest - x.rimb)) }], r) : el("p", { class: "muted" }, "Nessun prestito registrato."));
    box.append(el("h3", {}, "Recuperi di acconto sul cedolino"));
    const nomiRec = new Map(hcD.pers.map((x) => [String(x.id), x.nominativo])), rr = new Map(); hcD.rec.forEach((x) => { const k = x.dipendente_id ? String(x.dipendente_id) : "n:" + x.dipendente; if (!rr.has(k)) rr.set(k, { d: nomiRec.get(k) || x.dipendente, n: 0, tot: 0 }); const o = rr.get(k); o.n++; o.tot += Number(x.importo || 0); });
    box.append(rr.size ? tabellaGC([{ t: "Persona", forte: true, v: (x) => x.d }, { t: "Trattenute", n: true, v: (x) => x.n }, { t: "Totale recuperato", n: true, v: (x) => euro(x.tot) }], [...rr.values()].sort((a, b) => (a.d < b.d ? -1 : 1))) : el("p", { class: "muted" }, "Nessun recupero."));
    box.append(el("div", { class: "row" }, hcLink("Dividendi e finanziamenti dei soci ›", "s4/dividendi")));
  }
  function hcConsulente(box) {
    const m = new Map(); hcD.cons.forEach((x) => { const k = x.data.slice(0, 7); if (!m.has(k)) m.set(k, { k, righe: 0, pers: new Set(), docs: new Map() }); const o = m.get(k); o.righe++; o.pers.add(x.dipendente_id); if (x.documento_id && x.drive_id) o.docs.set(x.documento_id, x.drive_id); });
    const r = [...m.values()].sort((a, b) => (a.k < b.k ? 1 : -1));
    box.append(cifreGC([["Mesi con la stampa dello studio", String(r.length)], ["Invii registrati", String(hcD.inv.length)]]));
    box.append(el("p", { class: "muted" }, "Le stampe di controllo delle presenze che lo studio paghe manda ogni mese (una per persona). L'ultima lettura di ogni giorno è quella che vale."));
    box.append(tabellaGC([{ t: "Mese", forte: true, v: (x) => nomeMese(x.k + "-01") }, { t: "Persone", n: true, v: (x) => x.pers.size }, { t: "Giorni letti", n: true, v: (x) => x.righe }, { t: "Stampe", az: true, v: (x) => { const b = el("span", { class: "row" }); [...x.docs.values()].slice(0, 3).forEach((d, i) => b.append(fpLink(d, "Apri " + (i + 1)))); return b; } }], r.slice(0, 120)));
    box.append(el("h3", {}, "Invii allo studio")); box.append(hcD.inv.length ? tabellaGC([{ t: "Mese", v: (x) => nomeMese(x.mese) }, { t: "Inviato il", v: (x) => new Date(x.inviato_il).toLocaleDateString("it-IT") }, { t: "Come", v: (x) => x.canale || "" }, { t: "Nota", v: (x) => x.nota || "" }], hcD.inv) : el("p", { class: "muted" }, "Nessun invio registrato: i fogli presenze non sono ancora stati mandati dal gestionale."));
    box.append(el("div", { class: "row" }, hcLink("Foglio presenze e confronto ›", "s11/presenze")));
  }
  function hcPagamenti(box) {
    const anni = [...new Set(hcD.pag.map((x) => x.data.slice(0, 4)))].sort().reverse(), sa = el("select", { "aria-label": "Anno" }, ...skOpzioni(anni, "Tutti gli anni")), ce = el("input", { type: "search", placeholder: "Persona o causale", autocomplete: "off", "aria-label": "Cerca" }); sa.value = hcAnno; ce.value = hcCerca; box.append(skFiltro(["Anno", sa], ["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { hcAnno = sa.value; hcCerca = ce.value; out.replaceChildren(); const q = hcCerca.trim().toLowerCase(); const r = hcD.pag.filter((x) => (!hcAnno || x.data.startsWith(hcAnno)) && (!q || ((x.dipendente || "") + " " + (x.causale || "")).toLowerCase().includes(q)));
      out.append(cifreGC([["Pagamenti", String(r.length)], ["Importo", euro(r.filter((x) => !x.escluso).reduce((t, x) => t + Number(x.importo || 0), 0))]])); out.append(el("p", { class: "muted" }, r.length > 200 ? "Mostro i primi 200: restringi con i filtri." : "Tutti i pagamenti scelti.")); out.append(hcTabPag(r.slice(0, 200))); };
    sa.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }
  function hcProve(box) {
    const g = new Map(); hcPagAttivi().forEach((x) => { const k = x.movimento_id ? "bonifico in banca" : x.prova_tipo ? avNome(x.prova_tipo) : "nessuna prova"; if (!g.has(k)) g.set(k, { k, n: 0, imp: 0, con: 0 }); const o = g.get(k); o.n++; o.imp += Number(x.importo || 0); if (x.prova_drive_id) o.con++; });
    const r = [...g.values()].sort((a, b) => b.n - a.n);
    box.append(cifreGC([["Pagamenti", String(hcPagAttivi().length)], ["Con la prova su Drive", String(hcPagAttivi().filter((x) => x.prova_drive_id).length)], ["Senza prova", String(hcPagAttivi().filter((x) => !x.movimento_id && !x.prova_drive_id).length)]]));
    box.append(tabellaGC([{ t: "Tipo di prova", forte: true, v: (x) => x.k }, { t: "Pagamenti", n: true, v: (x) => x.n }, { t: "Importo", n: true, v: (x) => euro(x.imp) }, { t: "Con file", n: true, v: (x) => x.con }], r));
    box.append(el("h3", {}, "Pagamenti senza prova")); const sp = hcPagAttivi().filter((x) => !x.movimento_id && !x.prova_drive_id); box.append(sp.length ? hcTabPag(sp.slice(0, 100)) : el("p", { class: "muted" }, "Tutti i pagamenti hanno una prova."));
  }
  function hcAcquisizioni(box) {
    const m = new Map(); hcD.acq.forEach((x) => { const k = (x.data_operazione || "senza data").slice(0, 7); if (!m.has(k)) m.set(k, { k, n: 0, tipi: new Set() }); const o = m.get(k); o.n++; o.tipi.add(avNome(x.sottotipo)); });
    const r = [...m.values()].sort((a, b) => (a.k < b.k ? 1 : -1));
    box.append(cifreGC([["Documenti della banca letti", String(hcD.acq.length)], ["Mesi coperti", String(r.length)], ["Ultimo letto", hcD.acq.length && hcD.acq[0].data_operazione ? data(hcD.acq[0].data_operazione) : "—"]]));
    box.append(el("p", { class: "muted" }, "Distinte e esiti dei pagamenti degli stipendi che la banca ha prodotto e che sono già stati letti dai PDF."));
    box.append(tabellaGC([{ t: "Mese", forte: true, v: (x) => (x.k === "senza data" ? x.k : nomeMese(x.k + "-01")) }, { t: "Documenti", n: true, v: (x) => x.n }, { t: "Tipi", v: (x) => [...x.tipi].join(", ") }], r));
    box.append(el("div", { class: "row" }, hcLink("Bonifici e distinte ›", "s3/distinta-bonifici")));
  }

  /* PAGOPA (19/11/2026): pagamenti letti dalle ricevute */
  let pgDati = [], pgAnno = "", pgCerca = "", pgSolo = "azienda";
  async function caricaPagopa() {
    avviso(""); const r = await tutteLePagine(() => db.from("pagopa_pagamenti_elenco").select("*").order("data_pagamento", { ascending: false, nullsFirst: false }));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } pgDati = r.data || [];
    const kp = chiavePratica("pagopa"); if (kp) pgPratica(kp); else disegnaPagopa();
  }
  // #/s5/pagopa/<codice>: codice avviso, numero del verbale o altro codice del pagamento. Solo lettura.
  function pgPratica(k) {
    const att = { chiave: k };
    if (!pgDati.some((x) => corrispondePratica(x, att))) { disegnaPagopa(); nessunaPratica(k); return; }
    pgAnno = ""; pgSolo = "tutti"; pgCerca = k;
    if (!conPratica(att, disegnaPagopa)) { pgCerca = ""; disegnaPagopa(); nessunaPratica(k); }
  }
  function disegnaPagopa() {
    const box = $("pp-corpo"); box.replaceChildren();
    const anni = [...new Set(pgDati.map((x) => (x.data_pagamento || "").slice(0, 4)).filter(Boolean))].sort().reverse();
    const sa = el("select", { "aria-label": "Anno" }, ...skOpzioni(anni, "Tutti gli anni")), ss = el("select", { "aria-label": "Di chi" }, el("option", { value: "azienda" }, "Solo azienda"), el("option", { value: "tutti" }, "Anche persone")), ce = el("input", { type: "search", placeholder: "Cerca verbale, targa, ente…", autocomplete: "off", "aria-label": "Cerca" });
    sa.value = pgAnno; ss.value = pgSolo; ce.value = pgCerca; box.append(skFiltro(["Anno", sa], ["Di chi", ss], ["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { pgAnno = sa.value; pgSolo = ss.value; pgCerca = ce.value; out.replaceChildren(); const q = pgCerca.trim().toLowerCase();
      const r = pgDati.filter((x) => (!pgAnno || (x.data_pagamento || "").startsWith(pgAnno)) && (pgSolo === "tutti" || !x.personale) && (!q || ((x.oggetto || "") + " " + (x.verbale || "") + " " + (x.targa || "") + " " + (x.ente || "") + " " + (x.codice_avviso || "")).toLowerCase().includes(q)));
      const eseguiti = r.filter((x) => !/non eseguito/i.test(x.esito || "")), tot = eseguiti.reduce((t, x) => t + Number(x.totale || 0), 0), comm = eseguiti.reduce((t, x) => t + Number(x.commissione || 0), 0), non = r.length - eseguiti.length;
      out.append(cifreGC([["Pagamenti", String(eseguiti.length)], ["Pagato in totale", euro(tot)], ["Commissioni", euro(comm)], ["Non eseguiti", String(non)]]));
      if (!r.length) { out.append(el("p", { class: "muted" }, "Nessun pagamento con questi filtri.")); return; }
      out.append(tabellaGC([
        { t: "Data", forte: true, v: (x) => (x.data_pagamento ? data(x.data_pagamento) : "senza data") },
        { t: "Cosa", v: (x) => (x.verbale ? "Multa " + x.verbale + (x.targa ? " · " + x.targa : "") : x.oggetto || x.ente || "") },
        { t: "Ente", v: (x) => x.ente || "" },
        { t: "Totale", n: true, v: (x) => (x.totale == null ? "" : euro(x.totale)) },
        { t: "Esito", v: (x) => (/non eseguito/i.test(x.esito || "") ? etichettaGC("non eseguito", "rosso") : x.personale ? etichettaGC("persona", "info") : x.esito ? etichettaGC("eseguito", "fatto") : "") },
        { t: "Originale", az: true, v: (x) => skOriginale(x, "Apri ricevuta") },
      ], r.slice(0, 300), { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.oggetto || "Oggetto non letto."),
        el("p", { class: "muted" }, ["Codice avviso " + (x.codice_avviso || "non letto"), x.importo != null ? "importo " + euro(x.importo) : "", x.commissione != null ? "commissione " + euro(x.commissione) : "", x.psp ? "gestore " + x.psp : "", x.metodo ? x.metodo : "", x.documenti > 1 ? x.documenti + " documenti dello stesso pagamento" : "", x.note || ""].filter(Boolean).join(" · ")))); } }));
      if (r.length > 300) out.append(el("p", { class: "muted" }, "Mostro i primi 300: restringi con l'anno o la ricerca.")); };
    sa.addEventListener("change", vai); ss.addEventListener("change", vai); ce.addEventListener("input", vai); vai();
  }

  /* ARCHIVIO (19/11/2026): tutti i documenti, con ricerca nel nome o dentro il testo letto */
  const ARC_N = 50; let arcQ = "", arcTipo = "", arcAnno = "", arcModo = "nome", arcDati = [], arcTot = null, arcPag = 0, arcTipi = [], arcAnni = [], arcCarica = false;
  async function caricaArchivioDoc() {
    avviso(""); const [t, a] = await Promise.all([tutteLePagine(() => db.from("archivio_tipi").select("*").order("n", { ascending: false })), db.from("archivio_anni").select("*").order("anno", { ascending: false }).limit(100)]);
    const err = t.error || a.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; } arcTipi = t.data || []; arcAnni = a.data || [];
    const box = $("ad-corpo"); box.replaceChildren();
    const ce = el("input", { type: "search", placeholder: "Cerca…", autocomplete: "off", "aria-label": "Cerca" }), sm = el("select", { "aria-label": "Dove cercare" }, el("option", { value: "nome" }, "Nel nome del file"), el("option", { value: "testo" }, "Dentro il testo letto")),
      st = el("select", { "aria-label": "Tipo" }, el("option", { value: "" }, "Tutti i tipi"), ...arcTipi.map((x) => el("option", { value: x.tipo_documento }, x.tipo_documento + " (" + x.n + ")"))),
      sa = el("select", { "aria-label": "Anno" }, el("option", { value: "" }, "Tutti gli anni"), ...arcAnni.map((x) => el("option", { value: String(x.anno) }, x.anno + " (" + x.n + ")")));
    ce.value = arcQ; sm.value = arcModo; st.value = arcTipo; sa.value = arcAnno;
    const vai = () => { arcQ = ce.value; arcModo = sm.value; arcTipo = st.value; arcAnno = sa.value; cercaArchivio(true); };
    const bt = el("button", { type: "button" }, "Cerca"); bt.addEventListener("click", vai); ce.addEventListener("keydown", (e) => { if (e.key === "Enter") vai(); });
    [sm, st, sa].forEach((x) => x.addEventListener("change", vai));
    box.append(skFiltro(["Cerca", ce], ["Dove", sm], ["Tipo", st], ["Anno", sa]), el("div", { class: "azioni" }, bt), el("div", { id: "ad-risultati" })); await cercaArchivio(true);
  }
  async function cercaArchivio(reset) {
    if (arcCarica) return; arcCarica = true;
    try {
      if (reset) { arcPag = 0; arcDati = []; } const qt = arcQ.trim(); let ids = null;
      if (arcModo === "testo" && qt.length >= 4) { const r = await db.rpc("archivio_cerca_testo", { q: qt }); if (r.error) { avviso("Ricerca non riuscita: " + r.error.message); return; } ids = (r.data || []).map((x) => (typeof x === "string" ? x : Object.values(x)[0])); }
      let q = db.from("archivio_elenco").select("*", { count: "exact" });
      if (ids) q = q.in("documento_id", ids.length ? ids : ["00000000-0000-0000-0000-000000000000"]); else if (arcModo === "nome" && qt) q = q.ilike("nome_file", "%" + qt.replace(/[%_,()\\]/g, " ") + "%");
      if (arcTipo) q = q.eq("tipo_documento", arcTipo); if (arcAnno) q = q.eq("anno_riferimento", Number(arcAnno));
      const r = await q.order("creato_il", { ascending: false }).range(arcPag * ARC_N, arcPag * ARC_N + ARC_N - 1);
      if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } arcDati = arcDati.concat(r.data || []); arcTot = r.count == null ? null : r.count; disegnaArchivioRisultati((r.data || []).length === ARC_N);
    } finally { arcCarica = false; }
  }
  function disegnaArchivioRisultati(altri) {
    const box = $("ad-risultati"); if (!box) return; box.replaceChildren();
    if (arcModo === "testo" && arcQ.trim().length < 4) box.append(el("p", { class: "muted" }, "Per cercare dentro il testo scrivi almeno 4 lettere: sotto vedi gli ultimi documenti."));
    box.append(cifreGC([["Trovati", arcTot == null ? String(arcDati.length) : String(arcTot)], ["Mostrati", String(arcDati.length)]]));
    if (!arcDati.length) { box.append(el("p", { class: "muted" }, "Nessun documento con questi filtri.")); return; }
    box.append(tabellaGC([
      { t: "Documento", forte: true, v: (x) => x.nome_file }, { t: "Tipo letto", v: (x) => (x.tipo_documento || "") + (x.sottotipo ? " · " + x.sottotipo : "") },
      { t: "Anno", v: (x) => x.anno_riferimento || "" }, { t: "Lettura", v: (x) => x.esito_lettura || "" },
      { t: "Dimensione", n: true, v: (x) => (x.dimensione == null ? "" : x.dimensione > 1048576 ? (x.dimensione / 1048576).toFixed(1).replace(".", ",") + " MB" : Math.max(1, Math.round(x.dimensione / 1024)) + " KB") },
      { t: "Originale", az: true, v: (x) => skOriginale(x) },
    ], arcDati));
    if (altri) { const b = el("button", { type: "button", class: "sec" }, "Mostra altri " + ARC_N); b.addEventListener("click", () => { arcPag++; cercaArchivio(false); }); box.append(b); }
  }

  /* CONTROLLI E CONSULENTE (19/11/2026): verifiche di coerenza, documenti da chiedere, domande aperte */
  const CO_VISTE = [["controlli", "Controlli"], ["richieste", "Documenti da chiedere"], ["domande", "Domande per il titolare"]];
  let coVista = "controlli", coControlli = [], coRichieste = [], coDomande = [], coFam = "", coEsito = "";
  const schedaDi = (pannello) => { for (const z of SEZIONI) for (const sc of z.schede || []) if (sc.pannello === pannello) return "#/" + z.id + "/" + sc.id; return ""; };
  const CO_L = lettureLazy({ controlli: ["con"], richieste: ["ric"], domande: ["dom"] }, {
    con: () => db.from("controlli_coerenza").select("*").order("ordine").limit(100),
    ric: () => tutteLePagine(() => db.from("richieste_documenti").select("*").order("famiglia").order("periodo")),
    dom: () => db.from("promemoria_titolare").select("*").eq("stato", "aperto").order("id", { ascending: false }).limit(200),
  }, { con: (d) => { coControlli = d; }, ric: (d) => { coRichieste = d; }, dom: (d) => { coDomande = d; } });
  const coMostra = async () => { if (await CO_L.assicura(coVista)) disegnaControlli(); };
  async function caricaControlli() { avviso(""); CO_L.azzera(); coControlli = []; coRichieste = []; coDomande = []; await coMostra(); }
  function disegnaControlli() {
    skTabs("co-tabs", CO_VISTE, coVista, (k) => { coVista = k; }, coMostra); const box = $("co-corpo"); box.replaceChildren();
    if (coVista === "controlli") {
      const da = coControlli.filter((x) => Number(x.da_guardare) > 0).length;
      box.append(cifreGC([["Controlli", String(coControlli.length)], ["A posto", String(coControlli.length - da)], ["Da guardare", String(da)]]));
      if (!coControlli.length) { box.append(el("p", { class: "muted" }, "Nessun controllo disponibile.")); return; }
      box.append(tabellaGC([
        { t: "Area", forte: true, v: (x) => x.area }, { t: "Controllo", v: (x) => x.controllo },
        { t: "Da guardare", n: true, v: (x) => x.da_guardare + " su " + x.totale },
        { t: "Esito", v: (x) => (Number(x.da_guardare) > 0 ? etichettaGC("da guardare", "giallo") : etichettaGC("a posto", "fatto")) },
      ], coControlli, { dettaglio: (x, td) => { td.replaceChildren(); const h = x.pannello === "veicoli" ? schedaDi("veicoli") : x.codice === "promemoria_aperti" ? "" : schedaDi(x.pannello);
        const b = h ? el("a", { class: "btn small sec", href: h }, "Apri la pagina") : x.codice === "promemoria_aperti" ? (() => { const bb = el("button", { type: "button", class: "sec small" }, "Vedi le domande"); bb.addEventListener("click", () => { coVista = "domande"; disegnaControlli(); }); return bb; })() : "";
        td.append(el("div", { class: "fp-dett" }, el("p", {}, x.spiegazione || ""), b)); } }));
      return;
    }
    if (coVista === "richieste") {
      const fam = [...new Set(coRichieste.map((x) => x.famiglia).filter(Boolean))].sort();
      const sf = el("select", { "aria-label": "Famiglia" }, ...skOpzioni(fam, "Tutte le famiglie")), se = el("select", { "aria-label": "Esito" }, el("option", { value: "" }, "Tutti"), el("option", { value: "da_chiedere" }, "Da chiedere"), el("option", { value: "non_trovato" }, "Non trovato"));
      sf.value = coFam; se.value = coEsito; box.append(skFiltro(["Famiglia", sf], ["Esito", se])); const out = el("div", {}); box.append(out);
      const vai = () => { coFam = sf.value; coEsito = se.value; out.replaceChildren(); const r = coRichieste.filter((x) => (!coFam || x.famiglia === coFam) && (!coEsito || x.esito === coEsito));
        out.append(cifreGC([["Da chiedere", String(r.filter((x) => x.esito === "da_chiedere").length)], ["Non trovati", String(r.filter((x) => x.esito === "non_trovato").length)], ["Totale", String(r.length)]]));
        if (!r.length) { out.append(el("p", { class: "muted" }, "Nessun documento con questi filtri.")); return; }
        out.append(tabellaGC([{ t: "Famiglia", forte: true, v: (x) => x.famiglia || "" }, { t: "Periodo", v: (x) => x.periodo || "" }, { t: "Cosa manca", v: (x) => x.attesa || "" },
          { t: "Esito", v: (x) => (x.esito === "da_chiedere" ? etichettaGC("da chiedere", "giallo") : etichettaGC("non trovato", "neutro")) }, { t: "Candidati", n: true, v: (x) => x.n_candidati || 0 }], r.slice(0, 300),
          { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.note || "Nessuna nota."))); } }));
        if (r.length > 300) out.append(el("p", { class: "muted" }, "Mostrati i primi 300 di " + r.length + ".")); };
      sf.addEventListener("change", vai); se.addEventListener("change", vai); vai(); return;
    }
    box.append(cifreGC([["Domande aperte", String(coDomande.length)]]));
    if (!coDomande.length) { box.append(el("p", { class: "muted" }, "Nessuna domanda aperta.")); return; }
    box.append(tabellaGC([{ t: "Argomento", forte: true, v: (x) => x.argomento }, { t: "Da riproporre il", v: (x) => (x.da_riproporre_il ? data(x.da_riproporre_il) : "") }],
      coDomande, { dettaglio: (x, td) => {
        const numero = /^Trattenuta verbale ([A-Za-z0-9/-]+)$/.exec(x.argomento || "")?.[1];
        td.replaceChildren(el("div", { class: "fp-dett", style: "white-space:pre-wrap" }, x.dettaglio || "",
          numero ? el("p", {}, el("a", { href: vbLink(numero) }, "Apri fascicolo del verbale")) : ""));
      } }));
  }

  /* CARNET E ASSEGNI (19/11/2026): carnet, registro, prima nota provvisoria; ciclo di vita completo con storico */
  const AS_STATI = { disponibile: ["Disponibile", "neutro"], compilato: ["Compilato", "info"], documento_mancante: ["Documento mancante", "giallo"], emesso: ["Emesso", "info"], associato_a_fattura: ["Associato a fattura", "info"], parzialmente_assegnato: ["Parzialmente assegnato", "info"], provvisorio: ["Provvisorio", "info"], in_attesa_banca: ["Emesso — attesa banca", "giallo"], candidato_bancario: ["Candidato bancario", "giallo"], da_verificare: ["Da verificare", "rosso"], pagato_riconciliato: ["Pagato e riconciliato", "fatto"], annullato: ["Annullato", "neutro"], scaduto: ["Scaduto", "rosso"], respinto: ["Respinto", "rosso"], stornato: ["Stornato", "rosso"], sostituito: ["Sostituito", "neutro"], archiviato: ["Archiviato", "neutro"] };
  const asStato = (s) => { const x = AS_STATI[s] || [s, "neutro"]; return etichettaGC(x[0], x[1]); };
  const asNumero = (v) => (v === null || v === undefined ? "" : Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + " €");
  let asConti = [], asCarnet = [], asSerie = [], asSalti = [], asReg = [], asProv = [], asTab = "registro", asFiltro = { carnet: "", stato: "", testo: "", numero: "", esatto: "", min: "", max: "", fattura: "", anno: "", senzaFoto: false, senzaFattura: false, attesa: false, verificare: false, annullati: false }, asVisibili = 150, asApertoId = "";
  async function asCaricaFoto(file, cartella) {
    const ext = ((file.name.split(".").pop() || "jpg") + "").toLowerCase().replace(/[^a-z0-9]/g, "").slice(0, 5) || "jpg", percorso = cartella + "/" + Date.now() + "." + ext;
    const r = await db.storage.from("assegni").upload(percorso, file, { upsert: false, contentType: file.type || undefined }); if (r.error) throw r.error; return percorso;
  }
  async function asApriFoto(percorso) { const r = await db.storage.from("assegni").createSignedUrl(percorso, 300); if (r.error) { avviso("Foto non aperta: " + r.error.message); return; } window.open(r.data.signedUrl, "_blank", "noopener"); }
  const asErrore = (e) => avviso("Non fatto: " + ((e && e.message) || e));
  const asPulsante = (testo, fn, classe = "sec small", titolo = "") => { const b = el("button", { type: "button", class: classe, title: titolo || testo }, testo); b.addEventListener("click", async () => { b.disabled = true; try { await fn(); } catch (e) { asErrore(e); } b.disabled = false; }); return b; };

  /* ---- Carnet ---- */
  async function caricaCarnet() {
    avviso(""); const [a, b, c, d] = await Promise.all([db.from("conti").select("id,banca,iban").limit(20), db.from("assegni_carnet_riepilogo").select("*").order("data_apertura", { ascending: false }).limit(200),
      db.from("assegni_serie_rilevate").select("*").order("al", { ascending: false }).limit(100), db.from("assegni_salti").select("*").limit(500)]);
    const err = a.error || b.error || c.error || d.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    asConti = a.data || []; asCarnet = b.data || []; asSerie = c.data || []; asSalti = d.data || []; disegnaCarnet();
  }
  const asContoNome = (id) => { const c = asConti.find((x) => x.id === id); return c ? (c.banca || "") + " …" + String(c.iban || "").slice(-6) : ""; };
  function disegnaCarnet() {
    const box = $("cn-corpo"); box.replaceChildren(); const somma = (k) => asCarnet.reduce((t, x) => t + Number(x[k] || 0), 0);
    box.append(cifreGC([["Carnet", String(asCarnet.length)], ["Moduli disponibili", String(somma("disponibili"))], ["Disposto (attesa banca)", asNumero(somma("disposto"))], ["Addebitato e riconciliato", asNumero(somma("addebitato"))], ["Aperto", String(somma("aperti")) + " · " + asNumero(somma("aperto_importo"))]]));
    const f = el("div", { class: "as-form" }), campo = (t, i, tutta) => el("div", tutta ? { class: "tutta" } : {}, el("label", {}, t), i);
    const sc = el("select", { id: "cn-conto", "aria-label": "Conto" }, ...asConti.map((c) => el("option", { value: c.id }, asContoNome(c.id)))); const q5462 = asConti.find((c) => String(c.iban || "").endsWith("005462")); if (q5462) sc.value = q5462.id;
    const inNome = el("input", { type: "text", id: "cn-nome", placeholder: "Nome o codice del carnet" }), inPre = el("input", { type: "text", id: "cn-prefisso", placeholder: "Prefisso o serie (facoltativo)" }), inPrimo = el("input", { type: "text", id: "cn-primo", inputmode: "numeric", placeholder: "Primo numero, con gli zeri" }),
      inQ = el("input", { type: "number", id: "cn-quanti", min: "1", max: "500", placeholder: "Quanti moduli" }), inUlt = el("input", { type: "text", id: "cn-ultimo", inputmode: "numeric", placeholder: "oppure ultimo numero" }), inData = el("input", { type: "date", id: "cn-data", value: hrOggi() }), inNota = el("input", { type: "text", id: "cn-nota", placeholder: "Nota (facoltativa)" });
    f.append(campo("Conto", sc), campo("Nome o codice", inNome), campo("Prefisso / serie", inPre), campo("Primo numero (con gli zeri)", inPrimo), campo("Quantità dei moduli", inQ), campo("oppure ultimo numero", inUlt), campo("Data di apertura", inData), campo("Nota", inNota));
    const crea = asPulsante("Crea il carnet e genera gli assegni", async () => {
      if (!inNome.value.trim() || !inPrimo.value.trim()) { avviso("Servono il nome e il primo numero."); return; }
      const r = await db.rpc("assegni_carnet_crea", { p_conto: sc.value, p_nome: inNome.value.trim(), p_prefisso: inPre.value.trim(), p_primo: inPrimo.value.trim(), p_quantita: inQ.value ? Number(inQ.value) : null, p_ultimo: inUlt.value.trim() || null, p_apertura: inData.value || null, p_nota: inNota.value.trim() || null });
      if (r.error) { asErrore(r.error); return; } avviso("Carnet creato."); await caricaCarnet();
    }, "small", "Genera in sequenza tutti i numeri, conservando prefisso e zeri iniziali");
    box.append(el("h3", {}, "Nuovo carnet"), f, el("div", { class: "as-azioni" }, crea));
    box.append(el("h3", {}, "Carnet"));
    if (!asCarnet.length) box.append(el("p", { class: "muted" }, "Nessun carnet ancora. Crea il primo qui sopra oppure parti da una serie vista in banca (più sotto)."));
    else box.append(tabellaGC([
      { t: "Carnet", forte: true, v: (x) => x.nome }, { t: "Conto", v: (x) => asContoNome(x.conto_id) }, { t: "Numeri", v: (x) => x.primo_numero + " – " + x.ultimo_numero },
      { t: "Stato", v: (x) => etichettaGC(x.stato, x.stato === "attivo" ? "fatto" : x.stato === "sospeso" ? "giallo" : "neutro") },
      { t: "Disponibili", n: true, v: (x) => x.disponibili }, { t: "Emessi", n: true, v: (x) => x.emessi }, { t: "Riconciliati", n: true, v: (x) => x.riconciliati }, { t: "Annullati", n: true, v: (x) => x.annullati },
      { t: "Disposto", n: true, v: (x) => asNumero(x.disposto) }, { t: "Addebitato", n: true, v: (x) => asNumero(x.addebitato) },
    ], asCarnet, { dettaglio: (x, td) => {
      td.replaceChildren(); const dett = el("div", { class: "fp-dett" }), box2 = el("div", {});
      dett.append(cifreGC([["Moduli", x.moduli_presenti + " di " + x.quantita + (Number(x.moduli_mancanti) ? " (mancano " + x.moduli_mancanti + ")" : "")], ["Compilati", String(x.compilati) + " · " + asNumero(x.totale_compilato)], ["Disposto", asNumero(x.disposto)], ["Addebitato", asNumero(x.addebitato)], ["Annullato", asNumero(x.annullato)], ["Stornato / respinto", String(x.stornati_respinti) + " · " + asNumero(x.stornato)], ["Aperto", String(x.aperti) + " · " + asNumero(x.aperto_importo)], ["Residuo fatture collegate", asNumero(x.residuo_fatture_collegate)]]));
      dett.append(el("p", { class: "muted" }, "Disposto = emessi e non ancora trovati in banca. Addebitato = presenti nell'estratto conto. Stornato = addebiti poi riaccreditati o revocati. Aperto = richiedono ancora prova bancaria o associazione. Aperto il " + (x.data_apertura ? data(x.data_apertura) : "data non indicata") + "."));
      const az = el("div", { class: "as-azioni" });
      az.append(asPulsante("Vedi gli assegni", async () => { asFiltro.carnet = x.carnet_id; ricorda("scheda_s3", "registro-assegni"); sezione("s3"); }, "sec small", "Apre il registro filtrato su questo carnet"));
      if (x.stato === "attivo") az.append(asPulsante("Sospendi", async () => { const r = await db.rpc("assegni_carnet_stato", { p_carnet: x.carnet_id, p_stato: "sospeso" }); if (r.error) throw r.error; await caricaCarnet(); }, "sec small", "Impedisce nuove emissioni senza cancellare nulla"));
      if (x.stato === "sospeso") az.append(asPulsante("Riattiva", async () => { const r = await db.rpc("assegni_carnet_stato", { p_carnet: x.carnet_id, p_stato: "attivo" }); if (r.error) throw r.error; await caricaCarnet(); }));
      if (x.stato !== "archiviato") az.append(asPulsante("Archivia", async () => { const r = await db.rpc("assegni_carnet_stato", { p_carnet: x.carnet_id, p_stato: "archiviato" }); if (r.error) throw r.error; await caricaCarnet(); }, "sec small", "Lo tiene consultabile quando è esaurito"));
      az.append(asPulsante("Annulla il carnet", async () => { if (!confirm("Annullare il carnet? È ammesso solo se nessun assegno è stato emesso.")) return; const m = prompt("Motivo dell'annullamento:") || ""; if (!m.trim()) return; const r = await db.rpc("assegni_carnet_stato", { p_carnet: x.carnet_id, p_stato: "annullato", p_motivo: m }); if (r.error) throw r.error; await caricaCarnet(); }));
      az.append(asPulsante("Stampa registro", async () => { const r = await db.from("assegni_registro").select("numero,stato_ciclo,beneficiario,importo,data_emissione,fatture,fatture_banca").eq("carnet_id", x.carnet_id).order("numero").limit(600); if (r.error) throw r.error; asStampa("Registro del carnet " + x.nome, r.data || []); }));
      az.append(asPulsante("Trova numeri mancanti", async () => { const s = asSalti.filter((y) => y.carnet_id === x.carnet_id); box2.replaceChildren(s.length ? tabellaGC([{ t: "Numero", forte: true, v: (y) => y.numero }, { t: "Segnalazione", v: (y) => y.segnalazione }], s) : el("p", { class: "muted" }, "Nessun salto: la sequenza è regolare.")); }));
      const cop = el("label", { class: "btn small sec" }, "Foto della copertina", el("input", { type: "file", accept: "image/*,application/pdf", hidden: true }));
      cop.querySelector("input").addEventListener("change", async (e) => { const fl = e.target.files[0]; if (!fl) return; try { const pc = await asCaricaFoto(fl, "carnet/" + x.carnet_id); const r = await db.rpc("assegni_carnet_foto", { p_carnet: x.carnet_id, p_dove: "copertina", p_percorso: pc }); if (r.error) throw r.error; avviso("Foto salvata."); await caricaCarnet(); } catch (er) { asErrore(er); } });
      az.append(cop); if (x.foto_copertina) az.append(asPulsante("Apri la copertina", async () => asApriFoto(x.foto_copertina)));
      dett.append(az, box2); td.append(dett);
    } }));
    box.append(el("h3", {}, "Numeri visti in banca"), el("p", { class: "muted" }, "Ogni riga è una serie di assegni (da un numero all'altro) che la banca ha già pagato. Il carnet è il libretto di assegni: crearlo serve a sapere quali moduli sono ancora in bianco o mancano. «Compila il modulo» copia numeri e date nel modulo «Nuovo carnet» qui sopra: tu controlli e premi «Crea il carnet». Non crea nulla da solo e non cambia gli assegni già visti in banca."));
    if (!asSerie.length) box.append(el("p", { class: "muted" }, "Nessun numero visto solo in banca."));
    else box.append(tabellaGC([{ t: "Dal numero", forte: true, v: (x) => x.primo }, { t: "Al numero", v: (x) => x.ultimo }, { t: "In banca", n: true, v: (x) => x.assegni_in_banca }, { t: "Moduli nella serie", n: true, v: (x) => x.moduli_nella_serie }, { t: "Dal", v: (x) => (x.dal ? data(x.dal) : "") }, { t: "Al", v: (x) => (x.al ? data(x.al) : "") }, { t: "Totale", n: true, v: (x) => asNumero(x.totale) }, { t: "Carnet", v: (x) => (x.in_carnet ? etichettaGC("già in un carnet", "fatto") : etichettaGC("senza carnet", "giallo")) },
      { t: "", az: true, v: (x) => (x.in_carnet ? "" : asPulsante("Compila il modulo", async () => { inNome.value = "Serie " + x.primo; inPrimo.value = x.primo; inUlt.value = x.ultimo; inQ.value = ""; inNome.scrollIntoView({ block: "center" }); avviso("Modulo compilato con questa serie: controlla i numeri e premi «Crea il carnet»."); }, "sec small", "Riempie il modulo del nuovo carnet con questa serie")) }], asSerie));
  }
  function asStampa(titolo, righe) {
    const w = window.open("", "_blank"); if (!w) { avviso("Il browser ha bloccato la finestra di stampa: consenti i popup."); return; }
    const esc = (v) => String(v ?? "").replace(/[&<>]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;" }[c]));
    w.document.write("<!doctype html><meta charset='utf-8'><title>" + esc(titolo) + "</title><body style='font:13px system-ui;margin:20px'><h2>" + esc(titolo) + "</h2><table border='1' cellspacing='0' cellpadding='4' style='border-collapse:collapse;width:100%'><tr><th>Numero</th><th>Stato</th><th>Beneficiario</th><th>Importo</th><th>Emissione</th><th>Fattura</th></tr>" + righe.map((r) => "<tr><td>" + esc(r.numero) + "</td><td>" + esc((AS_STATI[r.stato_ciclo] || [r.stato_ciclo])[0]) + "</td><td>" + esc(r.beneficiario || "") + "</td><td style='text-align:right'>" + esc(r.importo == null ? "" : Number(r.importo).toFixed(2)) + "</td><td>" + esc(r.data_emissione || "") + "</td><td>" + esc(r.fatture || r.fatture_banca || "") + "</td></tr>").join("") + "</table>");
    w.document.close(); w.focus(); w.print();
  }

  /* ---- Registro assegni ---- */
  async function caricaRegAssegni() {
    avviso(""); const [a, b, c, d] = await Promise.all([tutteLePagine(() => db.from("assegni_registro").select("*").order("numero", { ascending: false })), tutteLePagine(() => db.from("assegni_prima_nota_provvisoria").select("*").order("data_emissione", { ascending: false })),
      db.from("assegni_carnet_riepilogo").select("carnet_id,nome").limit(200), db.from("conti").select("id,banca,iban").limit(20)]);
    const err = a.error || b.error || c.error || d.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    asReg = a.data || []; asProv = b.data || []; asCarnet = c.data || []; asConti = d.data || []; asVisibili = 150; disegnaRegAssegni();
  }
  function asFiltra(r) {
    const f = asFiltro, q = f.testo.trim().toLowerCase(), num = f.numero.replace(/\D/g, ""), fa = f.fattura.trim().toLowerCase(), imp = Number(r.importo);
    const anno = r.data_emissione || r.data_addebito || r.data_compilazione;
    return (!f.carnet || (f.carnet === "senza" ? !r.carnet_id : r.carnet_id === f.carnet)) && (!f.stato || r.stato_ciclo === f.stato) && (!q || ((r.beneficiario || "") + " " + (r.fornitore || "")).toLowerCase().includes(q))
      && (num.length < 3 || r.numero.includes(num)) && (!f.esatto || (r.importo != null && Math.abs(imp - Number(String(f.esatto).replace(",", "."))) < 0.005)) && (!f.min || (r.importo != null && imp >= Number(String(f.min).replace(",", "."))))
      && (!f.max || (r.importo != null && imp <= Number(String(f.max).replace(",", ".")))) && (!fa || ((r.fatture || "") + " " + (r.fatture_banca || "")).toLowerCase().includes(fa))
      && (!f.anno || !anno || String(anno).startsWith(f.anno)) && (!f.senzaFoto || !r.foto_presente) && (!f.senzaFattura || !(r.fatture || r.fatture_banca))
      && (!f.attesa || r.stato_bancario === "in attesa banca") && (!f.verificare || r.stato_ciclo === "da_verificare") && (!f.annullati || ["annullato", "respinto", "stornato"].includes(r.stato_ciclo));
  }
  function disegnaRegAssegni() {
    skTabs("rg-tabs", [["registro", "Registro"], ["provvisoria", "Prima nota provvisoria"]], asTab, (k) => { asTab = k; }, disegnaRegAssegni); const box = $("rg-corpo"); box.replaceChildren();
    if (asTab === "provvisoria") {
      const tot = asProv.reduce((t, x) => t + Number(x.importo || 0), 0);
      box.append(cifreGC([["Assegni disposti", String(asProv.length)], ["Totale disposto", asNumero(tot)], ["Senza foto", String(asProv.filter((x) => !x.foto_presente).length)]]));
      box.append(el("p", { class: "muted" }, "Impegni già disposti e non ancora trovati in banca. Questa pagina non cambia il saldo reale della banca: la Prima nota banca nasce solo quando il prelievo è nell'estratto conto."));
      if (!asProv.length) { box.append(el("p", { class: "muted" }, "Nessun assegno disposto in attesa della banca.")); return; }
      box.append(tabellaGC([{ t: "Numero", forte: true, v: (x) => x.numero }, { t: "Emissione", v: (x) => (x.data_emissione ? data(x.data_emissione) : "") }, { t: "Beneficiario", v: (x) => x.beneficiario || "" }, { t: "Importo", n: true, v: (x) => asNumero(x.importo) }, { t: "Fattura / rata", v: (x) => x.fatture || "non associato" },
        { t: "Foto", v: (x) => (x.foto_presente ? etichettaGC("presente", "fatto") : etichettaGC("mancante", "giallo")) }, { t: "Stato", v: (x) => asStato(x.stato_ciclo) }, { t: "Giorni", n: true, v: (x) => x.giorni_da_emissione }, { t: "Prova bancaria", v: (x) => (x.prova_bancaria === "candidata" ? etichettaGC("candidata", "giallo") : etichettaGC("mancante", "neutro")) }], asProv, { clic: (x) => asApriScheda(x.id) })); return;
    }
    // Nuovo assegno emesso (0590): numero, beneficiario, importo e foto; si lega alla fattura da solo se l'importo è uguale; quando l'assegno è incassato lo ritrovi in Prima nota banca cliccando il numero.
    const nn = el("input", { type: "text", inputmode: "numeric", placeholder: "Numero dell'assegno (10 cifre)", "aria-label": "Numero dell'assegno", style: "width:100%" });
    const nb = el("input", { type: "text", placeholder: "Fornitore o beneficiario", "aria-label": "Beneficiario", style: "width:100%;margin-top:4px" });
    const ni = el("input", { type: "text", inputmode: "decimal", placeholder: "Importo", "aria-label": "Importo", style: "width:100%;margin-top:4px" });
    const nc = el("input", { type: "text", placeholder: "Causale (per esempio il numero della fattura)", "aria-label": "Causale", style: "width:100%;margin-top:4px" });
    const nf = el("input", { type: "file", accept: "image/*", capture: "environment", "aria-label": "Foto dell'assegno", style: "margin-top:4px" });
    const salva = pulsanteGC("Salva assegno emesso", async (bt) => {
      const num = nn.value.replace(/\D/g, ""), imp = Number(String(ni.value).replace(",", "."));
      if (num.length < 4) { avviso("Scrivi il numero dell'assegno."); return; } if (!nb.value.trim()) { avviso("Scrivi il beneficiario."); return; } if (!(imp > 0)) { avviso("Scrivi l'importo."); return; }
      bt.disabled = true;
      try {
        let g = await db.from("assegni").select("id").eq("numero", num).maybeSingle(); if (g.error) throw g.error;
        if (!g.data) { const r = await db.rpc("assegni_genera_carnet", { p_primo: num, p_quanti: 1 }); if (r.error) throw r.error; g = await db.from("assegni").select("id").eq("numero", num).maybeSingle(); if (g.error || !g.data) throw new Error("assegno non creato"); }
        const c = await db.rpc("assegno_compila", { p_numero: num, p_beneficiario: nb.value.trim(), p_importo: imp, p_causale: nc.value.trim() || null }); if (c.error) throw c.error;
        if (nf.files[0]) { const pc = await asCaricaFoto(nf.files[0], "assegni/" + g.data.id); const f = await db.rpc("assegno_foto", { p_id: g.data.id, p_lato: "fronte", p_percorso: pc }); if (f.error) throw f.error; }
        const e = await db.rpc("assegno_emetti", { p_id: g.data.id, p_data_compilazione: oggiRoma(), p_data_emissione: oggiRoma(), p_importo: imp, p_beneficiario: nb.value.trim(), p_causale: nc.value.trim() || null, p_soggetto: null, p_nota: null }); if (e.error) throw e.error;
        avviso(String(c.data || "Salvato.") + " Quando l'assegno arriva in banca, lo trovi in Prima nota banca cliccando il numero.", true); await caricaRegAssegni();
      } catch (err) { avviso("Non salvato: " + ((err && err.message) || err)); bt.disabled = false; }
    });
    box.append(el("details", { class: "card rg-emetti", style: "margin:6px 0" }, el("summary", {}, el("b", {}, "Emetti un assegno: foto e numero")), el("p", { class: "muted" }, "Scrivi il numero, il beneficiario e l'importo e scatta la foto. Resta come assegno disposto; quando la banca lo incassa si collega da solo e dalla Prima nota banca si legge il fornitore."), nn, nb, ni, nc, nf, el("div", { class: "row", style: "margin-top:6px" }, salva)));
    const idxFiltri = box.children.length;
    const f = asFiltro, inp = (id, ph, k) => { const i = el("input", { type: "search", id, placeholder: ph, "aria-label": ph, autocomplete: "off" }); i.value = f[k]; i.addEventListener("input", () => { f[k] = i.value; asVisibili = 150; aggiornaListaRegistro(); }); return i; };
    const sc = el("select", { "aria-label": "Carnet" }, el("option", { value: "" }, "Tutti i carnet"), el("option", { value: "senza" }, "Senza carnet (visti in banca)"), ...asCarnet.map((c) => el("option", { value: c.carnet_id }, c.nome))); sc.value = f.carnet; sc.addEventListener("change", () => { f.carnet = sc.value; asVisibili = 150; aggiornaListaRegistro(); });
    const ss = el("select", { "aria-label": "Stato" }, el("option", { value: "" }, "Tutti gli stati"), ...Object.keys(AS_STATI).map((k) => el("option", { value: k }, AS_STATI[k][0]))); ss.value = f.stato; ss.addEventListener("change", () => { f.stato = ss.value; asVisibili = 150; aggiornaListaRegistro(); });
    const anni = [...new Set(asReg.map((r) => (r.data_emissione || r.data_addebito || r.data_compilazione || "").slice(0, 4)).filter(Boolean))].sort().reverse(); const sa = el("select", { "aria-label": "Anno" }, el("option", { value: "" }, "Tutti gli anni"), ...anni.map((a) => el("option", { value: a }, a))); sa.value = f.anno; sa.addEventListener("change", () => { f.anno = sa.value; asVisibili = 150; aggiornaListaRegistro(); });
    const cb = (t, k) => { const i = el("input", { type: "checkbox" }); i.checked = f[k]; i.addEventListener("change", () => { f[k] = i.checked; asVisibili = 150; aggiornaListaRegistro(); }); return el("label", { style: "display:inline-flex;gap:4px;align-items:center;margin-right:10px" }, i, t); };
    // una sola riga: ricerca, cinque spunte rapide, «Azzera» e «Altri filtri» (chiuso); regola dello spazio, 22/11/2026
    const grid = el("div", { class: "fp-filtri" }, ...[["Carnet", sc], ["Stato", ss], ["Anno", sa], ["Numero (da 3 cifre)", inp("rg-num", "Numero assegno", "numero")], ["Fattura", inp("rg-fatt", "Numero fattura", "fattura")], ["Importo esatto", inp("rg-esatto", "Importo esatto", "esatto")], ["Minimo", inp("rg-min", "Importo minimo", "min")], ["Massimo", inp("rg-max", "Importo massimo", "max")]].map(([e, c]) => el("div", {}, el("label", {}, e), c)));
    const az = el("button", { type: "button", class: "sec small" }, "Azzera i filtri"); az.addEventListener("click", () => { Object.assign(asFiltro, { carnet: "", stato: "", testo: "", numero: "", esatto: "", min: "", max: "", fattura: "", anno: "", senzaFoto: false, senzaFattura: false, attesa: false, verificare: false, annullati: false }); disegnaRegAssegni(); });
    box.append(el("div", { class: "rg-rapidi" }, inp("rg-testo", "Beneficiario o fornitore", "testo"), cb("Senza foto", "senzaFoto"), cb("Senza fattura", "senzaFattura"), cb("In attesa banca", "attesa"), cb("Da verificare", "verificare"), cb("Annullati, respinti, stornati", "annullati"), az,
      el("details", { class: "rg-altri" }, el("summary", {}, "Altri filtri"), grid)));
    // telefono: i filtri stanno in un riquadro chiuso, per vedere subito l'elenco (regola spazio, 21/11/2026)
    if (window.innerWidth <= 900) { const det = el("details", { class: "card", style: "margin:6px 0" }, el("summary", { style: "font-weight:700;cursor:pointer" }, "Filtri")); [...box.children].slice(idxFiltri).forEach((k) => det.append(k)); box.append(det); }
    box.append(el("div", { id: "rg-lista" })); aggiornaListaRegistro();
  }
  function aggiornaListaRegistro() {
    const l = $("rg-lista"); if (!l) return; l.replaceChildren(); const r = asReg.filter(asFiltra), vis = r.slice(0, asVisibili);
    const tot = r.reduce((t, x) => t + Number(x.importo || 0), 0);
    l.append(cifreGC([["Assegni", String(r.length)], ["Totale", asNumero(tot)], ["Senza foto", String(r.filter((x) => !x.foto_presente).length)], ["In attesa banca", String(r.filter((x) => x.stato_bancario === "in attesa banca").length)], ["Da verificare", String(r.filter((x) => x.stato_ciclo === "da_verificare").length)]]));
    if (!r.length) { l.append(el("p", { class: "muted" }, "Nessun assegno con questi filtri.")); return; }
    const due = (alto, basso) => el("div", {}, el("div", {}, alto), basso ? el("div", { class: "muted", style: "font-size:.85em" }, basso) : "");
    l.append(tabellaGC([
      { t: "Numero", forte: true, v: (x) => due(x.numero, x.carnet ? "carnet " + x.carnet : "") },
      { t: "Emesso", v: (x) => due(x.data_emissione ? data(x.data_emissione) : x.data_compilazione ? "compilato " + data(x.data_compilazione) : "—", x.data_addebito ? "addebitato " + data(x.data_addebito) : "") },
      { t: "Beneficiario / fornitore", v: (x) => { const nome = x.beneficiario || x.fornitore; if (nome) return due(nome, x.fornitore && x.beneficiario && x.fornitore !== x.beneficiario ? x.fornitore : ""); if (x.fornitore_fattura) return due(x.fornitore_fattura, "dalla fattura collegata"); return due(x.origine === "banca" ? "non scritto" : "", x.origine === "banca" ? "l'estratto non riporta il beneficiario" : ""); } },
      { t: "Importo", n: true, v: (x) => asNumero(x.importo) },
      { t: "Fattura / causale", v: (x) => due(((x.fatture || x.fatture_banca || "") + (x.residuo_fattura != null ? " · residuo " + asNumero(x.residuo_fattura) : "")) || "non associata", x.causale || "") },
      { t: "Stato", v: (x) => el("div", {}, asStato(x.stato_ciclo), " ", etichettaGC(x.foto_presente ? "foto" : "senza foto", x.foto_presente ? "fatto" : "giallo"), (x.sostituisce_numero || x.sostituito_da_numero) ? el("div", { class: "muted", style: "font-size:.85em" }, x.sostituisce_numero ? "sostituisce " + x.sostituisce_numero : "sostituito da " + x.sostituito_da_numero) : "", x.stato_bancario ? el("div", { class: "muted", style: "font-size:.85em" }, x.stato_bancario) : "") },
      { t: "", az: true, v: (x) => asPulsante("Apri", async () => asApriScheda(x.id), "small", "Compila, foto, fattura, annulla, storna, storico") },
    ], vis, { clic: (x) => asApriScheda(x.id) }));
    if (vis.length < r.length) { const b = el("button", { type: "button", class: "sec" }, "Mostra altri (" + (r.length - vis.length) + ")"); b.addEventListener("click", () => { asVisibili += 150; aggiornaListaRegistro(); }); l.append(b); }
  }
  async function asApriScheda(id) {
    const dlg = $("rg-dialog"); asApertoId = id; const rr = await db.from("assegni_registro").select("*").eq("id", id).maybeSingle(); if (rr.error || !rr.data) { avviso("Assegno non trovato."); return; } const x = rr.data;
    const [st, af, ca, rc] = await Promise.all([db.from("assegni_storico").select("*").eq("assegno_id", id).order("quando", { ascending: false }).limit(200), db.from("assegni_fatture").select("fattura_id,importo,fatture(numero,data,totale)").eq("assegno_id", id).limit(50),
      db.from("assegni_candidati_banca").select("*").eq("assegno_id", id).limit(20), db.from("assegni_riconciliazioni").select("*").eq("assegno_id", id).limit(20)]);
    dlg.replaceChildren(); const ricarica = async () => { await caricaRegAssegni(); await asApriScheda(id); };
    const chiudi = el("button", { type: "button", class: "sec small" }, "Chiudi"); chiudi.addEventListener("click", () => dlg.close());
    dlg.append(el("div", { class: "as-testa" }, el("div", {}, el("b", {}, "Assegno " + x.numero), " ", asStato(x.stato_ciclo), el("div", { class: "muted" }, [x.carnet ? "carnet " + x.carnet : "senza carnet", x.conto ? "conto …" + x.conto : "", x.origine === "banca" ? "rilevato da banca" : ""].filter(Boolean).join(" · "))), chiudi));
    const corpo = el("div", { class: "as-corpo" }); dlg.append(corpo);
    if (x.stato_ciclo === "documento_mancante") corpo.append(el("div", { class: "as-avviso" }, "Documento mancante: manca la foto del fronte. L'assegno è salvato ma resta da completare."));
    if (x.origine === "banca") corpo.append(el("div", { class: "as-avviso" }, "Assegno rilevato da banca — documento da recuperare. Numero e importo vengono dall'estratto conto; beneficiario, foto e fattura non sono noti e non sono inventati."));
    corpo.append(cifreGC([["Importo", asNumero(x.importo)], ["Quota assegnata a fatture", asNumero(x.quota_assegnata)], ["Residuo fattura", x.residuo_fattura == null ? "—" : asNumero(x.residuo_fattura)], ["Giorni dall'emissione", x.giorni_da_emissione == null ? "—" : String(x.giorni_da_emissione)]]));
    const sb = el("section", {}, el("h3", {}, "Banca"));
    if (x.movimento_id) sb.append(el("p", {}, "Addebito del " + (x.data_addebito ? data(x.data_addebito) : "?") + ": " + (x.movimento_descrizione || "movimento " + x.movimento_id)));
    else sb.append(el("p", { class: "muted" }, "Nessun addebito in banca: l'assegno emesso resta «in attesa banca». La foto prova l'emissione, non il pagamento."));
    (ca.data || []).forEach((c) => { const riga = el("div", { class: "as-azioni" }, el("span", {}, "Candidato: " + data(c.data) + " · " + asNumero(c.importo) + " · " + c.descrizione)); riga.append(asPulsante("Conferma questa riga", async () => { if (!confirm("Confermare che questo prelievo è l'assegno " + x.numero + "?")) return; const r = await db.rpc("assegno_conferma_riconciliazione", { p_id: id, p_movimento: c.movimento_id }); if (r.error) throw r.error; await ricarica(); })); sb.append(riga); });
    (rc.data || []).filter((c) => c.esito === "ambiguo").forEach((c) => sb.append(el("p", { class: "muted" }, "Numero trovato in banca ma da verificare: " + (c.nota || ""))));
    corpo.append(sb);
    const modificabile = !["annullato", "stornato", "respinto", "sostituito", "archiviato", "scaduto"].includes(x.stato_ciclo); const sf = el("section", {}, el("h3", {}, x.importo == null ? "Compila ed emetti" : "Modifica"));
    if (modificabile) {
      const f = el("div", { class: "as-form" }), campo = (t, i, tutta) => el("div", tutta ? { class: "tutta" } : {}, el("label", {}, t), i), val = (v) => (v == null ? "" : v);
      const dC = el("input", { type: "date", value: val(x.data_compilazione) || hrOggi() }), dE = el("input", { type: "date", value: val(x.data_emissione) }), im = el("input", { type: "text", inputmode: "decimal", value: x.importo == null ? "" : String(x.importo).replace(".", ",") }), be = el("input", { type: "text", value: val(x.beneficiario) }), ce = el("input", { type: "text", value: val(x.causale) }), no = el("input", { type: "text", value: val(x.nota) });
      f.append(campo("Data di compilazione", dC), campo("Data di emissione", dE), campo("Importo esatto", im), campo("Beneficiario", be), campo("Causale", ce, true), campo("Note", no, true));
      const riconc = x.stato_ciclo === "pagato_riconciliato";
      sf.append(f); if (riconc) sf.append(el("p", { class: "muted" }, "Assegno già riconciliato: i dati originali non si sovrascrivono. Ogni correzione crea una rettifica con motivo; se cambia l'importo la riconciliazione torna «Da verificare»."));
      sf.append(el("div", { class: "as-azioni" }, asPulsante(riconc ? "Registra la rettifica" : "Salva", async () => {
        const imp = Number(String(im.value).replace(",", "."));
        if (riconc) {
          const m = prompt("Motivo della rettifica:") || ""; if (!m.trim()) return; const campi = [["importo", im.value.replace(",", "."), x.importo == null ? "" : String(x.importo)], ["beneficiario", be.value, x.beneficiario || ""], ["causale", ce.value, x.causale || ""], ["nota", no.value, x.nota || ""]];
          for (const [k, v, old] of campi) if (String(v) !== String(old) && String(v) !== "") { const r = await db.rpc("assegno_rettifica", { p_id: id, p_campo: k, p_valore: String(v), p_motivo: m }); if (r.error) throw r.error; }
        } else { const r = await db.rpc("assegno_emetti", { p_id: id, p_data_compilazione: dC.value || null, p_data_emissione: dE.value || null, p_importo: imp, p_beneficiario: be.value, p_causale: ce.value || null, p_soggetto: x.soggetto_id || null, p_nota: no.value || null }); if (r.error) throw r.error; }
        await ricarica();
      }, "small", "Importo al centesimo; senza data di emissione resta «compilato»")));
    } else sf.append(el("p", { class: "muted" }, "Assegno «" + (AS_STATI[x.stato_ciclo] || [x.stato_ciclo])[0] + "»: niente modifiche."));
    corpo.append(sf);
    const sfo = el("section", {}, el("h3", {}, "Foto (fronte e retro)")), az = el("div", { class: "as-azioni" });
    [["fronte", x.foto_fronte], ["retro", x.foto_retro]].forEach(([lato, pc]) => {
      const lb = el("label", { class: "btn small sec" }, pc ? "Sostituisci la foto del " + lato : "Carica la foto del " + lato, el("input", { type: "file", accept: "image/*,application/pdf", hidden: true }));
      lb.querySelector("input").addEventListener("change", async (e) => { const fl = e.target.files[0]; if (!fl) return; try { const p2 = await asCaricaFoto(fl, "assegni/" + id); const r = await db.rpc("assegno_foto", { p_id: id, p_lato: lato, p_percorso: p2 }); if (r.error) throw r.error; await ricarica(); } catch (er) { asErrore(er); } });
      az.append(lb); if (pc) az.append(asPulsante("Apri il " + lato, async () => asApriFoto(pc)));
    });
    sfo.append(az); corpo.append(sfo);
    const sfa = el("section", {}, el("h3", {}, "Fattura o rata")); const leg = af.data || [];
    leg.forEach((l) => { const riga = el("div", { class: "as-azioni" }, el("span", {}, "Fattura " + ((l.fatture || {}).numero || "") + " del " + (((l.fatture || {}).data) ? data(l.fatture.data) : "") + " · totale " + asNumero((l.fatture || {}).totale) + " · quota " + asNumero(l.importo)));
      if (x.stato_ciclo !== "pagato_riconciliato") riga.append(asPulsante("Togli", async () => { const m = prompt("Motivo:") || ""; if (!m.trim()) return; const r = await db.rpc("assegno_dissocia_fattura", { p_id: id, p_fattura: l.fattura_id, p_motivo: m }); if (r.error) throw r.error; await ricarica(); })); sfa.append(riga); });
    if (!leg.length) sfa.append(el("p", { class: "muted" }, x.fatture_banca ? "Fattura collegata dalla banca: " + x.fatture_banca : "Nessuna fattura associata."));
    if (x.soggetto_id && x.importo != null && modificabile) {
      const cand = el("div", {}); const b = asPulsante("Mostra le fatture del fornitore", async () => { const r = await db.from("fatture").select("id,numero,data,totale").eq("soggetto_id", x.soggetto_id).order("data", { ascending: false }).limit(40); if (r.error) throw r.error; cand.replaceChildren(tabellaGC([{ t: "Fattura", forte: true, v: (y) => y.numero }, { t: "Data", v: (y) => data(y.data) }, { t: "Totale", n: true, v: (y) => asNumero(y.totale) }, { t: "", az: true, v: (y) => asPulsante("Associa", async () => { const q = prompt("Quota di questo assegno per la fattura " + y.numero + " (vuoto = tutto il possibile):", ""); const rr2 = await db.rpc("assegno_associa_fattura", { p_id: id, p_fattura: y.id, p_quota: q ? Number(String(q).replace(",", ".")) : null }); if (rr2.error) throw rr2.error; await ricarica(); }) }], r.data || [])); });
      sfa.append(el("div", { class: "as-azioni" }, b), cand);
    } else if (modificabile) sfa.append(el("p", { class: "muted" }, "Per associare una fattura servono l'importo e il fornitore."));
    corpo.append(sfa);
    const sz = el("section", {}, el("h3", {}, "Azioni")), az2 = el("div", { class: "as-azioni" });
    if (!["pagato_riconciliato", "annullato", "stornato", "respinto"].includes(x.stato_ciclo) && !x.movimento_id) az2.append(asPulsante("Annulla l'assegno", async () => { const m = prompt("Motivo dell'annullamento (il numero resta consumato):") || ""; if (!m.trim()) return; const r = await db.rpc("assegno_annulla", { p_id: id, p_motivo: m }); if (r.error) throw r.error; await ricarica(); }));
    if (x.stato_ciclo === "pagato_riconciliato") { az2.append(asPulsante("Storna", async () => { const m = prompt("Motivo dello storno:") || ""; if (!m.trim()) return; const r = await db.rpc("assegno_storna", { p_id: id, p_motivo: m, p_movimento_storno: null, p_respinto: false }); if (r.error) throw r.error; await ricarica(); }), asPulsante("Segna respinto", async () => { const m = prompt("Motivo (assegno respinto):") || ""; if (!m.trim()) return; const r = await db.rpc("assegno_storna", { p_id: id, p_motivo: m, p_movimento_storno: null, p_respinto: true }); if (r.error) throw r.error; await ricarica(); })); }
    if (["annullato", "stornato", "respinto", "scaduto"].includes(x.stato_ciclo) && !x.sostituito_da_numero) az2.append(asPulsante("Crea sostitutivo", async () => { const l = await db.from("assegni").select("id,numero").eq("stato_ciclo", "disponibile").order("numero").limit(30); if (l.error) throw l.error; const lista = l.data || []; if (!lista.length) { avviso("Non ci sono moduli liberi: crea o apri un carnet."); return; } const n = prompt("Numero del modulo sostitutivo (liberi: " + lista.slice(0, 10).map((y) => y.numero).join(", ") + "…):", lista[0].numero) || ""; const t = lista.find((y) => y.numero === n.trim()); if (!t) { avviso("Numero non libero."); return; } const r = await db.rpc("assegno_sostituisci", { p_vecchio: id, p_nuovo: t.id }); if (r.error) throw r.error; await ricarica(); }));
    if (x.fatture || x.fatture_banca) az2.append(asPulsante("Vedi le fatture", async () => { dlg.close(); ricorda("scheda_s2", "fatture"); sezione("s2"); }, "sec small", "Apre l'elenco delle fatture"));
    sz.append(az2); corpo.append(sz);
    const ss2 = el("section", {}, el("h3", {}, "Storico")); const h = st.data || [];
    ss2.append(h.length ? tabellaGC([{ t: "Quando", v: (y) => new Date(y.quando).toLocaleString("it-IT", { dateStyle: "short", timeStyle: "short" }) }, { t: "Chi", v: (y) => y.utente }, { t: "Cosa", v: (y) => y.azione + (y.campo ? " · " + y.campo : "") }, { t: "Prima", v: (y) => y.prima || "" }, { t: "Dopo", v: (y) => y.dopo || "" }, { t: "Motivo", v: (y) => [y.motivo, y.effetto].filter(Boolean).join(" — ") }], h) : el("p", { class: "muted" }, "Nessuna modifica registrata."));
    corpo.append(ss2); if (!dlg.open) dlg.showModal();
  }

  /* COLLEGAMENTI e AUTO E CONDUCENTI (19/11/2026) */
  const CL_STATO = { ok: ["In regola", "fatto"], attenzione: ["Da guardare", "giallo"], fermo: ["Fermo", "rosso"] };
  async function caricaCollegamenti() {
    avviso(""); const box = $("cgm-corpo"); box.replaceChildren();
    const r = await db.rpc("collegamenti_stato");
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const righe = r.data || [];
    const aree = [...new Set(righe.map((x) => x.area))];
    box.append(cifreGC([["Voci controllate", String(righe.length)], ["Da guardare", String(righe.filter((x) => x.stato === "attenzione").length)], ["Ferme", String(righe.filter((x) => x.stato === "fermo").length)]]));
    aree.forEach((a) => {
      box.append(el("h3", { style: "margin:1rem 0 .4rem" }, a));
      box.append(tabellaGC([
        { t: "Voce", forte: true, v: (x) => x.voce },
        { t: "Valore", n: true, v: (x) => el("b", {}, x.valore) },
        { t: "Stato", v: (x) => etichettaGC((CL_STATO[x.stato] || [x.stato, "neutro"])[0], (CL_STATO[x.stato] || [x.stato, "neutro"])[1]) },
      ], righe.filter((x) => x.area === a), { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.nota || "Nessuna nota."), x.aggiornato ? el("p", { class: "muted" }, "Aggiornato: " + new Date(x.aggiornato).toLocaleString("it-IT", { timeZone: "Europe/Rome" })) : "")); } }));
    });
  }

  let cdRighe = [], cdCerca = "";
  async function caricaConducenti() {
    avviso("");
    const r = await db.from("veicoli_conducenti_elenco").select("*").order("verbali", { ascending: false, nullsFirst: false });
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; } cdRighe = r.data || []; disegnaConducenti();
  }
  function disegnaConducenti() {
    const box = $("cd-corpo"); box.replaceChildren();
    const ce = el("input", { type: "search", placeholder: "Targa o intestatario", autocomplete: "off", "aria-label": "Cerca" }); ce.value = cdCerca; box.append(skFiltro(["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { cdCerca = ce.value; out.replaceChildren(); const q = cdCerca.trim().toLowerCase();
      const r = cdRighe.filter((x) => !q || ((x.targa || "") + " " + (x.intestatari || "")).toLowerCase().includes(q));
      out.append(cifreGC([["Targhe", String(r.length)], ["Verbali", String(r.reduce((t, x) => t + Number(x.verbali || 0), 0))], ["Verbali senza conducente indicato", String(r.reduce((t, x) => t + Number(x.verbali_senza_conducente || 0), 0))]]));
      out.append(tabellaGC([
        { t: "Targa", forte: true, v: (x) => x.targa },
        { t: "Intestato a", v: (x) => (x.intestatari || "—") + (x.veicolo_personale ? " (personale)" : "") },
        { t: "Verbali", n: true, v: (x) => x.verbali || 0 },
        { t: "Conducente", v: (x) => (x.conducente_attuale ? etichettaGC(x.conducente_attuale, "fatto") : etichettaGC("non indicato", "giallo")) },
        { t: "Senza conducente", n: true, v: (x) => x.verbali_senza_conducente || 0 },
      ], r, { dettaglio: (x, td) => cdDettaglio(x, td) })); };
    ce.addEventListener("input", vai); vai();
  }
  async function cdDettaglio(x, td) {
    td.replaceChildren(el("p", { class: "muted" }, "Carico…"));
    const r = await db.from("veicoli_conducenti").select("*").eq("targa", x.targa).is("annullato_il", null).order("dal", { ascending: false });
    if (r.error) { td.replaceChildren(el("p", { class: "muted" }, "Lettura non riuscita: " + r.error.message)); return; }
    const lista = r.data || [], dov = el("div", { class: "fp-dett" });
    dov.append(el("p", { class: "muted" }, "I documenti dicono solo a chi è intestato il verbale, non chi guidava. Qui scrivi chi guidava, il periodo e da dove lo sai."));
    if (lista.length) dov.append(tabellaGC([
      { t: "Conducente", forte: true, v: (c) => c.conducente },
      { t: "Dal", v: (c) => data(c.dal) }, { t: "Al", v: (c) => (c.al ? data(c.al) : "in corso") },
      { t: "Fonte", v: (c) => c.fonte + (c.nota ? " · " + c.nota : "") },
      { t: "Azioni", az: true, v: (c) => { const w = el("span", {});
        if (!c.al) w.append(pulsanteGC("Chiudi", async () => { const d = prompt("Fino a che giorno guidava? (aaaa-mm-gg)", new Date().toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" })); if (!d) return; const e = await db.rpc("conducente_chiudi", { p_id: c.id, p_al: d }); if (e.error) { avviso("Non chiuso: " + e.error.message); return; } await caricaConducenti(); }, "btn small"), " ");
        w.append(pulsanteGC("Annulla", async () => { const m = prompt("Perché annulli? (resta nello storico)"); if (!m) return; const e = await db.rpc("conducente_annulla", { p_id: c.id, p_motivo: m }); if (e.error) { avviso("Non annullato: " + e.error.message); return; } await caricaConducenti(); }, "btn small"));
        return w; } },
    ], lista));
    else dov.append(el("p", {}, "Nessun conducente scritto per questa targa."));
    const nome = el("input", { type: "text", placeholder: "Nome e cognome", "aria-label": "Conducente" }), dal = el("input", { type: "date", "aria-label": "Dal" }), al = el("input", { type: "date", "aria-label": "Al (vuoto = in corso)" }),
      fonte = el("input", { type: "text", placeholder: "Fonte: documento, messaggio, parola del titolare", "aria-label": "Fonte" }), nota = el("input", { type: "text", placeholder: "Nota (facoltativa)", "aria-label": "Nota" });
    const salva = pulsanteGC("Salva conducente", async (b) => {
      if (!nome.value.trim() || !dal.value || !fonte.value.trim()) { avviso("Servono nome, data di inizio e fonte."); return; }
      b.disabled = true; const e = await db.rpc("conducente_assegna", { p_targa: x.targa, p_conducente: nome.value, p_dal: dal.value, p_al: al.value || null, p_fonte: fonte.value, p_nota: nota.value || null });
      if (e.error) { b.disabled = false; avviso("Non salvato: " + e.error.message); return; }
      avviso("Conducente salvato.", true); await caricaConducenti(); }, "btn small");
    dov.append(el("h4", { style: "margin:.6rem 0 .3rem" }, "Aggiungi chi guidava"), skFiltro(["Conducente", nome], ["Dal", dal], ["Al (vuoto = in corso)", al], ["Fonte (obbligatoria)", fonte], ["Nota", nota]), salva);
    td.replaceChildren(dov);
  }

  /* IMPOSTAZIONI HACCP e HOME REPARTI (19/11/2026): conteggi veri dalla vista lotti_haccp_stato, nessun dato inventato */
  const LH_STATO = { ok: ["In regola", "fatto"], attenzione: ["Da fare", "giallo"] };
  async function caricaLottiHaccp(pagina, boxId) {
    avviso(""); const box = $(boxId); box.replaceChildren();
    const r = await db.from("lotti_haccp_stato").select("*").eq("pagina", pagina).order("ordine");
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return null; }
    return { box, righe: r.data || [] };
  }
  async function caricaImpHaccp() {
    const d = await caricaLottiHaccp("impostazioni", "ih-corpo"); if (!d) return;
    const { box, righe } = d;
    box.append(cifreGC([["Voci", String(righe.length)], ["Da fare", String(righe.filter((x) => x.stato === "attenzione").length)]]));
    [...new Set(righe.map((x) => x.area))].forEach((a) => {
      box.append(el("h3", { style: "margin:1rem 0 .4rem" }, a));
      box.append(tabellaGC([
        { t: "Voce", forte: true, v: (x) => x.voce },
        { t: "Quanti", n: true, v: (x) => el("b", {}, String(x.valore)) },
        { t: "Stato", v: (x) => etichettaGC((LH_STATO[x.stato] || [x.stato || "", ""])[0], (LH_STATO[x.stato] || [])[1] || "") },
        { t: "Pagina", az: true, v: (x) => hcLink("Apri ›", x.vai) },
      ], righe.filter((x) => x.area === a), { dettaglio: (x, td) => { td.replaceChildren(el("div", { class: "fp-dett" }, el("p", {}, x.nota || "Nessuna nota."))); } }));
    });
  }
  async function caricaHomeReparti() {
    const box = $("hr-corpo");
    const apri = (percorso) => () => vaiA(percorso);
    const gruppi = [
      ["Controlli del giorno", [
        ["Apertura", "Controlli prima del servizio", () => apriFaseHaccp("apertura")],
        ["Servizio", "Temperature e lavorazioni", () => apriFaseHaccp("servizio")],
        ["Chiusura", "Pulizie e controlli finali", () => apriFaseHaccp("chiusura")],
        ["Sanificazione", "Punti del piano di pulizia", () => apriFaseHaccp("sanificazione")],
        ["Abbattimento", "Registro dei controlli del freddo", () => apriFaseHaccp("abbattimento")],
        ["Non conformità", "Anomalie e azioni correttive", () => apriFaseHaccp("")],
      ]],
      ["Merci e produzioni", [
        ["Carico merci", "Fatture, partite e lotti da verificare", apri("s14/ricezione")],
        ["Fornitori", "Anagrafica e associazioni", apri("s14/associa")],
        ["Preparazioni", "Ricette e produzione", apri("s14/ricette")],
        ["Rintracciabilità", "Archivio dei lotti prodotti", apri("s15/archivio")],
        ["Libro allergeni", "Ingredienti, allergeni e tracce", apri("s15/allergeni")],
        ["Etichette", "Stampa dei lotti prodotti", apri("s15/etichette")],
      ]],
      ["Registri e documenti", [
        ["Archivio documentale", "Documenti aziendali", () => vaiAPannello("archiviodoc")],
        ["Lavagna magazzino", "Richieste da prelevare", apri("s14/lavagna")],
        ["Ordini", "Carrello e forniture", apri("s14/ordini")],
        ["Scorte minime", "Giacenze da controllare", apri("s14/scorte")],
        ["Smaltimenti", "Registro delle uscite", apri("s15/smaltimenti")],
      ]],
    ];
    const dati = el("div", { "aria-live": "polite" });
    box.replaceChildren(dati, ...gruppi.map(([titolo, voci]) =>
      el("section", { class: "lavoro-gruppo" }, el("h3", {}, titolo),
        el("div", { class: "lavoro-scorciatoie" }, voci.map(([nome, descrizione, azione]) => {
          const b = el("button", { type: "button", class: "lavoro-scorciatoia" },
            el("strong", {}, nome), el("small", {}, descrizione));
          b.addEventListener("click", azione);
          return b;
        })))));
    const r = await db.from("lotti_haccp_stato").select("voce,valore").eq("pagina", "home").order("ordine");
    if (r.error) { dati.textContent = "Conteggi non disponibili."; return; }
    if (r.data?.length) dati.append(cifreGC(r.data.map((x) => [x.voce, String(x.valore)])));
  }

  /* ARCHIVIO DOLCE (19/11/2026): ricettario sorgente immutabile (public/archivio_dolce.json, 217 ricette + 32 preparazioni base) */
  let adDati = null, adItems = [], adPerId = new Map(), adColl = [], adOper = [], adCostruito = false, adAperto = "";
  const ad = { q: "", scope: "recipe", fonte: "", tipo: "", ord: "number", visibili: 30, tema: "chiaro" };
  const adNorm = (v) => String(v ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLocaleLowerCase("it");
  const adTipo = (v) => String(v || "Non indicata").replace(/^[^\p{L}\p{N}]+/u, "").trim();
  const adConfronta = new Intl.Collator("it", { sensitivity: "base", numeric: true }).compare;
  // una parola della ricerca combacia se è contenuta nel testo oppure (da 5 lettere) se una parola del testo inizia con la sua radice: «lampone» trova «lamponi»
  const adToken = (testo, t) => { if (testo.includes(t)) return true; if (t.length < 5) return false; const radice = t.slice(0, -1); return testo.split(/[^\p{L}\p{N}]+/u).some((p) => p.startsWith(radice)); };
  async function caricaArchivioDolce() {
    avviso("");
    if (!adDati) {
      try { const r = await fetch("archivio_dolce.json", { cache: "no-cache" }); if (!r.ok) throw new Error("file non trovato (" + r.status + ")"); adDati = await r.json(); }
      catch (e) { avviso("L'archivio delle ricette non si legge: " + e.message); return; }
      adItems = [...adDati.recipes, ...adDati.components]; adPerId = new Map(adItems.map((x) => [x.id, x]));
      adItems.forEach((x) => { x._cerca = adNorm([x.name, x.source, x.type, x.components, x.parentRecipe, x.ingredients, x.notes, x.procedure].join(" ")); });
      ad.tema = ricorda("archivio_dolce_tema") === "scuro" ? "scuro" : "chiaro";
    }
    const [c, r] = await Promise.all([db.from("ricette_archivio_collegamenti").select("*").eq("attivo", true).limit(1000), db.from("ricette_elenco").select("id,nome,fonte,nascosta").limit(1000)]);
    adColl = c.error ? [] : c.data || []; adOper = r.error ? [] : r.data || [];
    disegnaArchivioDolce();
    const ap = ricorda("apri_archivio-dolce"); if (ap) { ricorda("apri_archivio-dolce", ""); apriSchedaDolce(ap); }
  }
  function adFiltrati() {
    const tok = adNorm(ad.q).split(/\s+/).filter(Boolean);
    const r = adItems.filter((x) => (ad.scope === "all" || x.kind === ad.scope) && (!ad.fonte || x.source === ad.fonte) && (!ad.tipo || adTipo(x.type) === ad.tipo) && tok.every((t) => adToken(x._cerca, t)));
    return r.sort((a, b) => ad.ord === "name" ? adConfronta(a.name, b.name) : ad.ord === "source" ? adConfronta(a.source, b.source) || adConfronta(a.name, b.name) : a.kind !== b.kind ? (a.kind === "recipe" ? -1 : 1) : a.number - b.number);
  }
  function disegnaArchivioDolce() {
    const box = $("ard-corpo"); const m = adDati.meta;
    if (!adCostruito) {
      adCostruito = true; box.replaceChildren();
      const radice = el("div", { class: "ard", id: "ard-radice" }); box.append(radice);
      const tema = el("button", { type: "button", class: "ard-btn", id: "ard-tema", "aria-label": "Cambia tema chiaro o scuro" }, "Tema"); tema.addEventListener("click", () => { ad.tema = ad.tema === "scuro" ? "chiaro" : "scuro"; ricorda("archivio_dolce_tema", ad.tema); radice.dataset.tema = ad.tema; const d = $("ard-dialog"); if (d) d.dataset.tema = ad.tema; });
      radice.append(el("div", { class: "ard-testa" }, el("div", {}, el("h2", { class: "ard-titolo" }, "Archivio ", el("em", {}, "Dolce")), el("p", { class: "muted", style: "margin:.3rem 0 0;color:var(--muted);font-family:system-ui,sans-serif;font-size:.88rem" }, "Le ricette del ricettario Ceraldi come sono scritte nel file originale: nulla è corretto né completato.")), el("div", { style: "display:flex;gap:10px;align-items:center" }, el("div", { class: "ard-num" }, String(m.recipeCount), el("small", {}, "ricette")), tema)));
      const cerca = el("input", { type: "search", id: "ard-cerca", placeholder: "Cerca per nome, ingrediente, fonte, nota…", autocomplete: "off", "aria-label": "Cerca nelle ricette" });
      const seg = el("div", { class: "ard-seg", role: "group", "aria-label": "Che cosa mostrare" });
      [["recipe", "Ricette (" + m.recipeCount + ")"], ["component", "Basi (" + m.componentCount + ")"], ["all", "Tutto (" + m.searchableItemCount + ")"]].forEach(([k, n]) => { const b = el("button", { type: "button", "data-scope": k, "aria-pressed": String(ad.scope === k) }, n); b.addEventListener("click", () => { ad.scope = k; ad.visibili = 30; aggiornaDolce(); }); seg.append(b); });
      const fonti = [...new Set(adItems.map((x) => x.source).filter(Boolean))].sort(adConfronta), tipi = [...new Set(adItems.map((x) => adTipo(x.type)).filter(Boolean))].sort(adConfronta);
      const sf = el("select", { id: "ard-fonte", "aria-label": "Fonte" }, el("option", { value: "" }, "Tutte le fonti"), ...fonti.map((v) => el("option", { value: v }, v)));
      const st = el("select", { id: "ard-tipo", "aria-label": "Tipologia" }, el("option", { value: "" }, "Tutte le tipologie"), ...tipi.map((v) => el("option", { value: v }, v)));
      const so = el("select", { id: "ard-ord", "aria-label": "Ordina per" }, el("option", { value: "number" }, "Ordine del file"), el("option", { value: "name" }, "Titolo"), el("option", { value: "source" }, "Fonte"));
      const az = el("button", { type: "button", class: "ard-btn", id: "ard-azzera" }, "Azzera");
      let t = 0; cerca.addEventListener("input", () => { clearTimeout(t); t = setTimeout(() => { ad.q = cerca.value.trim(); ad.visibili = 30; aggiornaDolce(); }, 120); });
      sf.addEventListener("change", () => { ad.fonte = sf.value; ad.visibili = 30; aggiornaDolce(); }); st.addEventListener("change", () => { ad.tipo = st.value; ad.visibili = 30; aggiornaDolce(); }); so.addEventListener("change", () => { ad.ord = so.value; aggiornaDolce(); });
      az.addEventListener("click", () => { Object.assign(ad, { q: "", scope: "recipe", fonte: "", tipo: "", ord: "number", visibili: 30 }); cerca.value = ""; sf.value = ""; st.value = ""; so.value = "number"; aggiornaDolce(); });
      radice.append(el("div", { class: "ard-barra" }, cerca, el("div", { class: "ard-riga" }, seg, sf, st, so, az)));
      radice.append(el("div", { class: "ard-conto", id: "ard-conto", "aria-live": "polite" }), el("div", { class: "ard-griglia", id: "ard-griglia" }), el("div", { id: "ard-altre" }));
      radice.append(el("p", { class: "ard-fonte" }, "File: " + m.sourceFile + " · SHA-256 " + m.sourceSha256));
      const dlg = el("dialog", { class: "ard-dialog", id: "ard-dialog", "aria-label": "Scheda della ricetta" }); radice.append(dlg);
      dlg.addEventListener("close", () => { adAperto = ""; });
    }
    $("ard-radice").dataset.tema = ad.tema; const d0 = $("ard-dialog"); if (d0) d0.dataset.tema = ad.tema;
    aggiornaDolce();
  }
  function aggiornaDolce() {
    const f = adFiltrati(), vis = f.slice(0, ad.visibili);
    document.querySelectorAll("#ard-radice [data-scope]").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.scope === ad.scope)));
    $("ard-conto").textContent = (ad.q ? "Risultati per «" + ad.q + "»: " : "") + f.length + (f.length === 1 ? " risultato" : " risultati");
    const g = $("ard-griglia"); g.replaceChildren();
    if (!vis.length) g.append(el("div", { class: "ard-vuoto" }, el("b", {}, "Nessuna ricetta trovata"), el("div", {}, "Cambia le parole cercate o premi «Azzera».")));
    vis.forEach((x) => {
      const anteprima = (x.ingredients || x.notes || x.procedure || "Informazione non indicata nel file.").replace(/\n/g, " · ");
      const pallini = el("span", { class: "pallini", title: "Ingredienti, procedimento, note" }, ...[x.ingredients, x.procedure, x.notes].map((v) => el("i", { class: v ? "ok" : "" })));
      const ap = el("button", { type: "button", class: "ard-btn", "data-apri": x.id, "aria-label": "Apri " + x.name }, "Apri"); ap.addEventListener("click", () => apriSchedaDolce(x.id));
      g.append(el("article", { class: "ard-card" }, el("div", { class: "k" }, el("span", {}, x.source || "Fonte non indicata"), el("span", {}, adTipo(x.type))), el("h3", {}, x.name), el("p", {}, anteprima), el("div", { class: "pie" }, pallini, ap)));
    });
    const altre = $("ard-altre"); altre.replaceChildren();
    if (vis.length < f.length) { const b = el("button", { type: "button", class: "ard-btn", style: "margin-top:10px" }, "Mostra altre (" + (f.length - vis.length) + ")"); b.addEventListener("click", () => { ad.visibili += 30; aggiornaDolce(); }); altre.append(b); }
  }
  const adRiquadroIngr = (testo) => {
    if (!testo) return el("div", { class: "manca" }, "Ingredienti non indicati nel file.");
    const ul = el("ul", { class: "ingr" });
    testo.split(/\r?\n/).filter((l) => l.trim()).forEach((l) => { const t = l.trim(); const tit = /:$/.test(t) || (/^[\p{Lu}\d\s'’À-ÖØ-Þ.\-/]+$/u.test(t) && t.length < 80 && !/\d\s*(g|gr|kg|ml|l|pz|n°)/i.test(t)); ul.append(el("li", { class: tit ? "tit" : "" }, t)); });
    return ul;
  };
  function adSchedaTesto(x) {
    const m = adDati.meta, p = x.provenance || {};
    return [x.name, (x.source || "Fonte non indicata") + " · " + adTipo(x.type) + (x.kind === "recipe" ? " · ricetta n. " + x.number : " · preparazione base"), "", "INGREDIENTI", x.ingredients || "Ingredienti non indicati nel file.", "", "PROCEDIMENTO", x.procedure || "Procedimento non indicato nel file.", "", "NOTE", x.notes || "Note o descrizione non indicate nel file.", "",
      "Provenienza: " + m.sourceFile + " · " + (p.sheet || "") + " riga " + (p.row ?? "?") + (p.sourceSheet ? " · foglio fonte " + p.sourceSheet + " riga " + p.sourceRow : ""), "SHA-256 " + m.sourceSha256].join("\n");
  }
  function adStampa(x) {
    const w = window.open("", "_blank"); if (!w) { avviso("Il browser ha bloccato la finestra di stampa: consenti i popup per questo sito."); return; }
    const esc = (v) => String(v).replace(/[&<>]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;" }[c]));
    w.document.write("<!doctype html><meta charset='utf-8'><title>" + esc(x.name) + "</title><body style=\"font:15px/1.5 Georgia,serif;margin:24px;max-width:760px\"><pre style=\"white-space:pre-wrap;font:inherit\">" + esc(adSchedaTesto(x)) + "</pre>");
    w.document.close(); w.focus(); w.print();
  }
  function apriSchedaDolce(id) {
    const x = adPerId.get(id); if (!x) return; adAperto = id;
    const dlg = $("ard-dialog"); dlg.replaceChildren(); dlg.dataset.tema = ad.tema;
    const m = adDati.meta, p = x.provenance || {};
    const cp = adItems.filter((c) => c.kind === "component" && x.kind === "recipe" && c.parentRecipe === x.name && c.source === x.source);
    const madre = x.kind === "component" ? adDati.recipes.find((r) => r.name === x.parentRecipe && r.source === x.source) : null;
    const meta = [adTipo(x.type), x.kind === "component" ? "Preparazione base" : "Ricetta n. " + x.number]; if (x.ingredientCount) meta.push(x.ingredientCount + " ingredienti (dato dell'indice)"); if (x.photo) meta.push("Foto: indicatore nel file");
    const chiudi = el("button", { type: "button", "aria-label": "Chiudi la scheda" }, "Chiudi"); chiudi.addEventListener("click", () => dlg.close());
    const stampa = el("button", { type: "button" }, "Stampa"); stampa.addEventListener("click", () => adStampa(x));
    const copia = el("button", { type: "button" }, "Copia il link"); copia.addEventListener("click", async () => { const h = schedaDi("archiviodolce"); const url = location.origin + location.pathname + h + "/" + x.id; try { await navigator.clipboard.writeText(url); copia.textContent = "Link copiato"; } catch { prompt("Copia il link:", url); } });
    dlg.append(el("div", { class: "d-testa" }, el("div", {}, el("div", { class: "d-fonte" }, x.source || "Fonte non indicata"), el("h2", {}, x.name), el("div", { class: "d-meta" }, ...meta.map((v) => el("span", {}, v)))), el("div", { class: "d-az" }, copia, stampa, chiudi)));
    const sx = el("div", {}), dx = el("div", {});
    sx.append(el("section", {}, el("h3", { class: "etich" }, "Ingredienti"), adRiquadroIngr(x.ingredients)));
    if (cp.length) { const c = el("div", { class: "coll" }); cp.forEach((k) => { const b = el("button", { type: "button", "data-apri": k.id }, k.name); b.addEventListener("click", () => apriSchedaDolce(k.id)); c.append(b); }); sx.append(el("section", {}, el("h3", { class: "etich" }, "Preparazioni collegate"), c)); }
    if (madre) { const b = el("button", { type: "button", "data-apri": madre.id }, madre.name); b.addEventListener("click", () => apriSchedaDolce(madre.id)); sx.append(el("section", {}, el("h3", { class: "etich" }, "Ricetta di appartenenza"), el("div", { class: "coll" }, b))); }
    sx.append(operativeDolce(x));
    dx.append(el("section", {}, el("h3", { class: "etich" }, "Procedimento"), x.procedure ? el("div", { class: "proc" }, x.procedure) : el("div", { class: "manca" }, "Procedimento non indicato nel file.")));
    dx.append(el("section", {}, el("h3", { class: "etich" }, "Note e descrizione"), x.notes ? el("div", { class: "nota" }, x.notes) : el("div", { class: "manca" }, "Note o descrizione non indicate nel file.")));
    const diff = x.sourceDifferences && x.sourceDifferences.ingredients;
    if (diff) dx.append(el("section", {}, el("h3", { class: "etich" }, "Differenza interna al file"), el("div", { class: "avviso-diff" }, el("strong", {}, "Il foglio unificato e il foglio fonte riportano ingredienti diversi."), el("div", {}, "Sopra c'è la versione del foglio «" + (p.sheet || "") + "» (riga " + (p.row ?? "?") + "). La versione del foglio «" + (p.sourceSheet || "fonte") + "» (riga " + (p.sourceRow ?? "?") + ") è:"), el("pre", {}, diff.sourceSheet), el("div", { class: "prov", style: "margin-top:6px" }, "Entrambe le versioni restano come nel file: nessuna è stata scelta o corretta."))));
    dx.append(el("section", {}, el("h3", { class: "etich" }, "Provenienza verificabile"), el("div", { class: "prov" }, "File: " + m.sourceFile, el("br"), "Foglio principale: " + (p.sheet || "") + " · riga " + (p.row ?? "?"), p.indexSheet ? el("br") : "", p.indexSheet ? "Indice: " + p.indexSheet + " · riga " + p.indexRow : "", p.sourceSheet ? el("br") : "", p.sourceSheet ? "Foglio fonte: " + p.sourceSheet + " · riga " + p.sourceRow : "", el("br"), "SHA-256: " + m.sourceSha256)));
    dlg.append(el("div", { class: "d-corpo" }, sx, dx));
    if (!dlg.open) dlg.showModal(); dlg.scrollTop = 0;
  }
  // Ricette operative collegate (relazione esplicita per fonte + id) e candidate per nome, mai collegate da sole
  function operativeDolce(x) {
    const box = el("section", {}, el("h3", { class: "etich" }, "Ricetta operativa"));
    const sha = adDati.meta.sourceSha256, nome = (id) => (adOper.find((o) => o.id === id) || {}).nome || "ricetta operativa";
    const legami = adColl.filter((c) => c.source_sha256 === sha && c.kind === x.kind && c.archivio_id === x.id);
    legami.forEach((c) => {
      const op = el("div", { class: "op" }, el("b", {}, nome(c.ricetta_id)), el("div", { class: "prov" }, "Collegata il " + String(c.creato_il).slice(0, 10) + " da " + c.creato_da));
      const ap = el("button", { type: "button" }, "Apri la ricetta operativa"); ap.addEventListener("click", () => { $("ard-dialog").close(); apriRicettaDaId(c.ricetta_id); });
      const sc = el("button", { type: "button" }, "Togli il collegamento"); sc.addEventListener("click", async () => { if (!confirm("Togliere il collegamento? La ricetta operativa e la scheda sorgente non cambiano.")) return; const r = await db.rpc("ricetta_archivio_scollega", { p_id: c.id }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } adColl = adColl.filter((k) => k.id !== c.id); apriSchedaDolce(x.id); });
      op.append(ap, sc); box.append(op);
    });
    const gia = new Set(legami.map((c) => c.ricetta_id));
    const senzaSigla = (v) => adNorm(String(v).replace(/\s*\((base|comune)\)\s*$/i, "")); // «pasta choux (base)» è la ricetta operativa «pasta choux»; le «variante di …» restano fuori
    const cand = adOper.filter((o) => !gia.has(o.id) && senzaSigla(o.nome) === senzaSigla(x.name));
    if (!legami.length && !cand.length) box.append(el("div", { class: "manca" }, "Nessuna ricetta operativa collegata. Se ne esiste una con questo nome, comparirà qui come candidata da confermare."));
    if (cand.length) box.append(el("div", { class: "prov" }, cand.length > 1 ? "Più ricette operative hanno questo nome: scegli quella giusta, nessuna è collegata da sola." : "Una ricetta operativa ha lo stesso nome: è solo una candidata, va confermata."));
    cand.forEach((o) => {
      const op = el("div", { class: "op" }, el("b", {}, o.nome), el("div", { class: "prov" }, "Candidata per nome" + (o.fonte ? " · fonte " + o.fonte : "")));
      const b = el("button", { type: "button" }, "Collega a questa scheda"); b.addEventListener("click", async () => {
        if (!confirm("Collegare «" + o.nome + "» alla scheda sorgente «" + x.name + "» (" + (x.source || "fonte non indicata") + ")?\nIl collegamento non copia dosi, non calcola costi e non cambia nessuna ricetta.")) return;
        b.disabled = true; const r = await db.rpc("ricetta_archivio_collega", { p_ricetta: o.id, p_kind: x.kind, p_id: x.id, p_sha: sha, p_nome: x.name, p_fonte: x.source || null });
        if (r.error) { avviso("Non salvato: " + r.error.message); b.disabled = false; return; }
        const c = await db.from("ricette_archivio_collegamenti").select("*").eq("attivo", true).limit(1000); adColl = c.data || adColl; apriSchedaDolce(x.id);
      });
      op.append(b); box.append(op);
    });
    return box;
  }

  /* UTENTI E ACCESSI (19/11/2026): chi può entrare, PIN dei collaboratori (mai il valore), tentativi sbagliati */
  const UA_VISTE = [["ammessi", "Chi può entrare"], ["pin", "PIN dei collaboratori"], ["errori", "PIN sbagliati"]];
  let uaVista = "ammessi", uaAmmessi = [], uaPin = [], uaErr = [], uaSolo = "attivi";
  const UA_L = lettureLazy({ ammessi: ["amm"], pin: ["pin"], errori: ["err"] }, {
    amm: () => db.from("utenti_ammessi_elenco").select("email,aggiunto_il").order("aggiunto_il").limit(100),
    pin: () => tutteLePagine(() => db.from("accessi_pin_collaboratori").select("*").order("nominativo")),
    err: () => db.from("accessi_pin_errori_giorno").select("*").order("giorno", { ascending: false }).limit(200),
  }, { amm: (d) => { uaAmmessi = d; }, pin: (d) => { uaPin = d; }, err: (d) => { uaErr = d; } });
  const uaMostra = async () => { if (await UA_L.assicura(uaVista)) disegnaUtentiAcc(); };
  async function caricaUtentiAcc() { avviso(""); UA_L.azzera(); uaAmmessi = []; uaPin = []; uaErr = []; await uaMostra(); }
  function disegnaUtentiAcc() {
    skTabs("ua-tabs", UA_VISTE, uaVista, (k) => { uaVista = k; }, uaMostra); const box = $("ua-corpo"); box.replaceChildren();
    if (uaVista === "ammessi") {
      box.append(cifreGC([["Persone ammesse", String(uaAmmessi.length)]]));
      box.append(el("p", { class: "muted" }, "Nel database c'è solo l'elenco di chi può entrare: non ci sono ruoli diversi. Chi è in elenco accede con la sua email."));
      if (!uaAmmessi.length) { box.append(el("p", { class: "muted" }, "Nessun utente letto.")); return; }
      box.append(tabellaGC([{ t: "Email", forte: true, v: (x) => x.email }, { t: "Aggiunto il", v: (x) => (x.aggiunto_il ? data(String(x.aggiunto_il).slice(0, 10)) : "") }], uaAmmessi)); return;
    }
    if (uaVista === "pin") {
      const ss = el("select", { "aria-label": "Chi mostrare" }, el("option", { value: "attivi" }, "Solo chi è in servizio"), el("option", { value: "senza" }, "In servizio senza PIN"), el("option", { value: "tutti" }, "Tutti"));
      ss.value = uaSolo; box.append(skFiltro(["Mostra", ss])); const out = el("div", {}); box.append(out);
      const vai = () => { uaSolo = ss.value; out.replaceChildren(); const att = uaPin.filter((x) => x.attivo), r = uaSolo === "tutti" ? uaPin : uaSolo === "senza" ? att.filter((x) => !x.pin_impostato) : att;
        out.append(cifreGC([["In servizio", String(att.length)], ["Con PIN", String(att.filter((x) => x.pin_impostato).length)], ["Senza PIN", String(att.filter((x) => !x.pin_impostato).length)]]));
        if (!r.length) { out.append(el("p", { class: "muted" }, "Nessuna persona con questo filtro.")); return; }
        out.append(tabellaGC([{ t: "Persona", forte: true, v: (x) => x.nominativo }, { t: "Ruolo", v: (x) => x.ruolo || "" }, { t: "In servizio", v: (x) => (x.attivo ? "sì" : "no") },
          { t: "PIN", v: (x) => (x.pin_impostato ? etichettaGC("impostato", "fatto") : etichettaGC("mancante", x.attivo ? "giallo" : "neutro")) }, { t: "Impostato il", v: (x) => (x.pin_impostato_il ? data(String(x.pin_impostato_il).slice(0, 10)) : "") }], r));
        out.append(el("p", { class: "muted" }, "Il PIN si genera dalla pagina «Portale collaboratori» (area Collaboratori).")); };
      ss.addEventListener("change", vai); vai(); return;
    }
    const tot = uaErr.reduce((t, x) => t + Number(x.n || 0), 0), ieri = new Date(Date.now() - 30 * 864e5).toISOString().slice(0, 10), ultimi = uaErr.filter((x) => x.giorno >= ieri).reduce((t, x) => t + Number(x.n || 0), 0);
    box.append(cifreGC([["Tentativi sbagliati in tutto", String(tot)], ["Negli ultimi 30 giorni", String(ultimi)]]));
    if (!uaErr.length) { box.append(el("p", { class: "muted" }, "Nessun tentativo di PIN sbagliato registrato.")); return; }
    box.append(tabellaGC([{ t: "Giorno", forte: true, v: (x) => data(x.giorno) }, { t: "Dove", v: (x) => x.fonte }, { t: "Tentativi", n: true, v: (x) => x.n }], uaErr));
  }

  /* MUTUI (19/11/2026): finanziamenti, rata per rata, rendiconti e documenti, letti dai PDF della banca */
  const MU_VISTE = [["fin", "Finanziamenti"], ["rate", "Rata per rata"], ["rend", "Rendiconti annuali"], ["doc", "Documenti"]];
  let muVista = "fin", muFin = [], muRate = [], muRend = [], muDoc = [], muAdd = [], muSel = "";
  const MU_L = lettureLazy({ fin: ["fin", "doc"], rate: ["fin", "rate", "add", "doc"], rend: ["fin", "rend", "doc"], doc: ["fin", "doc"] }, {
    fin: () => db.from("mutui_elenco").select("*").order("data_stipula", { ascending: false, nullsFirst: false }).limit(50),
    rate: () => tutteLePagine(() => db.from("mutui_rate_elenco").select("*").order("chiave").order("fase").order("rata_n")),
    rend: () => db.from("mutui_rendiconti").select("*").order("data_rendiconto").limit(200),
    doc: () => tutteLePagine(() => db.from("mutui_documenti_elenco").select("*").order("nome_file")),
    add: () => tutteLePagine(() => db.from("mutui_addebiti_banca").select("*").order("scadenza")),
  }, { fin: (d) => { muFin = d; }, rate: (d) => { muRate = d; }, rend: (d) => { muRend = d; }, doc: (d) => { muDoc = d; }, add: (d) => { muAdd = d; } });
  const muMostra = async () => { if (await MU_L.assicura(muVista)) disegnaMutui(); };
  async function caricaMutui() { avviso(""); MU_L.azzera(); muFin = []; muRate = []; muRend = []; muDoc = []; muAdd = []; await muMostra(); }
  function disegnaMutui() {
    skTabs("mu-tabs", MU_VISTE, muVista, (k) => { muVista = k; }, muMostra); const box = $("mu-corpo"); box.replaceChildren();
    if (!muFin.length) { box.append(el("p", { class: "muted" }, "Nessun mutuo letto nei documenti.")); return; }
    const nome = (c) => { const f = muFin.find((y) => y.chiave === c); return f ? (f.numero || c) + (f.tipo ? " · " + f.tipo : "") : c; };
    const oggi = new Date().toISOString().slice(0, 10), dr = (id) => muDoc.find((y) => y.documento_id === id) || {};
    if (muVista === "fin") {
      const somma = (k) => muFin.reduce((t, x) => t + Number(x[k] || 0), 0);
      box.append(cifreGC([["Finanziamenti", String(muFin.length)], ["Rate addebitate in banca", String(somma("n_addebiti_banca"))], ["Addebitato in banca", euro(somma("totale_addebiti_banca"))], ["Interessi (quietanze)", euro(somma("interessi_pagati"))]]));
      box.append(tabellaGC([
        { t: "Finanziamento", forte: true, v: (x) => x.numero || x.chiave }, { t: "Tipo", v: (x) => x.tipo || "" },
        { t: "Importo", n: true, v: (x) => (x.importo_accordato == null ? "" : euro(x.importo_accordato)) }, { t: "Tasso", n: true, v: (x) => (x.tasso == null ? "" : String(Number(x.tasso)).replace(".", ",") + " %") },
        { t: "Dal", v: (x) => (x.data_stipula ? data(x.data_stipula) : "") }, { t: "Fino al", v: (x) => (x.data_scadenza ? data(x.data_scadenza) : "") },
        { t: "Addebitato in banca", n: true, v: (x) => (x.totale_addebiti_banca == null ? "" : euro(x.totale_addebiti_banca) + " (" + x.n_addebiti_banca + " rate)") },
        { t: "Debito residuo (ultima quietanza)", n: true, v: (x) => (x.debito_residuo == null ? "" : euro(x.debito_residuo) + " al " + data(x.ultimo_addebito)) },
        { t: "Stato", v: (x) => (x.estinto_il ? etichettaGC("estinto il " + data(x.estinto_il), "neutro") : !x.rate_nel_piano ? etichettaGC(x.n_addebiti_banca ? "piano non letto, rate solo in banca" : "piano non letto", "giallo") : x.rate_scadute_senza_addebito > 0 ? etichettaGC(x.rate_scadute_senza_addebito + " rate senza addebito", "rosso") : etichettaGC("rate scadute tutte addebitate", "fatto")) },
      ], muFin, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.nota || "Nessuna nota."),
        el("p", { class: "muted" }, [x.garanzia ? "garanzia: " + x.garanzia : "", x.capitale_pagato != null ? "capitale delle quietanze " + euro(x.capitale_pagato) : "", x.interessi_pagati != null ? "interessi delle quietanze " + euro(x.interessi_pagati) : "", x.spese_pagate != null ? "spese incasso rata " + euro(x.spese_pagate) : "", x.n_quietanze ? x.n_quietanze + " quietanze lette per " + euro(x.totale_pagato) : "", x.rate_nel_piano ? x.rate_nel_piano + " rate nel piano" : "", x.rate_scadute_senza_quietanza ? x.rate_scadute_senza_quietanza + " rate scadute senza quietanza nell'archivio (" + (x.rate_scadute_senza_addebito || 0) + " anche senza addebito in banca)" : "", x.n_rendiconti ? x.n_rendiconti + " rendiconti annuali" : ""].filter(Boolean).join(" · ") || "Nessun dettaglio letto."))); } }));
      return;
    }
    if (muVista === "rate") {
      const combos = [...new Set(muRate.map((x) => x.chiave + "|" + x.fase)), ...muFin.filter((f) => !muRate.some((x) => x.chiave === f.chiave) && muAdd.some((q) => q.chiave === f.chiave)).map((f) => f.chiave + "|addebiti")];
      if (!combos.length) { box.append(el("p", { class: "muted" }, "Nessuna rata letta.")); return; }
      if (!combos.includes(muSel)) muSel = combos[0];
      const sel = el("select", { "aria-label": "Finanziamento" }, ...combos.map((c) => { const [k, f] = c.split("|"); return el("option", { value: c }, nome(k) + " · " + f); }));
      sel.value = muSel; box.append(skFiltro(["Finanziamento", sel])); const out = el("div", {}); box.append(out);
      const vai = () => { muSel = sel.value; out.replaceChildren(); const [k, f] = muSel.split("|");
        if (f === "addebiti") {
          const q = muAdd.filter((y) => y.chiave === k);
          out.append(el("p", { class: "muted" }, "Per questo finanziamento non c'è un piano letto: sono elencati gli addebiti trovati nell'estratto conto («MUTUO N.1788 … RATA …»). Capitale, interessi e debito residuo ci sono solo dove esiste la quietanza."));
          out.append(cifreGC([["Addebiti in banca", String(q.length)], ["Totale addebitato", euro(q.reduce((t, y) => t + Number(y.banca_importo || 0), 0))], ["Con quietanza", String(q.filter((y) => y.quietanza_id).length)]]));
          out.append(tabellaGC([{ t: "Scadenza", forte: true, v: (y) => (y.scadenza ? data(y.scadenza) : "") }, { t: "Addebitato", n: true, v: (y) => euro(y.banca_importo) + " il " + data(y.banca_data) }, { t: "Rata", n: true, v: (y) => (y.rata_n == null ? "" : y.rata_n) }, { t: "Capitale", n: true, v: (y) => (y.capitale == null ? "" : euro(y.capitale)) }, { t: "Interessi", n: true, v: (y) => (y.interessi == null ? "" : euro(y.interessi)) }, { t: "Debito residuo", n: true, v: (y) => (y.debito_residuo == null ? "" : euro(y.debito_residuo)) }, { t: "Quietanza", v: (y) => (y.quietanza_id ? etichettaGC("letta", "fatto") : etichettaGC("manca", "giallo")) }, { t: "Originale", az: true, v: (y) => skOriginale(y, "Apri quietanza") }], q));
          return; }
        const r = muRate.filter((y) => y.chiave === k && y.fase === f), pagate = r.filter((y) => y.quietanza_id || y.banca_id).length, scadute = r.filter((y) => y.scadenza <= oggi), senza = scadute.filter((y) => !y.quietanza_id && !y.banca_id).length;
        out.append(cifreGC([["Rate nel piano", String(r.length)], ["Scadute", String(scadute.length)], ["Con addebito o quietanza", String(pagate)], ["Scadute senza nulla", String(senza)]]));
        out.append(tabellaGC([
          { t: "N.", forte: true, v: (y) => y.rata_n }, { t: "Scadenza", v: (y) => (y.scadenza ? data(y.scadenza) : "") }, { t: "Rata", n: true, v: (y) => euro(y.importo) },
          { t: "Capitale", n: true, v: (y) => (y.capitale == null ? "" : euro(y.capitale)) }, { t: "Interessi", n: true, v: (y) => (y.interessi == null ? "" : euro(y.interessi)) },
          { t: "In banca", n: true, v: (y) => (y.banca_id ? euro(y.banca_importo) + " il " + data(y.banca_data) : "") },
          { t: "Esito", v: (y) => (y.quietanza_id && y.banca_id ? etichettaGC("addebitata", "fatto") : y.banca_id ? etichettaGC("solo in banca", "info") : y.quietanza_id ? etichettaGC("solo quietanza", "giallo") : y.scadenza > oggi ? etichettaGC("da pagare", "neutro") : etichettaGC("nessun addebito trovato", "rosso")) },
          { t: "Originale", az: true, v: (y) => (y.drive_id ? skOriginale(y, "Apri quietanza") : "") },
        ], r)); };
      sel.addEventListener("change", vai); vai(); return;
    }
    if (muVista === "rend") {
      if (!muRend.length) { box.append(el("p", { class: "muted" }, "Nessun rendiconto letto.")); return; }
      box.append(el("p", { class: "muted" }, "Il rendiconto di fine anno è il documento che la banca dà per dedurre gli interessi: capitale all'inizio e alla fine dell'anno, interessi dell'anno, tasso applicato."));
      box.append(tabellaGC([
        { t: "Finanziamento", forte: true, v: (x) => nome(x.chiave) }, { t: "Al", v: (x) => (x.data_rendiconto ? data(x.data_rendiconto) : "") },
        { t: "Capitale iniziale", n: true, v: (x) => (x.capitale_iniziale == null ? "" : euro(x.capitale_iniziale)) }, { t: "Capitale finale", n: true, v: (x) => (x.capitale_finale == null ? "" : euro(x.capitale_finale)) },
        { t: "Interessi dell'anno", n: true, v: (x) => (x.interessi == null ? "non scritti" : euro(x.interessi)) }, { t: "Tasso", n: true, v: (x) => (x.tasso == null ? "" : String(Number(x.tasso)).replace(".", ",") + " %") },
        { t: "Originale", az: true, v: (x) => skOriginale(dr(x.documento_id), "Apri rendiconto") },
      ], muRend.slice().reverse()));
      return;
    }
    box.append(tabellaGC([{ t: "Documento", forte: true, v: (x) => x.nome_file }, { t: "Tipo letto", v: (x) => x.sottotipo || "" }, { t: "Anno", v: (x) => x.anno_riferimento || "" }, { t: "Originale", az: true, v: (x) => skOriginale(x) }], muDoc.slice(0, 400)));
    if (muDoc.length > 400) box.append(el("p", { class: "muted" }, "Mostrati i primi 400 documenti di " + muDoc.length + "."));
  }

  /* VEICOLI E NOLEGGI (19/11/2026): fascicolo per targa e multe per veicolo */
  const VV_VISTE = [["fascicoli", "Fascicoli"], ["contratti", "Contratti e offerte"], ["costi", "Multe per veicolo"]], VV_MAP = { "fascicoli-noleggio": "fascicoli", "costi-dei-noleggi": "costi" };
  let vvVista = "fascicoli", vvVeicoli = [], vvDocs = [], vvContratti = [], vvOfferte = [], vvRic = [], vvFat = [], vvPag = [];
  async function caricaVeicoli() {
    avviso(""); vvVista = VV_MAP[ricorda("scheda_s8")] || "fascicoli";
    const [a, b, c, o, r, f, pg] = await Promise.all([db.from("noleggi_veicoli_elenco").select("*").order("verbali", { ascending: false }).limit(200), tutteLePagine(() => db.from("noleggi_veicoli_documenti_elenco").select("*").order("targa").order("nome_file")), db.from("noleggi_contratti").select("*").order("targa").limit(200), db.from("noleggi_offerte").select("*").order("offerta").limit(100), db.from("noleggi_riconciliazione_targa").select("*").limit(50), db.from("noleggi_fatture_targa").select("*").order("data").limit(500), db.from("noleggi_pagamenti").select("*").order("data_pagamento").limit(200)]);
    const err = a.error || b.error || c.error || o.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; } vvVeicoli = a.data || []; vvDocs = b.data || []; vvContratti = c.data || []; vvOfferte = o.data || []; vvRic = r.data || []; vvFat = f.data || []; vvPag = pg.data || []; disegnaVeicoli();
  }
  // Pagamenti Leasys e fatture di una targa (riconciliazione): cifre dalla vista, righe dalle tabelle.
  function riconciliazioneVeicolo(targa) {
    const r = vvRic.find((y) => y.targa === targa), fat = vvFat.filter((y) => y.targa === targa), pag = vvPag.filter((y) => y.targa === targa);
    if (!r || (!fat.length && !pag.length)) return el("span");
    const citata = (n) => pag.some((y) => (y.fatture_citate || []).includes(n)), n2 = (v) => (v == null ? "" : euro(v));
    const w = el("div", {}, el("h4", {}, "Pagamenti e fatture della targa"));
    if (r.diffida_data) w.append(el("p", {}, "Diffida del " + data(r.diffida_data) + " per " + n2(r.diffida_importo) + ". Pagato dopo la diffida (bonifici): " + n2(r.pagato_dopo_diffida) + (Number(r.differenza_su_diffida) ? " (" + (Number(r.differenza_su_diffida) > 0 ? "+" : "") + euro(r.differenza_su_diffida) + " rispetto alla diffida)" : "") + "."));
    w.append(cifreGC([["Fatture della targa", n2(r.totale_fatture) + " (" + r.n_fatture + ")"], ["Bonifici fatti", n2(r.totale_bonifici)], ["Pagato per la targa", n2(r.pagato_della_targa)], ["Fatture senza pagamento", n2(r.fatture_non_pagate)]]));
    w.append(el("p", { class: "muted" }, "Dei bonifici, " + n2(r.pagato_altre_fatture) + " pagano fatture di altre targhe o di prima. Sulle fatture citate nelle causali mancano " + n2(r.mancano_sulle_fatture_citate) + ". Addebiti automatici non attribuiti: " + n2(r.pagato_non_attribuito) + "."));
    w.append(el("h4", {}, "Pagamenti"));
    w.append(tabellaGC([{ t: "Data", v: (y) => data(y.data_pagamento) }, { t: "Tipo", v: (y) => y.tipo }, { t: "Importo", n: true, v: (y) => euro(y.importo) }, { t: "Per la targa", n: true, v: (y) => (y.quota_targa == null ? "non attribuito" : euro(y.quota_targa)) }, { t: "Causale / nota", v: (y) => [y.causale, y.nota].filter(Boolean).join(" — ") }], pag));
    w.append(el("h4", {}, "Fatture"));
    w.append(tabellaGC([{ t: "Data", v: (y) => data(y.data) }, { t: "Numero", forte: true, v: (y) => y.numero }, { t: "Tipo", v: (y) => y.tipo }, { t: "Importo targa", n: true, v: (y) => euro(y.importo_targa) }, { t: "Pagamento", v: (y) => (citata(y.numero) ? etichettaGC("citata in un bonifico", "fatto") : etichettaGC("senza pagamento", "giallo")) }, { t: "Fonte", v: (y) => y.fonte + (y.nota ? " — " + y.nota : "") }], fat));
    return w;
  }
  function disegnaVeicoli() {
    skTabs("vv-tabs", VV_VISTE, vvVista, (k) => { vvVista = k; }, disegnaVeicoli); const box = $("vv-corpo"); box.replaceChildren();
    const periodo = (x) => (x.primo_verbale ? data(x.primo_verbale) + (x.ultimo_verbale && x.ultimo_verbale !== x.primo_verbale ? " – " + data(x.ultimo_verbale) : "") : "");
    if (!vvVeicoli.length && !vvContratti.length) { box.append(el("p", { class: "muted" }, "Nessun veicolo trovato nei verbali letti.")); return; }
    if (vvVista === "contratti") {
      box.append(cifreGC([["Contratti letti", String(vvContratti.length)], ["Con canone letto", String(vvContratti.filter((x) => x.canone_mensile_imponibile != null).length)], ["Offerte", String(vvOfferte.length)]]));
      box.append(el("p", { class: "muted" }, "Ogni riga è letta dai documenti indicati: tocca per vedere cosa dicono. Una cella vuota vuol dire che il documento non lo scrive."));
      box.append(tabellaGC([
        { t: "Targa", forte: true, v: (x) => x.targa }, { t: "Noleggiatore", v: (x) => x.noleggiatore || "non scritto" }, { t: "Veicolo", v: (x) => x.marca_modello || "" },
        { t: "Stato", v: (x) => x.stato || "" }, { t: "Canone al mese (IVA esclusa)", n: true, v: (x) => (x.canone_mensile_imponibile == null ? "" : euro(x.canone_mensile_imponibile)) },
      ], vvContratti, { dettaglio: (x, td) => { td.replaceChildren(); const d = vvDocs.filter((y) => (x.fonti || []).includes(y.documento_id));
        td.append(el("div", { class: "fp-dett" }, el("p", {}, x.note || "Nessuna nota."), el("p", { class: "muted" }, [x.numero_contratto ? "contratto " + x.numero_contratto : "", x.codice_cliente ? "codice cliente " + x.codice_cliente : "", x.durata_mesi ? x.durata_mesi + " mesi" : "", x.km_contrattuali ? x.km_contrattuali + " km" : "", x.data_inizio ? "dal " + data(x.data_inizio) : "", x.data_fine ? "al " + data(x.data_fine) : "", x.km_restituzione ? x.km_restituzione + " km alla restituzione" : ""].filter(Boolean).join(" · ") || "Nessun numero di contratto letto."),
          riconciliazioneVeicolo(x.targa),
          d.length ? tabellaGC([{ t: "Documento", forte: true, v: (y) => y.nome_file }, { t: "Originale", az: true, v: (y) => skOriginale(y) }], d) : el("p", { class: "muted" }, (x.fonti || []).length + " documenti di origine (apri il fascicolo del veicolo per vederli).")));
      } }));
      if (vvOfferte.length) { box.append(el("h3", {}, "Offerte di noleggio ricevute"));
        box.append(tabellaGC([{ t: "Offerta", forte: true, v: (x) => x.offerta }, { t: "Veicolo", v: (x) => x.veicolo || "" }, { t: "Canone al mese", n: true, v: (x) => euro(x.canone_mensile) }, { t: "Durata", n: true, v: (x) => x.durata_mesi + " mesi" }, { t: "Km totali", n: true, v: (x) => x.km_totali }, { t: "Esito", v: (x) => (x.accettata ? etichettaGC("accettata", "fatto") : etichettaGC("proposta", "neutro")) }], vvOfferte, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.note || ""), el("p", { class: "muted" }, ["listino " + (x.listino == null ? "non letto" : euro(x.listino)), x.anticipo != null ? "anticipo " + euro(x.anticipo) + " + IVA" : "", x.valida_fino ? "valida fino al " + data(x.valida_fino) : ""].filter(Boolean).join(" · ")))); } })); }
      return;
    }
    if (vvVista === "fascicoli") {
      box.append(cifreGC([["Veicoli", String(vvVeicoli.length)], ["Intestati a persone", String(vvVeicoli.filter((x) => x.intestatario_persona).length)], ["Documenti collegati", String(vvDocs.length)]]));
      box.append(tabellaGC([
        { t: "Targa", forte: true, v: (x) => x.targa }, { t: "Intestatario", v: (x) => x.intestatari || "" },
        { t: "Noleggiatore", v: (x) => { const c = vvContratti.find((y) => y.targa === x.targa); return c ? (c.noleggiatore || "non scritto") + (c.marca_modello ? " · " + c.marca_modello : "") : ""; } },
        { t: "Verbali", n: true, v: (x) => x.verbali }, { t: "Periodo dei verbali", v: periodo }, { t: "Documenti del noleggio", n: true, v: (x) => x.documenti_noleggio },
        { t: "Persona", v: (x) => (x.intestatario_persona ? etichettaGC("a nome di persona", "giallo") : "") },
      ], vvVeicoli, { dettaglio: (x, td) => { td.replaceChildren(); const d = vvDocs.filter((y) => y.targa === x.targa);
        td.append(el("div", { class: "fp-dett" }, el("p", { class: "muted" }, x.documenti_totali + " documenti citano la targa " + x.targa + (x.documenti_totali > d.length ? " (qui i " + d.length + " di noleggio, assicurazioni, PEC, cartelle, verbali e PagoPA)" : "") + "."),
          d.length ? tabellaGC([{ t: "Documento", forte: true, v: (y) => y.nome_file }, { t: "Tipo", v: (y) => y.categoria }, { t: "Originale", az: true, v: (y) => skOriginale(y) }], d.slice(0, 80)) : el("p", { class: "muted" }, "Nessun documento collegato.")));
      } }));
    } else {
      const pag = vvVeicoli.reduce((t, x) => t + Number(x.pagato_verbali || 0), 0);
      box.append(cifreGC([["Multe (verbali)", String(vvVeicoli.reduce((t, x) => t + Number(x.verbali || 0), 0))], ["Con un pagamento trovato", String(vvVeicoli.reduce((t, x) => t + Number(x.verbali_con_pagamento || 0), 0))], ["Pagato (multe)", euro(pag)]]));
      box.append(el("p", { class: "muted" }, "Qui ci sono solo le multe. I canoni sono nella scheda «Contratti e offerte» e solo dove un documento li scrive (per ora una sola fattura di noleggio, quella LeasePlan del 2018); servizi e danni non sono stati letti. «Nessun pagamento trovato» non vuol dire non pagato: vuol dire che nell'archivio non c'è la quietanza."));
      box.append(tabellaGC([
        { t: "Targa", forte: true, v: (x) => x.targa }, { t: "Multe", n: true, v: (x) => x.verbali }, { t: "Con pagamento", n: true, v: (x) => x.verbali_con_pagamento },
        { t: "Pagato", n: true, v: (x) => euro(x.pagato_verbali) }, { t: "Periodo", v: periodo }, { t: "Intestatario", v: (x) => x.intestatari || "" },
      ], vvVeicoli));
      const cc = el("div", {}); box.append(cc);
      db.from("noleggi_costi_verificati").select("*").order("targa").order("data_fattura").then((r) => {
        if (r.error || !(r.data || []).length) return; const rr = r.data;
        const diff = (x) => (x.pagata_nel_file && x.pagamento_da_noi.startsWith("nessun") ? "file: pagata, in banca no" : !x.pagata_nel_file && !x.pagamento_da_noi.startsWith("nessun") ? "file: non pagata, in banca sì" : "concorda");
        cc.append(el("h3", { style: "margin:1rem 0 .4rem" }, "Canoni, bolli e riparazioni 2026 (vecchio gestionale, confrontati)"));
        cc.append(el("p", { class: "muted" }, "Righe del file del vecchio gestionale, confrontate con le nostre fatture e con la banca. «Concorda» = il file e noi diciamo la stessa cosa sul pagamento."));
        cc.append(cifreGC([["Righe", String(rr.length)], ["Concordano", String(rr.filter((x) => diff(x) === "concorda").length)], ["Da guardare", String(rr.filter((x) => diff(x) !== "concorda").length)], ["Totale righe", euro(rr.reduce((t, x) => t + Number(x.totale || 0), 0))]]));
        cc.append(tabellaGC([
          { t: "Targa", forte: true, v: (x) => x.targa }, { t: "Tipo", v: (x) => x.categoria }, { t: "Fattura", v: (x) => x.fattura + " · " + data(x.data_fattura) },
          { t: "Totale", n: true, v: (x) => euro(x.totale) }, { t: "Pagamento (noi)", v: (x) => x.pagamento_da_noi },
          { t: "Confronto", v: (x) => etichettaGC(diff(x), diff(x) === "concorda" ? "fatto" : "giallo") },
        ], rr));
      });
    }
  }

  /* PORTALE COLLABORATORI (HR passo 7b): indirizzo, chi può entrare, richieste e timbrature arrivate dal portale */
  async function caricaHrPortale() {
    avviso("");
    const [pe, ri, ti, se] = await Promise.all([
      db.from("anagrafica_collaboratori").select("id,nominativo,attivo,pin_impostato,pin_impostato_il").order("nominativo").limit(500),
      db.from("richieste_assenza").select("*").eq("origine", "portale").order("creata_il", { ascending: false }).limit(30),
      db.from("timbrature").select("*").eq("fonte", "portale").eq("annullata", false).order("momento", { ascending: false }).limit(30),
      db.from("sedi").select("id,attiva,lat,lon").limit(50)]);
    const err = pe.error || ri.error || ti.error || se.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    const pers = pe.data || [], nome = (id) => (pers.find((x) => x.id === id) || {}).nominativo || "—", box = $("po-corpo"); box.replaceChildren();
    const indirizzo = location.origin + "/portale.html";
    const copia = el("button", { type: "button" }, "Copia l'indirizzo");
    copia.addEventListener("click", async () => { try { await navigator.clipboard.writeText(indirizzo); avviso("Indirizzo copiato."); } catch (e) { avviso("Non riesco a copiare: " + indirizzo); } });
    box.append(el("div", { class: "row", style: "align-items:center" }, el("b", {}, "Indirizzo del portale"), el("a", { href: indirizzo, target: "_blank", rel: "noopener" }, indirizzo), copia, pulsanteGC("Apri il portale", () => window.open(indirizzo, "_blank"), "sec")));
    box.append(el("details", { class: "card" }, el("summary", { style: "cursor:pointer" }, "Come si usa il portale"), el("p", { class: "muted" }, "Il collaboratore lo apre dal telefono e può aggiungerlo alla schermata iniziale. Il PIN si genera nell'Anagrafica; chi lo dimentica ne riceve uno nuovo. Dopo 10 PIN sbagliati in 15 minuti l'accesso si ferma per un quarto d'ora.")));
    const sedi = (se.data || []).filter((x) => x.attiva && x.lat !== null && x.lon !== null);
    if (!sedi.length) box.append(el("div", { class: "msg" }, "Nessuna sede con posizione: le timbrature del portale si registrano ma senza la distanza dalla sede. Imposta la sede in ", el("a", { href: "#/s11/timbrature" }, "Timbrature"), "."));
    const attivi = pers.filter((x) => x.attivo), senza = attivi.filter((x) => !x.pin_impostato);
    box.append(el("h3", {}, "Chi può entrare (" + (attivi.length - senza.length) + " su " + attivi.length + ")"));
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.nominativo },
      { t: "Accesso", v: (x) => hrEt(x.pin_impostato ? "PIN impostato" : "Senza PIN", x.pin_impostato ? "ok" : "gi") },
      { t: "PIN dal", v: (x) => x.pin_impostato_il ? data(String(x.pin_impostato_il).slice(0, 10)) : "" },
      { t: "Azione", az: true, v: () => pulsanteGC("Anagrafica ›", () => vaiA("s11/anagrafica"), "sec small") }], attivi));
    const inAttesa = (ri.data || []).filter((x) => x.stato === "in attesa").length;
    box.append(el("h3", {}, "Richieste arrivate dal portale" + (inAttesa ? " (" + inAttesa + " da decidere)" : "")));
    if (!(ri.data || []).length) box.append(el("p", { class: "muted" }, "Nessuna richiesta dal portale finora."));
    else box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => nome(x.dipendente_id) },
      { t: "Cosa", v: (x) => x.tipo },
      { t: "Quando", v: (x) => x.dal === x.al ? data(x.dal) : data(x.dal) + " → " + data(x.al) },
      { t: "Stato", v: (x) => hrEt(x.stato, x.stato === "approvata" ? "ok" : x.stato === "in attesa" ? "gi" : "ne") },
      { t: "Arrivata il", v: (x) => data(String(x.creata_il).slice(0, 10)) },
      { t: "Azione", az: true, v: () => pulsanteGC("Decidi ›", () => vaiA("s11/ferie"), "sec small") }], ri.data));
    box.append(el("h3", {}, "Ultime timbrature fatte dal portale"));
    if (!(ti.data || []).length) box.append(el("p", { class: "muted" }, "Nessuna timbratura dal portale finora."));
    else box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => nome(x.dipendente_id) },
      { t: "Quando", v: (x) => new Date(x.momento).toLocaleString("it-IT", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" }) },
      { t: "Tipo", v: (x) => x.tipo },
      { t: "Posizione", v: (x) => x.fuori_raggio ? hrEt("lontano dalla sede (" + x.distanza_m + " m)", "ne") : x.distanza_m !== null ? hrEt(x.distanza_m + " m dalla sede", "ok") : hrEt(x.nota || "senza posizione", "gi") }], ti.data));
  }
  async function caricaHrContr() {
    avviso("");
    const [ra, an, mo] = await Promise.all([db.from("rapporti_dettaglio").select("*").order("nominativo").limit(500), db.from("anagrafica_collaboratori").select("*").order("nominativo").limit(500), db.from("contratti_modelli").select("*").order("tipo")]);
    const err = ra.error || an.error || mo.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    ctRap = ra.data || []; ctAna = new Map((an.data || []).map((x) => [x.id, x])); ctModelli = mo.data || []; disegnaHrContr();
  }
  function disegnaHrContr() {
    const t = $("ct-tabs"); t.replaceChildren();
    CT_VISTE.forEach(([k, n]) => { const b = el("button", { type: "button", class: k === ctVista ? "on" : "" }, n); b.addEventListener("click", () => { ctVista = k; disegnaHrContr(); }); t.append(b); });
    const box = $("ct-corpo"); box.replaceChildren();
    ({ rapporti: ctRapporti, genera: ctGenera, modelli: ctModelliVista })[ctVista](box);
  }
  const ctDataIt = (d) => (d ? hrData(String(d).slice(0, 10)) : "");
  function ctRapporti(box) {
    const righe = ctRap.map((r) => ({ r, a: ctAna.get(r.dipendente_id) || {} })).sort((x, y) => (x.a.attivo === y.a.attivo ? (x.r.nominativo < y.r.nominativo ? -1 : 1) : x.a.attivo ? -1 : 1));
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.r.nominativo + (x.a.attivo ? "" : " (cessato)") },
      { t: "Contratto", v: (x) => [x.a.contratto, x.a.orario].filter(Boolean).join(" · ") || "—" },
      { t: "Mansione", v: (x) => x.r.contratto_mansione || x.r.mansione_cedolino || "—" },
      { t: "Livello", v: (x) => x.r.livello_cedolino || (x.r.contratto_livello ? "livello " + x.r.contratto_livello + (x.r.contratto_qualifica ? " qualifica " + x.r.contratto_qualifica : "") : "—") },
      { t: "CCNL", v: (x) => x.r.contratto_ccnl || (x.r.cnel ? "codice CNEL " + x.r.cnel : "—") },
      { t: "Paga oraria", n: true, v: (x) => (x.r.paga_oraria_cedolino ? Number(x.r.paga_oraria_cedolino).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 5 }) + " €" : x.r.contratto_paga_ora ? euro(x.r.contratto_paga_ora) : "—") },
      { t: "Dal / al", v: (x) => (x.a.assunzione ? ctDataIt(x.a.assunzione) : "—") + (x.a.cessazione ? " - " + ctDataIt(x.a.cessazione) : "") },
      { t: "Originali", az: true, v: (x) => { const w = el("span", {}); if (x.r.drive_contratto) w.append(fpLink(x.r.drive_contratto, "Contratto"), " "); if (x.r.drive_cedolino) w.append(fpLink(x.r.drive_cedolino, "Ultimo cedolino")); return w; } },
    ], righe, { classe: (x) => (x.a.attivo ? "" : "giallo"), dettaglio: (x, td) => { td.replaceChildren(); const d = el("div", { class: "fp-dett" }), r = x.r;
      d.append(el("p", {}, el("b", {}, "Dal cedolino di " + (r.cedolino_mese ? String(r.cedolino_mese).padStart(2, "0") + "/" + r.cedolino_anno : "—") + ": "), "livello " + (r.livello_cedolino || "—") + " · mansione " + (r.mansione_cedolino || "—") + " · codice CNEL " + (r.cnel || "—") + " · paga oraria " + (r.paga_oraria_cedolino ? r.paga_oraria_cedolino + " €" : "—")));
      d.append(el("p", {}, el("b", {}, "Dal contratto archiviato: "), [r.contratto_tipo, r.contratto_mansione && "mansione " + r.contratto_mansione, r.contratto_livello && "livello " + r.contratto_livello, r.contratto_qualifica && "qualifica " + r.contratto_qualifica, r.contratto_ccnl && "CCNL " + r.contratto_ccnl, r.contratto_dal && "dal " + ctDataIt(r.contratto_dal), r.contratto_al && "al " + ctDataIt(r.contratto_al), r.contratto_ore && r.contratto_ore + " ore settimanali", r.contratto_paga_ora && "paga " + euro(r.contratto_paga_ora) + " l'ora"].filter(Boolean).join(" · ") || "nessun contratto letto"));
      d.append(el("p", { class: "muted" }, "Il contratto archiviato è l'ultimo letto per la persona, così come è scritto (anche con i campi lasciati in bianco o con errori). Se cedolino e contratto non coincidono vale il cedolino, che è più recente."));
      td.append(d); } }));
  }
  const CT_TITOLI = ["Datore di lavoro:", "Lavoratore:", "CONVENGONO", "OGGETTO, MANSIONI, INQUADRAMENTO", "PATTO DI PROVA", "PATTO DI STABILITÀ\\*", "LUOGO E ORARIO DI LAVORO", "TRATTAMENTO ECONOMICO", "[0-9]{1,2}\\. [A-ZÀ-Ü]", "SICUREZZA", "Napoli [0-9{][0-9/A-Z_{}]* Datore", "ALLEGATI"];
  const ctParagrafi = (testo) => testo.replace(new RegExp("([.;:)a-zA-ZÀ-ü0-9»”*]) (" + CT_TITOLI.join("|") + ")", "g"), "$1\n\n$2").split("\n\n");
  function ctGenera(box) {
    if (!ctModelli.length) { box.append(el("p", { class: "muted" }, "Non ci sono modelli di contratto.")); return; }
    const f = ctForm, vuoto = "………………";
    const campo = (id, etichetta, tipo = "text", extra = {}) => { const i = el("input", Object.assign({ type: tipo, "aria-label": etichetta, autocomplete: "off", value: f[id] || "" }, extra)); i.addEventListener("input", () => { f[id] = i.value; }); return el("div", {}, el("label", {}, etichetta), i); };
    const pers = el("select", { "aria-label": "Persona" }, el("option", { value: "" }, "Scrivi i dati a mano"), ...ctRap.map((r) => el("option", { value: r.dipendente_id }, r.nominativo))); pers.value = f.persona || "";
    pers.addEventListener("change", () => { f.persona = pers.value; const r = ctRap.find((x) => x.dipendente_id === pers.value), a = r ? ctAna.get(r.dipendente_id) : null;
      if (r) { f.nome = r.nominativo.toLowerCase().replace(/(^|[\s'])(\S)/g, (m, s, c) => s + c.toUpperCase()); f.cf = (a && a.codice_fiscale) || ""; f.mansione = r.contratto_mansione || ""; f.livello = r.contratto_livello || ""; f.qualifica = r.contratto_qualifica || ""; f.ccnl = r.contratto_ccnl || "PUBBLICI ESERCIZI"; f.ore = r.contratto_ore || ""; f.paga = r.contratto_paga_ora ? String(r.contratto_paga_ora).replace(".", ",") : ""; f.dal = a && a.assunzione || ""; }
      disegnaHrContr(); });
    const mod = el("select", { "aria-label": "Modello" }, ...ctModelli.map((m) => el("option", { value: m.id }, m.nome))); mod.value = f.modello || ctModelli[0].id; f.modello = mod.value; mod.addEventListener("change", () => { f.modello = mod.value; disegnaHrContr(); });
    const gen = el("select", { "aria-label": "Maschile o femminile" }, el("option", { value: "m" }, "Lavoratore (maschile)"), el("option", { value: "f" }, "Lavoratrice (femminile)")); gen.value = f.genere || "m"; gen.addEventListener("change", () => { f.genere = gen.value; });
    const m = ctModelli.find((x) => x.id === f.modello) || ctModelli[0], det = m.tipo === "determinato";
    if (!f.rapp) f.rapp = "Sig. Vincenzo Ceraldi nato a Napoli il 15/07/1974"; if (!f.ccnl) f.ccnl = "PUBBLICI ESERCIZI"; if (!f.firma) f.firma = hrOggi();
    const form = el("div", { class: "hp-forma card" }, el("b", {}, "Dati del contratto"), el("label", {}, "Persona"), pers, el("label", {}, "Modello"), mod, el("label", {}, "Lavoratore o lavoratrice"), gen,
      campo("nome", "Cognome e nome (come nel contratto)"), el("div", { class: "hp-barra" }, campo("natoA", "Nato/a a"), campo("natoIl", "Nato/a il", "date")), campo("residenza", "Residente in (via e città)"), campo("cf", "Codice fiscale", "text", { maxlength: "16" }),
      campo("mansione", "Mansioni"), el("div", { class: "hp-barra" }, campo("livello", "Livello"), campo("qualifica", "Qualifica")), campo("ccnl", "CCNL"),
      el("div", { class: "hp-barra" }, campo("dal", "Assunzione dal", "date"), det ? campo("al", "Fino al", "date") : null), el("div", { class: "hp-barra" }, campo("ore", "Ore settimanali del contratto", "text", { inputmode: "numeric" }), campo("oreOrario", "Ore nella clausola dell'orario", "text", { inputmode: "numeric", placeholder: "come le ore del contratto" })),
      campo("paga", "Paga oraria (euro, per esempio 8,28)", "text", { inputmode: "decimal" }), campo("firma", "Data di firma", "date"), campo("rapp", "Legale rappresentante"));
    if (m.tipo === "indeterminato") form.append(el("label", {}, "Retribuzione del CCNL (tabella)"), (() => { const t = el("textarea", { "aria-label": "Retribuzione del CCNL", style: "width:100%;min-height:80px;font:inherit;padding:10px;border:1.5px solid var(--field);border-radius:10px" }); t.value = f.retr || ""; t.addEventListener("input", () => { f.retr = t.value; }); return t; })());
    const crea = el("button", { type: "button" }, "Crea la bozza"); crea.addEventListener("click", () => { f.pronta = true; disegnaHrContr(); }); form.append(el("div", { class: "row", style: "margin-top:10px" }, crea));
    box.append(form);
    if (!f.pronta) return;
    const v = (x) => (String(x || "").trim() || vuoto), d = (x) => (x ? hrData(x) : vuoto), fem = f.genere === "f";
    const lavoratore = v(f.nome) + ", " + (fem ? "nata" : "nato") + " a " + v(f.natoA) + " il " + d(f.natoIl) + ", residente in " + v(f.residenza) + " con C.F. " + v(f.cf).toUpperCase();
    const oggetto = (fem ? "La Signora " : "Il Signor ") + v(f.nome) + (fem ? " è assunta" : " è assunto") + " da CERALDI GROUP SRL con assegnazione delle seguenti mansioni di " + v(f.mansione) + (fem ? " inquadrata" : " inquadrato") + " nel livello " + v(f.livello) + " e con qualifica " + v(f.qualifica) + " del Ccnl " + v(f.ccnl) + " L’assunzione decorre dal " + d(f.dal) + (det ? " al " + d(f.al) + " di " + v(f.ore) + " ore settimanali" : "");
    let testo = m.testo.replace("{{RAPPRESENTANTE}}", v(f.rapp)).replace("{{LAVORATORE}}", lavoratore).replace("{{OGGETTO}}", oggetto).replace("{{ORE_ORARIO}}", v(f.oreOrario || f.ore)).replace("{{PAGA}}", v(f.paga)).replace("{{DATA_FIRMA}}", d(f.firma)).replace("{{RETRIBUZIONE_CCNL}}", (f.retr || "").trim() || "[DA COMPLETARE: tabella retributiva del CCNL in vigore]");
    const out = el("div", { class: "card", id: "ct-stampa" }, el("div", { class: "msg" }, "BOZZA da far controllare al consulente del lavoro prima della firma. I campi senza dato sono lasciati con ………………."));
    ctParagrafi(testo).forEach((p, i) => out.append(el("p", { style: i === 0 ? "font-weight:800;font-size:1.1rem" : "margin:8px 0" }, p.trim())));
    const stampa = el("button", { type: "button" }, "Stampa o salva in PDF"), copia = el("button", { type: "button", class: "sec" }, "Copia il testo");
    stampa.addEventListener("click", () => { const w = window.open("", "_blank"); if (!w) { avviso("Il telefono ha bloccato la finestra di stampa: consenti i pop-up e riprova."); return; }
      const esc = (x) => x.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
      w.document.write("<!doctype html><meta charset=utf-8><title>Contratto di lavoro</title><body style=\"font:14px/1.5 Georgia,serif;margin:2cm\"><p style=\"font-weight:bold;color:#a00\">BOZZA da far controllare al consulente del lavoro prima della firma</p>" + ctParagrafi(testo).map((p, i) => "<p" + (i === 0 ? " style=\"font-weight:bold;font-size:16px\"" : "") + ">" + esc(p.trim()) + "</p>").join("") + "</body>"); w.document.close(); w.focus(); setTimeout(() => w.print(), 300); }); copia.addEventListener("click", async () => { try { await navigator.clipboard.writeText(ctParagrafi(testo).join("\n\n")); copia.textContent = "Copiato"; } catch { avviso("Copia non riuscita: seleziona il testo e copialo a mano."); } });
    box.append(el("div", { class: "row", style: "margin:8px 0" }, stampa, copia), out);
  }
  function ctModelliVista(box) {
    box.append(el("p", { class: "muted" }, "I modelli sono ricavati dal testo dei contratti già archiviati dal titolare: sono cambiati solo i dati della persona e le cifre, che nel testo sono segnaposto. Nel modello a tempo indeterminato la tabella retributiva del CCNL è quella del 2018 e non si ripropone: si completa a mano."));
    box.append(tabellaGC([{ t: "Modello", forte: true, v: (m) => m.nome }, { t: "Tipo", v: (m) => m.tipo }, { t: "Lunghezza", n: true, v: (m) => String(m.testo.length).replace(/\B(?=(\d{3})+$)/g, ".") + " caratteri" }], ctModelli, { dettaglio: (m, td) => { td.replaceChildren(); const d = el("div", { class: "fp-dett" }); ctParagrafi(m.testo).forEach((p) => d.append(el("p", {}, p.trim()))); td.append(d); } }));
  }
  async function caricaLavMag() {
    avviso("");
    const [lv, nn] = await Promise.all([db.from("lavagna_magazzino").select("*").order("id", { ascending: false }).limit(200), tutteLePagine(() => db.from("nomi_nostri").select("id,nome").order("nome").order("id"))]);
    if (lv.error || nn.error) { avviso("Lettura non riuscita: " + (lv.error || nn.error).message); return; }
    nomiNostri = nn.data || []; const dl = $("lm-nomi"); dl.replaceChildren(); nomiNostri.forEach((n) => dl.append(el("option", { value: n.nome })));
    const l = $("lm-lista"); l.replaceChildren();
    if ((lv.data || []).length) l.append(tabellaGC([
      { t: "Promemoria", forte: true, v: (v) => v.testo },
      { t: "Quantità", n: true, v: (v) => prNum(v.quantita) + " " + v.unita },
      { t: "Stato", v: (v) => v.stato === "da_prendere" ? etichettaGC("Da prendere", "giallo") : v.stato === "preso" ? etichettaGC("Preso", "fatto") : etichettaGC("Annullata", "neutro") },
      { t: "Chi e quando", v: (v) => (v.stato === "preso" ? "Preso da " + v.preso_da + " il " + new Date(v.preso_il).toLocaleString("it-IT") : "") + (v.nota ? (v.stato === "preso" ? " · " : "") + v.nota : "") },
      { t: "Azione", az: true, v: (v) => v.stato === "da_prendere" ? pulsanteGC("Annulla", async () => { await db.rpc("lavagna_annulla", { p_id: v.id }); await caricaLavMag(); }, "small sec") : "" },
    ], lv.data, { classe: (v) => v.stato === "da_prendere" ? "giallo" : "" }));
    if (!(lv.data || []).length) l.append(el("p", { class: "muted" }, "La lavagna è vuota."));
  }
  $("lm-aggiungi").addEventListener("click", async () => {
    const nome = $("lm-nome").value.trim(), n = nomiNostri.find((x) => x.nome.toLowerCase() === nome.toLowerCase());
    const q = Number($("lm-q").value.replace(",", ".")); if (!(q > 0)) { avviso("Scrivi la quantità."); return; }
    if (nome && !n) { avviso("Il prodotto deve essere un nome nostro del dizionario, oppure scrivi un promemoria libero."); return; }
    const testo = $("lm-testo").value.trim(); if (!n && !testo) { avviso("Scegli un prodotto o scrivi un promemoria."); return; }
    const { error } = await db.rpc("lavagna_aggiungi", { p_nome: n ? n.id : null, p_testo: n ? null : testo, p_quantita: q, p_unita: $("lm-u").value });
    if (error) { avviso(error.message); return; } ["lm-nome", "lm-q", "lm-testo"].forEach((i) => { $(i).value = ""; }); await caricaLavMag();
  });
  let scFornitori = [], scArticoli = [];
  async function caricaScorte() {
    avviso("");
    const [sc, nn, fo] = await Promise.all([db.from("scorte_minime").select("*").limit(1000), tutteLePagine(() => db.from("nomi_nostri").select("id,nome").order("nome").order("id")), tutteLePagine(() => db.from("fornitori_scheda").select("soggetto_id,denominazione,lotti_stato,escluso_magazzino,cessato").order("denominazione").order("soggetto_id"))]);
    const errore = sc.error || nn.error || fo.error; if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    nomiNostri = nn.data || []; scFornitori = (fo.data || []).filter((x) => !x.escluso_magazzino && !x.cessato);
    const sn = $("sc-nome"); sn.replaceChildren(el("option", { value: "" }, "Scegli il prodotto…")); nomiNostri.forEach((n) => sn.append(el("option", { value: n.id }, n.nome)));
    const sf = $("sc-forn"); sf.replaceChildren(el("option", { value: "" }, "Scegli il fornitore…")); scFornitori.forEach((x) => sf.append(el("option", { value: x.soggetto_id }, x.denominazione)));
    aggiornaUnitaScorta(); $("sc-art").replaceChildren();
    const l = $("sc-lista"); l.replaceChildren();
    const nomeScorta = (x) => (nomiNostri.find((y) => y.id === x.nome_nostro_id) || { nome: "?" }).nome;
    const umScorta = (x) => x.famiglia === "massa" ? "g" : x.famiglia === "volume" ? "ml" : "pz";
    if ((sc.data || []).length) l.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => nomeScorta(x) },
      { t: "Scorta minima", n: true, v: (x) => prNum(x.minima) + " " + umScorta(x) },
      { t: "Sotto soglia ordina", v: (x) => prNum(x.ordine_quantita) + " " + (x.ordine_unita || "") + " da " + (scFornitori.find((y) => y.soggetto_id === x.soggetto_id) || { denominazione: "fornitore non attivo" }).denominazione },
      { t: "Stato", v: (x) => x.attiva ? etichettaGC("Attiva", "fatto") : etichettaGC("Disattivata", "giallo") },
      { t: "Azione", az: true, v: (x) => pulsanteGC(x.attiva ? "Disattiva" : "Riattiva", async () => { await db.rpc("scorta_salva", { p_nome: x.nome_nostro_id, p_famiglia: x.famiglia, p_minima: x.minima, p_quantita: x.ordine_quantita, p_unita: x.ordine_unita, p_soggetto: x.soggetto_id, p_chiave: x.articolo_chiave, p_attiva: !x.attiva }); await caricaScorte(); }, "small sec") },
    ], sc.data, { classe: (x) => x.attiva ? "" : "giallo" }));
    if (!(sc.data || []).length) l.append(el("p", { class: "muted" }, "Nessuna scorta minima impostata."));
  }
  function aggiornaUnitaScorta() { const u = $("sc-u"); u.replaceChildren(); UM[$("sc-fam").value].forEach(([n]) => u.append(el("option", { value: n }, n))); }
  $("sc-fam").addEventListener("change", aggiornaUnitaScorta);
  $("sc-forn").addEventListener("change", async () => {
    const id = $("sc-forn").value, a = $("sc-art"); a.replaceChildren(); if (!id) return;
    const r = await db.from("ordini_prezzi_ultimi").select("chiave,descrizione,unita,data_fattura").eq("soggetto_id", id).order("data_fattura", { ascending: false }).limit(400); scArticoli = r.data || [];
    a.append(el("option", { value: "" }, "Scegli l'articolo…")); scArticoli.forEach((x) => a.append(el("option", { value: x.chiave }, x.descrizione + " (" + (x.unita || "—") + ", " + data(x.data_fattura) + ")")));
  });
  $("sc-art").addEventListener("change", () => { const x = scArticoli.find((y) => y.chiave === $("sc-art").value); if (x && x.unita) $("sc-qu").value = x.unita; });
  $("sc-salva").addEventListener("click", async () => {
    const mi = Number($("sc-min").value.replace(",", ".")), q = Number($("sc-q").value.replace(",", "."));
    if (!$("sc-nome").value || !$("sc-forn").value || !$("sc-art").value) { avviso("Scegli prodotto, fornitore e articolo."); return; }
    if (!(mi >= 0) || $("sc-min").value.trim() === "" || !(q > 0)) { avviso("Scrivi la scorta minima e la quantità da ordinare."); return; }
    const um = UM[$("sc-fam").value].find(([n]) => n === $("sc-u").value)[1];
    const { error } = await db.rpc("scorta_salva", { p_nome: $("sc-nome").value, p_famiglia: $("sc-fam").value, p_minima: mi * um, p_quantita: q, p_unita: $("sc-qu").value.trim() || null, p_soggetto: $("sc-forn").value, p_chiave: $("sc-art").value, p_attiva: true });
    if (error) { avviso(error.message); return; } avviso("Scorta minima salvata.", true); await caricaScorte();
  });
  /* BONIFICI E REGOLE BANCA (19/11/2026) */
  const BF_VISTE = [["Bonifici", "Bonifici"], ["Stipendi: distinte ed esiti", "Stipendi: distinte ed esiti"], ["Altre operazioni", "Altre operazioni"], ["titolare", "Elenco del titolare"]];
  let bfVista = "Bonifici", bfRighe = [], bfTit = [], bfDir = "", bfAnno = "", bfTrov = "", bfCerca = "";
  const BF_L = lettureLazy({ Bonifici: ["righe"], "Stipendi: distinte ed esiti": ["righe"], "Altre operazioni": ["righe"], titolare: ["tit"] }, {
    righe: () => tutteLePagine(() => db.from("bonifici_elenco").select("*").order("data_operazione", { ascending: false, nullsFirst: false }).order("documento_id")),
    tit: () => db.from("elenco_bonifici_titolare").select("*").order("data", { ascending: false }).limit(1000),
  }, { righe: (d) => { bfRighe = d; }, tit: (d) => { bfTit = d; } });
  const bfMostra = async () => { if (await BF_L.assicura(bfVista)) disegnaBonifici(); };
  async function caricaBonifici() {
    avviso(""); bfVista = ricorda("scheda_s3") === "distinta-bonifici" ? "Stipendi: distinte ed esiti" : "Bonifici"; BF_L.azzera(); bfRighe = []; bfTit = []; await bfMostra();
  }
  function disegnaBonifici() { skTabs("bf-tabs", BF_VISTE, bfVista, (k) => { bfVista = k; bfDir = ""; bfAnno = ""; bfTrov = ""; bfCerca = ""; }, bfMostra); const box = $("bf-corpo"); box.replaceChildren(); (bfVista === "titolare" ? bfTitolare : bfGruppo)(box); }
  function bfGruppo(box) {
    const base = bfRighe.filter((x) => x.gruppo === bfVista), anni = [...new Set(base.map((x) => (x.data_operazione || "").slice(0, 4)).filter(Boolean))].sort().reverse();
    const sd = el("select", { "aria-label": "Direzione" }, el("option", { value: "" }, "Entrate e uscite"), el("option", { value: "uscita" }, "Uscite"), el("option", { value: "entrata" }, "Entrate")), sa = el("select", { "aria-label": "Anno" }, ...skOpzioni(anni, "Tutti gli anni")),
      st = el("select", { "aria-label": "Controllo banca" }, el("option", { value: "" }, "Tutti"), el("option", { value: "si" }, "Trovati in banca"), el("option", { value: "no" }, "Non trovati in banca")), ce = el("input", { type: "search", placeholder: "Controparte, causale o riferimento", autocomplete: "off", "aria-label": "Cerca" });
    sd.value = bfDir; sa.value = bfAnno; st.value = bfTrov; ce.value = bfCerca;
    box.append(skFiltro(["Direzione", sd], ["Anno", sa], ...(bfVista === "Bonifici" ? [["Controllo banca", st]] : []), ["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { bfDir = sd.value; bfAnno = sa.value; bfTrov = st.value; bfCerca = ce.value; out.replaceChildren(); const q = bfCerca.trim().toLowerCase();
      const r = base.filter((x) => (!bfDir || x.direzione === bfDir) && (!bfAnno || (x.data_operazione || "").startsWith(bfAnno)) && (!bfTrov || (bfTrov === "si") === x.trovato_in_banca) && (!q || ((x.controparte || "") + " " + (x.causale || "") + " " + (x.riferimento || "")).toLowerCase().includes(q)));
      const tot = (d) => r.filter((x) => x.direzione === d).reduce((t, x) => t + Number(x.importo || 0), 0);
      out.append(cifreGC([["Operazioni", String(r.length)], ["Uscite", euro(tot("uscita"))], ["Entrate", euro(tot("entrata"))], ...(bfVista === "Bonifici" ? [["Non trovati in banca", String(r.filter((x) => !x.trovato_in_banca).length)]] : [])]));
      out.append(el("p", { class: "muted" }, r.length > 300 ? "Mostro le prime 300 operazioni: restringi con i filtri." : "Tutte le operazioni scelte."));
      out.append(tabellaGC([
        { t: "Data", v: (x) => (x.data_operazione ? data(x.data_operazione) : "") },
        { t: "Controparte", forte: true, v: (x) => x.controparte || "" },
        { t: "Causale", v: (x) => x.causale || "" },
        { t: "Importo", n: true, v: (x) => (x.importo === null ? "" : (x.direzione === "uscita" ? "−" : "") + euro(x.importo)) },
        { t: "Banca", v: (x) => (bfVista === "Bonifici" && x.sottotipo === "ricevuta_bonifico_banco_bpm" ? etichettaGC(x.trovato_in_banca ? "trovato in banca" : "non trovato", x.trovato_in_banca ? "fatto" : "giallo") : "") },
        { t: "Originale", az: true, v: (x) => skOriginale(x) },
      ], r.slice(0, 300), { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, [avNome(x.sottotipo), x.banca || "", x.riferimento ? "rif. " + x.riferimento : "", x.iban_controparte ? "IBAN " + x.iban_controparte : "", x.data_valuta ? "valuta " + data(x.data_valuta) : "", x.commissioni ? "commissioni " + euro(x.commissioni) : ""].filter(Boolean).join(" · ")), x.completo ? "" : el("p", { class: "muted" }, "Lettura incompleta: alcuni dati non erano nel documento."))); } })); };
    [sd, sa, st].forEach((c) => c.addEventListener("change", vai)); ce.addEventListener("input", vai); vai();
    if (ricorda("scheda_s3") === "distinta-bonifici" && bfVista.startsWith("Stipendi")) box.append(el("p", { class: "muted" }, "La distinta per la banca non si crea da qui: le distinte degli stipendi sono quelle dello studio paghe, già lette. Per pagare le fatture apri «Da pagare»."));
  }
  function bfTitolare(box) {
    const ce = el("input", { type: "search", placeholder: "Beneficiario o causale", autocomplete: "off", "aria-label": "Cerca" }); ce.value = bfCerca; box.append(skFiltro(["Cerca", ce]));
    const out = el("div", {}); box.append(out);
    const vai = () => { bfCerca = ce.value; out.replaceChildren(); const q = bfCerca.trim().toLowerCase(); const r = bfTit.filter((x) => !q || ((x.beneficiario || "") + " " + (x.causale || "")).toLowerCase().includes(q));
      out.append(cifreGC([["Bonifici dell'elenco", String(r.length)], ["Importo", euro(r.reduce((t, x) => t + Number(x.importo || 0), 0))]]));
      out.append(el("p", { class: "muted" }, "L'elenco dei bonifici fatti dal titolare (incollato il 16/11/2026), con le ultime cifre dell'IBAN. Serve a controllare i pagamenti degli stipendi."));
      out.append(tabellaGC([{ t: "N.", n: true, v: (x) => x.n }, { t: "Data", v: (x) => (x.data ? data(x.data) : "") }, { t: "Beneficiario", forte: true, v: (x) => x.beneficiario }, { t: "Causale", v: (x) => x.causale || "" }, { t: "Importo", n: true, v: (x) => euro(x.importo) }, { t: "IBAN (fine)", v: (x) => x.iban_fine || "" }], r.slice(0, 300)));
      if (r.length > 300) out.append(el("p", { class: "muted" }, "Mostro i primi 300: restringi con la ricerca.")); };
    ce.addEventListener("input", vai); vai();
  }

  // REGOLE BANCA
  const RB_FISSE = [["fattura", "Il movimento è collegato a una fattura (in «Da collegare»)."], ["prima nota", "Il movimento è registrato in prima nota."], ["F24", "Importo e data coincidono con un F24 versato."], ["PayPal", "Il movimento è collegato a un movimento PayPal."], ["giroconto", "La descrizione contiene «giroconto» (per esempio da SumUp al conto BPM)."], ["carta di credito", "Addebito «SPESA CON CARTA DI CREDITO NEXI»: da riscontrare con l'estratto Nexi."], ["incasso POS", "Entrata con sumup, numia, nexi, incasso pos o accredito pos (le uscite e i giroconti no)."], ["commissioni e spese", "La descrizione contiene commissioni, imposta di bollo, canone conto o internet banking, competenze, spese tenuta…"], ["stipendi", "La descrizione contiene «stipend»."]];
  let rbMov = [], rbReg = [], rbForm = null;
  async function caricaRegoleBanca() {
    avviso(""); const [m, r] = await Promise.all([tutteLePagine(() => db.from("banca_movimenti_spiegati").select("*").order("data_contabile", { ascending: false }).order("id")), db.from("banca_regole").select("*").order("id", { ascending: false }).limit(500)]);
    const err = m.error || r.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; } rbMov = m.data || []; rbReg = r.data || []; disegnaRegoleBanca();
  }
  function disegnaRegoleBanca() {
    const box = $("rb-corpo"); box.replaceChildren();
    const conteggi = new Map(); rbMov.forEach((x) => conteggi.set(x.spiegazione || "", (conteggi.get(x.spiegazione || "") || 0) + 1));
    const attive = rbReg.filter((x) => !x.annullata_il), nonSp = rbMov.filter((x) => !x.spiegazione);
    box.append(cifreGC([["Movimenti dal 1/1/2026", String(rbMov.length)], ["Spiegati", String(rbMov.length - nonSp.length)], ["Da insegnare", String(nonSp.length)], ["Regole tue attive", String(attive.length)]]));
    box.append(el("h3", {}, "Regole fisse"));
    box.append(tabellaGC([{ t: "Spiegazione", forte: true, v: (x) => x[0] }, { t: "Quando", v: (x) => x[1] }, { t: "Movimenti", n: true, v: (x) => String(conteggi.get(x[0]) || 0) }], RB_FISSE));
    box.append(el("h3", {}, "Le tue regole"));
    if (!rbReg.length) box.append(el("p", { class: "muted" }, "Non hai ancora insegnato nessuna regola."));
    else box.append(tabellaGC([
      { t: "Testo cercato", forte: true, v: (x) => x.pattern }, { t: "Categoria", v: (x) => x.categoria }, { t: "Movimenti", n: true, v: (x) => String(conteggi.get(x.categoria) || 0) },
      { t: "Stato", v: (x) => (x.annullata_il ? etichettaGC("annullata il " + data(x.annullata_il.slice(0, 10)), "neutro") : etichettaGC("attiva", "fatto")) },
      { t: "Azione", az: true, v: (x) => (x.annullata_il ? "" : pulsanteGC("Annulla", async () => { if (!confirm("Annullare la regola «" + x.pattern + "»? I movimenti tornano da insegnare.")) return; const r = await db.rpc("banca_regola_annulla", { p_id: x.id }); if (r.error) { avviso("Non annullata: " + r.error.message); return; } await caricaRegoleBanca(); }, "sec small")) },
    ], rbReg, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, "Creata il " + data(x.creata_il.slice(0, 10)) + (x.nota ? " · " + x.nota : "")))); } }));
    box.append(el("h3", {}, "Movimenti da insegnare (" + nonSp.length + ")"));
    if (rbForm) rbFormDisegna(box);
    if (!nonSp.length) { box.append(el("p", { class: "muted" }, "Tutti i movimenti sono spiegati.")); return; }
    box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data_contabile) }, { t: "Descrizione", forte: true, v: (x) => x.descrizione || "" }, { t: "Importo", n: true, v: (x) => euro(x.importo) },
      { t: "Azione", az: true, v: (x) => pulsanteGC("Insegna", () => { rbForm = { pattern: (x.descrizione || "").replace(/[^A-Za-zÀ-ü0-9 ]+/g, " ").trim().split(/\s+/).slice(0, 2).join(" "), categoria: "", nota: "", anteprima: null }; disegnaRegoleBanca(); window.scrollTo({ top: 0, behavior: "smooth" }); }, "small") },
    ], nonSp.slice(0, 200)));
    if (nonSp.length > 200) box.append(el("p", { class: "muted" }, "Mostro i primi 200 movimenti da insegnare: man mano che insegni, la lista si accorcia."));
  }
  function rbFormDisegna(box) {
    const f = rbForm, pat = el("input", { type: "text", value: f.pattern, maxlength: "120", autocomplete: "off", "aria-label": "Testo da cercare nella descrizione" }), cat = el("input", { type: "text", value: f.categoria, maxlength: "40", list: "rb-cat", autocomplete: "off", "aria-label": "Categoria" }), nota = el("input", { type: "text", value: f.nota, maxlength: "300", autocomplete: "off", "aria-label": "Nota facoltativa" });
    const dl = el("datalist", { id: "rb-cat" }, ...[...new Set([...RB_FISSE.map((x) => x[0]), ...rbReg.map((x) => x.categoria)])].map((c) => el("option", { value: c })));
    const anteprima = el("div", {}), salva = el("button", { type: "button" }, "Salva la regola"), prova = el("button", { type: "button", class: "sec" }, "Vedi quanti movimenti spiega"), chiudi = el("button", { type: "button", class: "sec" }, "Lascia stare");
    const mostra = (a) => { anteprima.replaceChildren(); if (!a) return; anteprima.append(el("p", {}, el("b", {}, a.n + " movimenti da insegnare")), ...(a.esempi || []).map((e) => el("p", { class: "muted" }, data(e.data) + " · " + euro(e.importo) + " · " + e.descrizione))); };
    mostra(f.anteprima);
    prova.addEventListener("click", async () => { f.pattern = pat.value; const r = await db.rpc("banca_regola_anteprima", { p_pattern: pat.value }); if (r.error) { avviso(r.error.message); return; } avviso(""); f.anteprima = r.data; mostra(r.data); });
    salva.addEventListener("click", async () => {
      if (!f.anteprima || f.pattern !== pat.value) { avviso("Prima premi «Vedi quanti movimenti spiega»."); return; } if (!cat.value.trim()) { avviso("Scrivi la categoria."); return; }
      salva.disabled = true; const r = await db.rpc("banca_regola_salva", { p_pattern: pat.value, p_categoria: cat.value, p_nota: nota.value }); if (r.error) { salva.disabled = false; avviso("Non salvata: " + r.error.message); return; }
      rbForm = null; await caricaRegoleBanca(); avviso("Regola salvata.");
    });
    chiudi.addEventListener("click", () => { rbForm = null; disegnaRegoleBanca(); });
    cat.addEventListener("input", () => { f.categoria = cat.value; }); nota.addEventListener("input", () => { f.nota = nota.value; });
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, "Nuova regola"), el("p", { class: "muted" }, "Scrivi una parte della descrizione (per esempio «ENEL ENERGIA»). Per più testi separali con | ."), el("label", {}, "Testo da cercare"), pat, el("label", {}, "Categoria"), cat, dl, el("label", {}, "Nota (facoltativa)"), nota, anteprima, el("div", { class: "row", style: "margin-top:10px" }, prova, salva, chiudi)));
  }
  /* SISTEMA (19/11/2026): stato dei dati, letture, operazioni automatiche, database */
  const SI_VISTE = [["stato", "Stato dei dati"], ["letture", "Letture dei documenti"], ["operazioni", "Operazioni automatiche"], ["db", "Database"]];
  let siVista = "stato", siStato = [], siLetture = [], siCode = [], siOper = [], siTab = [], siDb = null, siSoloAttive = true;
  const siMB = (b) => (b == null ? "" : b >= 1073741824 ? (b / 1073741824).toFixed(2).replace(".", ",") + " GB" : (b / 1048576).toFixed(1).replace(".", ",") + " MB");
  const SI_L = lettureLazy({ stato: ["stato"], letture: ["let", "code"], operazioni: ["oper"], db: ["tab", "db"] }, {
    stato: () => db.from("sistema_stato_dati").select("*").limit(100),
    let: () => db.from("sistema_letture").select("*").order("n", { ascending: false }).limit(200),
    code: () => db.from("sistema_code_lettura").select("*").order("coda"),
    oper: () => db.from("sistema_operazioni").select("*").order("jobname").limit(200),
    tab: () => db.from("sistema_tabelle").select("*").order("byte", { ascending: false }).limit(30),
    db: () => db.from("sistema_database").select("*").limit(1),
  }, { stato: (d) => { siStato = d; }, let: (d) => { siLetture = d; }, code: (d) => { siCode = d; }, oper: (d) => { siOper = d; }, tab: (d) => { siTab = d; }, db: (d) => { siDb = d[0] || null; } });
  const siMostra = async () => { if (await SI_L.assicura(siVista)) disegnaSistema(); };
  async function caricaSistema() { avviso(""); SI_L.azzera(); siStato = []; siLetture = []; siCode = []; siOper = []; siTab = []; siDb = null; await siMostra(); }
  function disegnaSistema() {
    skTabs("si-tabs", SI_VISTE, siVista, (k) => { siVista = k; }, siMostra); const box = $("si-corpo"); box.replaceChildren();
    if (siVista === "stato") {
      const diversi = siStato.filter((x) => Number(x.trovato) !== Number(x.atteso)).length;
      box.append(cifreGC([["Controlli", String(siStato.length)], ["Come atteso", String(siStato.length - diversi)], ["Diversi dall'atteso", String(diversi)]]));
      box.append(el("p", { class: "muted" }, "I valori attesi sono quelli del passaggio di consegne. Un valore diverso non è per forza un errore: può essere lavoro nuovo arrivato dopo (per esempio nuovi file)."));
      if (!siStato.length) { box.append(el("p", { class: "muted" }, "Nessun controllo letto.")); return; }
      box.append(tabellaGC([{ t: "Controllo", forte: true, v: (x) => x.controllo }, { t: "Atteso", n: true, v: (x) => x.atteso }, { t: "Trovato", n: true, v: (x) => x.trovato },
        { t: "Esito", v: (x) => (Number(x.trovato) === Number(x.atteso) ? etichettaGC("come atteso", "fatto") : etichettaGC("diverso", "giallo")) }], siStato, { dettaglio: (x, td) => { td.replaceChildren(); td.append(el("div", { class: "fp-dett" }, el("p", {}, x.nota || ""))); } })); return;
    }
    if (siVista === "letture") {
      box.append(el("h3", {}, "File in arrivo da Drive"), tabellaGC([
        { t: "Coda", v: (x) => x.coda }, { t: "Completati", n: true, v: (x) => x.completati },
        { t: "In lavorazione o in attesa", n: true, v: (x) => x.in_attesa }, { t: "Errori", n: true, v: (x) => x.errori },
        { t: "Primo file aperto dal", v: (x) => x.aperto_dal ? data(x.aperto_dal.slice(0, 10)) : "—" },
      ], siCode), el("h3", {}, "Documenti in archivio"));
      const n = siLetture.reduce((t, x) => t + Number(x.n), 0), det = siLetture.reduce((t, x) => t + Number(x.con_dettaglio), 0);
      box.append(cifreGC([["Documenti", String(n)], ["Con tipo di dettaglio letto", String(det)], ["Errori di lettura", String(siLetture.reduce((t, x) => t + Number(x.errori || 0), 0))], ["In attesa", String(siLetture.reduce((t, x) => t + Number(x.in_attesa || 0), 0))]]));
      box.append(el("p", { class: "muted" }, "«Lettura» è l'esito grezzo registrato per i documenti già presenti in archivio. Il tipo di dettaglio è quello letto dentro il documento: dove manca, il documento non ha ancora un lettore specifico."));
      box.append(tabellaGC([{ t: "Tipo", forte: true, v: (x) => x.tipo_documento || "" }, { t: "Documenti", n: true, v: (x) => x.n }, { t: "Con dettaglio", n: true, v: (x) => x.con_dettaglio },
        { t: "Letti", n: true, v: (x) => x.letti }, { t: "Conservati", n: true, v: (x) => x.conservati }, { t: "Scartati", n: true, v: (x) => x.scartati },
        { t: "Errori", n: true, v: (x) => x.errori }, { t: "In attesa", n: true, v: (x) => x.in_attesa },
        { t: "Aperto dal", v: (x) => x.piu_vecchio_aperto ? data(x.piu_vecchio_aperto.slice(0, 10)) : "—" }], siLetture)); return;
    }
    if (siVista === "operazioni") {
      const sa = el("select", { "aria-label": "Quali operazioni" }, el("option", { value: "attive" }, "Solo quelle attive"), el("option", { value: "tutte" }, "Tutte")); sa.value = siSoloAttive ? "attive" : "tutte"; box.append(skFiltro(["Mostra", sa])); const out = el("div", {}); box.append(out);
      const vai = () => { siSoloAttive = sa.value === "attive"; out.replaceChildren(); const r = siOper.filter((x) => !siSoloAttive || x.active), fall = siOper.filter((x) => Number(x.fallite_24h) > 0).length;
        out.append(cifreGC([["Operazioni", String(siOper.length)], ["Attive", String(siOper.filter((x) => x.active).length)], ["Con errori nelle ultime 24 ore", String(fall)]]));
        if (!r.length) { out.append(el("p", { class: "muted" }, "Nessuna operazione.")); return; }
        out.append(tabellaGC([{ t: "Operazione", forte: true, v: (x) => x.jobname }, { t: "Ogni", v: (x) => x.schedule }, { t: "Stato", v: (x) => (x.active ? etichettaGC("attiva", "fatto") : etichettaGC("spenta", "neutro")) },
          { t: "Ultimo esito", v: (x) => (x.ultimo_stato === "succeeded" ? etichettaGC("riuscita", "fatto") : x.ultimo_stato ? etichettaGC(x.ultimo_stato, "rosso") : "") },
          { t: "Ultima esecuzione", v: (x) => (x.ultima_esecuzione ? data(String(x.ultima_esecuzione).slice(0, 10)) + " " + new Date(x.ultima_esecuzione).toLocaleTimeString("it-IT", { hour: "2-digit", minute: "2-digit" }) : "") },
          { t: "Errori 24 ore", n: true, v: (x) => x.fallite_24h }], r)); };
      sa.addEventListener("change", vai); vai(); return;
    }
    if (siDb) box.append(cifreGC([["Dimensione", siMB(siDb.byte)], ["Tabelle", String(siDb.tabelle)], ["Viste", String(siDb.viste)], ["Funzioni", String(siDb.funzioni)]]));
    if (!siTab.length) { box.append(el("p", { class: "muted" }, "Nessun dato letto.")); return; }
    box.append(el("h3", {}, "Le 30 tabelle più grandi"));
    box.append(tabellaGC([{ t: "Tabella", forte: true, v: (x) => x.tabella }, { t: "Righe (stima)", n: true, v: (x) => x.righe_stimate }, { t: "Dimensione", n: true, v: (x) => siMB(x.byte) }], siTab));
  }
  // ── Assegni: movimenti «VOSTRO ASSEGNO N.» (vista assegni_banca), registro degli emessi, numeri mancanti ──
  const STATO_ASSEGNO = {
    riconciliato: ["Riconciliato", ""], collegato_in_parte: ["Collegato in parte", "giallo"],
    registrato_da_collegare: ["Registrato, da collegare", "giallo"], non_registrato: ["Non registrato", "giallo"],
    importo_diverso: ["Importo diverso", "rosso"], duplicato: ["Numero duplicato", "rosso"],
  };
  let assegniBanca = [], assegniNonTransitati = [], assegniMancanti = [], assegniProposte = [], assegniConferme = new Map(), assegniRapporto = new Map();
  let fornitoriAssegni = [];
  async function caricaAssegni() {
    avviso("");
    if (!fornitoriAssegni.length) { const fr = await tutteLePagine(() => db.from("fornitori_anagrafica").select("nome").order("nome").order("chiave")); fornitoriAssegni = [...new Set((fr.data || []).map((x) => x.nome).filter(Boolean))]; }
    const [ab, nt, nm, pr, cf, rp] = await Promise.all([
      tutteLePagine(() => db.from("assegni_banca").select("*").gte("data", "2026-01-01").order("data", { ascending: false }).order("movimento_id")),
      db.from("assegni_non_transitati").select("*").order("data_consegna").limit(500),
      db.from("assegni_numeri_mancanti").select("numero").order("numero", { ascending: false }).limit(500),
      tutteLePagine(() => db.from("banca_proposte_collegamento").select("*").not("numero_assegno", "is", null).order("fattura_id").order("movimento_id")),
      tutteLePagine(() => db.from("assegni_da_confermare").select("*").order("collegamento_id")),
      tutteLePagine(() => db.from("report_fatture_2026").select("numero,totale,movimenti").like("movimenti", "B,%").order("id")),
    ]);
    const errore = ab.error || nt.error || nm.error || pr.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    assegniBanca = ab.data || []; assegniNonTransitati = nt.data || []; assegniMancanti = nm.data || []; assegniProposte = pr.data || [];
    assegniConferme = new Map((cf.data || []).map((x) => [x.movimento_id, x]));
    assegniRapporto = new Map();
    (rp.data || []).forEach((x) => { const m = String(x.movimenti || "").match(/(\d{8,})\s*$/); if (m) assegniRapporto.set(m[1], x); });
    disegnaAssegni();
  }
  function disegnaAssegni() {
    const somma = assegniBanca.reduce((s, x) => s + Number(x.importo || 0), 0);
    const riconciliati = assegniBanca.filter((x) => x.stato === "riconciliato").length;
    $("as-n").textContent = assegniBanca.length;
    $("as-tot").textContent = euro(somma);
    $("as-ric").textContent = riconciliati + " di " + assegniBanca.length;
    $("as-aperti").textContent = assegniBanca.length - riconciliati;
    $("as-nota").textContent = "Numeri letti dalle causali della banca («VOSTRO ASSEGNO N. …»). Con il foglio degli assegni emessi l'abbinamento a fattura è automatico: stesso numero, stesso importo; senza, importo uguale e un solo candidato è una proposta che conferma il titolare.";
    const perMovimento = new Map();
    assegniProposte.forEach((p) => perMovimento.set(p.movimento_id, [...(perMovimento.get(p.movimento_id) || []), p]));
    const l = $("lista-assegni"); l.replaceChildren();
    const confDi = (x) => { const c = assegniConferme.get(x.movimento_id); return c && !c.confermato_il ? c : null; };
    if (assegniBanca.length) l.append(tabellaGC([
      { t: "Data", forte: true, v: (x) => data(x.data) },
      { t: "N.", n: true, v: (x) => x.numero },
      { t: "Stato", v: (x) => { const [testo, colore] = STATO_ASSEGNO[x.stato] || [x.stato, ""]; const conf = assegniConferme.get(x.movimento_id); const t = el("span", {});
        t.append(confDi(x) ? etichettaGC("Associazione da confermare", "giallo") : etichettaGC(testo, colore || "fatto"));
        if (conf && conf.confermato_il) t.append(etichettaGC("Confermata", "fatto")); return t; } },
      { t: "Dettaglio", v: (x) => { const conf = confDi(x); const w = el("div", {});
        w.append(el("div", {}, x.fatture_fornitori ? x.fatture_fornitori : (x.beneficiario ? "Beneficiario: " + x.beneficiario : "Nessuna fattura collegata")));
        if (conf) {
          w.append(el("div", { class: "m" }, "Associata a: fatt. " + conf.fattura + " del " + data(conf.data_fattura) + " · " + conf.denominazione + " (importo uguale al centesimo, unica possibilità)"));
          if (conf.data_fattura && conf.data_fattura.slice(0, 4) < String(x.data).slice(0, 4)) w.append(el("div", { class: "m" }, "Fattura " + conf.data_fattura.slice(0, 4) + ": resta nella contabilità " + conf.data_fattura.slice(0, 4) + " (competenza); il pagamento è del " + String(x.data).slice(0, 4) + ", alla data del movimento in banca."));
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
        }
        return w; } },
    ], assegniBanca, { classe: (x) => { const [, colore] = STATO_ASSEGNO[x.stato] || ["", ""]; return confDi(x) ? "giallo" : colore === "rosso" ? "rosso" : ""; } }));
    if (!assegniBanca.length) l.append(el("p", { class: "muted" }, "Nessun assegno transitato nel 2026."));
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

  // ── Prima nota: registri Cassa, Banca, SumUp come libri con saldo progressivo (21/11/2026, come la vecchia prima nota) e Carte ──
  // Righe dalla più recente, raggruppate per giorno; il saldo si calcola nelle viste prima_nota_cassa_libro / _banca_libro / _sumup_libro (migrazione 0557).
  const NOTA_REGISTRO = {
    cassa: "Cassa: corrispettivi in contanti (entrate), pagamenti in contanti dichiarati e versamenti in banca (uscite). Saldo = riporto del 01/01/2026 più le righe. Tocca una riga per il dettaglio.",
    banca: "Conto Banco BPM 5462: tutti i movimenti dell'estratto conto, con fornitore e fattura quando sono collegati. Il saldo progressivo comprende anche le liste movimenti provvisorie acquisite. Le vendite dei registri POS si consultano per circuito.",
    sumup: "Conto SumUp: versamenti SumUp, giroconti verso la banca e bonifici a dipendenti e fornitori da estratto.",
    carta: "Pagamenti con carta (Nexi/BNL), dichiarati dal titolare. L'addebito in banca non si conta una seconda volta.",
    provvisori: "Fatture senza prova di pagamento: non entrano in nessun saldo. Il metodo è quello scritto nell'anagrafica del fornitore, mai quello dell'XML. Tocca una riga per decidere.",
  };
  const LIBRI_PN = { cassa: "prima_nota_cassa_libro", banca: "prima_nota_banca_libro", sumup: "prima_nota_sumup_libro" };
  const PRIMO_MESE_PN = { cassa: "2026-01", banca: "2026-01", sumup: "2026-08" };
  const ESITO_PN = { riconciliato: ["Riconciliato", ""], dichiarato: ["Dichiarato", ""], da_verificare: ["Da verificare", "giallo"] };
  let primaNota = [], primaNotaScarti = [], pnRegPrec = null, pnSequenza = 0;
  async function caricaPrimaNota() {
    avviso("");
    const [pn, sc] = await Promise.all([
      tutteLePagine(() => db.from("prima_nota").select("id,registro,data,importo,esito,nota,riferimento,metodo,fattura:fatture(numero,soggetto:soggetti(denominazione))").is("annullato_il", null).order("data", { ascending: false, nullsFirst: false }).order("id")),
      db.from("prima_nota_scarti").select("motivo,dettaglio,report_id").is("risolto_il", null).order("report_id").limit(1000),
    ]);
    const errore = pn.error || sc.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    primaNota = pn.data || []; primaNotaScarti = sc.data || [];
    disegnaPrimaNota();
  }
  const segnoEuro = (n) => (Number(n) >= 0 ? "+" : "-") + euro(Math.abs(Number(n)));
  function mesiLibro(reg) {
    const limite = reg === "cassa" || reg === "banca" ? "2026-12" : "9999-12";
    const oggi = oggiRoma(), out = [];
    const ultimo = oggi.slice(0, 7) < limite ? oggi.slice(0, 7) : limite;
    let a = Number(ultimo.slice(0, 4)), m = Number(ultimo.slice(5, 7));
    for (let i = 0; i < 400; i++) { const k = a + "-" + String(m).padStart(2, "0"); out.push(k); if (k <= PRIMO_MESE_PN[reg]) break; m--; if (m === 0) { m = 12; a--; } }
    return out;
  }
  function scartiPrimaNota() {
    const sc = $("lista-pn-scarti"); sc.replaceChildren();
    const gruppi = {};
    primaNotaScarti.forEach((x) => { (gruppi[x.motivo] = gruppi[x.motivo] || []).push(x.dettaglio); });
    Object.entries(gruppi).forEach(([motivo, lista]) => {
      const d = el("details", {});
      d.append(el("summary", {}, motivo + " (" + lista.length + ")"), el("p", { class: "muted", style: "overflow-wrap:anywhere" }, lista.join(" · ")));
      sc.append(d);
    });
    if (!primaNotaScarti.length) sc.append(el("p", { class: "muted" }, "Nessuna riga in attesa."));
  }
  // ── Provvisori (0595, voce 6): fatture senza prova di pagamento. Conferma in cassa (data e motivo), attendi la banca, da decidere, dubbio ──
  const GRUPPI_PROV = { saldo_gruppo: ["Saldo documentato per il gruppo · riparto aperto", "info"], storico: ["Storico indica pagata · prova da verificare", "giallo"], da_decidere: ["Da decidere", "giallo"], attesa_banca: ["In attesa della banca", "info"], cassa: ["Cassa: da confermare", "giallo"], parziale: ["Pagata in parte", "rosso"], dubbio: ["Dubbio", "rosso"] };
  const DECISIONE_PROV = { da_decidere: "da decidere", attesa_banca: "attendi la banca", dubbio: "dubbio" };
  let provFiltro = "", provCerca = "";
  const numIt = (v) => Number(String(v).trim().replace(/\./g, "").replace(",", "."));
  async function disegnaProvvisori() {
    const box = $("lista-pn"); box.replaceChildren(el("p", { class: "muted" }, "Leggo i provvisori…"));
    const [r, c, h] = await Promise.all([
      db.from("fatture_provvisori").select("*").order("data", { ascending: true }).limit(1000),
      db.from("prima_nota").select("id,registro,data,importo,categoria,nota,fonte,creato_il,fattura:fatture(numero,soggetto:soggetti(denominazione))").in("fonte", ["conferma dal Provvisori (titolare)", "inserimento manuale del titolare"]).is("annullato_il", null).order("creato_il", { ascending: false }).limit(300),
      db.from("prima_nota_storico").select("prima_nota_id,campo,vecchio,nuovo,motivo,utente,creato_il").order("id", { ascending: false }).limit(1000),
    ]);
    const errore = r.error || c.error || h.error; if (errore) { box.replaceChildren(el("p", { class: "msg" }, "Lettura non riuscita: " + errore.message)); return; }
    const righe = r.data || [], tutte = () => disegnaProvvisori();
    box.replaceChildren();
    const somma = (g) => righe.filter((x) => x.gruppo === g).reduce((t, x) => t + Number(x.resta || 0), 0), conta = (g) => righe.filter((x) => x.gruppo === g).length;
    box.append(cifreGC(["da_decidere", "attesa_banca", "cassa", "parziale", "saldo_gruppo", "storico"].map((g) => [GRUPPI_PROV[g][0], conta(g) + " · " + euro(somma(g))])));
    const sel = el("select", { "aria-label": "Gruppo" }, el("option", { value: "" }, "Tutti i gruppi"), ...Object.keys(GRUPPI_PROV).map((g) => el("option", { value: g }, GRUPPI_PROV[g][0] + " (" + conta(g) + ")")));
    sel.value = provFiltro; const cerca = el("input", { type: "search", placeholder: "Cerca fornitore o numero", "aria-label": "Cerca" }); cerca.value = provCerca;
    const lista = el("div"), barra = el("div", { class: "row", hidden: "" }); const provSel = new Set();
    const filtra = () => { const q = norm2(cerca.value || ""); return righe.filter((x) => (!sel.value || x.gruppo === sel.value) && (!q || norm2((x.denominazione || "") + " " + (x.numero || "")).includes(q))); };
    const chiSel = () => righe.filter((x) => provSel.has(x.fattura_id));
    const nomeDi = (id) => { const x = righe.find((y) => y.fattura_id === id); return x ? x.denominazione + " " + x.numero : String(id).slice(0, 8); };
    // selezione multipla (0597): più fatture insieme, ognuna per conto suo
    const info = el("b", {});
    const dataSel = el("select", { "aria-label": "Data del pagamento" }, el("option", { value: "fattura" }, "Alla data di ogni fattura"), el("option", { value: "oggi" }, "Oggi"), el("option", { value: "altra" }, "Altra data…"));
    const dataTxt = el("input", { type: "text", inputmode: "numeric", placeholder: "gg/mm/aaaa", "aria-label": "Altra data", hidden: "", style: "max-width:130px" });
    const motivo = el("input", { type: "text", placeholder: "Motivo (se la data non è oggi)", "aria-label": "Motivo", style: "flex:2 1 220px" });
    const aggBarra = () => { const l = chiSel(); barra.hidden = !l.length; info.textContent = l.length + (l.length === 1 ? " selezionata · " : " selezionate · ") + euro(l.reduce((t, x) => t + Number(x.resta || 0), 0)); dataTxt.hidden = dataSel.value !== "altra"; };
    dataSel.addEventListener("change", aggBarra);
    const esito = (r) => {
      if (r.error) { avviso("Non registrato: " + r.error.message); return false; }
      const ok = (r.data.confermate || r.data.registrate); const nOk = Array.isArray(ok) ? ok.length : ok, ko = r.data.scartate || [];
      avviso((r.data.confermate ? "Scritte in Prima nota cassa: " : "Decisioni registrate: ") + nOk + (ko.length ? ". Non passate " + ko.length + ": " + ko.map((k) => nomeDi(k.fattura) + " (" + k.motivo + ")").join("; ") : "."), !ko.length);
      provSel.clear(); tutte(); return true;
    };
    const eseguiCassa = async (b) => {
      const ids = [...provSel]; let pdata = null; const oggi = oggiRoma();
      if (dataSel.value === "oggi") pdata = oggi; else if (dataSel.value === "altra") { pdata = dataIso(dataTxt.value.trim()); if (!pdata) { avviso("Data non valida: scrivila come gg/mm/aaaa."); return; } }
      if (pdata !== oggi && motivo.value.trim().length < 5) { avviso("La data non è oggi: scrivi il motivo."); return; }
      const l = chiSel(); if (!confirm("Scrivere " + l.length + " pagamenti in contanti in Prima nota cassa, per " + euro(l.reduce((t, x) => t + Number(x.resta || 0), 0)) + "?")) return;
      b.disabled = true; esito(await db.rpc("provvisorio_conferma_cassa_multipla", { p_fatture: ids, p_data: pdata, p_motivo: motivo.value.trim() || null })); b.disabled = false;
    };
    const eseguiDecidi = async (b, cosa) => { b.disabled = true; esito(await db.rpc("provvisorio_decidi_multipla", { p_fatture: [...provSel], p_esito: cosa, p_nota: motivo.value.trim() || null })); b.disabled = false; };
    barra.append(info, dataSel, dataTxt, motivo, pulsanteGC("Pagate in cassa", eseguiCassa), pulsanteGC("Attendi la banca", (b) => eseguiDecidi(b, "attesa_banca"), "small sec"), pulsanteGC("Da decidere", (b) => eseguiDecidi(b, "da_decidere"), "small sec"), pulsanteGC("Nessuna", () => { provSel.clear(); mostra(); }, "small sec"));
    const tutteBtn = pulsanteGC("Seleziona le visibili", () => { filtra().filter((x) => !["parziale", "storico", "saldo_gruppo"].includes(x.gruppo)).forEach((x) => provSel.add(x.fattura_id)); mostra(); }, "small sec");
    box.append(el("div", { class: "row" }, sel, cerca, tutteBtn), barra, lista);
    const mostra = () => {
      lista.replaceChildren(); const vis = filtra(); aggBarra();
      if (!vis.length) { lista.append(el("p", { class: "muted" }, "Nessuna fattura con questi filtri.")); return; }
      lista.append(tabellaGC([
        { t: "", az: true, v: (x) => { if (["parziale", "storico", "saldo_gruppo"].includes(x.gruppo)) return ""; const c = el("input", { type: "checkbox", "aria-label": "Scegli " + x.denominazione + " " + x.numero }); c.checked = provSel.has(x.fattura_id); c.addEventListener("change", () => { if (c.checked) provSel.add(x.fattura_id); else provSel.delete(x.fattura_id); aggBarra(); }); return c; } },
        { t: "Data", v: (x) => data(x.data) }, { t: "Fornitore", forte: true, v: (x) => x.denominazione }, { t: "Fattura", v: (x) => x.numero },
        { t: "Resta", n: true, v: (x) => euro(x.resta) }, { t: "Metodo del fornitore", v: (x) => x.metodo || "non scritto" },
        { t: "Gruppo", v: (x) => etichettaGC(GRUPPI_PROV[x.gruppo][0], GRUPPI_PROV[x.gruppo][1]) },
      ], vis, { classe: (x) => (x.gruppo === "dubbio" || x.gruppo === "parziale" ? "rosso" : x.gruppo === "attesa_banca" ? "" : "giallo"), dettaglio: (x, d) => schedaProvvisorio(x, d, tutte) }));
    };
    sel.addEventListener("change", () => { provFiltro = sel.value; mostra(); }); cerca.addEventListener("input", () => { provCerca = cerca.value; mostra(); });
    mostra();
    // registrazioni a mano e conferme: modifica con motivo (resta lo storico) e annullo
    box.append(el("h3", { style: "margin:1rem 0 .4rem" }, "Conferme in cassa e registrazioni a mano"));
    const storico = new Map(); (h.data || []).forEach((x) => { if (!storico.has(x.prima_nota_id)) storico.set(x.prima_nota_id, []); storico.get(x.prima_nota_id).push(x); });
    if (!(c.data || []).length) box.append(el("p", { class: "muted" }, "Nessuna conferma o registrazione a mano."));
    else box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) }, { t: "Registro", v: (x) => x.registro }, { t: "Fornitore", v: (x) => x.fattura?.soggetto?.denominazione || "–" },
      { t: "Importo", n: true, v: (x) => el("b", { class: Number(x.importo) < 0 ? "neg" : "" }, euro(x.importo)) },
      { t: "Che cosa", forte: true, v: (x) => (x.fattura ? "Fattura " + (x.fattura.numero || "–") + " · " : "") + (x.categoria ? x.categoria + " · " : "") + (x.nota || "") },
      { t: "Modifiche", v: (x) => (storico.get(x.id) || []).length ? etichettaGC((storico.get(x.id) || []).length + " nello storico", "info") : "" },
    ], c.data, { dettaglio: (x, d) => schedaModificaPN(x, d, storico.get(x.id) || [], tutte) }));
  }
  function schedaProvvisorio(x, d, ricarica) {
    d.replaceChildren(el("p", {}, x.perche));
    if (["storico", "saldo_gruppo"].includes(x.gruppo)) return;
    if (x.decisione) d.append(el("p", {}, etichettaGC("Decisione: " + (DECISIONE_PROV[x.decisione] || x.decisione), "info"), " " + (x.decisione_nota ? x.decisione_nota + " · " : "") + (x.decisione_utente || "") + " · " + (x.decisione_il ? data(x.decisione_il.slice(0, 10)) : "")));
    const dt = el("input", { type: "text", inputmode: "numeric", placeholder: "gg/mm/aaaa", "aria-label": "Data del pagamento" }); dt.value = oggiIt();
    const im = el("input", { type: "text", inputmode: "decimal", placeholder: "Importo", "aria-label": "Importo pagato" }); im.value = String(x.resta).replace(".", ",");
    const mo = el("input", { type: "text", placeholder: "Motivo (obbligatorio se la data non è oggi) o nota del dubbio", "aria-label": "Motivo o nota", style: "flex:2 1 260px" });
    const fai = async (b, cosa) => {
      b.disabled = true; let r;
      if (cosa === "cassa") {
        const iso = dataIso(dt.value.trim()); if (!iso) { avviso("Data non valida: scrivila come gg/mm/aaaa."); b.disabled = false; return; }
        const imp = numIt(im.value); if (!(imp > 0)) { avviso("Importo non valido."); b.disabled = false; return; }
        r = await db.rpc("provvisorio_conferma_cassa", { p_fattura: x.fattura_id, p_data: iso, p_importo: imp, p_motivo: mo.value.trim() || null });
      } else if (cosa === "divisione") {
        const iso = dataIso(dt.value.trim()); if (!iso) { avviso("Data non valida: scrivila come gg/mm/aaaa."); b.disabled = false; return; }
        const parte = numIt(pc.value); if (!(parte > 0)) { avviso("Scrivi quanto hai pagato in cassa."); b.disabled = false; return; }
        r = await db.rpc("provvisorio_conferma_divisione", { p_fattura: x.fattura_id, p_data: iso, p_importo_cassa: parte, p_motivo: mo.value.trim() || null });
      } else r = await db.rpc("provvisorio_decidi", { p_fattura: x.fattura_id, p_esito: cosa, p_nota: mo.value.trim() || null });
      if (r.error) { avviso("Non registrato: " + r.error.message); b.disabled = false; return; }
      avviso(cosa === "cassa" ? "Scritto in Prima nota cassa (numero " + r.data + "): pagata in contanti." : cosa === "divisione" ? "Parte in cassa scritta (numero " + r.data + "). Il resto resta in attesa della banca." : "Decisione registrata.", true); ricarica();
    };
    const pc = el("input", { type: "text", inputmode: "decimal", placeholder: "Parte pagata in cassa", "aria-label": "Parte pagata in cassa", style: "max-width:200px" });
    d.append(el("p", { class: "muted", style: "margin:.4rem 0 .2rem" }, "Pagata in contanti? La riga va in Prima nota cassa alla data che scrivi."),
      el("div", { class: "row" }, dt, im, mo, pulsanteGC("Pagata in cassa", (b) => fai(b, "cassa"))),
      el("div", { class: "row" }, pc, pulsanteGC("Dividi: parte in cassa, resto in banca", (b) => fai(b, "divisione"), "small sec"), el("span", { class: "muted" }, "Usa la data e il motivo di sopra; il resto resta in attesa della banca.")),
      el("div", { class: "row" }, pulsanteGC("Attendi la banca", (b) => fai(b, "attesa_banca"), "small sec"), pulsanteGC("Da decidere", (b) => fai(b, "da_decidere"), "small sec"), pulsanteGC("Segnala dubbio", (b) => fai(b, "dubbio"), "small sec"), ...(x.decisione ? [pulsanteGC("Togli la decisione", (b) => fai(b, "nessuna"), "small sec")] : [])));
    const boxAss = el("div"); d.append(boxAss); assegniProposti(x, boxAss, ricarica);
  }
  // Associa assegno dai Provvisori (0599): assegni dello stesso fornitore o dello stesso importo; l'assegno non è una prova, lo è l'addebito in banca
  async function assegniProposti(x, box, ricarica) {
    if (x.assegni_associati) box.append(el("p", {}, etichettaGC("Assegno associato: " + x.assegni_associati, "info"), " Attende l'addebito in banca: la prova è la banca."));
    const r = await db.from("fatture_assegni_proposti").select("*").eq("fattura_id", x.fattura_id).order("data_emissione", { ascending: false, nullsFirst: false }).limit(20);
    if (r.error || !(r.data || []).length) return;
    box.append(el("p", { class: "muted", style: "margin:.4rem 0 .2rem" }, "Assegni che potrebbero averla pagata. Controlla il beneficiario: lo stesso importo da solo non basta."),
      tabellaGC([
        { t: "Assegno", forte: true, v: (a) => a.assegno_numero }, { t: "Emesso", v: (a) => (a.data_emissione ? data(a.data_emissione) : "–") }, { t: "Beneficiario", v: (a) => a.beneficiario || "non scritto" },
        { t: "Importo", n: true, v: (a) => euro(a.importo) }, { t: "Libero", n: true, v: (a) => euro(a.libero) }, { t: "Perché", v: (a) => etichettaGC(a.perche, a.perche === "stesso importo" ? "giallo" : "fatto") },
        { t: "Foto", v: (a) => (a.foto_presente ? "sì" : "no") },
        { t: "", az: true, v: (a) => pulsanteGC("Associa " + euro(a.quota_proposta), async (b) => {
          if (!confirm("Associare l'assegno " + a.assegno_numero + " a questa fattura per " + euro(a.quota_proposta) + "? Non crea nessun movimento: la fattura resta in attesa della banca.")) return;
          b.disabled = true; const q = await db.rpc("assegno_associa_fattura", { p_id: a.assegno_id, p_fattura: x.fattura_id, p_quota: a.quota_proposta });
          if (q.error) { avviso("Non associato: " + q.error.message); b.disabled = false; return; }
          avviso("Assegno " + a.assegno_numero + " associato. La fattura resta in attesa dell'addebito in banca.", true); ricarica();
        }, "small sec") },
      ], r.data));
  }
  function schedaModificaPN(x, d, storico, ricarica) {
    d.replaceChildren(el("p", { class: "muted" }, "Per cambiare data o importo serve il motivo: la riga resta e il cambio va nello storico."));
    const dt = el("input", { type: "text", inputmode: "numeric", "aria-label": "Data" }); dt.value = data(x.data);
    const im = el("input", { type: "text", inputmode: "decimal", "aria-label": "Importo" }); im.value = String(Math.abs(Number(x.importo))).replace(".", ",");
    const mo = el("input", { type: "text", placeholder: "Motivo della modifica o dell'annullo", "aria-label": "Motivo", style: "flex:2 1 260px" });
    const salva = pulsanteGC("Salva la modifica", async (b) => {
      const iso = dataIso(dt.value.trim()); if (!iso) { avviso("Data non valida: scrivila come gg/mm/aaaa."); return; }
      const imp = numIt(im.value); if (!(imp > 0)) { avviso("Importo non valido."); return; }
      b.disabled = true; const r = await db.rpc("prima_nota_modifica", { p_id: x.id, p_data: iso, p_importo: imp, p_motivo: mo.value.trim() });
      if (r.error) { avviso("Non modificata: " + r.error.message); b.disabled = false; return; }
      avviso(r.data === "modificata" ? "Modificata. Il cambio è nello storico." : "Nessun cambiamento.", r.data === "modificata"); ricarica();
    });
    const annulla = pulsanteGC("Annulla la riga", async (b) => {
      if (!mo.value.trim()) { avviso("Scrivi il motivo dell'annullo."); return; } if (!confirm("Annullare questa riga? Resta nell'elenco come annullata.")) return;
      b.disabled = true; const manuale = x.fonte === "inserimento manuale del titolare";
      const r = manuale ? await db.rpc("prima_nota_annulla_manuale", { p_id: x.id, p_motivo: mo.value.trim() }) : await db.rpc("provvisorio_annulla_conferma", { p_id: x.id, p_motivo: mo.value.trim() });
      if (r.error) { avviso("Non annullata: " + r.error.message); b.disabled = false; return; }
      avviso(r.data === "annullata" ? "Riga annullata." : "Questa riga non si può annullare da qui.", r.data === "annullata"); ricarica();
    }, "small sec");
    d.append(el("div", { class: "row" }, dt, im, mo, salva, annulla));
    if (storico.length) d.append(el("p", { class: "muted", style: "margin:.4rem 0 0" }, "Storico: " + storico.map((s) => s.campo + " " + s.vecchio + " → " + s.nuovo + " (" + s.motivo + ", " + (s.utente || "") + ", " + data(String(s.creato_il).slice(0, 10)) + ")").join(" · ")));
  }
  async function disegnaPrimaNota() {
    const reg = $("pn-registro").value, vista = LIBRI_PN[reg], sel = $("pn-mese"), corrente = sel.value, mia = ++pnSequenza;
    $("pn-nota").textContent = NOTA_REGISTRO[reg];
    const prov = reg === "provvisori", circuito = { pos_numia: "NUMIA", pos_sumup: "SUMUP" }[reg]; $("pn-n").closest(".tot").hidden = prov || !!circuito; sel.hidden = prov;
    scartiPrimaNota();
    if (prov) { pnRegPrec = reg; await disegnaProvvisori(); return; }
    if (circuito) {
      const box = $("lista-pn");
      box.textContent = "Carico il registro POS…";
      $("pn-nota").textContent = circuito === "NUMIA" ? "Importi documentati dagli estratti bancari per data di vendita in causale. Le righe contano gli accrediti per circuito, anche American Express. Le commissioni mensili hanno registrazione distinta." : "Vendite e rimborsi POS dalle API SumUp per data italiana. Gli accrediti si verificano nel conto SumUp. I giroconti verso Banco BPM compaiono in banca alla data dell’estratto.";
      const r = await tutteLePagine(() => db.from("pos_registri_giorni").select("*").eq("circuito", circuito).order("data", { ascending: false }));
      if (mia !== pnSequenza) return;
      if (r.error) { box.textContent = "Lettura non riuscita: " + r.error.message; return; }
      const mesi = [...new Set(r.data.map((x) => x.data.slice(0, 7)))];
      sel.replaceChildren(el("option", { value: "" }, "Tutti i mesi"), ...mesi.map((m) => el("option", { value: m }, nomeMese(m))));
      sel.value = reg === pnRegPrec && (corrente === "" || mesi.includes(corrente)) ? corrente : (mesi[0] || "");
      pnRegPrec = reg;
      const giorni = r.data.filter((x) => x.data.startsWith(sel.value));
      box.replaceChildren(tabellaGC([
        { t: "Giorno vendita", v: (x) => data(x.data) },
        { t: circuito === "NUMIA" ? "Importi positivi da estratto" : "Vendite POS lorde", n: true, v: (x) => euro(x.lordo) },
        { t: circuito === "NUMIA" ? "Rettifiche" : "Rimborsi", n: true, v: (x) => euro(x.rettifiche) },
        { t: "Importo del giorno", n: true, v: (x) => euro(x.importo) },
        { t: "Righe fonte", n: true, v: (x) => x.righe },
      ], giorni));
      return;
    }
    if (vista) {
      const mesi = mesiLibro(reg); sel.replaceChildren(el("option", { value: "" }, "Ultime operazioni"));
      mesi.forEach((m) => sel.append(el("option", { value: m }, m.slice(5) + "/" + m.slice(0, 4))));
      sel.value = reg !== pnRegPrec ? mesi[0] : (corrente === "" || mesi.includes(corrente) ? corrente : mesi[0]); pnRegPrec = reg;
      let q = db.from(vista).select("*"); const mese = sel.value;
      if (mese) { const a = Number(mese.slice(0, 4)), m = Number(mese.slice(5, 7)); const fine = (m === 12 ? (a + 1) + "-01" : a + "-" + String(m + 1).padStart(2, "0")) + "-01"; q = q.gte("data", mese + "-01").lt("data", fine); }
      const r = await q.order("seq", { ascending: false }).limit(mese ? 2000 : 300);
      if (mia !== pnSequenza) return;
      if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
      disegnaLibro(reg, r.data || []); return;
    }
    pnRegPrec = reg;
    const dellReg = primaNota.filter((x) => x.registro === reg);
    const mesi = [...new Set(dellReg.map((x) => (x.data || "").slice(0, 7)))].sort().reverse();
    sel.replaceChildren(el("option", { value: "" }, "Tutti i mesi"));
    mesi.forEach((m) => sel.append(el("option", { value: m }, m === "" ? "Senza data" : m.slice(5) + "/" + m.slice(0, 4))));
    sel.value = mesi.includes(corrente) ? corrente : "";
    const righe = dellReg.filter((x) => sel.value === "" || (x.data || "").slice(0, 7) === sel.value);
    const usc = righe.filter((x) => Number(x.importo) < 0).reduce((s, x) => s - Number(x.importo), 0);
    const ent = righe.filter((x) => Number(x.importo) > 0).reduce((s, x) => s + Number(x.importo), 0);
    $("pn-n").textContent = righe.length; $("pn-usc").textContent = euro(usc); $("pn-ent").textContent = euro(ent);
    $("pn-ver-l").textContent = "Da verificare"; $("pn-ver").textContent = righe.filter((x) => x.esito === "da_verificare").length;
    const l = $("lista-pn"); l.replaceChildren();
    if (righe.length) l.append(tabellaGC([
      { t: "Data", forte: true, v: (x) => x.data ? data(x.data) : "Senza data" },
      { t: "Fornitore", v: (x) => x.fattura?.soggetto?.denominazione || "–" },
      { t: "Fattura", v: (x) => "Fattura " + (x.fattura?.numero || "–") + (x.metodo ? " · " + x.metodo : "") },
      { t: "Importo", n: true, v: (x) => el("b", { class: Number(x.importo) < 0 ? "neg" : "" }, euro(x.importo)) },
    ], righe, { classe: (x) => (x.esito === "da_verificare" ? "giallo" : ""), dettaglio: (x, d) => { const [testo] = ESITO_PN[x.esito] || [x.esito]; d.replaceChildren(el("p", {}, testo + (x.riferimento ? " · rif. " + x.riferimento : "") + (x.nota ? " · " + x.nota : ""))); } }));
    else l.append(el("p", { class: "muted" }, "Nessuna riga in questo registro."));
  }
  // Assegno incassato in Prima nota banca (0590): il numero in evidenza si clicca e si legge il fornitore; se manca si completa da qui (beneficiario, causale, foto).
  const pnMarca = (t) => el("mark", { style: "background:#ffe08a;font-weight:700;padding:0 4px;border-radius:3px" }, t);
  function schedaAssegnoRapida(x) {
    const sopra = el("div", { style: "position:fixed;inset:0;z-index:60;background:rgba(0,0,0,.4);display:flex;align-items:flex-start;justify-content:center;overflow:auto;padding:16px" });
    const card = el("div", { class: "card", style: "background:#fff;max-width:480px;width:100%;margin-top:8vh" }); sopra.append(card);
    const chiudi = () => sopra.remove();
    const noto = x.fornitore || x.assegno_beneficiario;
    card.append(el("h3", { style: "margin:.1rem 0" }, "Assegno n. ", pnMarca(x.assegno_numero)),
      el("p", {}, "Addebitato il " + data(x.data) + " · ", el("b", {}, euro(x.uscita))),
      el("p", {}, "Fornitore: ", noto ? el("b", {}, noto) : etichettaGC("non registrato", "giallo")),
      el("p", {}, "Fatture: " + (x.fatture || x.assegno_fatture || "nessuna collegata")),
      el("p", { class: "muted" }, "Stato: " + (x.assegno_stato || "–") + ". La banca è l'unica prova dell'addebito; foto e beneficiario li hai tu."));
    const az = el("div", { class: "row" });
    if (x.assegno_foto) az.append(pulsanteGC("Vedi la foto", () => asApriFoto(x.assegno_foto), "small sec"));
    az.append(pulsanteGC("Apri nel registro", () => { chiudi(); asFiltro.numero = x.assegno_numero; ricorda("scheda_s3", "registro-assegni"); sezione("s3"); }, "small sec"), pulsanteGC("Chiudi", chiudi, "small sec"));
    card.append(az);
    if (!noto || !x.assegno_foto) {
      card.append(el("h4", { style: "margin:.6rem 0 .2rem" }, noto ? "Aggiungi la foto" : "Scrivi di chi è"));
      const ben = el("input", { type: "text", placeholder: "Fornitore o beneficiario", "aria-label": "Beneficiario", style: "width:100%" }); if (noto) ben.value = noto;
      const cau = el("input", { type: "text", placeholder: "Causale (per esempio il numero della fattura)", "aria-label": "Causale", style: "width:100%;margin-top:4px" });
      const fo = el("input", { type: "file", accept: "image/*", capture: "environment", "aria-label": "Foto dell'assegno", style: "margin-top:4px" });
      card.append(ben, cau, fo, el("div", { class: "row", style: "margin-top:6px" }, pulsanteGC("Salva", async (b) => {
        if (!ben.value.trim()) { avviso("Scrivi il fornitore o il beneficiario."); return; } b.disabled = true;
        try {
          const c = await db.rpc("assegno_compila", { p_numero: x.assegno_numero, p_beneficiario: ben.value.trim(), p_importo: Number(x.uscita), p_causale: cau.value.trim() || null }); if (c.error) throw c.error;
          if (fo.files[0] && x.assegno_id) { const pc = await asCaricaFoto(fo.files[0], "assegni/" + x.assegno_id); const f = await db.rpc("assegno_foto", { p_id: x.assegno_id, p_lato: "fronte", p_percorso: pc }); if (f.error) throw f.error; }
          const e = await db.rpc("assegno_emetti", { p_id: x.assegno_id, p_data_compilazione: oggiRoma(), p_data_emissione: null, p_importo: Number(x.uscita), p_beneficiario: ben.value.trim(), p_causale: cau.value.trim() || null, p_soggetto: null, p_nota: null }); if (e.error) throw e.error;
          avviso(String(c.data || "Salvato."), true); chiudi(); disegnaPrimaNota();
        } catch (err) { avviso("Non salvato: " + ((err && err.message) || err)); b.disabled = false; }
      }, "small")));
    }
    sopra.addEventListener("click", (e) => { if (e.target === sopra) chiudi(); }); document.body.append(sopra);
  }
  function disegnaLibro(reg, righe) {
    const ent = righe.reduce((s, x) => s + Number(x.entrata), 0), usc = righe.reduce((s, x) => s + Number(x.uscita), 0);
    $("pn-n").textContent = righe.length; $("pn-ent").textContent = euro(ent); $("pn-usc").textContent = euro(usc);
    $("pn-ver-l").textContent = "Saldo a fine periodo"; $("pn-ver").textContent = righe.length ? euro(righe[0].saldo) : "–";
    const descr = reg === "cassa" ? (x) => x.fornitore || (x.tipo === "corrispettivi" ? "Corrispettivi" : "Banca")
      : reg === "banca" ? (x) => x.fornitore || x.assegno_beneficiario || x.descrizione : (x) => x.descrizione;
    const dettBanca = (x) => { const t = x.fatture ? "Fattura " + x.fatture : (x.fornitore ? x.descrizione : "");
      if (!x.assegno_numero) return t; const b = el("button", { type: "button", class: "btn small sec", title: "Di chi è questo assegno?" }, "Assegno ", pnMarca(x.assegno_numero)); b.addEventListener("click", (e) => { e.stopPropagation(); schedaAssegnoRapida(x); });
      return el("span", { style: "display:flex;gap:6px;align-items:center;flex-wrap:wrap" }, b, t ? el("span", {}, t) : ""); };
    const dett = reg === "cassa" ? (x) => x.dettaglio : reg === "banca" ? dettBanca : (x) => x.dettaglio || "";
    const l = $("lista-pn"); l.replaceChildren();
    if (!righe.length) { l.append(el("p", { class: "muted" }, "Nessuna operazione in questo periodo.")); return; }
    l.append(tabellaGC([
      { t: "Data", forte: true, v: (x) => data(x.data) },
      { t: reg === "banca" ? "Fornitore / movimento" : "Fornitore", v: descr },
      { t: "Dettaglio", v: dett },
      { t: "Entrate", n: true, v: (x) => (Number(x.entrata) ? el("b", { class: "pos" }, euro(x.entrata)) : "–") },
      { t: "Uscite", n: true, v: (x) => (Number(x.uscita) ? el("b", { class: "neg" }, euro(x.uscita)) : "–") },
      { t: "Saldo", n: true, v: (x) => euro(x.saldo) },
    ], righe, {
      gruppo: (x) => x.data,
      titoloGruppo: (g, items) => { const net = items.reduce((s, y) => s + Number(y.entrata) - Number(y.uscita), 0); return data(g) + " · " + items.length + (items.length === 1 ? " operazione" : " operazioni") + " · " + segnoEuro(net); },
      classe: (x) => (x.esito === "da_verificare" ? "giallo" : ""),
      dettaglio: (x, d) => d.replaceChildren(el("p", {}, x.nota || x.descrizione || "Nessun altro dettaglio.")),
    }));
  }
  $("pn-registro").addEventListener("change", () => { $("pn-mese").value = ""; pnRegPrec = null; disegnaPrimaNota(); });
  $("pn-mese").addEventListener("change", disegnaPrimaNota);

  // ── B&B · strutture, borsellino, ricariche e rimborsi ──
  async function chiamaFunzione(nome, corpo) {
    const { data: ses } = await db.auth.getSession();
    if (!ses.session) throw new Error("sessione scaduta: riaccedete");
    const r = await fetch(URL_DB + "/functions/v1/" + nome, { method: "POST",
      headers: { Authorization: "Bearer " + ses.session.access_token, "Content-Type": "application/json" }, body: JSON.stringify(corpo) });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) throw new Error(j.motivo || j.errore || ("errore " + r.status));
    return j;
  }
  const STATO_RICARICA = { catturata: ["Accreditata", ""], in_attesa: ["In attesa", "giallo"], preparata: ["Preparata", "giallo"], annullata: ["Annullata", ""],
    da_verificare: ["Da verificare", "rosso"], rimborsata: ["Rimborsata", ""] };
  let bbStrutture = [], bbRicariche = [], bbRimborsi = [], bbDaAssegnare = [], bbExtra = {};
  async function caricaBbStrutture() {
    avviso("");
    const [st, ri, rb, da, ex] = await Promise.all([
      db.from("bb_borsellino").select("*").order("nome"),
      db.from("bb_ricariche").select("id,struttura_id,importo,metodo,stato,creato_il,nota").order("creato_il", { ascending: false }).limit(500),
      db.from("bb_rimborsi").select("ricarica_id,importo,stato,motivo,creato_il").order("creato_il", { ascending: false }).limit(500),
      db.from("sumup_ricariche_da_assegnare").select("*").order("data", { ascending: false }).limit(200),
      db.from("bb_strutture").select("id,codice_destinatario,pec,note"),
    ]);
    const errore = st.error || ri.error || rb.error || da.error || ex.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    bbStrutture = st.data || []; bbRicariche = ri.data || []; bbRimborsi = rb.data || []; bbDaAssegnare = da.data || [];
    bbExtra = {}; (ex.data || []).forEach((x) => { bbExtra[x.id] = x; });
    disegnaBbStrutture();
  }
  function disegnaBbStrutture() {
    $("bs-n").textContent = bbStrutture.length;
    $("bs-tot").textContent = euro(bbStrutture.reduce((s, x) => s + Number(x.saldo || 0), 0));
    $("bs-da").textContent = bbDaAssegnare.length;
    const l = $("lista-bs"); l.replaceChildren();
    bbStrutture.forEach((st) => {
      const box = el("div", { class: "inv", style: "grid-template-columns:1fr auto" });
      const nome = el("input", { type: "text", value: st.nome, "aria-label": "Nome della struttura" });
      const salva = el("button", { class: "btn small", type: "button" }, "Salva nome");
      salva.addEventListener("click", async () => {
        const { error } = await db.rpc("bb_struttura_rinomina", { p_id: st.struttura_id, p_nome: nome.value });
        if (error) { avviso("Nome non salvato: " + error.message); return; }
        await caricaBbStrutture();
      });
      box.append(nome, salva, el("span", { class: "m", style: "grid-column:1/-1" }, "Credito: " + euro(st.saldo)));
      const pinBox = el("div", { class: "m", style: "grid-column:1/-1" });
      pinBox.append(el("span", {}, st.pin_impostato_il ? "PIN scelto dall'albergatore il " + data(String(st.pin_impostato_il).slice(0, 10)) + " · " : "In attesa che l'albergatore scelga il PIN · "));
      const invia = el("button", { class: "btn small", type: "button" }, st.pin_impostato_il ? "Nuovo invito (PIN dimenticato)" : "Prepara l'invito");
      invia.addEventListener("click", async () => {
        if (st.pin_impostato_il && !confirm("Preparare un nuovo invito per «" + nome.value + "»? Serve se ha dimenticato il PIN: quando lo usa, sceglie un PIN nuovo e il vecchio smette di funzionare.")) return;
        await preparaInvito(st);
      });
      pinBox.append(invia);
      box.append(pinBox);
      box.append(editorAnagrafica(st));
      const mie = bbRicariche.filter((r) => r.struttura_id === st.struttura_id);
      if (mie.length) {
        const d = el("details", { style: "grid-column:1/-1" });
        d.append(el("summary", {}, "Ricariche (" + mie.length + ")"));
        mie.forEach((r) => {
          const rimborsato = bbRimborsi.filter((x) => x.ricarica_id === r.id && x.stato === "eseguito").reduce((s, x) => s + Number(x.importo), 0);
          const [testo, colore] = STATO_RICARICA[r.stato] || [r.stato, ""];
          const riga = el("div", { class: "inv" });
          const t = el("span", { class: "f" }, data(r.creato_il.slice(0, 10)) + " · " + r.metodo);
          t.append(el("span", { class: "tag " + colore }, testo));
          riga.append(t, el("span", { class: "a" }, euro(r.importo)));
          if (rimborsato > 0) riga.append(el("span", { class: "m", style: "grid-column:1/-1" }, "Rimborsati " + euro(rimborsato)));
          if (r.nota) riga.append(el("span", { class: "m", style: "grid-column:1/-1" }, r.nota));
          if (r.stato === "catturata") {
            const importo = el("input", { type: "text", inputmode: "decimal", placeholder: "Importo da rimborsare", "aria-label": "Importo da rimborsare" });
            const motivo = el("input", { type: "text", placeholder: "Motivo (obbligatorio)", "aria-label": "Motivo del rimborso" });
            const vai = el("button", { class: "btn small", type: "button", style: "grid-column:1/-1" }, "Rimborsa");
            vai.addEventListener("click", async () => {
              const v = Number(importo.value.trim().replace(",", "."));
              if (!Number.isFinite(v) || v <= 0) { avviso("Importo del rimborso non valido."); return; }
              if (!motivo.value.trim()) { avviso("Scrivi il motivo del rimborso."); return; }
              if (!confirm("Rimborsare " + euro(v) + " con il metodo della ricarica (" + r.metodo + ")?")) return;
              vai.disabled = true;
              try {
                const e = await chiamaFunzione("bb-rimborso", { ricarica_id: r.id, importo: v, motivo: motivo.value.trim() });
                avviso(e.esito === "eseguito" ? "Rimborso eseguito." : "Rimborso non eseguito: " + (e.motivo || e.esito));
              } catch (err) { avviso("Rimborso non eseguito: " + err.message); }
              await caricaBbStrutture();
            });
            riga.append(importo, motivo, vai);
          }
          d.append(riga);
        });
        box.append(d);
      }
      l.append(box);
    });
    if (!bbStrutture.length) l.append(el("p", { class: "muted" }, "Nessuna struttura."));
    const a = $("lista-bs-da"); a.replaceChildren();
    bbDaAssegnare.forEach((p) => {
      const r = el("div", { class: "inv" });
      r.append(el("span", { class: "f" }, data(String(p.data).slice(0, 10)) + " · " + p.codice), el("span", { class: "a" }, euro(p.importo)));
      const sel = el("select", { "aria-label": "Struttura" }, el("option", { value: "" }, "Scegli la struttura"));
      bbStrutture.forEach((x) => sel.append(el("option", { value: x.struttura_id }, x.nome)));
      const vai = el("button", { class: "btn small", type: "button" }, "Assegna");
      vai.addEventListener("click", async () => {
        if (!sel.value) { avviso("Scegli la struttura."); return; }
        vai.disabled = true;
        try { await chiamaFunzione("bb-ricarica-sumup", { azione: "assegna", struttura_id: sel.value, codice: p.codice }); }
        catch (err) { avviso("Non assegnato: " + err.message); }
        await caricaBbStrutture();
      });
      r.append(sel, vai); a.append(r);
    });
    if (!bbDaAssegnare.length) a.append(el("p", { class: "muted" }, "Nessun pagamento da assegnare."));
  }
  function numeroWhatsapp(t) {
    let n = String(t || "").replace(/[^0-9]/g, "");
    if (n.startsWith("00")) n = n.slice(2);
    if (n.length === 10 && n.startsWith("3")) n = "39" + n;
    return n;
  }
  async function preparaInvito(st, idBox) {
    const { data: token, error } = await db.rpc("bb_struttura_invito", { p_id: st.struttura_id });
    if (error) { avviso("Invito non creato: " + error.message); return; }
    const link = location.origin + "/albergatore.html?s=" + st.struttura_id + "&i=" + token;
    const testo = "Buongiorno" + (st.referente ? " " + st.referente : "") + ", ecco il link per accedere alla vostra area colazioni (" + st.nome + "): " + link +
      "\nAprilo, scegli il tuo PIN di 6 cifre e aggiungi l'app alla schermata Home del telefono o del computer. Il link vale 7 giorni e si usa una sola volta.";
    const box = $(idBox || "bs-invito"); box.hidden = false; box.replaceChildren();
    box.append(el("b", { style: "grid-column:1/-1" }, "Invito per «" + st.nome + "»"));
    const campo = el("input", { type: "text", value: link, readonly: "", "aria-label": "Link di invito", style: "grid-column:1/-1" });
    const copia = el("button", { class: "btn small", type: "button" }, "Copia il link");
    copia.addEventListener("click", async () => { try { await navigator.clipboard.writeText(link); copia.textContent = "Copiato"; } catch { campo.select(); } });
    const wa = el("a", { class: "btn small", href: "https://wa.me/" + numeroWhatsapp(st.telefono) + "?text=" + encodeURIComponent(testo), target: "_blank", rel: "noopener" }, "Invia con WhatsApp");
    const mail = el("a", { class: "btn small", href: "mailto:" + (st.email || "") + "?subject=" + encodeURIComponent("Accesso area colazioni") + "&body=" + encodeURIComponent(testo) }, "Invia per email");
    box.append(campo, copia, wa, mail, el("span", { class: "m", style: "grid-column:1/-1" }, "Il link si vede solo adesso: se lo perdi, ne prepari un altro. " + (st.telefono ? "" : "Manca il telefono: WhatsApp si apre senza destinatario.")));
    box.scrollIntoView({ block: "nearest" });
  }
  $("bs-aggiungi").addEventListener("click", async () => {
    const nome = $("bs-nuovo").value.trim();
    if (!nome) { avviso("Scrivi il nome della struttura."); return; }
    const campi = { p_nome: nome, p_referente: $("bs-referente").value, p_email: $("bs-email").value, p_telefono: $("bs-telefono").value, p_partita_iva: $("bs-piva").value, p_indirizzo: $("bs-indirizzo").value, p_note: "" };
    const { data: id, error } = await db.rpc("bb_struttura_crea_anagrafica", campi);
    if (error) { avviso("Non creata: " + error.message); return; }
    ["bs-nuovo", "bs-referente", "bs-email", "bs-telefono", "bs-piva", "bs-indirizzo"].forEach((x) => { $(x).value = ""; });
    await caricaBbStrutture();
    const st = bbStrutture.find((x) => x.struttura_id === id);
    if (st) await preparaInvito(st);
  });

  // ── B&B · offerte colazione collegate al Menu ──
  async function caricaBbOfferte() {
    avviso("");
    const [im, pr, of] = await Promise.all([
      db.from("impostazioni_leggibili").select("valore").eq("chiave", "bb_offerte").maybeSingle(),
      tutteLePagine(() => db.from("menu_prodotti_elenco").select("id,nome,prezzo_banco,bb,categoria").order("nome").order("id")),
      tutteLePagine(() => db.from("bb_offerte_prodotti").select("offerta,prodotto_id,ruolo,attivo").order("offerta").order("prodotto_id")),
    ]);
    const errore = im.error || pr.error || of.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    const importi = String((im.data && im.data.valore) || "4,5,6,7,12").split(",").map(Number).filter(Boolean);
    const prodotti = pr.data || [], assegn = of.data || [];
    const l = $("lista-bo"); l.replaceChildren();
    const usabili = prodotti.filter((x) => x.bb && x.prezzo_banco !== null);
    importi.forEach((imp) => {
      const mie = assegn.filter((a) => Number(a.offerta) === imp && a.attivo);
      const princ = mie.filter((a) => a.ruolo === "principale").map((a) => prodotti.find((x) => x.id === a.prodotto_id)).filter(Boolean);
      const bev = mie.filter((a) => a.ruolo === "bevanda").map((a) => prodotti.find((x) => x.id === a.prodotto_id)).filter(Boolean);
      let valide = 0, fuori = 0;
      princ.forEach((a) => bev.forEach((b) => { if (Number(a.prezzo_banco) + Number(b.prezzo_banco) <= imp + 1e-9) valide++; else fuori++; }));
      const d = el("details", { class: "inv", style: "display:block" });
      d.append(el("summary", {}, "Menu da " + euro(imp) + " · " + princ.length + " prodotti, " + bev.length + " bevande · " + valide + " combinazioni valide" + (fuori ? " (" + fuori + " oltre l'importo, non proposte)" : "")));
      if (!usabili.length) d.append(el("p", { class: "muted" }, "Nessun prodotto disponibile: nella scheda Menu › Prodotti segna i prodotti «per i B&B» e decidi il prezzo banco."));
      usabili.forEach((x) => {
        const att = assegn.find((a) => Number(a.offerta) === imp && a.prodotto_id === x.id);
        const r = el("div", { class: "inv", style: "grid-template-columns:1fr auto" });
        r.append(el("span", { class: "f" }, x.nome + " · " + euro(x.prezzo_banco)));
        const sel = el("select", { "aria-label": "Ruolo di " + x.nome },
          el("option", { value: "" }, "Non in questo menu"), el("option", { value: "principale" }, "Prodotto"), el("option", { value: "bevanda" }, "Bevanda"));
        sel.value = att && att.attivo ? att.ruolo : "";
        sel.addEventListener("change", async () => {
          const ruolo = sel.value || (att ? att.ruolo : "principale");
          const { error } = await db.rpc("bb_offerta_imposta", { p_offerta: imp, p_prodotto: x.id, p_ruolo: ruolo, p_attivo: !!sel.value });
          if (error) { avviso("Non salvato: " + error.message); return; }
          await caricaBbOfferte();
        });
        r.append(sel); d.append(r);
      });
      const senzaPrezzo = prodotti.filter((x) => x.bb && x.prezzo_banco === null).length;
      if (senzaPrezzo) { const lp = el("button", { type: "button", class: "btn small" }, "Imposta i prezzi"); lp.addEventListener("click", () => apriPrezzi("")); d.append(el("p", { class: "muted" }, senzaPrezzo + " prodotti per i B&B non compaiono perché senza prezzo banco: un prezzo non deciso non si inventa. "), lp); }
      l.append(d);
    });
  }

  // ── B&B · ricariche e rimborsi da seguire ──
  async function caricaBbRicariche() {
    avviso("");
    const [ri, rb] = await Promise.all([
      db.from("bb_ricariche").select("id,importo,metodo,stato,nota,creato_il,struttura:bb_strutture(nome)").in("stato", ["in_attesa", "da_verificare"]).order("creato_il", { ascending: false }).limit(300),
      db.from("bb_rimborsi").select("id,importo,metodo,stato,nota,motivo,creato_il,struttura:bb_strutture(nome)").in("stato", ["richiesto", "fallito"]).order("creato_il", { ascending: false }).limit(300),
    ]);
    if (ri.error || rb.error) { avviso("Lettura non riuscita: " + (ri.error || rb.error).message); return; }
    const r = ri.data || [], b = rb.data || [];
    $("br-ver").textContent = r.filter((x) => x.stato === "da_verificare").length; $("br-att").textContent = r.filter((x) => x.stato === "in_attesa").length; $("br-rim").textContent = b.length;
    const l = $("lista-br"); l.replaceChildren();
    const voci = [...r.map((x) => ({ tipo: "ricarica", x })), ...b.map((x) => ({ tipo: "rimborso", x }))];
    if (voci.length) l.append(tabellaGC([
      { t: "Struttura", forte: true, v: ({ x }) => (x.struttura && x.struttura.nome) || "–" },
      { t: "Che cosa", v: ({ tipo, x }) => tipo === "ricarica" ? "Ricarica · " + x.metodo : "Rimborso" },
      { t: "Stato", v: ({ tipo, x }) => tipo === "ricarica" ? (x.stato === "da_verificare" ? etichettaGC("Da verificare", "giallo") : etichettaGC("In attesa", "info")) : etichettaGC(x.stato, "rosso") },
      { t: "Data e nota", v: ({ tipo, x }) => tipo === "ricarica" ? data(x.creato_il.slice(0, 10)) + (x.nota ? " · " + x.nota : "") : x.motivo + (x.nota ? " · " + x.nota : "") },
      { t: "Importo", n: true, v: ({ x }) => el("b", {}, euro(x.importo)) },
    ], voci, { classe: ({ tipo, x }) => tipo === "rimborso" ? "rosso" : x.stato === "da_verificare" ? "giallo" : "" }));
    if (!r.length && !b.length) l.append(el("p", { class: "muted" }, "Niente da seguire."));
  }

  // ── B&B · anagrafica e fatturazione di una struttura ──
  function editorAnagrafica(st) {
    const ex = bbExtra[st.struttura_id] || {};
    const d = el("details", { style: "grid-column:1/-1" });
    d.append(el("summary", {}, "Dati e fatturazione"));
    const campi = [
      ["referente", "Referente", st.referente, "text", null],
      ["telefono", "Telefono (WhatsApp)", st.telefono, "tel", null],
      ["email", "Email", st.email, "email", null],
      ["partita_iva", "Partita IVA", st.partita_iva, "text", "numeric"],
      ["codice_destinatario", "Codice destinatario (7 caratteri)", ex.codice_destinatario, "text", null],
      ["pec", "PEC", ex.pec, "email", null],
      ["indirizzo", "Indirizzo", st.indirizzo, "text", null],
      ["note", "Note", ex.note, "text", null],
    ];
    const f = {};
    const g = el("div", { class: "inv", style: "grid-template-columns:1fr 1fr" });
    campi.forEach(([k, etichetta, v, tipo, modo]) => {
      const a = { type: tipo, placeholder: etichetta, "aria-label": etichetta, value: v || "" };
      if (modo) a.inputmode = modo;
      if (k === "indirizzo" || k === "note") a.style = "grid-column:1/-1";
      f[k] = el("input", a); g.append(f[k]);
    });
    const salva = el("button", { class: "btn small", type: "button", style: "grid-column:1/-1" }, "Salva i dati");
    salva.addEventListener("click", async () => {
      salva.disabled = true;
      const a = await db.rpc("bb_struttura_aggiorna_anagrafica", { p_id: st.struttura_id, p_referente: f.referente.value, p_email: f.email.value, p_telefono: f.telefono.value,
        p_partita_iva: f.partita_iva.value, p_indirizzo: f.indirizzo.value, p_note: f.note.value });
      if (a.error) { avviso("Dati non salvati: " + a.error.message); salva.disabled = false; return; }
      const b = await db.rpc("bb_struttura_fiscali", { p_id: st.struttura_id, p_codice_destinatario: f.codice_destinatario.value, p_pec: f.pec.value });
      if (b.error) { avviso("Dati non salvati: " + b.error.message); salva.disabled = false; return; }
      avviso("Dati salvati.", true);
      await caricaBbStrutture();
    });
    g.append(salva);
    d.append(g, el("p", { class: "muted" }, "Codice destinatario e PEC servono per la fattura della struttura. La regola su fattura o scontrino delle ricariche è in attesa della commercialista."));
    return d;
  }

  const bbOraIt = (iso) => iso ? new Date(iso).toLocaleString("it-IT", { timeZone: "Europe/Rome", day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }) : "";
  const bbOggi = () => new Date().toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
  const bbNaturale = (a, b) => String(a).localeCompare(String(b), "it", { numeric: true });
  const bbCopia = async (testo, bottone) => { try { await navigator.clipboard.writeText(testo); if (bottone) bottone.textContent = "Copiato"; } catch { window.prompt("Copia il testo", testo); } };

  // ── B&B · camere ──
  async function caricaBbCamere() {
    avviso("");
    const [st, ca] = await Promise.all([db.from("bb_strutture").select("id,nome").order("nome"), db.from("bb_camere").select("id,struttura_id,nome,ospiti,attiva,nota").order("nome")]);
    if (st.error || ca.error) { avviso("Lettura non riuscita: " + (st.error || ca.error).message); return; }
    const sel = $("bc-struttura"), prima = sel.value; sel.replaceChildren();
    (st.data || []).forEach((s) => sel.append(el("option", { value: s.id }, s.nome)));
    if (prima) sel.value = prima;
    const l = $("lista-bc"); l.replaceChildren();
    (st.data || []).forEach((s) => {
      const mie = (ca.data || []).filter((c) => c.struttura_id === s.id).sort((a, b) => bbNaturale(a.nome, b.nome));
      const box = el("div", { class: "inv", style: "grid-template-columns:1fr" });
      box.append(el("span", { class: "f" }, s.nome + " · " + mie.filter((c) => c.attiva).length + " camere attive"));
      mie.forEach((c) => {
        const r = el("div", { class: "m", style: "display:flex;gap:8px;align-items:center;justify-content:space-between;padding:4px 0" });
        const t = el("span", {}, "Camera " + c.nome + " · " + c.ospiti + " ospiti"); if (!c.attiva) t.append(el("span", { class: "tag" }, "disattivata"));
        const b = el("button", { class: "btn small", type: "button" }, c.attiva ? "Disattiva" : "Riattiva");
        b.addEventListener("click", async () => {
          const { error } = await db.rpc("bb_camera_attiva", { p_id: c.id, p_attiva: !c.attiva });
          if (error) { avviso("Non salvato: " + error.message); return; }
          await caricaBbCamere();
        });
        r.append(t, b); box.append(r);
      });
      if (!mie.length) box.append(el("span", { class: "m" }, "Nessuna camera: l'albergatore scrive la camera a mano."));
      l.append(box);
    });
    if (!(st.data || []).length) l.append(el("p", { class: "muted" }, "Nessuna struttura."));
  }
  $("bc-aggiungi").addEventListener("click", async () => {
    const nome = $("bc-nome").value.trim();
    if (!$("bc-struttura").value) { avviso("Scegli la struttura."); return; }
    if (!nome) { avviso("Scrivi la camera."); return; }
    const ospiti = parseInt($("bc-ospiti").value.trim(), 10) || 2;
    const { error } = await db.rpc("bb_camera_salva", { p_struttura: $("bc-struttura").value, p_nome: nome, p_ospiti: ospiti, p_nota: null });
    if (error) { avviso("Camera non salvata: " + error.message); return; }
    $("bc-nome").value = ""; $("bc-ospiti").value = "";
    await caricaBbCamere();
  });

  // ── B&B · ordini del giorno (asporto da preparare, QR ospite) ──
  async function caricaBbOrdini() {
    avviso("");
    if (!$("bo-giorno").value) $("bo-giorno").value = bbOggi();
    const giorno = $("bo-giorno").value;
    const ms = new Date(giorno + "T12:00:00Z").getTime();
    const da = new Date(ms - 36 * 3600000).toISOString(), a = new Date(ms + 36 * 3600000).toISOString();
    const [as, va, us] = await Promise.all([
      db.from("bb_asporto").select("codice,ora,stato,impegnato,addebitato,nota,struttura:bb_strutture(nome),righe:bb_asporto_righe(nome,quantita,consegnata)").eq("giorno", giorno).order("ora"),
      db.from("bb_voucher").select("codice,camera,scelta,importo,servizio,supplemento,creato_il,struttura:bb_strutture(nome)").eq("stato", "valido").order("creato_il", { ascending: false }).limit(300),
      db.from("bb_voucher").select("codice,usato_il").eq("stato", "usato").gte("usato_il", da).lte("usato_il", a).limit(500),
    ]);
    if (as.error || va.error || us.error) { avviso("Lettura non riuscita: " + (as.error || va.error || us.error).message); return; }
    const ordini = as.data || [], validi = va.data || [];
    const usatiOggi = (us.data || []).filter((x) => new Date(x.usato_il).toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" }) === giorno).length;
    const preparati = ordini.filter((o) => o.stato !== "annullato");
    const prod = new Map(); let pezzi = 0;
    preparati.forEach((o) => lista(o.righe).forEach((r) => { prod.set(r.nome, (prod.get(r.nome) || 0) + r.quantita); pezzi += r.quantita; }));
    $("bo-n").textContent = preparati.length; $("bo-pezzi").textContent = pezzi; $("bo-usati").textContent = usatiOggi; $("bo-validi").textContent = validi.length;
    const lp = $("lista-bo-prod"); lp.replaceChildren();
    [...prod].sort((x, y) => bbNaturale(x[0], y[0])).forEach(([nome, q]) => {
      const c = el("div", { class: "inv" }); c.append(el("span", { class: "f" }, nome), el("span", { class: "a" }, q + " pz")); lp.append(c);
    });
    if (!prod.size) lp.append(el("p", { class: "muted" }, "Niente da preparare per questo giorno."));
    const la = $("lista-bo-asp"); la.replaceChildren();
    const STATI = { ordinato: ["Da ritirare", "giallo"], consegnato: ["Ritirato", "fatto"], annullato: ["Annullato", ""], non_ritirato: ["Non ritirato", "rosso"] };
    ordini.forEach((o) => {
      const [testo, colore] = STATI[o.stato] || [o.stato, ""];
      const c = el("div", { class: "inv" });
      const t = el("span", { class: "f" }, String(o.ora).slice(0, 5) + " · " + ((o.struttura && o.struttura.nome) || "–")); t.append(el("span", { class: "tag " + colore }, testo));
      c.append(t, el("span", { class: "a" }, euro(o.stato === "ordinato" ? o.impegnato : (o.addebitato ?? o.impegnato))));
      c.append(el("span", { class: "m", style: "grid-column:1/-1" }, lista(o.righe).map((r) => (r.consegnata !== null && r.consegnata !== undefined ? r.consegnata + "/" : "") + r.quantita + "× " + r.nome).join(", ") + (o.nota ? " · " + o.nota : "")));
      if (o.stato === "ordinato") {
        const b = el("button", { class: "btn small", type: "button", style: "grid-column:1/-1" }, "Annulla l'ordine");
        b.addEventListener("click", async () => {
          if (!confirm("Annullare l'ordine asporto? L'importo impegnato torna disponibile all'albergo, che riceve un avviso.")) return;
          const { data: e, error } = await db.rpc("bb_tit_asporto_annulla", { p_codice: o.codice });
          if (error) { avviso("Non annullato: " + error.message); return; }
          avviso(e === "annullato" ? "Ordine annullato." : "L'ordine non si può più annullare.", e === "annullato");
          await caricaBbOrdini();
        });
        c.append(b);
      }
      la.append(c);
    });
    if (!ordini.length) la.append(el("p", { class: "muted" }, "Nessun ordine asporto per questo giorno."));
    const lq = $("lista-bo-qr"); lq.replaceChildren();
    const perStr = new Map();
    validi.forEach((v) => { const n = (v.struttura && v.struttura.nome) || "–"; if (!perStr.has(n)) perStr.set(n, []); perStr.get(n).push(v); });
    [...perStr].forEach(([nome, lista]) => {
      const c = el("div", { class: "inv", style: "grid-template-columns:1fr" });
      c.append(el("span", { class: "f" }, nome + " · " + lista.length + " QR da usare"));
      const scelte = new Map(); lista.forEach((v) => { const k = (v.scelta || ("Menu da " + euro(v.importo))) + (v.servizio === "tavolo" ? " · AL TAVOLO (+" + euro(v.supplemento) + " a persona)" : " · al banco"); scelte.set(k, (scelte.get(k) || 0) + 1); });
      [...scelte].forEach(([k, n]) => c.append(el("span", { class: "m" }, n + "× " + k)));
      const d = el("details", {}); d.append(el("summary", {}, "Elenco dei QR"));
      lista.forEach((v) => {
        const r = el("div", { class: "m", style: "display:flex;gap:8px;align-items:center;justify-content:space-between;padding:4px 0" });
        r.append(el("span", {}, "Camera " + v.camera + (v.servizio === "tavolo" ? " · AL TAVOLO" : "") + " · " + (v.scelta || euro(v.importo)) + " · " + data(v.creato_il.slice(0, 10))));
        const b = el("button", { class: "btn small", type: "button" }, "Annulla");
        b.addEventListener("click", async () => {
          if (!confirm("Annullare il QR della camera " + v.camera + "? Il credito non cambia: si scala solo alla lettura del banco.")) return;
          const { data: e, error } = await db.rpc("bb_tit_voucher_annulla", { p_codice: v.codice });
          if (error) { avviso("Non annullato: " + error.message); return; }
          avviso(e === "annullato" ? "QR annullato." : "Il QR non si può più annullare.", e === "annullato");
          await caricaBbOrdini();
        });
        r.append(b); d.append(r);
      });
      c.append(d); lq.append(c);
    });
    if (!validi.length) lq.append(el("p", { class: "muted" }, "Nessun QR in attesa."));
    if (validi.length >= 300) lq.append(el("p", { class: "muted" }, "Si vedono i 300 più recenti."));
  }
  $("bo-giorno").addEventListener("change", caricaBbOrdini);
  $("bo-oggi").addEventListener("click", () => { $("bo-giorno").value = bbOggi(); caricaBbOrdini(); });

  // ── B&B · incassi e consumi per mese ──
  let bbMesi = [];
  async function caricaBbIncassi() {
    avviso("");
    const [r, b] = await Promise.all([db.from("bb_riepilogo_mensile").select("*").order("mese", { ascending: false }).limit(1000), db.from("bb_borsellino").select("saldo")]);
    if (r.error || b.error) { avviso("Lettura non riuscita: " + (r.error || b.error).message); return; }
    bbMesi = r.data || [];
    const mesi = [...new Set(bbMesi.map((x) => x.mese))];
    const sel = $("bi-mese"), prima = sel.value; sel.replaceChildren();
    mesi.forEach((m) => sel.append(el("option", { value: m }, new Date(m + "T12:00:00Z").toLocaleDateString("it-IT", { month: "long", year: "numeric", timeZone: "UTC" }))));
    if (prima && mesi.includes(prima)) sel.value = prima;
    $("bi-mese").dataset.credito = String((b.data || []).reduce((s, x) => s + Number(x.saldo || 0), 0));
    disegnaBbIncassi();
  }
  function disegnaBbIncassi() {
    const m = $("bi-mese").value, righe = bbMesi.filter((x) => x.mese === m);
    const somma = (k) => righe.reduce((s, x) => s + Number(x[k] || 0), 0);
    $("bi-ric").textContent = euro(somma("ricariche")); $("bi-rim").textContent = euro(somma("rimborsi")); $("bi-qr").textContent = euro(somma("consumi_qr")); $("bi-asp").textContent = euro(somma("consumi_asporto"));
    const l = $("lista-bi"); l.replaceChildren();
    righe.sort((x, y) => bbNaturale(x.nome, y.nome)).forEach((x) => {
      const c = el("div", { class: "inv" });
      c.append(el("span", { class: "f" }, x.nome), el("span", { class: "a" }, euro(x.ricariche)));
      c.append(el("span", { class: "m", style: "grid-column:1/-1" }, "Ricariche " + euro(x.ricariche) + " · rimborsi " + euro(x.rimborsi) + " · colazioni " + x.colazioni + " (" + euro(x.consumi_qr) + ") · asporto " + euro(x.consumi_asporto) + (Number(x.storni) ? " · storni " + euro(x.storni) : "")));
      l.append(c);
    });
    if (!righe.length) l.append(el("p", { class: "muted" }, "Nessun movimento del credito ancora."));
    else l.append(el("p", { class: "muted" }, "Credito totale degli albergatori adesso: " + euro(Number($("bi-mese").dataset.credito || 0)) + "."));
  }
  $("bi-mese").addEventListener("change", disegnaBbIncassi);

  // ── B&B · impostazioni del servizio ──
  const BB_IMPOST = [
    { k: "bb_offerte", t: "Menu colazione (euro)", aiuto: "Gli importi dei menu che l'albergatore può scegliere, separati da virgola. Solo euro interi.", modo: "decimal" },
    { k: "bb_ricarica_tagli", t: "Importi rapidi di ricarica (euro)", aiuto: "I pulsanti di ricarica che vede l'albergatore, separati da virgola. Solo euro interi.", modo: "decimal" },
    { k: "bb_tavolo_supplemento", t: "Servizio al tavolo: supplemento a persona (euro)", aiuto: "L'albergatore sceglie, quando crea i QR, se far consumare al banco o al tavolo. Al tavolo si aggiunge questo importo per ogni persona e lo paga l'albergatore dal suo credito. Metti 0 per spegnere il servizio al tavolo.", modo: "decimal" },
    { k: "bb_ricarica_min", t: "Ricarica minima (euro)", aiuto: "", modo: "decimal" },
    { k: "bb_ricarica_max", t: "Ricarica massima (euro)", aiuto: "", modo: "decimal" },
    { k: "bb_asporto_ordine_entro", t: "Asporto: si ordina entro le (giorno prima)", aiuto: "L'albergatore può ordinare l'asporto fino a quest'ora del giorno prima del ritiro; dopo, il primo giorno disponibile è quello dopo.", tipo: "time" },
    { k: "bb_asporto_ritiro_entro", t: "Ritiro dell'asporto entro le", aiuto: "Oltre quest'ora l'ordine non ritirato si addebita, perché il prodotto è stato preparato.", tipo: "time" },
    { k: "bb_asporto_annullo_ore", t: "Annullo dell'asporto: ore prima del ritiro", aiuto: "L'albergatore può annullare fino a queste ore prima. Poi si addebita quanto ritirato.", modo: "numeric" },
    { k: "bb_recensioni_link", t: "Link per le recensioni", aiuto: "Compare nella pagina dell'ospite dopo la colazione. Lascia vuoto per non mostrare niente.", tipo: "url" },
  ];
  async function caricaBbImpost() {
    avviso("");
    const { data: d, error } = await db.from("impostazioni_leggibili").select("chiave,valore").like("chiave", "bb\\_%");
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    const v = {}; (d || []).forEach((x) => { v[x.chiave] = x.valore; });
    const l = $("lista-bm"); l.replaceChildren();
    BB_IMPOST.forEach((o) => {
      const c = el("div", { class: "inv" });
      c.append(el("span", { class: "f" }, o.t));
      const a = { type: o.tipo || "text", value: v[o.k] || "", "aria-label": o.t, style: "grid-column:1/-1" };
      if (o.modo) a.inputmode = o.modo;
      if (o.tipo === "url") a.placeholder = "https://…";
      const inp = el("input", a);
      const b = el("button", { class: "btn small", type: "button" }, "Salva");
      b.addEventListener("click", async () => {
        b.disabled = true;
        const { error: e } = await db.rpc("bb_impostazione_salva", { p_chiave: o.k, p_valore: inp.value });
        if (e) avviso("Non salvato: " + e.message); else avviso("Salvato: " + o.t + ".", true);
        b.disabled = false; if (!e) await caricaBbImpost();
      });
      c.append(inp);
      if (o.aiuto) c.append(el("span", { class: "m", style: "grid-column:1/-1" }, o.aiuto));
      c.append(b); l.append(c);
    });
  }

  // ── B&B · area dell'albergatore vista dal titolare ──
  async function caricaBbAlb() {
    avviso("");
    const [st, tel, vo, asp, no] = await Promise.all([
      db.from("bb_borsellino").select("*").order("nome"),
      db.rpc("bb_tit_telefoni"),
      tutteLePagine(() => db.from("bb_voucher").select("struttura_id,stato").order("id")),
      db.from("bb_asporto").select("struttura_id").eq("stato", "ordinato").limit(1000),
      db.from("bb_notifiche").select("struttura_id").is("letta_il", null).limit(1000),
    ]);
    const errore = st.error || tel.error || vo.error || asp.error || no.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    const l = $("lista-ba"); l.replaceChildren();
    (st.data || []).forEach((s) => {
      const t = ((tel.data || []).find((x) => x.struttura_id === s.struttura_id)) || { aperte: 0, ultimo_uso: null };
      const mieiV = (vo.data || []).filter((x) => x.struttura_id === s.struttura_id);
      const conta = (stato) => mieiV.filter((x) => x.stato === stato).length;
      const c = el("div", { class: "inv" });
      c.append(el("span", { class: "f" }, s.nome), el("span", { class: "a" }, euro(s.saldo)));
      c.append(el("span", { class: "m", style: "grid-column:1/-1" }, s.pin_impostato_il ? "PIN scelto il " + data(String(s.pin_impostato_il).slice(0, 10)) : "In attesa che scelga il PIN (invito non ancora usato)"));
      c.append(el("span", { class: "m", style: "grid-column:1/-1" }, t.aperte + (t.aperte === 1 ? " telefono collegato ora" : " telefoni collegati ora") + (t.ultimo_uso ? " · ultimo uso " + bbOraIt(t.ultimo_uso) : " · mai usato")));
      c.append(el("span", { class: "m", style: "grid-column:1/-1" }, "QR: " + conta("valido") + " da usare, " + conta("usato") + " consumati, " + conta("annullato") + " annullati · asporto da ritirare: " +
        (asp.data || []).filter((x) => x.struttura_id === s.struttura_id).length + " · avvisi non letti: " + (no.data || []).filter((x) => x.struttura_id === s.struttura_id).length));
      const az = el("div", { style: "grid-column:1/-1;display:flex;flex-wrap:wrap;gap:8px;margin-top:6px" });
      az.append(el("a", { class: "btn small", href: "albergatore.html?s=" + s.struttura_id, target: "_blank", rel: "noopener" }, "Apri l'area"));
      const inv = el("button", { class: "btn small", type: "button" }, s.pin_impostato_il ? "Nuovo invito" : "Prepara l'invito");
      const boxInv = el("div", { class: "inv", id: "ba-inv-" + s.struttura_id, hidden: "" });
      inv.addEventListener("click", async () => {
        if (s.pin_impostato_il && !confirm("Preparare un nuovo invito per «" + s.nome + "»? Serve se ha dimenticato il PIN: il vecchio PIN smette di funzionare quando usa il nuovo link.")) return;
        await preparaInvito(s, "ba-inv-" + s.struttura_id);
      });
      const sc = el("button", { class: "btn small", type: "button" }, "Scollega i telefoni");
      sc.addEventListener("click", async () => {
        if (!confirm("Scollegare tutti i telefoni di «" + s.nome + "»? Dovranno rimettere il PIN. Credito e QR non cambiano.")) return;
        const { data: n, error } = await db.rpc("bb_tit_telefoni_scollega", { p_struttura: s.struttura_id });
        if (error) { avviso("Non scollegati: " + error.message); return; }
        avviso(n + " sessioni chiuse.", true); await caricaBbAlb();
      });
      az.append(inv, sc); c.append(az, boxInv); l.append(c);
    });
    if (!(st.data || []).length) l.append(el("p", { class: "muted" }, "Nessuna struttura."));
  }

  // ── B&B · pagine pubbliche e dell'ospite ──
  async function caricaBbOspite() {
    avviso("");
    const [im, vo] = await Promise.all([
      db.from("impostazioni_leggibili").select("valore").eq("chiave", "bb_recensioni_link").maybeSingle(),
      db.from("bb_voucher").select("codice,camera,stato,scelta,servizio,creato_il,struttura:bb_strutture(nome)").order("creato_il", { ascending: false }).limit(30),
    ]);
    if (im.error || vo.error) { avviso("Lettura non riuscita: " + (im.error || vo.error).message); return; }
    const pagine = [
      ["Pagina dell'ospite", "ospite.html?c=<codice del buono>", "Il QR da mostrare al banco, la scelta e gli allergeni. Il link di ogni buono lo dà l'albergatore."],
      ["Area dell'albergatore", "albergatore.html", "Si entra dal link personale di ogni struttura, con il PIN."],
      ["Banco da tablet", "banco.html", "Lettura dei QR con il PIN del banco."],
      ["Carta dei clienti", "carta.html", "La carta pubblica del Menu."],
    ];
    const lk = $("lista-bg-link"); lk.replaceChildren();
    pagine.forEach(([nome, file, desc]) => {
      const c = el("div", { class: "inv" });
      c.append(el("span", { class: "f" }, nome), el("span", { class: "m", style: "grid-column:1/-1" }, desc));
      if (!file.includes("<")) {
        const url = location.origin + "/" + file;
        const az = el("div", { style: "grid-column:1/-1;display:flex;flex-wrap:wrap;gap:8px" });
        const cp = el("button", { class: "btn small", type: "button" }, "Copia il link"); cp.addEventListener("click", () => bbCopia(url, cp));
        az.append(el("a", { class: "btn small", href: file, target: "_blank", rel: "noopener" }, "Apri"), cp); c.append(az);
      } else c.append(el("span", { class: "m", style: "grid-column:1/-1" }, location.origin + "/" + file));
      lk.append(c);
    });
    const rec = $("bg-recensioni"); rec.replaceChildren();
    const link = (im.data && im.data.valore) || "";
    const cr = el("div", { class: "inv" });
    cr.append(el("span", { class: "f" }, link ? "Link impostato" : "Link non impostato"));
    cr.append(el("span", { class: "m", style: "grid-column:1/-1" }, link || "Finché è vuoto, dopo la colazione l'ospite vede solo il ringraziamento. Incolla qui il link «Scrivi una recensione» della tua scheda Google."));
    const inp = el("input", { type: "url", placeholder: "https://…", "aria-label": "Link per le recensioni", value: link, style: "grid-column:1/-1" });
    const sv = el("button", { class: "btn small", type: "button" }, "Salva il link");
    sv.addEventListener("click", async () => {
      const { error } = await db.rpc("bb_impostazione_salva", { p_chiave: "bb_recensioni_link", p_valore: inp.value });
      if (error) { avviso("Link non salvato: " + error.message); return; }
      avviso("Link salvato.", true); await caricaBbOspite();
    });
    cr.append(inp, sv); rec.append(cr);
    const lq = $("lista-bg-qr"); lq.replaceChildren();
    const ST = { valido: ["Da usare", "giallo"], usato: ["Consumato", "fatto"], annullato: ["Annullato", ""] };
    (vo.data || []).forEach((v) => {
      const [testo, colore] = ST[v.stato] || [v.stato, ""];
      const url = location.origin + "/ospite.html?c=" + encodeURIComponent(v.codice);
      const c = el("div", { class: "inv" });
      const t = el("span", { class: "f" }, ((v.struttura && v.struttura.nome) || "–") + " · camera " + v.camera + (v.servizio === "tavolo" ? " · al tavolo" : "")); t.append(el("span", { class: "tag " + colore }, testo));
      c.append(t, el("span", { class: "a" }, data(v.creato_il.slice(0, 10))));
      c.append(el("span", { class: "m", style: "grid-column:1/-1" }, v.scelta || "Menu a importo"));
      const az = el("div", { style: "grid-column:1/-1;display:flex;flex-wrap:wrap;gap:8px" });
      const cp = el("button", { class: "btn small", type: "button" }, "Copia il link"); cp.addEventListener("click", () => bbCopia(url, cp));
      az.append(el("a", { class: "btn small", href: url, target: "_blank", rel: "noopener" }, "Apri la pagina"), cp); c.append(az);
      lq.append(c);
    });
    if (!(vo.data || []).length) lq.append(el("p", { class: "muted" }, "Nessun buono ancora: appena un albergatore crea i QR compaiono qui."));
  }

  // ── Menu · carta dei clienti e QR ──
  let libQr = null;
  function caricaLibQr() {
    if (window.qrcode) return Promise.resolve();
    if (libQr) return libQr;
    libQr = new Promise((ok, no) => { const sc = document.createElement("script"); sc.src = "https://cdnjs.cloudflare.com/ajax/libs/qrcode-generator/1.4.4/qrcode.min.js"; sc.onload = ok; sc.onerror = () => no(new Error("lettore QR non caricato")); document.head.append(sc); });
    return libQr;
  }
  async function caricaCartaQr() {
    avviso("");
    const link = location.origin + "/carta.html"; $("cq-link").value = link; $("cq-apri").href = link;
    try { await caricaLibQr(); const q = window.qrcode(0, "M"); q.addData(link); q.make(); $("cq-qr").innerHTML = q.createSvgTag({ cellSize: 6, margin: 1, scalable: true }); }
    catch (e) { $("cq-qr").textContent = "QR non disponibile: " + e.message; }
    const [c, p] = await Promise.all([db.rpc("carta_pubblica"), tutteLePagine(() => db.from("menu_prodotti_elenco").select("id,nome,prezzo_banco,prezzo_tavolo,visibilita,categoria").order("nome").order("id"))]);
    if (c.error || p.error) { avviso("Lettura non riuscita: " + (c.error || p.error).message); return; }
    const inCarta = new Set(); ((c.data && c.data.categorie) || []).forEach((k) => (k.prodotti || []).forEach((x) => inCarta.add(x.id)));
    const fuori = (p.data || []).filter((x) => !inCarta.has(x.id));
    $("cq-n").textContent = inCarta.size; $("cq-no").textContent = fuori.length;
    const l = $("lista-cq"); l.replaceChildren();
    fuori.forEach((x) => {
      const motivo = x.prezzo_banco === null && x.prezzo_tavolo === null ? "nessun prezzo deciso" : !x.categoria ? "senza categoria" : x.visibilita === "esaurito" ? "esaurito" : x.visibilita === "nascosto" ? "nascosto" : x.visibilita === "stagione" ? "di stagione: la regola per pubblicarlo non è ancora definita" : x.visibilita === "orario" ? "fuori dal suo orario" : "categoria nascosta o fuori orario";
      const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, x.nome), el("span", { class: "m", style: "grid-column:1/-1" }, motivo));
      const bp = el("button", { type: "button", class: "btn small", style: "grid-column:1/-1" }, "Imposta i prezzi"); bp.addEventListener("click", () => apriPrezzi(x.nome)); r.append(bp); l.append(r);
    });
    if (!fuori.length) l.append(el("p", { class: "muted" }, (p.data || []).length ? "Tutti i prodotti sono in carta." : "Nessun prodotto nel Menu."));
  }
  $("cq-copia").addEventListener("click", async () => { try { await navigator.clipboard.writeText($("cq-link").value); $("cq-copia").textContent = "Copiato"; } catch { $("cq-link").select(); } });
  $("cq-stampa").addEventListener("click", () => {
    const w = window.open("", "_blank"); if (!w) { avviso("Il browser ha bloccato la finestra di stampa."); return; }
    w.document.write("<!doctype html><title>QR carta</title><body style='font-family:sans-serif;text-align:center;margin:40px'><h1>Ceraldi Caffè</h1><p>Inquadra per vedere la carta</p><div style='width:320px;margin:auto'>" + $("cq-qr").innerHTML + "</div><p>" + $("cq-link").value + "</p></body>");
    w.document.close(); w.focus(); w.print();
  });

  // ── Prezzi: un solo scrittore per tutte le pagine (funzione prodotto_prezzi_salva) ──
  const COLONNE_VETRINA = "id,codice,nome,categoria,origine,prezzo_banco,prezzo_tavolo,senza_prezzo,manca_tavolo,manca_banco,senza_descrizione,senza_foto,allergeni_da_confermare,visibilita";
  const prezzoTesto = (v) => (v === null || v === undefined ? "" : Number(v).toFixed(2).replace(".", ","));
  function leggiPrezzo(t) {
    const x = String(t || "").trim().replace(/\s|€/g, "").replace(",", ".");
    if (x === "") return { ok: true, v: null };
    if (!/^\d+(\.\d{1,2})?$/.test(x)) return { ok: false };
    const n = Number(x); return { ok: true, v: n === 0 ? null : n };
  }
  // Riga con i due prezzi e «Salva»: dopo il salvataggio si rilegge il prodotto dal database e si mostra ciò che c'è davvero.
  function rigaPrezzi(x, dopoSalva) {
    const r = el("div", { class: "riga-prezzi" });
    r.append(el("div", { class: "nome" }, x.nome + (x.categoria ? " · " + x.categoria : "")));
    const b = el("input", { type: "text", inputmode: "decimal", placeholder: "non deciso", value: prezzoTesto(x.prezzo_banco), "aria-label": "Prezzo banco di " + x.nome });
    const t = el("input", { type: "text", inputmode: "decimal", placeholder: "non deciso", value: prezzoTesto(x.prezzo_tavolo), "aria-label": "Prezzo tavolo di " + x.nome });
    r.append(el("div", {}, el("label", {}, "Banco (€)"), b), el("div", {}, el("label", {}, "Tavolo (€)"), t));
    const esito = el("div", { class: "esito muted" }, (x.codice || "") + (x.origine === "ricetta" ? " · da ricetta" : ""));
    const salva = el("button", { type: "button", class: "btn small" }, "Salva i prezzi");
    const vai = async () => {
      const pb = leggiPrezzo(b.value), pt = leggiPrezzo(t.value);
      if (!pb.ok || !pt.ok) { esito.textContent = "Prezzo non valido: scrivi un importo con al massimo due decimali (per esempio 1,30)."; return; }
      salva.disabled = true; esito.textContent = "Salvo…";
      const { error } = await db.rpc("prodotto_prezzi_salva", { p_id: x.id, p_banco: pb.v, p_tavolo: pt.v });
      if (error) { esito.textContent = "Non salvato: " + error.message + " (i valori scritti restano qui)."; salva.disabled = false; return; }
      const fresco = await db.from("menu_vetrina").select(COLONNE_VETRINA).eq("id", x.id).maybeSingle();
      salva.disabled = false;
      if (fresco.error || !fresco.data) { esito.textContent = "Salvato, ma non riesco a rileggere il prodotto: ricarica la pagina."; return; }
      b.value = prezzoTesto(fresco.data.prezzo_banco); t.value = prezzoTesto(fresco.data.prezzo_tavolo);
      esito.textContent = "✔ Salvato: banco " + (fresco.data.prezzo_banco === null ? "non deciso" : euro(fresco.data.prezzo_banco)) + " · tavolo " + (fresco.data.prezzo_tavolo === null ? "non deciso" : euro(fresco.data.prezzo_tavolo));
      if (dopoSalva) dopoSalva(fresco.data);
    };
    salva.addEventListener("click", vai); [b, t].forEach((i) => i.addEventListener("keydown", (e) => { if (e.key === "Enter") vai(); }));
    r.append(salva, esito); return r;
  }
  let prezziDati = [];
  async function apriPrezzi(cerca) {
    $("prezzi-pannello").hidden = false; document.body.style.overflow = "hidden";
    if (typeof cerca === "string") $("prezzi-cerca").value = cerca;
    $("prezzi-avviso").hidden = true;
    const r = await tutteLePagine(() => db.from("menu_vetrina").select(COLONNE_VETRINA).neq("visibilita", "nascosto").order("nome").order("id"));
    if (r.error) { $("prezzi-avviso").hidden = false; $("prezzi-avviso").textContent = "Lettura non riuscita: " + r.error.message; return; }
    prezziDati = r.data || []; disegnaPrezzi();
  }
  function disegnaPrezzi() {
    const q = $("prezzi-cerca").value.trim().toLowerCase(), f = $("prezzi-filtro").value, l = $("prezzi-lista"); l.replaceChildren();
    const vis = prezziDati.filter((x) => (!q || x.nome.toLowerCase().includes(q) || (x.codice || "").toLowerCase().includes(q))
      && (f === "tutti" || (f === "senza" && x.senza_prezzo) || (f === "tavolo" && x.manca_tavolo) || (f === "banco" && x.manca_banco)));
    if (!prezziDati.length) l.append(el("p", { class: "muted" }, "Nessun prodotto nel Menu: aggiungilo da Menu › Prodotti."));
    else if (!vis.length) l.append(el("p", { class: "muted" }, "Nessun prodotto con questa ricerca."));
    const resta = (x) => f === "tutti" || (f === "senza" && x.senza_prezzo) || (f === "tavolo" && x.manca_tavolo) || (f === "banco" && x.manca_banco);
    vis.slice(0, 60).forEach((x) => { const riga = rigaPrezzi(x, (n) => { Object.assign(x, n); if (!resta(x)) setTimeout(() => riga.remove(), 700); }); l.append(riga); });
    if (vis.length > 60) l.append(el("p", { class: "muted" }, "Altri " + (vis.length - 60) + " prodotti: restringi la ricerca."));
  }
  function chiudiPrezzi() { $("prezzi-pannello").hidden = true; document.body.style.overflow = ""; const att = document.querySelector("#schede .on"); if (att) att.click(); }
  $("prezzi-fab").addEventListener("click", () => apriPrezzi());
  $("prezzi-chiudi").addEventListener("click", chiudiPrezzi);
  $("prezzi-cerca").addEventListener("input", disegnaPrezzi); $("prezzi-filtro").addEventListener("change", disegnaPrezzi);
  document.addEventListener("keydown", (e) => { if (e.key === "Escape" && !$("prezzi-pannello").hidden) chiudiPrezzi(); });

  // ── Lotti · Vetrina Menu ──
  // Vetrina Menu: solo ciò che i clienti vedono (niente basi e ingredienti, «nascosto») e solo i prodotti a cui manca un prezzo:
  // quando il prezzo è salvato la riga sparisce (richiesta del titolare, 19/11/2026), così non si scorre sempre la stessa lista.
  const manca_prezzo = (x) => x.senza_prezzo || x.manca_tavolo || x.manca_banco;
  async function caricaVetrina() {
    avviso("");
    const r = await tutteLePagine(() => db.from("menu_vetrina").select(COLONNE_VETRINA).neq("visibilita", "nascosto").order("categoria", { nullsFirst: false }).order("nome").order("id"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const d = r.data || [];
    const conta = () => { $("vt-n").textContent = d.length; $("vt-sp").textContent = d.filter((x) => x.senza_prezzo).length; $("vt-mt").textContent = d.filter((x) => x.manca_tavolo).length; $("vt-sf").textContent = d.filter((x) => x.senza_foto).length; };
    conta();
    const l = $("lista-vt"); l.replaceChildren();
    const vuoto = () => { if (!l.querySelector(".riga-prezzi")) l.replaceChildren(el("p", { class: "muted" }, d.length ? "Tutti i prezzi del Menu sono inseriti." : "Nessun prodotto nel Menu: aggiungilo da Menu › Prodotti o da una ricetta.")); };
    d.filter(manca_prezzo).forEach((x) => {
      const riga = rigaPrezzi(x, (n) => {
        Object.assign(x, n); conta();
        if (!manca_prezzo(x)) setTimeout(() => { riga.remove(); vuoto(); }, 700);
      });
      const problemi = [x.senza_prezzo ? "Nessun prezzo" : null, x.manca_tavolo ? "Prezzo tavolo da definire" : null, x.manca_banco ? "Prezzo banco da definire" : null].filter(Boolean);
      if (problemi.length) riga.append(el("div", { class: "esito", style: "color:var(--warn)" }, problemi.join(" · ")));
      l.append(riga);
    });
    vuoto();
  }

  // ── Lotti · Magazzino (FIFO) ──
  let mgArt = [], mgSaldi = [], mgTab = "giacenze", mgFiltro = "tutti", mgCarrello = [];
  const giorniDa = (d) => Math.floor((Date.now() - new Date(d + "T12:00:00").getTime()) / 86400000);
  async function caricaMagazzino() {
    avviso("");
    const [ar, ca, mo, saldi] = await Promise.all([
      tutteLePagine(() => db.from("magazzino_articoli").select("*").order("descrizione").order("soggetto_id").order("chiave").order("unita").order("nome_nostro_id")),
      db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id"),
      db.from("magazzino_movimenti").select("id,creato_il,tipo,quantita,unita,origine,operatore,riga:fatture_righe(descrizione)").order("creato_il", { ascending: false }).limit(60),
      tutteLePagine(() => db.from("magazzino_saldi_canonici").select("*").order("nome_nostro").order("nome_nostro_id").order("unita_saldo").order("formato")),
    ]);
    const errore = ar.error || ca.error || mo.error || saldi.error; if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    mgArt = ar.data || []; mgSaldi = saldi.data || []; mgCarrello = ca.data || [];
    $("mg-n").textContent = new Set(mgSaldi.map(x => x.nome_nostro_id)).size; $("mg-car").textContent = mgCarrello.length; $("mg-sc").textContent = mgArt.filter((x) => giorniDa(x.prima_data) > 30).length; $("mg-da").textContent = mgArt.filter((x) => !x.nome_nostro_id).length;
    disegnaMagazzino(); disegnaMgCarrello();
    const m = $("lista-mg-mov"); m.replaceChildren();
    (mo.data || []).forEach((x) => { const r = el("div", { class: "inv" + (x.tipo === "storno" ? " giallo" : "") }); r.append(el("span", { class: "f" }, (x.riga && x.riga.descrizione) || "–"), el("span", { class: "a" }, (x.tipo === "storno" ? "+" : "−") + Number(x.quantita) + " " + (x.unita || "")));
      r.append(el("span", { class: "m", style: "grid-column:1/-1" }, new Date(x.creato_il).toLocaleString("it-IT") + " · " + x.origine + " · " + (x.operatore || ""))); m.append(r); });
    if (!(mo.data || []).length) m.append(el("p", { class: "muted" }, "Nessun movimento ancora."));
  }
  function mostraTabMg(t) {
    mgTab = t; $("mg-tab").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.t === t));
    $("mg-giacenze").hidden = t !== "giacenze" && t !== "forniture"; $("mg-carrello").hidden = t !== "carrello"; $("mg-movimenti").hidden = t !== "movimenti";
    if (t === "giacenze" || t === "forniture") disegnaMagazzino();
  }
  $("mg-tab").addEventListener("click", (e) => { const b = e.target.closest("button"); if (b) mostraTabMg(b.dataset.t); });
  $("mg-filtro").addEventListener("click", (e) => { const b = e.target.closest("button"); if (!b) return; mgFiltro = b.dataset.f; $("mg-filtro").querySelectorAll("button").forEach((x) => x.classList.toggle("on", x === b)); disegnaMagazzino(); });
  function disegnaMgCarrello() {
    const c = $("mg-carrello"); c.replaceChildren();
    c.append(el("p", { class: "muted" }, "Qui vedi cosa hai messo nel carrello. L'ordine si conferma e si invia, diviso per fornitore, in Lotti › Ordini."));
    if (!mgCarrello.length) { c.append(el("p", { class: "muted" }, "Il carrello è vuoto.")); return; }
    mgCarrello.forEach((x) => { const r = el("div", { class: "inv" + (x.automatica ? " giallo" : "") }); const fd = el("span", { class: "f" }, x.descrizione); if (x.automatica) fd.append(el("span", { class: "tag giallo" }, "Sotto scorta: da confermare")); r.append(fd, el("span", { class: "a" }, prNum(x.quantita) + " " + (x.unita || ""))); c.append(r); });
    const v = el("button", { type: "button", class: "btn" }, "Vai a Ordini per inviare"); v.addEventListener("click", () => { const b = document.querySelector('#schede button[data-scheda="ordini"]'); if (b) b.click(); }); c.append(v);
  }
  function disegnaMagazzino() {
    const q = norm2(ricercaPulita($("mg-cerca")) || ""), l = $("lista-mg"); l.replaceChildren();
    const corrisponde = (x) => (!q || norm2(x.descrizione + " " + (x.fornitore || "") + " " + (x.nome_nostro || "")).includes(q)) && (mgFiltro === "tutti" || (mgFiltro === "scad" && giorniDa(x.prima_data) > 30) || (mgFiltro === "carrello" && Number(x.in_carrello) > 0));
    if (mgTab === "giacenze") {
      const perRiga = new Map();
      mgArt.forEach(art => lista(art.righe).forEach(id => perRiga.set(String(id),art)));
      const conFonti = mgSaldi.map(saldo => {
        const fonti = [...new Set(lista(saldo.righe).map(id => perRiga.get(String(id))).filter(Boolean))];
        return {saldo,fonti};
      }).filter(({saldo,fonti}) => (!q && mgFiltro === "tutti") || fonti.some(corrisponde) ||
        (mgFiltro === "tutti" && norm2(saldo.nome_nostro || "").includes(q)));
      if (!conFonti.length) {
        l.append(el("p", {class:"muted"}, mgSaldi.length ? "Nessun prodotto con questa scelta." : "Nessuna giacenza associata a un nome canonico."));
        return;
      }
      l.append(tabellaGC([
        {t:"Nome canonico",forte:true,v:({saldo}) => saldo.nome_nostro},
        {t:"Giacenza totale",n:true,v:({saldo}) => el("b",{},prNum(saldo.giacenza) + " " + (saldo.unita_saldo || "") + (saldo.formato ? " · formato da verificare" : ""))},
        {t:"Fornitori",n:true,v:({saldo}) => String(saldo.fornitori)},
        {t:"Lotti",n:true,v:({saldo}) => String(saldo.lotti)},
        {t:"Azioni",az:true,v:(_,apri) => pulsanteGC("Vedi forniture",apri,"small sec")}
      ],conFonti.slice(0,80),{dettaglio:({fonti},det) => {
        det.replaceChildren();
        if (fonti.length) tabellaFornitureMagazzino(fonti,det);
        else det.append(el("p",{class:"muted"},"Ricarica il magazzino per aggiornare le forniture."));
      }}));
      if (conFonti.length>80) l.append(el("p",{class:"muted"},"Mostrati 80 saldi su " + conFonti.length + ". Restringi la ricerca."));
      return;
    }
    const vis = mgArt.filter(corrisponde);
    if (!vis.length) { l.append(el("p", { class: "muted" }, mgArt.length ? "Nessun articolo con questa scelta." : "Il magazzino è vuoto: nasce dalle fatture di fornitori «merce» dal 1° settembre 2026.")); return; }
    tabellaFornitureMagazzino(vis,l);
  }
  function tabellaFornitureMagazzino(vis,l) {
    l.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => { const t = el("span", {}, x.descrizione), vecchio = giorniDa(x.prima_data);
        if (vecchio > 30) t.append(el("span", { class: "tag giallo", title: "Il lotto più vecchio ha oltre 30 giorni" }, "lotto di " + vecchio + " giorni"));
        if (Number(x.in_carrello) > 0) t.append(etichettaGC("nel carrello: " + prNum(x.in_carrello), "info"));
        if (!x.nome_nostro) t.append(etichettaGC("senza nome nostro", "neutro"));
        return t; } },
      { t: "Fornitore", v: (x) => x.fornitore },
      { t: "Lotti", v: (x) => x.lotti + (x.lotti === 1 ? " lotto" : " lotti") + " dal " + data(x.prima_data) + " al " + data(x.ultima_data) },
      { t: "Ultimo prezzo", n: true, v: (x) => x.ultimo_prezzo ? euro(x.ultimo_prezzo) + (x.unita ? " / " + x.unita : "") : "" },
      { t: "Giacenza", n: true, v: (x) => el("b", {}, prNum(x.giacenza) + " " + (x.unita || "")) },
      { t: "Azioni", az: true, v: (x, apri) => pulsanteGC("Preleva / Ordina / Butta", apri, "small") },
    ], vis.slice(0, 80), { classe: (x) => giorniDa(x.prima_data) > 30 ? "giallo" : "", dettaglio: (x, det) => {
      det.replaceChildren();
      const qn = el("input", { type: "text", inputmode: "decimal", value: "1", "aria-label": "Quantità", style: "width:90px;min-height:40px" });
      const um = el("span", { class: "m" }, x.unita || "");
      const nota = el("select", { "aria-label": "A cosa serve" }); ["Produzione", "Bar", "Banco", "Altro"].forEach((o) => nota.append(el("option", { value: o }, "Per: " + o)));
      const prel = el("button", { type: "button", class: "btn small" }, "Preleva"), ord = el("button", { type: "button", class: "btn small sec" }, "Ordina"), butta = el("button", { type: "button", class: "btn small sec" }, "Butta");
      const letto = () => { const n = Number(qn.value.replace(",", ".")); if (!(n > 0)) { avviso("Scrivi una quantità maggiore di zero."); return null; } return n; };
      prel.addEventListener("click", async () => { const n = letto(); if (n === null) return; prel.disabled = true; const { data: j, error } = await db.rpc("magazzino_preleva", { p_righe: x.righe, p_quantita: n, p_nota: nota.value, p_chiave: crypto.randomUUID() }); prel.disabled = false;
        if (error) { avviso(error.message); return; } if (j.esito === "giacenza_insufficiente") { avviso("In magazzino ci sono solo " + prNum(j.disponibile) + " " + (x.unita || "") + "."); return; } avviso("Prelevati " + prNum(n) + " " + (x.unita || "") + " di " + x.descrizione + ".", true); await caricaMagazzino(); });
      ord.addEventListener("click", async () => { const n = letto(); if (n === null) return; ord.disabled = true; const { error } = await db.rpc("ordini_carrello_aggiungi", { p_soggetto: x.soggetto_id, p_chiave: x.chiave, p_descrizione: x.descrizione, p_unita: x.unita, p_quantita: n, p_prezzo: x.ultimo_prezzo, p_nota: null }); ord.disabled = false;
        if (error) { avviso(error.message); return; } avviso("Nel carrello: " + prNum(n) + " " + (x.unita || "") + " di " + x.descrizione + ". La giacenza non cambia.", true); await caricaMagazzino(); });
      butta.addEventListener("click", () => { const b = document.querySelector('#schede button[data-scheda="smaltimenti"]'); if (b) { b.click(); setTimeout(() => { $("sm-cerca").value = x.descrizione.split(" ").slice(0, 2).join(" "); cercaLottiSmaltimento(); }, 300); } });
      det.append(el("div", { class: "row", style: "align-items:center;margin-top:6px;gap:8px" }, qn, um, nota), el("div", { class: "row", style: "margin-top:6px;gap:8px" }, prel, ord, butta));
      det.append(el("p", { class: "muted", style: "margin:.4rem 0 0;font-size:.82rem" }, "Preleva: esce ora · Ordina: va nel carrello, la giacenza non cambia · Butta: spreco con motivo."));
    } }));
    if (vis.length > 80) l.append(el("p", { class: "muted" }, "Mostrati 80 su " + vis.length + ": restringi la ricerca."));
  }
  $("mg-cerca").addEventListener("input", () => { clearTimeout(mgTimer); mgTimer = setTimeout(disegnaMagazzino, 250); });
  let mgTimer = null;

  // ── Banco: lettura del QR ospite ──
  let bancoOccupato = false, bancoVideo = null, bancoCicli = 0;
  async function caricaBbBanco() {
    avviso("");
    const letture = await db.from("bb_voucher").select("codice,camera,importo,servizio,supplemento,usato_il,struttura:bb_strutture(nome)").eq("stato", "usato").order("usato_il", { ascending: false }).limit(30);
    const l = $("lista-bn"); l.replaceChildren();
    if (letture.error) { avviso("Lettura non riuscita: " + letture.error.message); return; }
    if ((letture.data || []).length) l.append(tabellaGC([
      { t: "Struttura", forte: true, v: (x) => (x.struttura && x.struttura.nome) || "–" },
      { t: "Camera", v: (x) => x.camera + (x.servizio === "tavolo" ? " · al tavolo" : "") },
      { t: "Quando", v: (x) => new Date(x.usato_il).toLocaleString("it-IT") },
      { t: "Codice", v: (x) => x.codice },
      { t: "Importo", n: true, v: (x) => el("b", {}, euro(x.importo)) },
    ], letture.data));
    if (!(letture.data || []).length) l.append(el("p", { class: "muted" }, "Nessuna lettura ancora."));
    $("bn-camera").hidden = !("BarcodeDetector" in window) || !(navigator.mediaDevices && navigator.mediaDevices.getUserMedia);
  }
  function mostraAsportoBanco(a) {
    const box = $("bn-esito"); box.style.display = "grid";
    if (a.esito === "sconosciuto") { box.className = "inv rosso"; box.replaceChildren(el("span", { class: "f" }, "QR non riconosciuto"), el("span", { class: "m", style: "grid-column:1/-1" }, "Controlla il codice e riprova.")); return; }
    const quando = a.giorno ? new Date(a.giorno + "T12:00:00").toLocaleDateString("it-IT") + " " + String(a.ora).slice(0, 5) : "";
    if (a.esito !== "ordinato") {
      box.className = "inv giallo"; box.replaceChildren(el("span", { class: "f" }, ({ consegnato: "Asporto già ritirato", annullato: "Ordine annullato", non_ritirato: "Ordine scaduto (non ritirato)" })[a.esito] || a.esito),
        el("span", { class: "m", style: "grid-column:1/-1" }, (a.struttura || "") + " · ritiro " + quando + " · nessun credito scalato adesso")); return;
    }
    box.className = "inv"; box.replaceChildren(el("span", { class: "f" }, "Asporto · " + (a.struttura || "")), el("span", { class: "a" }, euro(a.impegnato)), el("span", { class: "m", style: "grid-column:1/-1" }, "Ritiro " + quando + ". Indica quanto viene consegnato (di default tutto):"));
    const campi = [];
    a.righe.forEach((r) => {
      const i = el("input", { type: "text", inputmode: "numeric", value: String(r.quantita), "aria-label": "Quantità consegnata di " + r.nome, style: "width:90px" });
      const riga = el("div", { style: "grid-column:1/-1;display:flex;gap:8px;align-items:center" }, el("span", { style: "flex:1" }, r.nome + " · " + euro(r.prezzo) + " (ordinati " + r.quantita + ")"), i);
      box.append(riga); campi.push([r, i]);
    });
    const tot = el("span", { class: "m", style: "grid-column:1/-1" }); box.append(tot);
    const q = ([r, i]) => Math.min(r.quantita, Math.max(0, Math.floor(Number(i.value) || 0)));
    const calcola = () => { const t = campi.reduce((x, c) => x + q(c) * Number(c[0].prezzo), 0); tot.textContent = "Si addebita " + euro(t) + " su " + euro(a.impegnato) + (t < Number(a.impegnato) ? " · la differenza torna nel credito dell'albergo" : ""); };
    campi.forEach((c) => c[1].addEventListener("input", calcola)); calcola();
    const ok = el("button", { type: "button", class: "btn", style: "grid-column:1/-1" }, "Conferma la consegna");
    ok.addEventListener("click", async () => {
      ok.disabled = true;
      try {
        const x = await chiamaFunzione("bb-banco", { azione: "asporto_consegna", codice: a.codice, consegnate: campi.map((c) => ({ riga_id: c[0].id, quantita: q(c) })) });
        box.className = "inv"; box.replaceChildren(el("span", { class: "f" }, x.esito === "consegnato" ? "✔ Consegnato" : "Già gestito"),
          el("span", { class: "m", style: "grid-column:1/-1" }, x.esito === "consegnato" ? "Addebitati " + euro(x.addebitato) + (x.tornano > 0 ? " · tornano " + euro(x.tornano) + " nel credito (l'albergatore è avvisato)" : "") : "Questo ordine era già stato consegnato: nessun addebito in più."));
      } catch (err) { avviso("Consegna non riuscita: " + err.message); ok.disabled = false; }
    });
    box.append(ok);
  }
  async function leggiBanco(codice) {
    if (bancoOccupato) return; bancoOccupato = true;
    const box = $("bn-esito"); box.style.display = "grid"; box.className = "inv"; box.replaceChildren(el("span", { class: "f" }, "Leggo…"));
    try {
      if (/^BBA:/i.test(codice.trim())) { mostraAsportoBanco(await chiamaFunzione("bb-banco", { azione: "asporto_apri", codice })); bancoOccupato = false; $("bn-codice").value = ""; return; }
      const e = await chiamaFunzione("bb-banco", { codice });
      if (e.esito === "sconosciuto") { const a = await chiamaFunzione("bb-banco", { azione: "asporto_apri", codice }); if (a.esito !== "sconosciuto") { mostraAsportoBanco(a); bancoOccupato = false; $("bn-codice").value = ""; return; } }
      const nomeStr = (e.struttura || "") + (e.camera ? " · camera " + e.camera : "") + (e.scelta ? " · " + e.scelta : "");
      if (e.esito === "consumato") { box.className = "inv"; box.replaceChildren(el("span", { class: "f" }, "✔ Consegna: " + (e.scelta || "la colazione")), el("span", { class: "a" }, euro(e.importo)), el("span", { class: "m", style: "grid-column:1/-1" }, nomeStr + " · credito scalato")); }
      else if (e.esito === "usato") { box.className = "inv giallo"; box.replaceChildren(el("span", { class: "f" }, "Già usato"), el("span", { class: "m", style: "grid-column:1/-1" }, nomeStr + " · questo QR non vale più: nessun credito scalato")); }
      else if (e.esito === "annullato") { box.className = "inv giallo"; box.replaceChildren(el("span", { class: "f" }, "QR annullato"), el("span", { class: "m", style: "grid-column:1/-1" }, nomeStr + " · l'albergatore lo ha annullato: non consegnare")); }
      else { box.className = "inv rosso"; box.replaceChildren(el("span", { class: "f" }, "QR non riconosciuto"), el("span", { class: "m", style: "grid-column:1/-1" }, "Controlla il codice e riprova.")); }
    } catch (err) { box.className = "inv rosso"; box.replaceChildren(el("span", { class: "f" }, "Lettura non riuscita"), el("span", { class: "m", style: "grid-column:1/-1" }, err.message)); }
    $("bn-codice").value = ""; bancoOccupato = false;
    await caricaBbBanco();
  }
  $("bn-pin-salva").addEventListener("click", async () => {
    const pin = $("bn-pin").value.trim(); if (!/^\d{6}$/.test(pin)) { avviso("Il PIN è di 6 cifre."); return; }
    const { error } = await db.rpc("bb_banco_imposta_pin", { p_pin: pin });
    if (error) { avviso("PIN non impostato: " + error.message); return; }
    $("bn-pin").value = ""; avviso("PIN del banco impostato. I tablet già collegati devono rimetterlo.");
  });
  $("bn-leggi").addEventListener("click", () => { const c = $("bn-codice").value.trim(); if (c) leggiBanco(c); });
  $("bn-codice").addEventListener("keydown", (e) => { if (e.key === "Enter") $("bn-leggi").click(); });
  function fermaFotocamera() { if (bancoVideo) { bancoVideo.getTracks().forEach((t) => t.stop()); bancoVideo = null; } $("bn-video").hidden = true; $("bn-camera").textContent = "Leggi con la fotocamera"; }
  $("bn-camera").addEventListener("click", async () => {
    if (bancoVideo) { fermaFotocamera(); return; }
    try {
      bancoVideo = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "environment" } });
      const v = $("bn-video"); v.srcObject = bancoVideo; v.hidden = false; await v.play(); $("bn-camera").textContent = "Chiudi la fotocamera";
      const rilevatore = new BarcodeDetector({ formats: ["qr_code"] });
      const ciclo = async () => {
        if (!bancoVideo) return;
        try { const r = await rilevatore.detect(v); if (r.length && !bancoOccupato) { const testo = r[0].rawValue || ""; if (/^BB[QA]:/i.test(testo)) { fermaFotocamera(); await leggiBanco(testo); return; } } } catch { /* riprova */ }
        setTimeout(ciclo, 250);
      };
      ciclo();
    } catch (e) { avviso("Fotocamera non disponibile: " + e.message + ". Puoi scrivere il codice a mano."); fermaFotocamera(); }
  });

  // ── Cose da guardare ────────────────────────────────────────────────────
  // Una funzione del database (cose_da_guardare) dice cosa c'è da guardare adesso; la pagina legge e basta.
  let cgFiltro = "tutte";
  const CG_PORTE = [
    ["Contabilità", "Fatture, banca, cassa e pagamenti.", [["Fatture", "s2/fatture"], ["Da pagare", "s3/pagare"], ["Da collegare", "s3/collegare"], ["Conti", "s3/conti"], ["Prima nota", "s3/registrazioni"], ["Assegni", "s3/assegni"]]],
    ["Tributi", "Tributi, cartelle, F24 e scadenze.", [["Tributi", "s5/tributi"], ["Avvisi e cartelle", "s5/avvisi"], ["F24", "s6/f24"], ["Calendario", "s6/calendario"]]],
    ["Personale", "Collaboratori e paghe.", [["Paghe", "s12/cedolini"], ["Fascicolo paghe", "s12/fascicolo-paghe"], ["Anagrafica", "s11/anagrafica"]]],
    ["Laboratorio", "Magazzino, ricette, produzione e HACCP.", [["Magazzino", "s14/magazzino"], ["Ricette", "s14/ricette"], ["Produzione", "s14/produzione"], ["Ordini", "s14/ordini"], ["HACCP", "s15/haccp"]]],
    ["Menu", "La carta, i prodotti e il QR.", [["Vetrina", "s18/vetrina"], ["Prodotti", "s18/prodotti"], ["Carta e QR", "s18/carta"]]],
    ["B&B", "Colazioni per le strutture.", [["Ordini del giorno", "s19/ordini-del-giorno"], ["Strutture", "s19/strutture"], ["Camere", "s19/camere"], ["Incassi", "s19/incassi"]]]];
  async function caricaGuardare() {
    avviso(""); const box = $("p-guardare"); box.replaceChildren(el("p", { class: "muted" }, "Carico…"));
    const r = await db.rpc("cose_da_guardare"); if (r.error) { box.replaceChildren(); avviso("Lettura non riuscita: " + r.error.message); return; }
    const d = r.data || {}, voci = d.voci || [], ordine = { rosso: 0, giallo: 1, info: 2 };
    const NOME = { tutte: "Tutte", rosso: "Da fare", giallo: "Da controllare", info: "Da sapere" };
    const disegna = () => {
      box.replaceChildren();
      const pill = el("div", { class: "cg-pill", role: "group", "aria-label": "Quali mostrare" });
      Object.entries(NOME).forEach(([k, t]) => { const n = k === "tutte" ? voci.length : voci.filter((x) => x.gravita === k).length; const b = el("button", { type: "button", class: k === cgFiltro ? "on" : "", "aria-pressed": String(k === cgFiltro) }, t + " " + n); b.addEventListener("click", () => { cgFiltro = k; disegna(); }); pill.append(b); });
      const k = el("div", { class: "cg-kpi" }); (d.cifre || []).forEach((c) => k.append(el("div", {}, el("small", {}, c.etichetta), el("b", {}, c.valore), c.nota ? el("span", {}, c.nota) : ""))); box.append(k);
      const lista = voci.filter((x) => cgFiltro === "tutte" || x.gravita === cgFiltro).sort((a, b) => ordine[a.gravita] - ordine[b.gravita]);
      const coda = el("ul", { class: "cg-coda" });
      lista.forEach((x) => { const b = el("button", { type: "button", class: x.gravita === "rosso" ? "" : "sec" }, x.gravita === "rosso" ? "Apri" : "Vedi"); b.addEventListener("click", () => vaiA(x.pagina));
        coda.append(el("li", { class: x.gravita }, el("span", { class: "p", "aria-hidden": "true" }), el("div", {}, el("b", {}, x.titolo), el("span", { class: "d" }, x.dettaglio || "")), b)); });
      const serve = el("div", { class: "cg-card" }, el("div", { class: "cg-top" }, el("h3", { style: "margin:0" }, "Serve a te"), pill), lista.length ? coda : el("p", { class: "muted" }, "Niente da guardare con questa scelta."));
      const trib = d.tributi || [], mx = Math.max(1, ...trib.map((x) => x.quanti)), ET = { "torna": "La cifra torna" };
      const tb = el("div", { class: "cg-card" }, el("h3", {}, "Tributi: la cifra torna?"));
      trib.forEach((x) => tb.append(el("div", { class: "cg-bar" }, el("span", {}, ET[x.etichetta] || x.etichetta.charAt(0).toUpperCase() + x.etichetta.slice(1)), el("div", { class: "t" }, el("i", { class: x.etichetta === "torna" ? "" : "m", style: "width:" + Math.max(3, Math.round(x.quanti / mx * 100)) + "%" })), el("b", {}, String(x.quanti)))));
      tb.append(el("p", { class: "muted", style: "margin:10px 0 0" }, "Il «dovuto provvisorio» viene dal modello F24 del commercialista: si chiude con il 770 o la dichiarazione dell'anno."));
      box.append(el("div", { class: "cg-grid" }, serve, tb));
      // Porte per andare nelle pagine (prima erano nella pagina «Le stanze»)
      const porte = el("div", { class: "porte" });
      CG_PORTE.forEach(([nome, cosa, vai]) => { const p = el("section", { class: "porta" }, el("h2", {}, nome), el("p", { class: "cosa" }, cosa)), riga = el("div", { class: "vai" });
        vai.forEach(([t, h]) => { const b = el("button", { type: "button", class: "sec" }, t); b.addEventListener("click", () => vaiA(h)); riga.append(b); }); p.append(riga); porte.append(p); });
      box.append(porte);
    };
    disegna();
  }
  async function caricaStato() {
    const e = await db.from("caricamento_estratti").select("*").order("file", { ascending: false });
    if (!e.error) tabella($("tab-stato-estratti"), [["Esito"], ["Motivo"], ["File", 1]], (e.data || []).map((x) => [x.esito, x.motivo, num(x.file)]));
    const { data: d, error } = await db.from("caricamento_stato").select("*").order("file", { ascending: false });
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    tabella($("tab-stato"), [["Esito"], ["Motivo"], ["File", 1]], (d || []).map((x) => [x.esito, x.motivo, num(x.file)]));
  }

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
      if (x.drive_id) det.append(el("a", { href: "https://drive.google.com/file/d/" + encodeURIComponent(x.drive_id) + "/view", target: "_blank", rel: "noopener", class: "btn small" }, "Apri originale su Drive ›"));
      f24BancaDettaglio(x, det);
    } }));
  }

  // ── Fatture estere: lette dai PDF (migrazione 0050). La pagina legge e basta. ──
  let estere = [];
  const importoValuta = (v, val) => v === null || v === undefined ? "non letto"
    : (val && val !== "EUR" ? Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + " " + val : euro(v));
  async function caricaEstere() {
    const copia = await listaCopia({ nome: "estere", lista: "fatture_estere", tabella: "fatture_estere_elenco", colData: "data", colChiave: "documento_id" });
    if (copia.error) { avviso("Lettura non riuscita: " + copia.error.message); return; }
    estere = copia.data;
    const anni = [...new Set(estere.map((x) => x.data ? x.data.slice(0, 4) : ""))].sort().reverse();
    const sel = $("fe-anno"); const prima = sel.value; sel.replaceChildren();
    anni.forEach((a) => sel.append(el("option", { value: a }, a ? "Anno " + a + (a < "2026" ? " (storico)" : "") : "Senza data")));
    const annoCorrente = String(new Date().getFullYear());
    const preferito = anni.includes(annoCorrente) ? annoCorrente : anni.find(Boolean);
    sel.value = sel.dataset.inizializzato && anni.includes(prima) ? prima : (preferito || "");
    if (anni.length) sel.dataset.inizializzato = "1";
    disegnaEstere();
  }
  function disegnaEstere() {
    const a = $("fe-anno").value, fl = $("fe-filtro").value;
    const righe = estere.filter((x) => (x.data ? x.data.slice(0, 4) : "") === a)
      .filter((x) => !fl || (fl === "commercialista" ? x.avviso_commercialista : fl === "pagamento" ? x.avviso_pagamento : x.anomalia));
    const eur = righe.filter((x) => x.valuta === "EUR" && x.totale !== null);
    $("fe-n").textContent = righe.length;
    $("fe-eur").textContent = eur.length ? euro(eur.reduce((s, x) => s + Number(x.totale), 0)) : "–";
    $("fe-com").textContent = righe.filter((x) => x.avviso_commercialista).length;
    $("fe-pag").textContent = righe.filter((x) => x.avviso_pagamento).length;
    const l = $("fe-lista"); l.replaceChildren();
    if (!righe.length) l.append(el("p", { class: "muted" }, "Nessuna fattura estera per questa scelta."));
    if (!righe.length) return;
    l.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (x) => x.fornitore + " · " + x.paese },
      { t: "Numero", v: (x) => x.numero ? x.numero : "non letto" },
      { t: "Data", v: (x) => x.periodo_documento_al === x.data && x.data ? data(x.data) + " · fine periodo" : (x.data ? data(x.data) : "non letta") },
      { t: "Stato", v: (x) => {
        const t = el("span", {});
        if (x.storica) t.append(etichettaGC("storica", "info"));
        if (x.avviso_commercialista) t.append(etichettaGC("da verificare con lo studio", "giallo"));
        if (x.canale_prova) t.append(etichettaGC(x.canale_prova, "info"));
        else if (x.paypal_id) t.append(etichettaGC("pagata con PayPal", "info"));
        else if (x.movimento_id) t.append(etichettaGC("pagata in banca", "info"));
        else if (x.avviso_pagamento) t.append(etichettaGC("pagamento da agganciare", "giallo"));
        if (x.anomalia) t.append(etichettaGC(x.anomalia, "rosso"));
        return t.childNodes.length ? t : ""; } },
      { t: "Tipo", v: (x) => x.servizi === true ? "servizi" : x.servizi === false ? "beni" : "" },
      { t: "Totale", n: true, v: (x) => el("b", {}, importoValuta(x.totale, x.valuta)) },
    ], righe, {
      classe: (x) => x.anomalia ? "rosso" : x.avviso_commercialista ? "giallo" : "",
      dettaglio: async (x, det) => {
      const tb = el("table", { style: "width:100%" }); det.replaceChildren(tb);
      [["Partita IVA estera", x.id_iva], ["Totale", importoValuta(x.totale, x.valuta)],
       ["Imponibile", x.imponibile === null ? "non letto" : importoValuta(x.imponibile, x.valuta)],
       ["IVA esposta", x.imposta === null ? (x.inversione_contabile ? "nessuna (inversione contabile o esente)" : "non letta") : importoValuta(x.imposta, x.valuta)],
       ["Proposta per il commercialista", x.tipo_proposto],
       ["Periodo fatturato nel PDF", x.periodo_documento_dal && x.periodo_documento_al ? data(x.periodo_documento_dal) + " – " + data(x.periodo_documento_al) : ""],
       ["Emissione indicata nel documento", x.periodo_documento_al === x.data && x.data ? "Data di emissione distinta da verificare" : ""],
       ["Ricezione del documento", x.data_ricezione ? data(x.data_ricezione) + (x.fonte_ricezione ? " (" + x.fonte_ricezione + ")" : "") : "Da documentare"],
       ["Promemoria per lo studio", x.data_promemoria_studio ? data(x.data_promemoria_studio) + " · data proposta dal gestionale" : (x.avviso_commercialista ? "Scadenza da verificare" : "")],
       ["Pagamento", x.pagamento || "Da verificare"],
       ["Riferimento ordine", x.ordine_fornitore],
       ["Transazione", x.paypal_id || x.movimento_sumup_codice || (x.movimento_id ? "Movimento banca " + x.movimento_id : "")],
       ["Data addebito", (x.data_carta || x.data_sumup || x.data_paypal || x.data_pagamento) ? data(x.data_carta || x.data_sumup || x.data_paypal || x.data_pagamento) : ""],
       ["Periodo del resoconto", x.periodo_commissioni_dal && x.periodo_commissioni_al ? data(x.periodo_commissioni_dal) + " – " + data(x.periodo_commissioni_al) : ""]].filter(([, v]) => v !== null && v !== undefined && v !== "").forEach(([k, v]) => { const r = el("tr"); r.append(el("td", {}, k), el("td", { style: "overflow-wrap:anywhere" }, v || "")); tb.append(r); });
      if (x.avviso_commercialista) det.append(el("p", { class: "muted" }, "Avviso per il commercialista: " + x.avviso_commercialista));
      const linkProva = (url, testo) => det.append(el("p", {}, el("a", { href: url, target: "_blank", rel: "noopener noreferrer" }, testo)));
      if (x.drive_prova_pagamento) linkProva("https://drive.google.com/open?id=" + encodeURIComponent(x.drive_prova_pagamento), "Apri estratto o resoconto");
      const gmail = "https://mail.google.com/mail/u/" + (x.gmail_casella ? "?authuser=" + encodeURIComponent(x.gmail_casella) : "0/") + "#";
      if (x.gmail_messaggio) linkProva(gmail + "all/" + encodeURIComponent(x.gmail_messaggio), "Apri comunicazione originale");
      const termini = [x.ordine_fornitore, x.numero].filter(Boolean).map((s) => '"' + String(s).replace(/["{}]/g, " ").trim() + '"');
      if (termini.length) linkProva(gmail + "search/" + encodeURIComponent("{" + termini.join(" ") + "}"), "Cerca numero fattura o ordine in Gmail");
      if (x.fornitore) linkProva(gmail + "search/" + encodeURIComponent('"' + String(x.fornitore).replace(/["{}]/g, " ").trim() + '"'), "Cerca la corrispondenza del fornitore");
      if (x.drive_id) det.append(el("a", { href: "https://drive.google.com/file/d/" + encodeURIComponent(x.drive_id) + "/view", target: "_blank", rel: "noopener", class: "m" }, "Apri originale su Drive ›"));
      if (x.paypal_id) {
        const prova = el("p", { class: "muted" }, "Ricerca estratto PayPal…");
        det.append(prova);
        const { data: pagamento, error } = await db.from("paypal_elenco").select("drive_id").eq("transaction_id", x.paypal_id).maybeSingle();
        if (error) prova.textContent = "Lettura dell’estratto PayPal non riuscita.";
        else if (!pagamento || !pagamento.drive_id) prova.textContent = "Estratto PDF PayPal da reperire.";
        else prova.replaceChildren(el("a", { href: "https://drive.google.com/open?id=" + encodeURIComponent(pagamento.drive_id), target: "_blank", rel: "noopener noreferrer" }, "Apri estratto PayPal"));
      }
      },
    }));
  }
  $("fe-anno").addEventListener("change", disegnaEstere);
  $("fe-filtro").addEventListener("change", disegnaEstere);


  // ── Tributi: dovuto (770), pagato con quietanza, residuo e stato per codice e periodo ──
  // Una sola fonte: la vista tributi_dovuto_versato (migrazione 0033). La pagina legge e basta.
  let tributi = [], trSolo = null;
  const COLORE_STATO = { "Pagato (quietanza)": "info", "Pagato in ritardo": "giallo", "Pagato con ravvedimento": "giallo", "Da pagare": "giallo",
    "Scaduto da verificare": "rosso", "Non trovato in archivio": "rosso", "Credito in compensazione": "info",
    "Chiuso con cartella": "info", "In cartella": "rosso" };
  const STATI_DA_GUARDARE = ["Scaduto da verificare", "Non trovato in archivio", "Da pagare", "In cartella"];
  // Pagina Tributi semplice (richiesta del titolare, 19/11/2026): un solo stato per riga, in poche parole; il resto sta nel dettaglio e dietro «Altri dettagli».
  const STATO_BREVE = { "Pagato (quietanza)": "Pagato", "Pagato in ritardo": "In ritardo", "Pagato con ravvedimento": "Ravveduto", "Da pagare": "Da pagare",
    "Scaduto da verificare": "Scaduto", "Non trovato in archivio": "Senza quietanza", "Credito in compensazione": "Credito",
    "Chiuso con cartella": "Con cartella", "In cartella": "In cartella" };
  // «Controllo importo» (0652): dice se la cifra torna, a parte lo stato. Solo i casi che non si spiegano da soli finiscono tra «da guardare».
  const CONTROLLI_DA_GUARDARE = ["pagato in più", "pagato meno del dovuto"];
  const controlloImporto = (x) => (x.fasc && x.fasc.controllo_importo) || "";
  const controlloBreve = (x) => { const c = controlloImporto(x), d = x.fasc && x.fasc.differenza !== null && x.fasc.differenza !== undefined ? Math.abs(Number(x.fasc.differenza)) : null;
    return c === "pagato in più" ? "in più " + euro(d) : c === "pagato meno del dovuto" ? "meno " + euro(d) : c === "pagato in più: dovuto provvisorio" ? "in più (dovuto provvisorio)" : ""; };
  const daGuardare = (x) => Boolean(x.anomalia) || STATI_DA_GUARDARE.includes(x.stato) || CONTROLLI_DA_GUARDARE.includes(controlloImporto(x));
  const ESITO_OK = "Corretto, controllato e pagato";
  const ESITO_OK_ATTESA = "Corretto e pagato: dichiarazione non ancora dovuta";
  const esitoBuono = (e) => e === ESITO_OK || e === ESITO_OK_ATTESA;
  const fascicoloAperto = (x) => x.fasc && x.fasc.natura === "tributo" && ![ESITO_OK, ESITO_OK_ATTESA, "Credito in compensazione"].includes(x.fasc.esito);
  const periodoTributo = (x) => (x.mese ? String(x.mese).padStart(2, "0") + "/" : "") + (x.anno || "senza anno");
  // Che cosa è un codice: dizionario della tabella codici_tributo (migrazione 0249). Etichetta del titolare, altrimenti descrizione dell'Agenzia delle Entrate.
  // Le etichette sono in MAIUSCOLO: si riscrivono in minuscolo con la prima lettera maiuscola, tenendo maiuscole le sigle (IRPEF, IVA, IMU, TARI…).
  let descrCodici = new Map();
  const SIGLE = /\b(irpef|ires|irap|iva|imu|tari|tares|tasi|tefa|inps|inail|tosap|cosap|isa|zes|dpr|dlgs|d\.lgs|dl|icp|dpa|cimp|tfr|ue|ris|dm10|dmra|cig)\b/gi;
  const frase = (s) => {
    s = String(s || "").replace(/\s+/g, " ").trim();
    if (!s || s !== s.toUpperCase()) return s;
    s = s.toLowerCase().replace(SIGLE, (m) => m.toUpperCase());
    return s.charAt(0).toUpperCase() + s.slice(1);
  };
  const descrizioneCodice = (c) => descrCodici.get(String(c || "")) || "";
  async function caricaTributi() {
    // Una sola fonte: la vista tributi_pagina (migrazione 0661) dà già il fascicolo (fasc), la cartella esattoriale abbinata (cartella),
    // lo stato con la cartella (stato; stato_archivio è quello di prima) e la descrizione del codice. Niente unioni nel telefono.
    const rt = await tutteLePagine(() => db.from("tributi_pagina").select("*").order("sezione").order("codice").order("anno").order("mese"));
    if (rt.error) { avviso("Lettura non riuscita: " + rt.error.message); return; }
    tributi = rt.data || [];
    descrCodici = new Map();
    tributi.forEach((x) => { const t = frase(x.descrizione_codice); if (t && !descrCodici.has(x.codice)) descrCodici.set(x.codice, t); });
    const anni = [...new Set(tributi.map((x) => x.anno))].sort((a, b) => (b || 0) - (a || 0));
    const sel = $("tr-anno"); const prima = sel.value; sel.replaceChildren();
    anni.forEach((a) => sel.append(el("option", { value: a === null ? "" : a }, a === null ? "Senza anno" : "Anno " + a)));
    if ([...sel.options].some((o) => o.value === prima)) sel.value = prima;
    const st = $("tr-stato"); const primaSt = st.value; st.replaceChildren();
    st.append(el("option", { value: "" }, "Tutti gli stati"), el("option", { value: "guardare" }, "Da guardare"), el("option", { value: "fascicolo" }, "Fascicolo da completare"));
    [...new Set(tributi.map((x) => x.stato))].sort().forEach((s) => st.append(el("option", { value: s }, STATO_BREVE[s] || s)));
    if ([...st.options].some((o) => o.value === primaSt)) st.value = primaSt;
    trSolo = null; const kp = chiavePratica("tributi"); if (kp) trPratica(kp); else disegnaTributi();
  }
  // #/s5/tributi/<codice>: codice del tributo, numero della cartella abbinata o parola della descrizione. Solo lettura.
  function trPratica(k) {
    const att = { chiave: k, trova: (x) => (x.codice && String(x.codice) === k) || (x.cartella && String(x.cartella.numero_cartella || "").startsWith(k)) || (descrizioneCodice(x.codice) || "").toLowerCase().includes(k.toLowerCase()) };
    if (!tributi.some(att.trova)) { disegnaTributi(); nessunaPratica(k); return; }
    trSolo = att; conPratica(att, disegnaTributi);
  }
  function rigaCalcolo(t, etichetta, importo, fonte, apri) {
    const tr = el("tr"), voce = el("td", { style: "overflow-wrap:anywhere" }, etichetta);
    if (fonte) voce.append(el("div", { class: "muted", style: "font-size:.82rem" }, fonte));
    const cella = el("td", { class: "n", style: "vertical-align:top" });
    if (apri) {
      const b = el("button", { type: "button", class: "small sec", title: "Tocca per vedere la quietanza" }, importo + " ›");
      cella.append(b);
      const dove = el("td", { colspan: "2", hidden: "" }), tr2 = el("tr"); tr2.append(dove);
      b.addEventListener("click", (e) => { e.stopPropagation(); apri(dove); });
      tr.append(voce, cella); t.append(tr, tr2); return;
    }
    cella.append(importo);
    tr.append(voce, cella); t.append(tr);
  }
  // Tocco sull'importo pagato: elenco delle quietanze (protocollo, data, importo) con il PDF su Drive
  async function mostraQuietanze(x, dove) {
    if (!dove.hidden) { dove.hidden = true; return; }
    dove.hidden = false; dove.replaceChildren(el("p", { class: "muted" }, "Cerco le quietanze…"));
    const prot = x.protocolli || [];
    const { data: f24, error } = prot.length ? await db.from("f24_unici").select("documento_id,protocollo,data_versamento,totale_debito,totale_credito,saldo").in("protocollo", prot) : { data: [], error: null };
    if (error) { dove.replaceChildren(el("p", { class: "msg" }, "Lettura non riuscita: " + error.message)); return; }
    const ids = (f24 || []).map((r) => r.documento_id).filter(Boolean);
    const { data: pos } = ids.length ? await db.from("documenti_posizioni").select("documento_id,drive_id").in("documento_id", ids) : { data: [] };
    const drive = new Map((pos || []).map((r) => [r.documento_id, r.drive_id]));
    dove.replaceChildren();
    if (!(f24 || []).length) { dove.append(el("p", { class: "muted" }, "Nessuna quietanza trovata per i protocolli di questo tributo.")); return; }
    f24.forEach((r) => {
      const box = el("div", { class: "card", style: "margin:.3rem 0" });
      box.append(el("div", {}, "Quietanza " + r.protocollo + " · versata il " + data(r.data_versamento)),
        el("div", { class: "muted" }, "Debito " + euro(r.totale_debito) + " · credito " + euro(r.totale_credito) + " · saldo " + euro(r.saldo)),
        el("div", { class: "muted" }, "Con il protocollo dell'Agenzia delle Entrate il pagamento è eseguito."));
      const id = drive.get(r.documento_id);
      if (id) box.append(el("a", { href: "https://drive.google.com/file/d/" + encodeURIComponent(id) + "/view", target: "_blank", rel: "noopener", class: "m" }, "Apri la quietanza su Drive ›"));
      else box.append(el("div", { class: "muted" }, "Il file della quietanza non è collegato a Drive."));
      dove.append(box);
    });
  }
  function bloccoFascicolo(x, box) {
    const f = x.fasc; if (!f || f.natura !== "tributo") return;
    const spunta = (ok, testo) => el("li", { style: "list-style:none" }, (ok ? "✅ " : "❌ ") + testo);
    const c = el("div", { class: "card", style: "margin:.5rem 0" });
    c.append(el("h4", { style: "margin:0 0 .3rem" }, "Fascicolo del tributo"), el("ul", { style: "margin:0;padding:0" },
      spunta(f.f24_presente, "F24 con quietanza " + (f.f24_presente ? "presente" : "mancante")),
      f.fonte_non_ancora_dovuta
        ? el("li", { style: "list-style:none" }, "⏳ Fonte originaria (" + f.fonte_attesa + "): non ancora dovuta. Si presenta entro il " + data(f.fonte_termine) + "; solo dopo si chiede. Per ora si controlla l'F24 del commercialista contro la quietanza.")
        : f.fonte_attesa === "modello F24 del commercialista" ? spunta(f.dichiarazione_presente, "Modello F24 della commercialista " + (f.dichiarazione_presente ? "presente" : "mancante"))
        : spunta(f.dichiarazione_presente, "Fonte originaria (" + f.fonte_attesa + ") " + (f.dichiarazione_presente ? "presente" : "mancante" + (f.fonte_termine ? " (termine chiuso il " + data(f.fonte_termine) + ")" : "") + (f.fonte_dovuto ? ": il dovuto oggi viene da «" + f.fonte_dovuto + "», che dichiara ma non è la fonte" : ""))),
      spunta(f.estratto_presente, "Riga di estratto conto " + (f.estratto_presente ? "trovata (stesso importo e data di incasso)" : "non trovata"))));
    // Ravvedimento: sì/no e avviso se il pagamento è in ritardo o maggiore del dovuto senza ravvedimento
    const ravv = Boolean(f.ravvedimento_registrato || f.ravvedimento_rilevato);
    const inRitardo = /ritardo|ravvedimento/i.test(x.stato || "") || (x.pagato !== null && x.dovuto !== null && Number(x.pagato) > Number(x.dovuto) + 0.005);
    if (x.pagato !== null) c.append(ravv
      ? el("p", { class: "msg ok" }, "✅ Ravvedimento: SÌ" + (f.ravv_sanzione !== null && f.ravv_sanzione !== undefined ? " (sanzione " + euro(f.ravv_sanzione || 0) + ", interessi " + euro(f.ravv_interessi || 0) + ")" : "") + ". Resta in archivio per i controlli sulle cartelle esattoriali.")
      : inRitardo
        ? el("p", { class: "msg" }, "⚠️ Ravvedimento: NO. Il pagamento è in ritardo o maggiore del dovuto e non risulta ravveduto: possibile sanzione, da controllare con la commercialista.")
        : el("p", { class: "muted" }, "Ravvedimento: non serve (pagato entro la scadenza, quietanza con protocollo dell'Agenzia delle Entrate)."));
    c.append(el("p", { class: esitoBuono(f.esito) ? "msg ok" : "msg" }, "Esito: " + f.esito + "."));
    const salva = async (campi) => {
      const { error } = await db.rpc("tributo_fascicolo_salva", { p_sezione: x.sezione, p_codice: x.codice, p_anno: x.anno, p_mese: x.mese,
        p_via: campi.via ?? f.via ?? null, p_stato: campi.stato ?? f.fonte_stato, p_documento: campi.documento ?? f.documento ?? null, p_nota: campi.nota ?? f.nota_fascicolo ?? null,
        p_ravvedimento: campi.ravvedimento ?? f.ravvedimento_registrato, p_sanzione: campi.sanzione ?? f.ravv_sanzione ?? null, p_interessi: campi.interessi ?? f.ravv_interessi ?? null, p_ravv_nota: campi.ravv_nota ?? f.ravvedimento_nota ?? null });
      if (error) { avviso(error.message); return false; } avviso("Fascicolo salvato.", true); await caricaTributi(); return true;
    };
    const soloModello = f.fonte_attesa === "modello F24 del commercialista";
    if (!f.dichiarazione_presente && !f.fonte_non_ancora_dovuta && soloModello) {
      // Per questi tributi la fonte è il modello F24 della commercialista: non si chiede al titolare, arriva dalla posta e si collega da solo.
      c.append(el("p", { class: "muted" }, "Manca il modello F24 della commercialista per questo periodo. Appena arriva dalla posta viene letto e collegato da solo."));
    } else if (!f.dichiarazione_presente && !f.fonte_non_ancora_dovuta) {
      c.append(el("p", {}, "Termine di presentazione chiuso e fonte originaria mancante. Come la procuriamo?"));
      const vie = [["scaricare_dal_sito", "La scarico dal sito (cassetto fiscale)"], ["chiedere_commercialista", "La chiedo alla commercialista"], ["in_possesso", "Ce l'ho io: la carico"]];
      const r = el("div", { class: "row" });
      vie.forEach(([v, t]) => { const b = el("button", { type: "button", class: "small " + (f.via === v ? "" : "sec") }, (f.via === v ? "✓ " : "") + t); b.addEventListener("click", () => salva({ via: v, stato: "richiesta" })); r.append(b); });
      c.append(r);
      if (f.via) c.append(el("p", { class: "muted" }, ({ scaricare_dal_sito: "Da scaricare dal cassetto fiscale (Agenzia delle Entrate).", chiedere_commercialista: "Da chiedere alla commercialista.", in_possesso: "Mettila nella cartella Drive «00 DA LEGGERE», poi scrivi qui il nome del file." })[f.via] + " Resta «richiesta» finché non segni il documento come caricato."));
      const doc = el("input", { type: "text", placeholder: "Nome del documento ricevuto o caricato (es. IRAP 2024.pdf)", value: f.documento || "", autocomplete: "off", "aria-label": "Documento ricevuto" });
      const bc = el("button", { type: "button", class: "small" }, "Segna la fonte come ricevuta"); bc.addEventListener("click", () => salva({ stato: "caricata", documento: doc.value }));
      c.append(doc, bc);
    } else if (f.documento) c.append(el("p", { class: "muted" }, "Fonte registrata: " + f.documento + "."));
    if (f.pagato !== null && (/maggiore|ritardo/.test(f.esito) || f.ravvedimento_registrato)) {
      c.append(el("p", {}, f.ravvedimento_registrato ? "Ravvedimento registrato (sanzione " + euro(f.ravv_sanzione || 0) + ", interessi " + euro(f.ravv_interessi || 0) + "): resta in archivio per i controlli sulle cartelle esattoriali." : "Se il versamento è stato ravveduto, registralo: serve per i controlli futuri sulle cartelle esattoriali."));
      const sz = el("input", { type: "text", inputmode: "decimal", placeholder: "Sanzione pagata", value: f.ravv_sanzione ?? "", "aria-label": "Sanzione" }), it = el("input", { type: "text", inputmode: "decimal", placeholder: "Interessi pagati", value: f.ravv_interessi ?? "", "aria-label": "Interessi" });
      const nt = el("input", { type: "text", placeholder: "Nota (es. F24 della sanzione, protocollo)", value: f.ravvedimento_nota || "", autocomplete: "off", "aria-label": "Nota ravvedimento" });
      const num2 = (v) => (v.trim() === "" ? null : Number(v.replace(",", ".")));
      const br = el("button", { type: "button", class: "small" }, f.ravvedimento_registrato ? "Aggiorna il ravvedimento" : "Registra il ravvedimento");
      br.addEventListener("click", () => salva({ ravvedimento: true, sanzione: num2(sz.value), interessi: num2(it.value), ravv_nota: nt.value }));
      c.append(el("div", { class: "row" }, sz, it), nt, br);
    }
    box.append(c);
  }
  function dettaglioTributoCompleto(x, box) {
    const t = el("table", { style: "width:100%" }); box.replaceChildren(t);
    const dc = descrizioneCodice(x.codice);
    if (dc) box.prepend(el("p", { style: "margin:.2rem 0 .5rem" }, "Che cosa è: " + dc.replace(/\.$/, "") + "."));
    const h = el("tr"); h.append(el("th", {}, "Voce e fonte"), el("th", { class: "n" }, "Importo")); t.append(h);
    rigaCalcolo(t, "Dovuto", x.dovuto === null ? "manca" : euro(x.dovuto), x.dovuto === null ? (x.dovuto_mancante || "le sanzioni e gli interessi non hanno un dovuto proprio") : x.fonte_dovuto + " · " + x.righi_770 + (x.righi_770 === 1 ? " rigo" : " righi"));
    rigaCalcolo(t, "Pagato con quietanza", x.pagato === null ? "nessuna quietanza" : euro(x.pagato),
      x.pagato === null ? "nessuna quietanza in archivio per questo codice e periodo" : x.quietanze + (x.quietanze === 1 ? " quietanza " : " quietanze ") + (x.protocolli || []).join(", ") + " · versato il " + data(x.ultimo_versamento) + (x.primo_versamento !== x.ultimo_versamento ? " (dal " + data(x.primo_versamento) + ")" : "") + " · quietanza con protocollo dell'Agenzia delle Entrate: pagato",
      x.pagato === null ? null : (dove) => mostraQuietanze(x, dove));
    if (x.modelli) rigaCalcolo(t, x.modelli === 1 ? "Modello F24 del commercialista" : x.modelli + " modelli F24 del commercialista", x.dovuto_modello === null ? "discordanti" : euro(x.dovuto_modello),
      (x.modelli > 1 ? "importi dei modelli: " + (x.modello_importi || []).map(euro).join(" · ") + ". " : "") + "Il modello dichiara, non prova il pagamento." + (x.modello_diverso_dal_770 ? " Diverso dal 770: vale il 770." : ""));
    if (controlloImporto(x)) rigaCalcolo(t, "La cifra torna?", controlloImporto(x) === "torna" ? "sì" : x.fasc.differenza === null || x.fasc.differenza === undefined ? "no" : (Number(x.fasc.differenza) > 0 ? "+" : "−") + euro(Math.abs(Number(x.fasc.differenza))),
      ({ "torna": "il pagato è uguale al dovuto", "pagato senza dovuto": "c'è la quietanza ma non il dovuto (manca la dichiarazione o il modello)", "pagato meno del dovuto": "la quietanza è inferiore al dovuto", "pagato in più (ravvedimento)": "il di più è atteso: ravvedimento (interessi e sanzioni)", "pagato in più: dovuto provvisorio": "il dovuto viene dal modello F24 del commercialista e può essere incompleto: confrontare con la dichiarazione", "pagato in più": "pagato più del dovuto senza un ravvedimento che lo spieghi" })[controlloImporto(x)] || "");
    if (x.residuo !== null) rigaCalcolo(t, (x.stato_archivio || x.stato) === "Non trovato in archivio" ? "Senza quietanza in archivio" : "Residuo", euro(x.residuo), "dovuto meno pagato con quietanza, mai sotto zero");
    if (x.cartella) {
      const c = x.cartella;
      rigaCalcolo(t, "Cartella esattoriale", euro(c.importo), "cartella n. " + c.numero_cartella + (c.ente_creditore ? " (" + c.ente_creditore + ")" : "") + ", riga " + c.riga + ", codice " + c.codice_ruolo
        + " · " + (c.ha_ricevuta ? "pagata il " + data(c.data_pagamento) + (c.importo_pagato !== null ? ", " + euro(c.importo_pagato) + " in tutto" : "") + ": ricevuta in archivio"
          : c.pagata && c.pagato_portale !== null && c.pagato_portale !== undefined ? "pagata per intero secondo il portale della riscossione al " + data(c.data_portale) + (c.rateizzata ? ", con rateizzazione" : "")
            + " (pagato " + euro(c.pagato_portale) + (Number(c.sgravio_portale) > 0 ? ", sgravato " + euro(c.sgravio_portale) : "") + ")" + (Number(c.residuo_portale) > 0 ? "; restano " + euro(c.residuo_portale) + " di interessi o oneri" : "")
          : c.pagata ? "chiusa: il portale della riscossione dice residuo zero (pagata o annullata, la ricevuta non è in archivio)" : "non risulta pagata")
        + " · abbinata per anno, codice e importo");
    }
    if (x.versato_dichiarato !== null) rigaCalcolo(t, "Versato dichiarato nel 770", euro(x.versato_dichiarato), (x.data_dichiarata ? "data dichiarata " + data(x.data_dichiarata) : "") + (x.interessi_dichiarati !== null ? " · di cui interessi " + euro(x.interessi_dichiarati) : ""));
    if (x.compensato !== null) rigaCalcolo(t, "Usato in compensazione (credito)", euro(x.compensato), "righe a credito delle quietanze");
    if (x.sanzione !== null) rigaCalcolo(t, "Sanzione di ravvedimento", euro(x.sanzione), "codice " + x.codici_sanzione + " nella stessa delega e per lo stesso periodo");
    if (x.scarto !== null) {
      const ecc = Number(x.pagato) - Number(x.dovuto);
      rigaCalcolo(t, "Pagato meno dovuto", euro(ecc), "confronto al centesimo (solo codice 1040)");
      if (x.interessi_calcolati !== null) rigaCalcolo(t, "Interessi legali calcolati", euro(x.interessi_calcolati), "dalla scadenza " + data(x.scadenza) + " al versamento " + data(x.ultimo_versamento));
      if (x.interessi_cumulati !== null) rigaCalcolo(t, "Interessi cumulati al tributo", euro(x.interessi_cumulati), "eccedenza uguale agli interessi legali: accettata");
      rigaCalcolo(t, "Scarto", euro(x.scarto), Number(x.scarto) === 0 ? "nessuno scarto" : (x.interessi_calcolati !== null ? "l'eccedenza non coincide con gli interessi legali: da guardare" : "pagato e dovuto non coincidono: da guardare"));
    }
    const note = [];
    if (x.scadenza) note.push("Scadenza " + data(x.scadenza) + ".");
    if (x.ravvedimento) note.push("Ravvedimento: risulta da " + x.ravvedimento_fonte + ".");
    if (x.periodo_dedotto) note.push("Periodo ricavato dalla rata dell'F24 (00/mese) e dalla data di versamento: l'F24 delle addizionali riporta l'anno d'imposta, non il mese.");
    if (x.anomalia) note.push("Da guardare: " + x.anomalia + ".");
    if (note.length) box.append(el("p", { class: "muted" }, note.join(" ")));
    bloccoFascicolo(x, box);
  }
  function dettaglioTributo(x, box) {
    box.replaceChildren();
    const t = el("table", { style: "width:100%" }); box.append(t);
    rigaCalcolo(t, "Dovuto", x.dovuto === null ? "manca" : euro(x.dovuto));
    rigaCalcolo(t, "Pagato", x.pagato === null ? "nessuna quietanza" : euro(x.pagato), null, x.pagato === null ? null : (dove) => mostraQuietanze(x, dove));
    if (x.residuo !== null && x.stato !== "Credito in compensazione") rigaCalcolo(t, "Residuo", euro(x.residuo));
    if (x.scadenza) rigaCalcolo(t, "Scadenza", data(x.scadenza));
    // Il resto (che cosa è il codice, fonti, calcoli, fascicolo, ravvedimento) sta dietro il tasto; si apre da solo se la riga richiede un'azione.
    const altro = el("div", { hidden: "" });
    const apri = (aperto) => { altro.hidden = !aperto; b.textContent = aperto ? "Nascondi i dettagli" : "Altri dettagli"; if (aperto && !altro.childNodes.length) dettaglioTributoCompleto(x, altro); };
    const b = pulsanteGC("Altri dettagli", () => apri(altro.hidden), "small sec");
    box.append(el("div", { class: "row" }, b), altro);
    if (daGuardare(x) || fascicoloAperto(x)) apri(true);
  }
  function disegnaTributi() {
    const a = $("tr-anno").value, st = $("tr-stato").value, q = $("tr-cerca").value.trim().toLowerCase();
    const anno = trSolo ? tributi.filter(trSolo.trova) : tributi.filter((x) => String(x.anno === null ? "" : x.anno) === a);
    const pillBox = $("tr-pill"); pillBox.replaceChildren();
    [["", "Tutti", anno.length], ["guardare", "Da guardare", anno.filter(daGuardare).length], ["fascicolo", "Fascicolo da completare", anno.filter(fascicoloAperto).length]].forEach(([v, nome, n]) => {
      const b = el("button", { type: "button", class: !trSolo && st === v ? "on" : "" }, nome + " " + n);
      b.addEventListener("click", () => { $("tr-stato").value = v; trSolo = null; disegnaTributi(); });
      pillBox.append(b);
    });
    const righe = anno.filter((x) => trSolo || (!st || (st === "guardare" ? daGuardare(x) : st === "fascicolo" ? fascicoloAperto(x) : x.stato === st)) && (!q || ((x.codice || "") + " " + descrizioneCodice(x.codice)).toLowerCase().includes(q)))
      .sort((x, y) => (x.mese || 99) - (y.mese || 99) || String(x.codice || "").localeCompare(String(y.codice || "")));
    const somma = (campo) => { const v = righe.filter((x) => x[campo] !== null); return v.length ? euro(v.reduce((s, x) => s + Number(x[campo]), 0)) : "manca"; };
    $("tr-dovuto").textContent = somma("dovuto");
    $("tr-pagato").textContent = somma("pagato");
    $("tr-guardare").textContent = righe.filter(daGuardare).length;
    const l = $("tr-lista"); l.replaceChildren();
    if (trSolo) { const bt = el("button", { type: "button", class: "small sec" }, "Togli il filtro"); bt.addEventListener("click", () => { trSolo = null; disegnaTributi(); }); l.append(el("div", { class: "msg" }, "Pratica " + trSolo.chiave + ": " + righe.length + (righe.length === 1 ? " riga " : " righe "), bt)); }
    if (!righe.length) l.append(el("p", { class: "muted" }, "Nessuna riga per questa scelta."));
    if (!righe.length) return;
    const coloreT = (x) => x.anomalia ? "rosso" : COLORE_STATO[x.stato] || "";
    l.append(tabellaGC([
      { t: "Codice e periodo", forte: true, v: (x) => { const t = el("div", {}, (x.codice ? "Codice " + x.codice : x.sezione) + " · " + periodoTributo(x) + (x.natura !== "tributo" ? " · " + x.natura : ""));
        const dc = descrizioneCodice(x.codice);
        if (dc) t.append(el("div", { class: "muted", style: "font-weight:400;font-size:.9rem" }, dc.length > 40 ? dc.slice(0, 38).trimEnd() + "…" : dc));
        return t; } },
      { t: "Stato", v: (x) => x.anomalia ? etichettaGC("Da guardare", "rosso")
        : fascicoloAperto(x) ? etichettaGC(x.fasc.esito, /inferiore|Manca la fonte|Manca la quietanza/.test(x.fasc.esito) ? "rosso" : "giallo")
        : (() => { const w = el("span", {}, etichettaGC(STATO_BREVE[x.stato] || x.stato, COLORE_STATO[x.stato] || "neutro")), cb = controlloBreve(x); if (cb) w.append(" ", etichettaGC(cb, CONTROLLI_DA_GUARDARE.includes(controlloImporto(x)) ? "giallo" : "neutro")); return w; })() },
      { t: "Dovuto", n: true, v: (x) => x.stato === "Credito in compensazione" ? "" : x.natura === "tributo" ? (x.dovuto === null ? "manca" : euro(x.dovuto)) : "" },
      { t: "Pagato", n: true, v: (x) => x.stato === "Credito in compensazione" ? "credito " + euro(x.compensato) : el("b", {}, x.pagato === null ? "nessuna quietanza" : euro(x.pagato)) },
      { t: "Residuo", n: true, v: (x) => x.residuo !== null && x.stato !== "Credito in compensazione" ? euro(x.residuo) : "" },
    ], righe, { classe: (x) => { const c = coloreT(x); return c === "rosso" || c === "giallo" ? c : ""; }, dettaglio: (x, det) => dettaglioTributo(x, det) }));
  }
  $("tr-anno").addEventListener("change", () => { trSolo = null; disegnaTributi(); });
  $("tr-stato").addEventListener("change", () => { trSolo = null; disegnaTributi(); });
  $("tr-cerca").addEventListener("input", () => { trSolo = null; disegnaTributi(); });
  $("tr-filtri-b").addEventListener("click", () => document.querySelector(".tr-barra").classList.toggle("aperto"));
  $("tr-aiuto-b").addEventListener("click", () => { const a = $("tr-aiuto"); a.hidden = !a.hidden; $("tr-aiuto-b").textContent = a.hidden ? "Come si legge" : "Nascondi"; });

  // ── 770 ───────────────────────────────────────────────────────────────────
  let dich770 = [];
  const COLORE_770 = { "pagato": "info", "in ritardo, ravveduto": "giallo", "in ritardo senza ravvedimento": "rosso", "non versato": "rosso", "F24 non trovato": "rosso", "F24 con periodo diverso": "giallo", "F24 non ancora scaricato": "" };
  async function carica770() {
    const { data: d, error } = await db.from("dichiarazioni_770_elenco").select("*").order("anno_imposta", { ascending: false }).order("data_invio");
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    dich770 = d || [];
    const anni = [...new Set(dich770.map((x) => x.anno_imposta))];
    const sel = $("d770-anno"); const prima = sel.value; sel.replaceChildren();
    anni.forEach((a) => { const n = dich770.filter((x) => x.anno_imposta === a).reduce((s, x) => s + Number(x.da_guardare), 0); sel.append(el("option", { value: a }, "Imposta " + a + " (770/" + (a + 1) + ")" + (n ? " · " + n + " da guardare" : ""))); });
    if (prima && anni.map(String).includes(prima)) sel.value = prima;
    await disegna770();
  }
  async function disegna770() {
    const a = Number($("d770-anno").value); if (!a) return;
    const l = $("d770-dich"); l.replaceChildren();
    const dichiarazioni = dich770.filter((x) => x.anno_imposta === a);
    if (dichiarazioni.length) l.append(tabellaGC([
      { t: "Dichiarazione", forte: true, v: (x) => { const t = el("span", {}, "Dichiarazione " + x.identificativo); if (Number(x.da_guardare)) t.append(etichettaGC(x.da_guardare + " da guardare", "rosso")); return t; } },
      { t: "Invio", v: (x) => data(x.data_invio) },
      { t: "Quadri", v: (x) => x.quadri || "" },
      { t: "Righi", n: true, v: (x) => x.righi },
      { t: "Pagati", n: true, v: (x) => x.pagati },
    ], dichiarazioni, { classe: (x) => Number(x.da_guardare) ? "rosso" : "" }));
    let q = db.from("controllo_770").select("*").eq("anno_imposta", a).eq("sostituito", false).order("anno").order("mese").order("tributo").order("identificativo").order("quadro").order("modulo").order("n");
    if ($("d770-filtro").value === "guardare") q = q.neq("esito", "pagato");
    const { data: d, error } = await tutteLePagine(() => q);
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    const lr = $("d770-righi"); lr.replaceChildren();
    if (!(d || []).length) { lr.append(el("p", { class: "muted" }, "Nessun rigo da guardare per quest'anno.")); return; }
    lr.append(tabellaGC([
      { t: "Tributo", forte: true, v: (x) => { const b = el("button", { type: "button", class: "small sec", title: "Apri la dichiarazione inviata" }, x.tributo + " · " + String(x.mese).padStart(2, "0") + "/" + x.anno + " ›"); b.addEventListener("click", () => apri770Dichiarazione(x)); return b; } },
      { t: "Esito", v: (x) => etichettaGC(x.esito, COLORE_770[x.esito] || "neutro") },
      { t: "Scadenza", v: (x) => data(x.scadenza) },
      { t: "Nel 770", v: (x) => (x.data_versamento ? "versato il " + data(x.data_versamento) : "nessun versamento") + (x.ravvedimento ? " (ravvedimento)" : "") },
      { t: "F24", v: (x) => x.f24_data ? "F24 del " + data(x.f24_data) + " " + euro(x.f24_importo) + (x.data_diversa ? " · data diversa dal 770" : "") + (x.importo_diverso ? " · importo diverso" : "") + (x.f24_metodo && x.f24_metodo !== "stesso periodo e importo" ? " · " + x.f24_metodo : "") : "" },
      { t: "Importo", n: true, v: (x, apri) => { const b = el("button", { type: "button", class: "small sec", title: "Tocca per vedere la quietanza" }, (x.versato === null ? "ritenute " + euro(x.ritenute) : euro(x.versato)) + " ›"); b.addEventListener("click", apri); return b; } },
    ], d, { classe: (x) => { const c = COLORE_770[x.esito] || ""; return c === "rosso" || c === "giallo" ? c : ""; }, dettaglio: dettaglio770 }));
  }
  // Tocco sul codice tributo: apre su Drive il PDF del quadro del 770 inviato che contiene il rigo
  async function apri770Dichiarazione(x) {
    const { data: qd, error } = await db.from("d770_quadri").select("documento_id, dichiarazioni_770!inner(identificativo)").eq("quadro", x.quadro).eq("modulo", x.modulo).eq("dichiarazioni_770.identificativo", x.identificativo).limit(1);
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    const doc = (qd || [])[0] && qd[0].documento_id;
    const { data: pos } = doc ? await db.from("documenti_posizioni").select("drive_id").eq("documento_id", doc).limit(1) : { data: [] };
    const id = (pos || [])[0] && pos[0].drive_id;
    if (!id) { avviso("Il file della dichiarazione non è collegato a Drive."); return; }
    window.open("https://drive.google.com/file/d/" + encodeURIComponent(id) + "/view", "_blank", "noopener");
  }
  // Tocco sull'importo: tutte le quietanze dello stesso tributo e periodo, con il PDF su Drive
  async function dettaglio770(x, box) {
    box.replaceChildren(el("p", { class: "muted" }, "Cerco le quietanze…"));
    let righeF = [];
    if (/^38/.test(x.tributo)) { if (x.f24_protocollo) { const { data: u } = await db.from("f24_unici").select("id,protocollo,data_versamento,documento_id").eq("protocollo", x.f24_protocollo); righeF = (u || []).map((f) => ({ f, debito: x.f24_importo })); } }
    else {
      const { data: rr, error } = await db.from("f24_righe").select("f24_id,debito").eq("codice", x.tributo).eq("mese", x.mese).eq("anno", x.anno).gt("debito", 0);
      if (error) { box.replaceChildren(el("p", { class: "msg" }, "Lettura non riuscita: " + error.message)); return; }
      const ids = [...new Set((rr || []).map((r) => r.f24_id))];
      const { data: u } = ids.length ? await db.from("f24_unici").select("id,protocollo,data_versamento,documento_id").in("id", ids) : { data: [] };
      const per = new Map((u || []).map((f) => [f.id, f]));
      righeF = (rr || []).filter((r) => per.has(r.f24_id)).map((r) => ({ f: per.get(r.f24_id), debito: r.debito })).sort((a, b) => String(a.f.data_versamento).localeCompare(String(b.f.data_versamento)));
    }
    const docs = righeF.map((r) => r.f.documento_id).filter(Boolean);
    const { data: pos } = docs.length ? await db.from("documenti_posizioni").select("documento_id,drive_id").in("documento_id", docs) : { data: [] };
    const drive = new Map((pos || []).map((r) => [r.documento_id, r.drive_id]));
    box.replaceChildren();
    if (!righeF.length) { box.append(el("p", { class: "muted" }, "Nessuna quietanza trovata per questo tributo e periodo.")); return; }
    const tot = righeF.reduce((s, r) => s + Number(r.debito), 0);
    if (righeF.length > 1) box.append(el("p", {}, righeF.length + " versamenti per lo stesso tributo e periodo, in tutto " + euro(tot) + ". Questo rigo del 770 ne dichiara " + euro(x.versato === null ? x.ritenute : x.versato) + "."));
    righeF.forEach((r) => {
      const c = el("div", { class: "card", style: "margin:.3rem 0" });
      c.append(el("div", {}, "Quietanza " + r.f.protocollo + " · versata il " + data(r.f.data_versamento) + " · " + euro(r.debito)));
      const id = drive.get(r.f.documento_id);
      if (id) c.append(el("a", { href: "https://drive.google.com/file/d/" + encodeURIComponent(id) + "/view", target: "_blank", rel: "noopener", class: "m" }, "Apri la quietanza su Drive ›"));
      else c.append(el("div", { class: "muted" }, "Il file della quietanza non è collegato a Drive."));
      box.append(c);
    });
  }

  // ── Caricamento manuale di fatture XML / ZIP (funzione fatture-carica) ──
  const bytesInBase64 = (buf) => { let b = ""; const u = new Uint8Array(buf); for (let i = 0; i < u.length; i += 0x8000) b += String.fromCharCode.apply(null, u.subarray(i, i + 0x8000)); return btoa(b); };
  $("fc-avvia").addEventListener("click", async () => {
    const files = [...$("fc-file").files]; const out = $("fc-esito");
    if (!files.length) { out.textContent = "Scegli almeno un file XML o ZIP."; return; }
    $("fc-avvia").disabled = true; out.textContent = "Preparo i file…";
    try {
      const voci = [];
      for (const f of files) {
        if (/\.zip$/i.test(f.name)) {
          if (!window.JSZip) throw new Error("lettore ZIP non caricato: ricaricate la pagina");
          const z = await window.JSZip.loadAsync(await f.arrayBuffer());
          for (const nome of Object.keys(z.files)) { if (z.files[nome].dir || !/\.xml$/i.test(nome)) continue; voci.push({ nome: nome.split("/").pop(), leggi: () => z.files[nome].async("arraybuffer") }); }
        } else voci.push({ nome: f.name, leggi: () => f.arrayBuffer() });
      }
      if (!voci.length) { out.textContent = "Nessun file XML trovato."; $("fc-avvia").disabled = false; return; }
      const nuoveImpronte = new Set();
      const conteggio = {}; const problemi = []; let fatti = 0;
      for (let i = 0; i < voci.length; i += 4) {
        const gruppo = await Promise.all(voci.slice(i,i+4).map(async v => {
          const bytes = await v.leggi();
          const digest = new Uint8Array(await crypto.subtle.digest("SHA-256",bytes));
          const impronta = Array.from(digest,b => b.toString(16).padStart(2,"0")).join("");
          return {nome:v.nome,base64:bytesInBase64(bytes),impronta};
        }));
        const r = await chiamaFunzione("fatture-carica", {file:gruppo.map(({nome,base64}) => ({nome,base64}))});
        (r.esiti || []).forEach((e, indice) => {
          conteggio[e.esito] = (conteggio[e.esito] || 0) + 1;
          if (e.esito === "letto" && gruppo[indice]) nuoveImpronte.add(gruppo[indice].impronta);
          if (!["letto","gia_presente"].includes(e.esito) && e.motivo) problemi.push(e.nome + ": " + e.motivo);
        });
        fatti += gruppo.length; out.textContent = "Letti " + fatti + " di " + voci.length + "…";
      }
      out.textContent = voci.length + " file: " + Object.entries(conteggio).map(([k, n]) => n + " " + k.replace(/_/g, " ")).join(", ") + "." + (problemi.length ? " Da vedere: " + problemi.slice(0, 5).join(" · ") + (problemi.length > 5 ? " (+" + (problemi.length - 5) + ")" : "") : "");
      await caricaMesi();
      if (nuoveImpronte.size) {
        const {data:pendenti,error} = await db.rpc("lotti_pendenti_import",{p_impronte:[...nuoveImpronte]});
        if (error) out.append(" Impossibile verificare i prodotti da decidere. Apri Fornitori e dizionario.");
        else if (lista(pendenti).length) {
          const apri = pulsanteGC("Decidi i prodotti di queste fatture (" + pendenti.length + ")", () => {
            asImportati = new Set(pendenti);
            ricorda("associa_modo","prodotti"); location.hash = "#/s14/associa";
          }, "small");
          out.append(" ",apri);
        }
      }
    } catch (err) { out.textContent = "Non riuscito: " + err.message; }
    $("fc-avvia").disabled = false;
  });

  // ── Cedolini ──────────────────────────────────────────────────────────────
  // I periodi di rapporto si ricavano dagli eventi letti dai documenti (vista rapporto_eventi): assunzione (con data fine se a termine),
  // proroga (sposta la fine, stessa data di inizio), dimissioni/risoluzione (fine = giorno prima della decorrenza), cessazione (ultimo giorno).
  let cedTutti = [], cedEventi = [];
  async function caricaCedolini() {
    const copia = await listaCopia({ nome: "cedolini", lista: "cedolini", tabella: "cedolini_elenco", colData: "anno", colChiave: "id" });
    if (copia.error) { avviso("Lettura non riuscita: " + copia.error.message); return; }
    cedTutti = copia.data;
    const ev = await tutteLePagine(() => db.from("rapporto_eventi").select("*").order("documento_id"));
    cedEventi = ev.error ? [] : (ev.data || []);
    const anni = [...new Set(cedTutti.map((x) => x.anno))].sort((a, b) => b - a);
    const sel = $("ced-anno"); const prima = sel.value; sel.replaceChildren();
    anni.forEach((a) => sel.append(el("option", { value: a }, String(a))));
    if (prima && anni.map(String).includes(prima)) sel.value = prima;
    disegnaCedolini();
  }
  const FINE_TIPO = { dimissioni: "Dimissioni", risoluzione: "Risoluzione consensuale", cessazione: "Cessazione", assunzione: "Fine contratto a termine", proroga: "Fine contratto (dopo proroga)" };
  function periodiRapporto(cf, eventiIn, mesiIn) {
    const ev = (eventiIn || cedEventi).filter((e) => e.cf === cf);
    const per = new Map();
    const get = (inizio) => { if (!per.has(inizio)) per.set(inizio, { inizio, fine: null, docFine: null, tipoFine: null, docInizio: null }); return per.get(inizio); };
    ev.filter((e) => e.evento === "assunzione" && e.data_inizio).forEach((e) => { const p = get(e.data_inizio); p.docInizio = p.docInizio || e; if (e.data_fine && !p.docFine) { p.fine = e.data_fine; p.docFine = e; p.tipoFine = "assunzione"; } });
    ev.filter((e) => e.evento === "proroga" && e.data_inizio && e.data_fine).forEach((e) => { const p = get(e.data_inizio); if (!p.fine || e.data_fine > p.fine || p.tipoFine === "assunzione") { p.fine = e.data_fine; p.docFine = e; p.tipoFine = "proroga"; } });
    ev.filter((e) => ["dimissioni", "risoluzione", "cessazione"].includes(e.evento) && e.data_inizio && e.data_fine).forEach((e) => { const p = get(e.data_inizio); p.fine = e.data_fine; p.docFine = e; p.tipoFine = e.evento; });
    // Se dopo la fine documentata arrivano almeno tre cedolini di mesi interi, il rapporto è proseguito (per esempio contratto a termine
    // diventato a tempo indeterminato senza il documento di trasformazione): la fine non vale più. Un solo cedolino dopo la fine (saldo, TFR) non basta.
    const mesiCed = mesiIn || cedTutti.filter((x) => x.codice_fiscale === cf && x.mese <= 12).map((x) => x.anno * 12 + x.mese);
    per.forEach((p) => {
      if (!p.fine) return;
      const f = Number(p.fine.slice(0, 4)) * 12 + Number(p.fine.slice(5, 7));
      if (mesiCed.filter((v) => v > f + 1).length >= 3 && !["dimissioni", "risoluzione", "cessazione"].includes(p.tipoFine)) { p.fine = null; p.docFine = null; p.tipoFine = null; p.esteso = true; }
    });
    return [...per.values()].sort((x, y) => x.inizio.localeCompare(y.inizio));
  }
  const linkDoc = (e) => e && e.drive_id ? "https://drive.google.com/file/d/" + encodeURIComponent(e.drive_id) + "/view" : null;
  // Il cedolino di un mese è atteso dal decimo giorno del mese dopo: prima non si dice «manca» (richiesta del titolare, 19/11/2026).
  const cedolinoDovuto = (a, m) => Date.now() >= new Date(a, m, 10).getTime();
  function cellaCedolino(cf, a, m, c, periodi, primo, ultimo) {
    const td = el("td");
    if (c) {
      const testo = c.netto === null ? "letto" : num(c.netto, 2);
      const cl = "ced-chip" + (Number(c.netto) === 0 ? " zero" : "");
      td.append(c.drive_id ? el("a", { class: cl, href: "https://drive.google.com/file/d/" + encodeURIComponent(c.drive_id) + "/view", target: "_blank", rel: "noopener" }, testo) : el("span", { class: cl }, testo));
      return td;
    }
    if (m > 12) return td;
    const mIni = a + "-" + String(m).padStart(2, "0") + "-01";
    const mFin = a + "-" + String(m).padStart(2, "0") + "-" + String(new Date(a, m, 0).getDate()).padStart(2, "0");
    if (periodi.length) {
      const dentro = periodi.find((p) => p.inizio <= mFin && (!p.fine || p.fine >= mIni));
      if (dentro) {
        const finisceQui = dentro.fine && dentro.fine >= mIni && dentro.fine <= mFin;
        if (finisceQui && dentro.docFine) {
          const u = linkDoc(dentro.docFine);
          const t = FINE_TIPO[dentro.tipoFine] + " il " + data(dentro.fine);
          td.append(u ? el("a", { class: "ced-chip fine", href: u, target: "_blank", rel: "noopener", title: t + " · " + dentro.docFine.nome_file }, "fine " + data(dentro.fine).slice(0, 5)) : el("span", { class: "ced-chip fine", title: t }, "fine " + data(dentro.fine).slice(0, 5)));
        } else if (cedolinoDovuto(a, m)) td.append(el("span", { class: "ced-chip manca", title: "In forza dal " + data(dentro.inizio) + (dentro.fine ? " al " + data(dentro.fine) : "") + ": cedolino da richiedere" }, "manca"));
        return td;
      }
      const prec = [...periodi].reverse().find((p) => p.fine && p.fine < mIni);
      const titolo = prec ? "Non in forza dopo il " + data(prec.fine) + " (" + FINE_TIPO[prec.tipoFine].toLowerCase() + ")" : "Non in forza: nessun rapporto documentato in questo mese";
      td.append(el("span", { class: "ced-chip nonf", title: titolo }, "fuori"));
      return td;
    }
    if (m > primo && m < ultimo) td.append(el("span", { class: "ced-chip manca", title: "Tra il primo e l'ultimo cedolino dell'anno, nessun documento di rapporto" }, "manca"));
    return td;
  }
  function disegnaCedolini() {
    const a = Number($("ced-anno").value);
    const q = $("ced-cerca").value.trim().toLowerCase();
    const anno = cedTutti.filter((x) => x.anno === a);
    const persone = {};
    cedTutti.forEach((x) => { if (x.nominativo) persone[x.codice_fiscale] = x.nominativo; });
    const perCf = {};
    anno.forEach((x) => { (perCf[x.codice_fiscale] = perCf[x.codice_fiscale] || {})[x.mese] = x; });
    const t = $("ced-tab"); t.replaceChildren();
    const mesi = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14];
    const th = el("thead"); const tr = el("tr"); tr.append(el("th", {}, "Dipendente")); mesi.forEach((m) => tr.append(el("th", {}, m <= 12 ? MESI[m - 1].slice(0, 3) : (m === 13 ? "13ª" : "14ª")))); th.append(tr); t.append(th);
    const tb = el("tbody"); const somme = new Array(15).fill(0); let righe = 0;
    Object.keys(perCf).sort((x, y) => (persone[x] || x).localeCompare(persone[y] || y)).forEach((cf) => {
      if (q && !(persone[cf] || cf).toLowerCase().includes(q)) return;
      const presenti = Object.keys(perCf[cf]).map(Number).filter((m) => m <= 12);
      const primo = Math.min(...presenti), ultimo = Math.max(...presenti);
      const periodi = periodiRapporto(cf);
      const celle = mesi.map((m) => cellaCedolino(cf, a, m, perCf[cf][m], periodi, primo, ultimo));
      if ($("ced-filtro").value === "da_vedere" && !celle.some((td) => td.querySelector(".ced-chip.manca"))) return;
      const r = el("tr"); r.append(el("td", {}, persone[cf] || cf));
      celle.forEach((td, i) => { r.append(td); const c = perCf[cf][mesi[i]]; if (c && c.netto !== null) somme[mesi[i]] += Number(c.netto); });
      tb.append(r); righe++;
    });
    t.append(tb);
    if (righe) {
      const rt = el("tr", { class: "ced-tot" }); rt.append(el("td", {}, "Totale netto"));
      mesi.forEach((m) => rt.append(el("td", {}, somme[m] ? num(somme[m], 0) : "")));
      const tf = el("tfoot"); tf.append(rt); t.append(tf);
    } else t.append(el("caption", { class: "muted" }, "Nessun cedolino per questa scelta."));
  }
  $("ced-cerca").addEventListener("input", disegnaCedolini);
  $("ced-filtro").addEventListener("change", disegnaCedolini);

  // ── Lotti: da associare e dizionario ──────────────────────────────────────
  let asFornitori = [], asCoda = [], nomiNostri = [], asImportati = null;
  function modoAssocia(m) {
    $("as-modo").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.modo === m));
    $("as-fornitori").hidden = m !== "fornitori"; $("as-prodotti").hidden = m !== "prodotti"; $("as-proposte").hidden = m !== "proposte"; $("as-schede").hidden = m !== "schede"; $("as-dizionario").hidden = m !== "dizionario";
    if (m !== "prodotti") asImportati = null;
    ricorda("associa_modo", m);
    if (m === "fornitori") caricaFornitoriLotti(); else if (m === "dizionario") caricaDizionario(); else if (m === "proposte") caricaProposte(); else if (m === "schede") caricaSchede(); else caricaCoda();
  }
  // ── Proposte del dizionario (vista dizionario_proposte): conferma a gruppi, mai in automatico per i casi dubbi ──
  let proposte = [];
  async function caricaProposte() {
    const { data: d, error } = await tutteLePagine(() => db.from("dizionario_proposte").select("*").order("articolo_id"));
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    proposte = d || []; disegnaProposte();
  }
  function disegnaProposte() {
    const q = norm2(ricercaPulita($("as-cerca-pr")) || ""); const l = $("as-lista-pr"); l.replaceChildren();
    const gruppi = new Map();
    proposte.filter((x) => !q || norm2(x.nome_proposto + " " + x.descrizione).includes(q)).forEach((x) => { if (!gruppi.has(x.nome_proposto)) gruppi.set(x.nome_proposto, []); gruppi.get(x.nome_proposto).push(x); });
    if (!gruppi.size) { l.append(el("p", { class: "muted" }, proposte.length ? "Nessuna proposta con questa ricerca." : "Nessuna proposta: tutto ciò che si poteva proporre è già associato.")); return; }
    l.append(el("p", { class: "muted" }, proposte.length + " articoli in " + gruppi.size + " nomi."));
    [...gruppi.entries()].sort((a, b) => b[1].length - a[1].length).slice(0, 60).forEach(([nome, righe]) => {
      const box = el("details", { class: "card", style: "margin:.4rem 0" }); box.append(el("summary", {}, el("b", {}, nome), righe.some((x) => x.derivata) ? el("span", { class: "tag info" }, "nome composto") : "", " · " + righe.length + (righe.length === 1 ? " articolo" : " articoli")));
      const caselle = righe.map((x) => { const c = el("input", { type: "checkbox", style: "width:auto;min-height:0;margin-right:8px" }); c.dataset.id = x.articolo_id; box.append(el("label", { style: "display:flex;align-items:flex-start;padding:4px 0" }, c, el("span", {}, x.descrizione, el("span", { class: "muted" }, " · " + (x.righe || 0) + " righe" + (x.ultima_data ? " · ultimo " + data(x.ultima_data) : ""))))); return [c, x]; });
      const inizia = el("button", { type: "button", class: "small sec" }, "Seleziona quelli che iniziano col nome");
      inizia.addEventListener("click", () => { const k = norm2(nome).slice(0, 5); caselle.forEach(([c, x]) => { c.checked = norm2(x.descrizione).startsWith(k); }); });
      const tutti = el("button", { type: "button", class: "small sec" }, "Togli tutte"); tutti.addEventListener("click", () => caselle.forEach(([c]) => { c.checked = false; }));
      const ok = el("button", { type: "button", class: "small" }, "Conferma i selezionati come «" + nome + "»");
      ok.addEventListener("click", async () => {
        const ids = caselle.filter(([c]) => c.checked).map(([, x]) => x.articolo_id); if (!ids.length) { avviso("Spunta almeno un articolo."); return; }
        const no = caselle.filter(([c]) => !c.checked).map(([, x]) => x.articolo_id);
        ok.disabled = true; const { data: n, error: er } = await db.rpc("dizionario_conferma", { p_nome: nome, p_articoli: ids, p_rifiutati: no }); ok.disabled = false;
        if (er) { avviso(er.message); return; } avviso(n + " articoli associati a «" + nome + "»" + (no.length ? "; " + no.length + " tolti dalla spunta ti vengono riproposti con un altro nome." : "."), true); await Promise.all([caricaProposte(), contaProdottiDaDecidere()]);
      });
      box.append(el("div", { class: "row", style: "margin-top:6px" }, inizia, tutti, ok)); l.append(box);
    });
    if (gruppi.size > 60) l.append(el("p", { class: "muted" }, "Mostrati i 60 nomi con più articoli: restringi la ricerca per vedere gli altri."));
  }
  $("as-cerca-pr").addEventListener("input", () => { clearTimeout(prTimer); prTimer = setTimeout(disegnaProposte, 300); });
  let prTimer = null;
  // ── Schede tecniche: prodotti senza scheda (vista schede_tecniche_mancanti) e inserimento ──
  let schedeMancanti = [], schedeAll = [], schedeEsistenti = new Map();
  async function caricaSchede() {
    const [m, a, e] = await Promise.all([tutteLePagine(() => db.from("schede_tecniche_mancanti").select("*").order("ricette", { ascending: false }).order("nome_nostro_id")), db.from("allergeni").select("codice,nome,ordine").order("ordine"), tutteLePagine(() => db.from("schede_tecniche").select("*").order("id"))]);
    const er = m.error || a.error || e.error; if (er) { avviso("Lettura non riuscita: " + er.message); return; }
    schedeMancanti = m.data || []; schedeAll = a.data || []; schedeEsistenti = new Map((e.data || []).map((x) => [x.nome_nostro_id, x])); disegnaSchede();
  }
  function disegnaSchede() {
    const q = norm2(ricercaPulita($("as-cerca-sc")) || ""); const l = $("as-lista-sc"); l.replaceChildren();
    const vis = schedeMancanti.filter((x) => !q || norm2(x.nome).includes(q));
    l.append(el("p", { class: "msg" + (vis.length ? "" : " ok") }, vis.length ? vis.length + " prodotti senza scheda tecnica confermata (" + vis.filter((x) => x.stato === "manca").length + " senza nessuna scheda)." : "Tutte le schede dei prodotti usati sono confermate."));
    const segnalazioni = el("details",{class:"card"});
    segnalazioni.append(el("summary",{},el("b",{},"Segnalazioni allergeni da verificare e prodotti fuori ricettario")));
    l.append(segnalazioni);
    segnalazioni.addEventListener("toggle",async () => {
      if (!segnalazioni.open || segnalazioni.dataset.letto) return;
      segnalazioni.dataset.letto = "1";
      const {data:elenco,error} = await db.from("lotti_dichiarazioni_allergeni")
        .select("nome_file,nome_nostro_id,metodo,righe_contiene,righe_non_contiene,presenti").order("nome_file");
      if (error) { delete segnalazioni.dataset.letto; segnalazioni.append(el("p",{class:"msg"},"Lettura non riuscita.")); return; }
      const dubbi = lista(elenco).filter(x => !x.nome_nostro_id || (x.righe_non_contiene>0 && (x.righe_contiene>0 || lista(x.presenti).length)));
      if (!dubbi.length) segnalazioni.append(el("p",{class:"muted"},"Tutte le segnalazioni sono abbinate e concordi."));
      else segnalazioni.append(tabellaGC([
        {t:"Nome nel file",forte:true,v:x=>x.nome_file},
        {t:"Associazione",v:x=>x.nome_nostro_id ? "Collegata" : x.metodo === "referenza esclusa dai lotti" ? "Esclusa dai lotti" : x.metodo === "assente dall’ultimo elenco ammessi" ? "Fuori dall’ultimo elenco ammessi" : "Nome da abbinare"},
        {t:"Contiene",n:true,v:x=>x.righe_contiene},
        {t:"Non contiene",n:true,v:x=>x.righe_non_contiene},
        {t:"Documentati nelle referenze",v:x=>etichetteAllergeniRicetta(x.presenti) || "—"}
      ],dubbi));
    });
    vis.slice(0, 80).forEach((x) => {
      const ex = schedeEsistenti.get(x.nome_nostro_id) || {}; const box = el("details", { class: "card", style: "margin:.4rem 0" });
      box.append(el("summary", {}, el("b", {}, x.nome), el("span", { class: "tag " + (x.stato === "manca" ? "rosso" : "giallo") }, x.stato === "manca" ? "scheda mancante" : "da confermare"), " · in " + x.ricette + (x.ricette === 1 ? " ricetta" : " ricette") + (x.ultima_fattura ? " · " + x.ultimo_fornitore + ", fattura " + x.ultima_fattura + " del " + data(x.data_fattura) : "")));
      const ing = el("textarea", { rows: 4, style: "width:100%", placeholder: "Ingredienti come scritti sulla scheda (es. acqua, zucchero, aroma di limone, colorante E102)", "aria-label": "Ingredienti della scheda" }); ing.value = ex.ingredienti || "";
      const addit = el("input", { type: "text", placeholder: "Additivi e coloranti, separati da virgola (es. E102 tartrazina)", "aria-label": "Additivi", autocomplete: "off", value: lista(ex.additivi).join(", ") });
      const doc = el("input", { type: "text", placeholder: "Nome del documento (es. scheda aroma limone.pdf)", "aria-label": "Documento", autocomplete: "off", value: ex.documento || "" });
      const chips = el("div", { class: "chips" }); const scelti = new Set(lista(ex.allergeni)), tracce = new Set(lista(ex.tracce));
      schedeAll.forEach((al) => { const b = el("button", { type: "button", class: "chip" }, al.nome); b.classList.toggle("on", scelti.has(al.codice)); b.addEventListener("click", () => { scelti.has(al.codice) ? scelti.delete(al.codice) : scelti.add(al.codice); b.classList.toggle("on", scelti.has(al.codice)); }); chips.append(b); });
      const ct = el("div", { class: "chips" }); schedeAll.forEach((al) => { const b = el("button", { type: "button", class: "chip" }, al.nome); b.classList.toggle("on", tracce.has(al.codice)); b.addEventListener("click", () => { tracce.has(al.codice) ? tracce.delete(al.codice) : tracce.add(al.codice); b.classList.toggle("on", tracce.has(al.codice)); }); ct.append(b); });
      const salva = async (conf) => { const { error } = await db.rpc("scheda_tecnica_salva", { p_nome_nostro: x.nome_nostro_id, p_prodotto: x.nome, p_fornitore: x.ultimo_fornitore || null, p_ingredienti: ing.value, p_allergeni: [...scelti], p_additivi: addit.value.split(",").map((t) => t.trim()).filter(Boolean), p_tracce: [...tracce], p_documento: doc.value, p_confermata: conf }); if (error) { avviso(error.message); return; } avviso(conf ? "Scheda confermata." : "Scheda salvata, da confermare.", true); await caricaSchede(); };
      const b1 = el("button", { type: "button", class: "small sec" }, "Salva (da confermare)"), b2 = el("button", { type: "button", class: "small" }, "Conferma la scheda");
      b1.addEventListener("click", () => salva(false)); b2.addEventListener("click", () => salva(true));
      box.append(ing, addit, el("p", { class: "muted", style: "margin:.4rem 0 .1rem" }, "Contiene (allergeni della scheda):"), chips, el("p", { class: "muted", style: "margin:.4rem 0 .1rem" }, "Può contenere tracce di:"), ct, doc, el("div", { class: "row", style: "margin-top:6px" }, b1, b2)); l.append(box);
    });
    if (vis.length > 80) l.append(el("p", { class: "muted" }, "Mostrati 80 su " + vis.length + ": restringi la ricerca."));
  }
  $("as-cerca-sc").addEventListener("input", () => { clearTimeout(scTimer); scTimer = setTimeout(disegnaSchede, 300); });
  let scTimer = null;
  async function contaProdottiDaDecidere() {
    const {count, error} = await db.from("lotti_coda").select("id", {count:"exact",head:true});
    const n = error || !Number.isInteger(count) ? null : count;
    $("as-modo").querySelector('[data-modo="prodotti"]').textContent = n === null ? "Da decidere" : "Da decidere (" + n + ")";
    return n;
  }
  async function caricaAssocia() {
    const n = await contaProdottiDaDecidere();
    modoAssocia(ricorda("associa_modo") || (n > 0 ? "prodotti" : "fornitori"));
  }
  async function caricaFornitoriLotti() {
    const { data: d, error } = await db.from("lotti_fornitori_elenco").select("*").eq("stato", $("as-stato").value).order("righe", { ascending: false }).limit(1000);
    if (error) { avviso("Questa pagina si attiva quando le tabelle dei Lotti sono nel database. (" + error.message + ")"); return; }
    asFornitori = d || []; disegnaFornitoriLotti();
  }
  function disegnaFornitoriLotti() {
    const q = $("as-cerca-f").value.trim().toLowerCase();
    const l = $("as-lista-f"); l.replaceChildren();
    const vis = asFornitori.filter((x) => !q || (x.denominazione || "").toLowerCase().includes(q));
    if (!vis.length) { l.append(el("p", { class: "muted" }, "Nessun fornitore in questo elenco.")); return; }
    l.append(tabellaGC([
      { t: "Fornitore", forte: true, v: (x) => x.denominazione },
      { t: "Ultima fattura", v: (x) => x.ultima_fattura ? data(x.ultima_fattura) : "" },
      // I fornitori «Non è merce» non si mostrano con i loro prodotti: niente conteggi, niente esempi, niente «da associare».
      { t: "Prodotti", v: (x) => x.stato === "non_merce" ? "Non è merce: i suoi prodotti non entrano nella coda da associare."
        : num(x.prodotti) + " prodotti" + (x.stato === "merce" ? ", di cui " + num(x.da_associare) + " da associare" : "") + " · " + lista(x.esempi).join(" · ") },
      { t: "Azioni", az: true, v: (x) => { const w = el("span", {});
        [["merce", "Merce"], ["non_merce", "Non è merce"], ["da_decidere", "Da decidere"]].filter(([st]) => st !== x.stato).forEach(([st, n]) => {
          const b = pulsanteGC(n, async () => {
            b.disabled = true;
            const { error } = await db.rpc("lotti_segna_fornitore", { p_soggetto: x.soggetto_id, p_stato: st });
            if (error) { avviso("Non salvato: " + error.message); b.disabled = false; return; }
            asFornitori = asFornitori.filter((y) => y !== x); disegnaFornitoriLotti(); await contaProdottiDaDecidere();
          }, "small" + (st === "merce" ? "" : " sec"));
          w.append(b, " ");
        });
        w.append(pulsanteGC("Scheda fornitore", () => { fornApri = x.soggetto_id; ricorda("forn_filtro", "tutti"); location.hash = "#/s2/fornitori"; }, "small sec"));
        return w; } },
    ], vis));
  }
  async function caricaNomi() {
    const { data: d } = await tutteLePagine(() => db.from("nomi_nostri").select("id,nome").order("nome").order("id"));
    nomiNostri = d || [];
    const dl = $("as-nomi"); dl.replaceChildren(); nomiNostri.forEach((n) => dl.append(el("option", { value: n.nome })));
  }
  async function caricaCoda() {
    await caricaNomi();
    const { data: d, error } = await tutteLePagine(() => db.from("lotti_coda").select("id,descrizione,fornitore,unita_misura,righe,prima_data,ultima_data").order("ultima_data", { ascending: false }).order("id"));
    if (error) { avviso("Questa pagina si attiva quando le tabelle dei Lotti sono nel database. (" + error.message + ")"); return; }
    asCoda = d || []; disegnaCoda();
  }
  function disegnaCoda() {
    const q = $("as-cerca-p").value.trim().toLowerCase();
    const l = $("as-lista-p"); l.replaceChildren();
    const candidati = asImportati ? asCoda.filter(x => asImportati.has(x.id)) : asCoda;
    if (asImportati) {
      l.append(el("p",{class:"muted"},"Prodotti da decidere nelle fatture appena importate: " + candidati.length + ". ",
        pulsanteGC("Mostra tutti",() => { asImportati=null; disegnaCoda(); },"small sec")));
    }
    const vis = candidati.filter((x) => !q || x.descrizione.toLowerCase().includes(q) || x.fornitore.toLowerCase().includes(q));
    if (!vis.length) { l.append(el("p", { class: "muted" }, candidati.length ? "Nessun prodotto con questa ricerca." : asImportati ? "Tutti i prodotti di queste fatture hanno una decisione." : "Nessun prodotto da associare. I prodotti entrano qui quando un fornitore è segnato «Merce».")); return; }
    l.append(el("p", { class: "card" }, "Vuoi includere questo prodotto o lo vuoi escludere dalla sezione Ricette e Lotti?"));
    vis.slice(0,100).forEach((x) => {
      const r = el("div", { class: "inv" });
      r.append(el("span", { class: "f" }, x.descrizione), el("span", { class: "m", style: "text-align:right" }, x.righe + (x.righe === 1 ? " volta" : " volte")));
      r.append(el("span", { class: "m", style: "grid-column:1/-1" }, x.fornitore + " · " + (x.prima_data === x.ultima_data ? data(x.ultima_data) : "dal " + data(x.prima_data) + " al " + data(x.ultima_data)) + (x.unita_misura ? " · " + x.unita_misura : "")));
      const campo = el("input", { type: "text", list: "as-nomi", placeholder: "Nome canonico per includere il prodotto", "aria-label": "Nome nostro", style: "grid-column:1/-1;margin-top:6px" });
      r.append(campo);
      const bb = el("div", { class: "row", style: "grid-column:1/-1;margin-top:6px" });
      // Calcolare le proposte per tutte le righe prima di mostrarle rallenta l'intera coda.
      campo.addEventListener("focus", async () => {
        const {data:riga,error} = await db.from("lotti_coda").select("proposte").eq("id",x.id).maybeSingle();
        if (error || !riga || !bb.isConnected) return;
        lista(riga.proposte).slice(0,3).forEach(nome => {
          const b = pulsanteGC(nome,() => { campo.value = nome; },"small sec");
          bb.append(b);
        });
      },{once:true});
      const ok = el("button", { type: "button", class: "small" }, "Includi in Ricette e Lotti");
      ok.addEventListener("click", async () => {
        const nome = campo.value.trim(); if (!nome) { avviso("Scegli o scrivi il nome canonico."); campo.focus(); return; }
        ok.disabled = no.disabled = true;
        const esiste = nomiNostri.find((n) => n.nome.toLowerCase() === nome.toLowerCase());
        const { error } = await db.rpc("lotti_associa", esiste ? { p_articolo: x.id, p_nome_nostro: esiste.id } : { p_articolo: x.id, p_nuovo_nome: nome });
        if (error) { avviso("Non salvato: " + error.message); ok.disabled = no.disabled = false; return; }
        if (!esiste) await caricaNomi();
        await contaProdottiDaDecidere();
        asCoda = asCoda.filter((y) => y !== x); disegnaCoda();
      });
      const no = el("button", { type: "button", class: "small sec" }, "Escludi da Ricette e Lotti");
      no.addEventListener("click", async () => {
        ok.disabled = no.disabled = true;
        const { error } = await db.rpc("lotti_escludi", { p_articolo: x.id });
        if (error) { avviso("Non salvato: " + error.message); no.disabled = ok.disabled = false; return; }
        await contaProdottiDaDecidere();
        asCoda = asCoda.filter((y) => y !== x); disegnaCoda();
      });
      bb.append(ok, no); r.append(bb); l.append(r);
    });
    if (vis.length>100) l.append(el("p",{class:"muted"},"Primi 100 di " + vis.length + ". Cerca il prodotto o il fornitore per restringere la lista."));
  }
  let dizionario = [];
  async function caricaDizionario() {
    const { data: d, error } = await tutteLePagine(() => db.from("lotti_dizionario").select("*").order("nome").order("id"));
    if (error) { avviso("Questa pagina si attiva quando le tabelle dei Lotti sono nel database. (" + error.message + ")"); return; }
    dizionario = d || []; disegnaDizionario();
  }
  function disegnaDizionario() {
    const q = $("diz-cerca").value.trim().toLowerCase();
    const l = $("diz-lista"); l.replaceChildren();
    const vis = dizionario.filter((x) => !q || x.nome.toLowerCase().includes(q) || lista(x.articoli).some((a) => (a.descrizione || "").toLowerCase().includes(q)));
    if (!vis.length) { l.append(el("p", { class: "muted" }, dizionario.length ? "Nessun nome con questa ricerca." : "Il dizionario è vuoto: si riempie associando i prodotti.")); return; }
    vis.forEach((x) => {
      const r = el("div", { class: "inv" });
      r.append(el("span", { class: "f" }, x.nome), el("span", { class: "m", style: "text-align:right" }, x.fornitori + (x.fornitori === 1 ? " fornitore" : " fornitori")));
      lista(x.articoli).forEach((a) => {
        const riga = el("span", { class: "m", style: "grid-column:1/-1;display:flex;justify-content:space-between;gap:8px;align-items:center" });
        riga.append(el("span", {}, a.descrizione + " — " + a.fornitore + (a.ultima ? ", ultima " + data(a.ultima) : "")));
        const b = el("button", { type: "button", class: "small sec" }, "Togli");
        b.addEventListener("click", async () => {
          b.disabled = true;
          const { error } = await db.rpc("lotti_rimetti_in_coda", { p_articolo: a.id });
          if (error) { avviso("Non salvato: " + error.message); b.disabled = false; return; }
          caricaDizionario();
        });
        riga.append(b); r.append(riga);
      });
      l.append(r);
    });
  }

  // ── Tastierino: ogni importo e ogni data scritti a mano ───────────────────
  // input.importo: valore in data-valore con il punto (12.50), mostrato «12,50 €». Vuoto = non deciso.
  // input.datait: valore in data-valore come aaaa-mm-gg, mostrato gg/mm/aaaa.
  const mostraImporto = (v) => v === "" || v === undefined || v === null ? "" : Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + " €";
  function impostaCampo(inp, v) {
    inp.dataset.valore = v ?? "";
    inp.value = inp.classList.contains("datait") ? (v ? data(v) : "") : mostraImporto(v);
  }
  const valoreCampo = (inp) => inp.dataset.valore === "" || inp.dataset.valore === undefined ? null : inp.dataset.valore;
  let tastCampo = null, tastTesto = "";
  function tastDisegna() {
    const d = tastCampo.classList.contains("datait");
    if (d) { const c = tastTesto.padEnd(8, "_"); $("tast-vis").textContent = c.slice(0, 2) + "/" + c.slice(2, 4) + "/" + c.slice(4, 8); }
    else $("tast-vis").textContent = (tastTesto || "0") + " €";
  }
  function apriTastierino(inp) {
    tastCampo = inp;
    const v = valoreCampo(inp);
    if (inp.classList.contains("datait")) tastTesto = v ? v.slice(8, 10) + v.slice(5, 7) + v.slice(0, 4) : "";
    else tastTesto = v ? String(Number(v).toFixed(2)).replace(".", ",").replace(/,00$/, "") : "";
    const lab = document.querySelector('label[for="' + inp.id + '"]');
    $("tast-tit").textContent = (lab ? lab.textContent : "") + (inp.classList.contains("datait") ? " (gg/mm/aaaa)" : "");
    const g = $("tast-g"); g.replaceChildren();
    const tasti = ["1", "2", "3", "4", "5", "6", "7", "8", "9", inp.classList.contains("datait") ? "" : ",", "0", "⌫", "Vuoto", "Annulla", "OK"];
    tasti.forEach((t) => {
      const b = el("button", { type: "button" }, t); if (t === "OK") b.className = "ok";
      if (t === "") { b.disabled = true; b.style.visibility = "hidden"; }
      b.addEventListener("click", () => tastPremi(t)); g.append(b);
    });
    tastDisegna(); $("tast").hidden = false;
  }
  function tastPremi(t) {
    const d = tastCampo.classList.contains("datait");
    if (t === "Annulla") { $("tast").hidden = true; return; }
    if (t === "Vuoto") { impostaCampo(tastCampo, ""); $("tast").hidden = true; tastCampo.dispatchEvent(new Event("change")); return; }
    if (t === "⌫") tastTesto = tastTesto.slice(0, -1);
    else if (t === ",") { if (!tastTesto.includes(",")) tastTesto = (tastTesto || "0") + ","; }
    else if (t === "OK") {
      let v = "";
      if (d) {
        if (tastTesto.length !== 8) { $("tast-vis").textContent = "Data incompleta"; return; }
        const iso = tastTesto.slice(4) + "-" + tastTesto.slice(2, 4) + "-" + tastTesto.slice(0, 2);
        const x = new Date(iso + "T12:00:00Z");
        if (isNaN(x) || x.toISOString().slice(0, 10) !== iso) { $("tast-vis").textContent = "Data non valida"; return; }
        v = iso;
      } else if (tastTesto) {
        const n = Number(tastTesto.replace(",", "."));
        if (!isFinite(n)) return;
        v = n.toFixed(2);
      }
      impostaCampo(tastCampo, v); $("tast").hidden = true; tastCampo.dispatchEvent(new Event("change")); return;
    } else if (/\d/.test(t)) {
      if (d) { if (tastTesto.length < 8) tastTesto += t; }
      else { const dec = tastTesto.split(",")[1]; if ((dec === undefined || dec.length < 2) && tastTesto.replace(",", "").length < 9) tastTesto = (tastTesto === "0" ? "" : tastTesto) + t; }
    }
    tastDisegna();
  }
  document.addEventListener("click", (e) => { const i = e.target.closest("input.importo, input.datait"); if (i) { e.preventDefault(); apriTastierino(i); } });
  document.addEventListener("keydown", (e) => {
    if ($("tast").hidden) return;
    if (/^\d$/.test(e.key)) tastPremi(e.key); else if (e.key === "," || e.key === ".") tastPremi(",");
    else if (e.key === "Backspace") tastPremi("⌫"); else if (e.key === "Enter") tastPremi("OK"); else if (e.key === "Escape") tastPremi("Annulla");
    else return;
    e.preventDefault();
  });
  $("tast").addEventListener("click", (e) => { if (e.target.id === "tast") $("tast").hidden = true; });

  // ── Menu: prodotti ────────────────────────────────────────────────────────
  const ATTIVA = "Questa pagina si attiva quando le tabelle del Menu sono nel database.";
  let prodotti = [], ricette = [], categorie = [], allergeniElenco = [], prodottoAperto = null;
  async function caricaCategorie() {
    const [c, a] = await Promise.all([db.from("menu_categorie").select("*").order("ordine"), db.from("allergeni").select("*").order("ordine")]);
    categorie = c.data || []; allergeniElenco = a.data || [];
  }
  async function caricaProdotti() {
    $("pr-scelta").hidden = true;
    const { data: d, error } = await db.from("menu_prodotti_elenco").select("*").order("nome");
    if (error) { avviso(ATTIVA + " (" + error.message + ")"); prodotti = []; disegnaProdotti(); return; }
    prodotti = d || []; await caricaCategorie(); disegnaProdotti();
  }
  function disegnaProdotti() {
    const q = $("pr-cerca").value.trim().toLowerCase(), f = $("pr-filtro").value;
    const inMenu = prodotti.filter((x) => x.visibilita !== "nascosto");
    $("pr-n").textContent = inMenu.length; $("pr-dc").textContent = inMenu.filter((x) => lista(x.da_completare).length).length;
    const l = $("pr-lista"); l.replaceChildren();
    const vis = prodotti.filter((x) => (!q || x.nome.toLowerCase().includes(q) || x.codice.toLowerCase().includes(q))
      && (f === "nascosti" ? x.visibilita === "nascosto" : x.visibilita !== "nascosto")
      && (f === "tutti" || f === "nascosti" || (f === "dc" ? lista(x.da_completare).length : x.origine === f)));
    if (!vis.length) { l.append(el("p", { class: "muted" }, prodotti.length ? "Nessun prodotto con questa ricerca." : "Nessun prodotto: aggiungilo da una ricetta o come prodotto che non produciamo.")); return; }
    vis.sort((a, b) => (a.categoria || "~").localeCompare(b.categoria || "~") || a.nome.localeCompare(b.nome));
    l.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => x.nome },
      { t: "Categoria", v: (x) => x.categoria || "Senza categoria" },
      { t: "Codice", v: (x) => x.codice },
      { t: "Origine", v: (x) => (x.origine === "ricetta" ? "da ricetta" : "non lo produciamo") + (x.visibilita !== "sempre" ? " · " + x.visibilita : "") },
      { t: "Da completare", v: (x) => { const t = el("span", {}); lista(x.da_completare).forEach((d) => t.append(etichettaGC(d, "giallo"))); return t.childNodes.length ? t : ""; } },
      { t: "Tavolo", n: true, v: (x) => x.prezzo_tavolo ? euro(x.prezzo_tavolo) : "" },
      { t: "Banco", n: true, v: (x) => el("b", {}, x.prezzo_banco ? euro(x.prezzo_banco) : "—") },
    ], vis, { classe: (x) => lista(x.da_completare).length ? "giallo" : "", clic: apriProdotto }));
  }
  async function sceltaRicetta() {
    const box = $("pr-scelta"); box.hidden = !box.hidden; if (box.hidden) return;
    const { data: d, error } = await db.from("ricette_elenco").select("id,nome,base_nome,semilavorato,prodotto_id").is("prodotto_id", null).eq("semilavorato", false).eq("nascosta", false).order("nome");
    if (error) { avviso(ATTIVA + " (" + error.message + ")"); return; }
    ricette = d || []; disegnaSceltaRicetta();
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
    t.append(el("p", { class: "muted" }, x.codice + " · " + (x.origine === "ricetta" ? "lo produciamo: ingredienti e allergeni vengono dalla ricetta" : "non lo produciamo: si gestisce da qui")));
    if (x.origine === "ricetta") {
      const a = el("button", { type: "button", class: "sec small" }, "Apri la ricetta «" + (x.ricetta_nome || "") + "»");
      a.addEventListener("click", () => apriRicettaDaId(x.ricetta_id)); t.append(a);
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
  $("pr-da-ricetta").addEventListener("click", sceltaRicetta); $("pr-cerca-r").addEventListener("input", disegnaSceltaRicetta);
  $("pr-diretto").addEventListener("click", nuovoDiretto);

  // ── Lotti: ricette ────────────────────────────────────────────────────────
  let ricetteTutte = [];
  async function caricaRicette() {
    const { data: d, error } = await tutteLePagine(() => db.from("ricette_elenco").select("*").eq("nascosta", false).order("nome").order("id"));
    if (error) { avviso("Questa pagina si attiva quando le tabelle delle ricette sono nel database. (" + error.message + ")"); ricetteTutte = []; disegnaRicette(); return; }
    const fo = await tutteLePagine(() => db.from("ricette").select("id,foto_url").not("foto_url", "is", null).order("id")); const mappa = new Map((fo.data || []).map((x) => [x.id, x.foto_url]));
    ricetteTutte = (d || []).map((r) => ({ ...r, foto_url: mappa.get(r.id) || null })); disegnaRicette();
  }
  function varianteSenzaBase(r) {
    return !r.base_id && /\(variante di:/i.test(r.nome || "");
  }
  function disegnaRicette() {
    const q = $("ri-cerca").value.trim().toLowerCase(), f = $("ri-filtro").value, l = $("ri-lista"); l.replaceChildren();
    const vis = ricetteTutte.filter((r) => (!q || r.nome.toLowerCase().includes(q) || (r.righe || []).some((i) => (i.testo + " " + (i.nome || "")).toLowerCase().includes(q)))
      && (f === "tutte" || (f === "menu" && r.prodotto_id) || (f === "nonmenu" && !r.prodotto_id && !r.semilavorato) || (f === "semi" && r.semilavorato)
        || (f === "senzaporzioni" && !(Number(r.porzioni) > 0)) || (f === "senzapeso" && !(Number(r.peso_pezzo_g) > 0))
        || (f === "senzabase" && varianteSenzaBase(r))));
    if (!vis.length) { l.append(el("p", { class: "muted" }, ricetteTutte.length ? "Nessuna ricetta con questa ricerca." : "Nessuna ricetta nel database.")); return; }
    const griglia = el("div", { class: "gr-ric" }); l.append(griglia);
    let mostrate = 0;
    function altre() {
      const fine = Math.min(mostrate + 120, vis.length);
      vis.slice(mostrate, fine).forEach((r) => {
        const b = el("button", { type: "button", class: "sc-ric" });
        b.append(r.foto_url ? el("img", { src: r.foto_url, alt: r.nome, loading: "lazy" }) : el("div", { class: "no-foto" }, (r.nome || "?")[0].toUpperCase()));
        const t = el("div", { class: "sc-txt" }, el("b", {}, r.nome), el("span", { class: "m" }, [r.base_nome ? "variante di " + r.base_nome : "", r.porzioni ? r.porzioni + " pezzi" : "", r.ingredienti + " ingr."].filter(Boolean).join(" · ")));
        if (r.prodotto_codice) t.append(el("span", { class: "tag info" }, "nel Menu"));
        if (r.semilavorato) t.append(el("span", { class: "tag" }, "preparazione interna"));
        b.append(t); b.addEventListener("click", () => apriRicetta(r)); griglia.append(b);
      });
      mostrate = fine;
      continua.hidden = mostrate === vis.length;
      continua.textContent = "Mostra altre ricette (" + mostrate + " di " + vis.length + ")";
    }
    const continua = el("button", { type: "button", class: "sec" });
    continua.addEventListener("click", altre);
    l.append(continua);
    altre();
  }
  async function apriRicettaDaId(id) {
    const { data: d, error } = await db.from("ricette_elenco").select("*").eq("id", id).maybeSingle();
    if (error || !d) { avviso("Ricetta non trovata."); return; }
    apriRicetta(d);
  }
  const categorieAllergeniRicette = {glutine:"Cereali con glutine",crostacei:"Crostacei",uova:"Uova",pesce:"Pesce",
    arachidi:"Arachidi",soia:"Soia",latte:"Latte",frutta_guscio:"Frutta a guscio",sedano:"Sedano",senape:"Senape",
    sesamo:"Sesamo",solfiti:"Solfiti",lupini:"Lupini",molluschi:"Molluschi"};
  function etichetteAllergeniRicetta(codici) {
    return [...new Set(lista(codici))].map(c => categorieAllergeniRicette[c] || c).join(", ");
  }
  async function riscontroAllergeniRicetta(r, area) {
    const {data:ris,error} = await db.rpc("ricetta_riscontro_allergeni",{p_ricetta:r.id});
    if (!area.isConnected) return;
    if (error) { area.append(el("p",{class:"msg"},"Lettura degli allergeni non riuscita.")); return; }
    const ingredienti = lista(ris && ris.ingredienti);
    const mancanti = lista(ris && ris.senza_riscontro);
    if (!ingredienti.length && !mancanti.length) {
      area.append(el("p",{class:"muted"},"Nessun riscontro disponibile per gli ingredienti della ricetta."));
      return;
    }
    const riepilogo = el("div",{});
    const presenti = etichetteAllergeniRicetta(ingredienti.flatMap(i => lista(i.presenti)));
    const tracce = etichetteAllergeniRicetta(ingredienti.flatMap(i => lista(i.tracce)));
    if (presenti) riepilogo.append(el("p",{},el("b",{},"Dichiarati nelle referenze collegate · "),presenti));
    if (tracce) riepilogo.append(el("p",{},el("b",{},"Possibili tracce nelle referenze · "),tracce));
    area.append(riepilogo);
    if (ingredienti.length) {
      area.append(tabellaGC([
        {t:"Ingrediente",forte:true,v:i=>i.nome},
        {t:"Segnalazione del file",v:i=>i.si && i.no ? "Indicazioni discordanti" : i.si ? "Contiene allergeni" : i.no ? "Nessuna presenza segnalata nel file" : i.matrice ? "Matrice per referenza" : "Scheda tecnica"},
        {t:"Documentati nelle referenze",v:i=>etichetteAllergeniRicetta(i.presenti) || "—"},
        {t:"Possibili tracce",v:i=>etichetteAllergeniRicetta(i.tracce) || "—"},
        {t:"Da verificare",v:i=>[i.si && i.no ? "Dichiarazioni discordanti" : "",
          i.no && lista(i.presenti).length ? "Il documento segnala una presenza" : "",
          i.si && !lista(i.presenti).length ? "Tipo da identificare" : "",etichetteAllergeniRicetta(i.verifica)].filter(Boolean).join(" · ") || "—"},
        {t:"Fonti",az:true,v:(_,apri)=>pulsanteGC("Vedi referenze",apri,"small sec")}
      ],ingredienti,{dettaglio:async (i,det) => {
        det.replaceChildren(el("p",{class:"muted"},"Caricamento referenze…"));
        const {data:canonico,error} = await db.from("nomi_nostri").select("allergeni_matrice").eq("id",i.nome_nostro_id).maybeSingle();
        det.replaceChildren();
        if (error) { det.append(el("p",{class:"msg"},"Lettura delle referenze non riuscita.")); return; }
        const fonti = lista(canonico && canonico.allergeni_matrice && canonico.allergeni_matrice.referenze);
        if (!fonti.length) { det.append(el("p",{class:"muted"},"Nessuna referenza con categorie specificate nella matrice.")); return; }
        fonti.forEach(f=>{
          const contenuto = el("div",{class:"card"},el("b",{},f.descrizione),el("div",{class:"muted"},f.fornitore));
          for (const [chiave,titolo] of [["presenti","Dichiarati"],["tracce","Possibili tracce"],["da_verificare","Da verificare"]]) {
            const nomi=etichetteAllergeniRicetta(f[chiave]); if (nomi) contenuto.append(el("div",{},titolo+" · "+nomi));
          }
          contenuto.append(el("div",{class:"muted"},[f.stato_fonte,f.fonte].filter(Boolean).join(" · ")));
          const matrice = el("details",{});
          matrice.append(el("summary",{},"Vedi le 14 categorie della matrice"));
          const elenco = el("dl",{});
          for (const [codice,nome] of Object.entries(categorieAllergeniRicette)) {
            elenco.append(el("dt",{},el("b",{},nome)),el("dd",{},(f.stati || {})[codice] || "Nessun dato"));
          }
          matrice.append(elenco);
          if (f.nota) matrice.append(el("p",{class:"muted"},f.nota));
          contenuto.append(matrice);
          det.append(contenuto);
        });
      }}));
    }
    if (mancanti.length) area.append(el("p",{class:"muted"},el("b",{},"Ingredienti senza riscontro · "),mancanti.join(", ")));
  }
  function apriRicetta(r) {
    mostra("v-ricetta"); avviso("");
    const t = $("rr-testa"); t.dataset.ricetta = r.id; t.replaceChildren(el("h1", {}, r.nome)); if (r.foto_url) t.append(el("img", { src: r.foto_url, alt: r.nome, style: "max-width:100%;width:320px;border-radius:12px;display:block;margin:.4rem 0" }));
    t.append(el("p", { class: "muted" }, [r.base_nome ? "Variante di " + r.base_nome + (r.extra_per === "pezzo" ? ": qui solo gli extra per pezzo" : "") : "", r.porzioni ? r.porzioni + " pezzi per dose" : "", r.peso_pezzo_g ? num(r.peso_pezzo_g) + " g a pezzo" : ""].filter(Boolean).join(" · ")));
    const produci = el("button", { type: "button" }, "Produci questa ricetta");
    produci.addEventListener("click", () => {
      prDaScheda = r.id;
      mostra("v-elenco");
      vaiAPannello("produzione");
    });
    t.append(produci);
    const allergeni = el("details",{class:"card"});
    allergeni.append(el("summary",{},el("b",{},"Allergeni degli ingredienti e delle basi")));
    t.append(allergeni);
    allergeni.addEventListener("toggle",() => {
      if (allergeni.open && !allergeni.dataset.letto) {
        allergeni.dataset.letto = "1";
        riscontroAllergeniRicetta(r,allergeni);
      }
    });
    if (r.base_id) t.append(pulsanteGC("Apri la base · " + (r.base_nome || "ricetta"), () => apriRicettaDaId(r.base_id), "small sec"));
    if (varianteSenzaBase(r)) t.append(el("p", { class: "msg" }, "Questa variante riporta il nome della base, ma manca il collegamento. Verifica gli ingredienti della scheda prima di registrare."));
    if (!(Number(r.porzioni) > 0) || !(Number(r.peso_pezzo_g) > 0)) {
      t.append(el("p", { class: "muted" }, !(Number(r.porzioni) > 0)
        ? "Mancano i pezzi per dose. Per produrla, indica in Produzione quante dosi hai lavorato e quanto hai ottenuto."
        : "Peso del pezzo da completare. Puoi produrre in pezzi oppure indicare kg ottenuti e dosi lavorate."));
    }
    if (r.prodotto_id) {
      const b = el("button", { type: "button", class: "sec small" }, "Apri nel Menu (" + r.prodotto_codice + ")");
      b.addEventListener("click", async () => { await caricaProdotti(); const p = prodotti.find((x) => x.id === r.prodotto_id); if (p) apriProdotto(p); });
      t.append(b);
    } else if (!r.semilavorato) {
      const b = el("button", { type: "button", class: "small" }, "Metti nel Menu");
      b.addEventListener("click", async () => {
        b.disabled = true;
        const { data: id, error } = await db.rpc("menu_da_ricetta", { p_ricetta: r.id });
        if (error) { avviso("Non salvato: " + error.message); b.disabled = false; return; }
        await caricaProdotti(); const p = prodotti.find((x) => x.id === id); if (p) apriProdotto(p);
      });
      t.append(b);
    }
    db.from("ricette_archivio_collegamenti").select("*").eq("ricetta_id", r.id).eq("attivo", true).limit(5).then(({ data: lg }) => {
      if (t.dataset.ricetta !== String(r.id)) return;
      (lg || []).forEach((c) => { const bt = el("button", { type: "button", class: "sec small" }, "Scheda sorgente: " + (c.nome_archivio || "Archivio Dolce")); bt.addEventListener("click", () => { const h = schedaDi("archiviodolce").match(/^#\/([a-z0-9-]+)\/([a-z0-9-]+)$/i); if (!h) return; ricorda("scheda_" + h[1], h[2]); ricorda("apri_" + h[2], c.archivio_id); mostra("v-elenco"); sezione(h[1]); }); t.append(bt); });
    });
    const tb = $("rr-righe"); tb.replaceChildren();
    const h = el("tr"); ["Ingrediente", "Nome nostro", "Quantità"].forEach((x, i) => h.append(el("th", i === 2 ? { class: "n" } : {}, x))); tb.append(h);
    (r.righe || []).forEach((i) => {
      const tr = el("tr"); tr.append(el("td", {}, i.testo), el("td", {}, i.nome || "—"), el("td", { class: "n" }, i.q === null ? "non scritta" : num(i.q) + " " + (i.u || "")));
      tb.append(tr);
    });
    if (!(r.righe || []).length) tb.append(el("caption", { class: "muted" }, r.base_nome ? "Nessun extra: è la ricetta base." : "Nessun ingrediente scritto."));
    db.from("ricette_ingredienti_scheda").select("*").eq("ricetta_id", r.id).then(({ data: sc }) => {
      if (t.dataset.ricetta !== String(r.id)) return;
      const per = new Map((sc || []).map((x) => [x.testo, x])); const righe = [...tb.querySelectorAll("tr")];
      righe[0].append(el("th", {}, "Scheda tecnica"));
      (r.righe || []).forEach((i, k) => {
        const x = per.get(i.testo), td = el("td", { class: "muted", style: "font-size:.85rem" });
        if (x && x.scheda_ingredienti) { td.append(x.scheda_ingredienti); if ((x.scheda_additivi || []).length) td.append(el("div", {}, "Additivi: " + x.scheda_additivi.join(", "))); if ((x.scheda_allergeni || []).length) td.append(el("div", {}, el("b", {}, "Allergeni: " + x.scheda_allergeni.join(", ")))); if (!x.scheda_confermata) td.append(el("div", { class: "tag giallo" }, "da confermare")); }
        else if (x && x.scheda_mancante) td.append(el("span", { class: "tag rosso" }, "Manca la scheda tecnica"));
        else td.append("—");
        if (righe[k + 1]) righe[k + 1].append(td);
      });
    });
    costiRicetta(r, tb);
  }
  // Costo, margine e valori nutrizionali di una ricetta (viste ricette_margini, ricette_ingredienti_costo, ricette_nutrizione: migrazioni 0250-0252).
  // Il costo non vale mai zero per ciò che manca: gli ingredienti senza nome nostro o senza prezzo restano fuori e la ricetta è «parziale».
  async function costiRicetta(r, tb) {
    const tabella = tb.closest("table") || tb;
    tabella.parentElement.querySelectorAll(".rr-extra").forEach((x) => x.remove());
    const box = el("div", { class: "rr-extra" }); tabella.after(box);
    box.append(el("p", { class: "muted" }, "Calcolo costi e valori nutrizionali…"));
    const [rm, rn, ri] = await Promise.all([
      db.from("ricette_margini").select("*").eq("ricetta_id", r.id).maybeSingle(),
      db.from("ricette_nutrizione").select("*").eq("ricetta_id", r.id).maybeSingle(),
      db.from("ricette_ingredienti_costo").select("testo,ordine,stato,costo,prezzo_confronto,unita_confronto,prezzo_del,fonte_prezzo,convertito,conversione_nota").eq("ricetta_id", r.id).order("ordine")]);
    box.replaceChildren();
    const kv = (k, v) => el("div", { class: "kv" }, el("span", {}, k), el("b", {}, v));
    const m = rm.data;
    if (rm.error) box.append(el("p", { class: "msg" }, "Costi non disponibili: " + rm.error.message));
    else if (m) {
      const c = el("div", { class: "card" }); c.append(el("h4", { style: "margin:0 0 .3rem" }, "Costo e margine"));
      c.append(el("span", { class: "tag " + (m.completo ? "fatto" : "giallo") }, m.completo ? "costo completo" : "costo parziale: " + m.ingredienti_valorizzati + " ingredienti su " + m.ingredienti_totali));
      c.append(kv("Costo per dose", m.costo_dose === null ? "—" : euro(m.costo_dose)), kv("Costo per pezzo", m.costo_pezzo === null ? "—" : euro(m.costo_pezzo)),
        kv("Prezzo al banco", m.prezzo_banco === null ? "non indicato" : euro(m.prezzo_banco)),
        kv("Margine", m.margine_pct === null ? "—" : euro(m.margine_eur) + " · " + String(m.margine_pct).replace(".", ",") + "%"));
      const manca = [];
      if (m.senza_nome_nostro) manca.push(m.senza_nome_nostro + " senza nome nostro");
      if (m.senza_prezzo) manca.push(m.senza_prezzo + " senza prezzo di acquisto");
      if (m.non_valorizzabili) manca.push(m.non_valorizzabili + " con unità non confrontabile o «q.b.»");
      if (m.bagna_non_conteggiata) manca.push("la bagna (g per pezzo) non è conteggiata");
      if (m.pezzi_per_dose === null) manca.push("mancano i pezzi per dose");
      if (!m.completo) c.append(el("p", { class: "msg" }, "Il costo non conta: " + (manca.join(", ") || "alcuni dati") + ". Il margine è sovrastimato. Per completarlo: dare un «nome nostro» agli ingredienti e farli comparire in una fattura."));
      c.append(el("p", { class: "muted" }, "Il margine non è l'utile netto: contano solo le materie prime, dall'ultimo prezzo di acquisto."));
      const nAcqua = (ri.data || []).filter((x) => x.fonte_prezzo === "senza costo").length;
      if (nAcqua) c.append(el("p", { class: "msg info" }, nAcqua + (nAcqua === 1 ? " ingrediente è acqua di rubinetto" : " ingredienti sono acqua di rubinetto") + ": costo zero."));
      const nDaControllare = (ri.data || []).filter((x) => x.stato === "quantità da controllare").length;
      if (nDaControllare) c.append(el("p", { class: "msg" }, nDaControllare + (nDaControllare === 1 ? " quantità sembra sbagliata" : " quantità sembrano sbagliate") + " (oltre 30 kg o litri): il costo non conta finché non viene corretta."));
      const mancanti = (ri.data || []).filter((x) => !String(x.stato).startsWith("ok"));
      const nListino = (ri.data || []).filter((x) => x.stato === "ok da listino").length;
      if (nListino) c.append(el("p", { class: "msg info" }, nListino + (nListino === 1 ? " ingrediente usa" : " ingredienti usano") + " un prezzo di listino (indicativo) perché manca quello di fattura."));
      const nConv = (ri.data || []).filter((x) => x.convertito).length;
      if (nConv) c.append(el("p", { class: "msg info" }, nConv + (nConv === 1 ? " ingrediente è convertito" : " ingredienti sono convertiti") + " da grammi a pezzi o litri con un peso medio da confermare (per esempio un uovo = 55 g)."));
      if (mancanti.length) {
        const det = el("details", {}, el("summary", {}, "Cosa manca ingrediente per ingrediente (" + mancanti.length + ")"));
        mancanti.forEach((x) => det.append(el("div", { class: "kv" }, el("span", {}, x.testo), el("b", {}, x.stato))));
        c.append(det);
      }
      const ok = (ri.data || []).filter((x) => String(x.stato).startsWith("ok"));
      if (ok.length) {
        const det = el("details", {}, el("summary", {}, "Ingredienti valorizzati (" + ok.length + ")"));
        ok.forEach((x) => det.append(el("div", { class: "kv" }, el("span", {}, x.testo + " · " + euro(x.prezzo_confronto) + " " + String(x.unita_confronto || "").replace("€", "") + (x.prezzo_del ? " del " + data(x.prezzo_del) : "") + (x.fonte_prezzo === "listino" ? " · da listino" : "")), el("b", {}, euro(x.costo)))));
        c.append(det);
      }
      box.append(c);
    }
    const n = rn.data;
    if (n && n.peso_totale_g) {
      const c = el("div", { class: "card" }); c.append(el("h4", { style: "margin:0 0 .3rem" }, "Valori nutrizionali per 100 g"));
      const cop = Number(n.copertura_pct);
      c.append(el("span", { class: "tag " + (cop >= 100 ? "fatto" : "giallo") }, "calcolati sul " + cop + "% del peso"));
      const f1 = (v) => (v === null || v === undefined ? "—" : String(v).replace(".", ","));
      if (n.kcal_100g === null) c.append(el("p", { class: "muted" }, "Nessun ingrediente ha un valore nutrizionale: non si può calcolare."));
      else {
        c.append(kv("Energia", n.kcal_100g + " kcal"), kv("Grassi", f1(n.grassi_100g) + " g (di cui saturi " + f1(n.saturi_100g) + " g)"),
          kv("Carboidrati", f1(n.carboidrati_100g) + " g (di cui zuccheri " + f1(n.zuccheri_100g) + " g)"), kv("Fibre", f1(n.fibre_100g) + " g"),
          kv("Proteine", f1(n.proteine_100g) + " g"), kv("Sale", f1(n.sale_100g) + " g"));
        if (n.kcal_pezzo !== null) c.append(kv("Energia per pezzo", n.kcal_pezzo + " kcal"));
        else if (n.e_variante) c.append(el("p", { class: "muted" }, "Variante: i valori per pezzo richiedono anche la base."));
        if (cop < 100) c.append(el("p", { class: "msg" }, "Solo il " + cop + "% del peso ha un valore nutrizionale: i numeri sono parziali. Gli ingredienti non coperti non contano."));
      }
      c.append(el("p", { class: "muted" }, "Valori medi USDA, indicativi: da confermare con le schede tecniche dei prodotti usati."));
      box.append(c);
    }
  }
  $("ri-cerca").addEventListener("input", disegnaRicette); $("ri-filtro").addEventListener("change", disegnaRicette);

  // ── Sezioni e schede ─────────────────────────────────────────────────────
  // Le schede senza «pannello» sono pagine create e ancora vuote: dicono cosa conterranno.
  const VUOTA = (titolo, cosa, fonte, stato) => ({ titolo, cosa, fonte, stato });
  const SEZIONI = [
    { id: "s1", nome: "Pagine iniziali", schede: [
      { id: "cose-da-guardare", nome: "Cose da guardare", pannello: "guardare" },
      { id: "dashboard", nome: "Dashboard", pannello: "dashboard" },
      { id: "alert", nome: "Alert", pannello: "alert" },
      { id: "inserisci", nome: "Inserisci", pannello: "inserisci" },
      { id: "importa", nome: "Importa", pannello: "importa" } ] },
    { id: "s2", nome: "Fatture e documenti", schede: [
      { id: "fatture", nome: "Fatture", pannello: "fatture" },
      { id: "estere", nome: "Fatture estere", pannello: "estere" },
      { id: "emesse", nome: "Fatture emesse", pannello: "emesse" },
      { id: "righeacquisti", nome: "Righe acquisti", pannello: "righeacquisti" },
      { id: "corrispettivi", nome: "Corrispettivi", pannello: "corrispettivi" },
      { id: "fornitori", nome: "Fornitori", pannello: "fornitori" },
      { id: "listini", nome: "Listini fornitori", pannello: "listini" },
      { id: "archivio", nome: "Archivio", pannello: "archiviodoc" },
      { id: "atti", nome: "Atti amministrativi", pannello: "atti" },
      { id: "protocollo", nome: "Scheda protocollo", pannello: "protocollo" },
      { id: "posta", nome: "Posta in arrivo", pannello: "posta" },
      { id: "posta-parole", nome: "Posta da leggere", pannello: "postaleggere" } ] },
    { id: "s3", nome: "Cassa, banca e pagamenti", schede: [
      { id: "registrazioni", nome: "Prima nota", pannello: "primanota" },
      { id: "verificapn", nome: "Verifica prima nota", pannello: "verificapn" },
      { id: "conti", nome: "Conti", pannello: "banca" },
      { id: "collegare", nome: "Da collegare", pannello: "collegare" },
      { id: "riconc", nome: "Riconciliazione banca", pannello: "riconc" },
      { id: "cassa", nome: "Cassa", pannello: "cassa" },
      { id: "coerenza", nome: "Coerenza POS", pannello: "coerenza" },
      { id: "assegni", nome: "Assegni", pannello: "assegni", gruppo: "assegni", breve: "Assegni in banca" },
      { id: "carnet", nome: "Carnet", pannello: "assegnicarnet", gruppo: "assegni", breve: "Carnet" },
      { id: "registro-assegni", nome: "Registro assegni", pannello: "assegniregistro", gruppo: "assegni", breve: "Registro" },
      { id: "pagare", nome: "Da pagare", pannello: "dapagare" },
      { id: "cartepers", nome: "Carte personali", pannello: "cartepers" },
      { id: "estratti-tutti", nome: "Estratti", pannello: "estrattitutti" },
      { id: "pacchetto", nome: "Pacchetto commercialista", pannello: "pacchetto" },
      { id: "riconc-stipendi", nome: "Riconciliazione: stipendi", pannello: "riconcstip" }, { id: "riconc-documenti", nome: "Riconciliazione: documenti", pannello: "riconcdoc" }, { id: "bonifici", nome: "Bonifici", pannello: "bonifici" }, { id: "distinta-bonifici", nome: "Distinta bonifici", pannello: "bonifici" }, { id: "pagopa", nome: "PagoPA", pannello: "pagopa", nascosta: true }, { id: "paypal", nome: "PayPal", pannello: "paypal" }, { id: "regole-banca", nome: "Regole banca", pannello: "regolebanca" } ] },
    { id: "s4", nome: "Contabilità e prospetti", schede: [
      { id: "bilancio", nome: "Bilancio", pannello: "bilancio" },
      { id: "piano-dei-conti", nome: "Piano dei conti", pannello: "pianoconti" },
      { id: "finanziaria", nome: "Finanziaria", pannello: "finanziaria" },
      { id: "controllomese", nome: "Controllo mensile", pannello: "controllomese" },
      { id: "dividendi", nome: "Dividendi ai soci", pannello: "soci" }, { id: "analitiche", nome: "Analitiche", pannello: "analitiche" },
      { id: "previsioni", nome: "Previsioni", vuota: VUOTA("Previsioni", "Budget, utile obiettivo, acquisti previsti e dati ISA.", "Nessuno: nei documenti letti non ci sono budget, utile obiettivo né dati ISA.", "Senza dati. Non invento previsioni: servono i documenti del consulente.") },
      { id: "beni", nome: "Mutui e finanziamenti", pannello: "mutui" } ] },
    { id: "s5", nome: "Tributi e cartelle", schede: [
      { id: "tributi", nome: "Tributi", pannello: "tributi" },
      { id: "avvisi", nome: "Avvisi e cartelle", pannello: "cartelle" },
      { id: "pagopa", nome: "PagoPA", pannello: "pagopa" } ] },
    { id: "s6", nome: "Altre pagine fiscali", schede: [
      { id: "f24", nome: "F24", pannello: "f24" },
      { id: "770", nome: "770 e dichiarazioni", pannello: "770" },
      { id: "iva", nome: "IVA", pannello: "iva" },
      { id: "inps", nome: "INPS", pannello: "inps" },
      { id: "ritenute", nome: "Ritenute", pannello: "ritenute" },
      { id: "calendario", nome: "Calendario e scadenze", pannello: "calendario" } ] },
    { id: "s7", nome: "Vecchie voci fiscali", schede: [
      { id: "vecchie-voci-fiscali", nome: "Vecchie voci fiscali", vuota: VUOTA("Vecchie voci fiscali", "Le voci fiscali del vecchio gestionale, da portare nella struttura nuova.", "Il vecchio gestionale non è collegato a questo database.", "Senza dati. Serve l'esportazione del vecchio gestionale: finché non c'è, non si mostra nulla.") } ] },
    { id: "s8", nome: "Noleggi e veicoli", schede: [
      { id: "fascicoli-noleggio", nome: "Fascicoli noleggio", pannello: "veicoli" },
      { id: "auto-e-conducenti", nome: "Auto e conducenti", pannello: "conducenti" },
      { id: "verbali-dei-noleggi", nome: "Verbali dei noleggi", pannello: "verbali" },
      { id: "costi-dei-noleggi", nome: "Costi dei noleggi", pannello: "veicoli", nascosta: true } ] },
    { id: "s9", nome: "Controlli, consulente e assistenza", schede: [
      { id: "controlli-e-consulente", nome: "Controlli e consulente", pannello: "controlli" } ] },
    { id: "s10", nome: "Impostazioni e integrazioni", schede: [
      { id: "utenti", nome: "Utenti e accessi", pannello: "utentiacc" },
      { id: "collegamenti", nome: "Collegamenti", pannello: "collegamenti" },
      { id: "sistema", nome: "Sistema", pannello: "sistema" },
      { id: "fonti-dati", nome: "Da dove arrivano i dati", pannello: "fonti" },
      { id: "mittenti", nome: "Mittenti email attendibili", pannello: "mittenti" } ] },
    { id: "s11", nome: "Collaboratori e paghe: persone", tutte: true, schede: [
      { id: "anagrafica", nome: "Anagrafica", pannello: "dipendenti" },
      { id: "documenti-personali", nome: "Documenti personali", pannello: "docpers" },
      { id: "contratti", nome: "Assunzione e contratti", pannello: "hrcontr" },
      { id: "presenze", nome: "Foglio presenze", pannello: "hrpresenze" },
      { id: "turni", nome: "Turni", pannello: "hrturni" },
      { id: "ferie", nome: "Ferie e permessi", pannello: "hrferie" },
      { id: "timbrature", nome: "Timbrature", pannello: "hrtimb" },
      { id: "missioni", nome: "Missioni", pannello: "hrmiss" } ] },
    { id: "s12", nome: "Collaboratori e paghe: retribuzioni", tutte: true, schede: [
      { id: "fascicolo-paghe", nome: "Fascicolo paghe", pannello: "fascpaghe" },
      { id: "cedolini", nome: "Paghe (netti)", pannello: "cedolini" },
      { id: "tredicesima", nome: "13ª e 14ª", pannello: "hrmens" },
      { id: "tfr", nome: "TFR", pannello: "hrtfr" },
      { id: "calcola-f24", nome: "Calcola F24", pannello: "hrf24" } ] },
    { id: "s13", nome: "Portale collaboratori", tutte: true, schede: [
      { id: "portale-collaboratori", nome: "Portale collaboratori", pannello: "hrportale" } ] },
    { id: "s22", nome: "Collaboratori e paghe: archivio salari e controlli", tutte: true, schede: [
      { id: "pannello-hr", nome: "Pannello di controllo", pannello: "hrcontrolli" },
      { id: "diagnostica-hr", nome: "Diagnostica", pannello: "hrcontrolli", nascosta: true },
      { id: "impostazioni-hr", nome: "Impostazioni", pannello: "hrcontrolli", nascosta: true },
      { id: "riepilogo-salari", nome: "Riepilogo salari", pannello: "hrcontrolli", nascosta: true },
      { id: "da-controllare", nome: "Da controllare", pannello: "hrcontrolli", nascosta: true },
      { id: "documenti-azienda", nome: "Documenti azienda", pannello: "hrcontrolli", nascosta: true },
      { id: "verifica-estratti", nome: "Verifica estratti", pannello: "hrcontrolli", nascosta: true },
      { id: "rapporti-finanziari", nome: "Rapporti finanziari", pannello: "hrcontrolli", nascosta: true },
      { id: "consulente", nome: "Consulente", pannello: "hrcontrolli", nascosta: true },
      { id: "riconciliazione-pagamenti", nome: "Riconciliazione pagamenti", pannello: "hrcontrolli", nascosta: true },
      { id: "prove-bancarie", nome: "Prove bancarie", pannello: "hrcontrolli", nascosta: true },
      { id: "acquisizioni-bancarie", nome: "Acquisizioni bancarie", pannello: "hrcontrolli", nascosta: true },
      { id: "riconciliazione-estratti", nome: "Riconciliazione estratti", pannello: "hrcontrolli", nascosta: true } ] },
    { id: "s14", nome: "HACCP e Lotti: produzione, scorte, acquisti", schede: [
      { id: "associa", nome: "Fornitori e dizionario", pannello: "associa" },
      { id: "magazzino", nome: "Magazzino", pannello: "magazzino" },
      { id: "ricezione", nome: "Carico merci", pannello: "ricezionemerce" },
      { id: "ricette", nome: "Ricette", pannello: "ricette" },
      { id: "archivio-dolce", nome: "Archivio Dolce", pannello: "archiviodolce" },
      { id: "costiacq", nome: "Costi acquistati", pannello: "costiacq" },
      { id: "produzione", nome: "Produzione", pannello: "produzione" },
      { id: "ordini", nome: "Ordini", pannello: "ordini", tab: "ordina" },
      { id: "lavagna", nome: "Lavagna magazzino", pannello: "lavmag" },
      { id: "richieste", nome: "Richieste da ordinare", pannello: "ordini", tab: "lavagna" },
      { id: "cataloghi", nome: "Cataloghi fornitori", pannello: "cataloghi" },
      { id: "comparatore", nome: "Confronto prezzi", pannello: "ordini", tab: "confronta" },
      { id: "scorte", nome: "Scorte minime", pannello: "scorte" } ] },
    { id: "s15", nome: "HACCP e Lotti: registri e controlli", schede: [
      { id: "allergeni", nome: "Libro allergeni", pannello: "allergeni" },
      { id: "haccp", nome: "HACCP", pannello: "haccp" },
      { id: "archivio", nome: "Lotti e archivio", pannello: "archivio" },
      { id: "smaltimenti", nome: "Smaltimenti", pannello: "smaltimenti" },
      { id: "etichette", nome: "Etichette", pannello: "etichette" } ] },
    { id: "s16", nome: "HACCP e Lotti: impostazioni", schede: [
      { id: "impostazioni-haccp", nome: "Impostazioni HACCP", pannello: "imphaccp" } ] },
    { id: "s17", nome: "Home operativa dei reparti: tablet", schede: [
      { id: "home-reparti", nome: "Home reparti", pannello: "homerep" } ] },
    { id: "s18", nome: "Menu digitale: carta e servizio", schede: [
      { id: "vetrina", nome: "Vetrina Menu", pannello: "vetrina" },
      { id: "prodotti", nome: "Prodotti", pannello: "prodotti" },
      { id: "carta", nome: "Carta e QR", pannello: "cartaqr" },
      { id: "ordini-locale", nome: "Ordini del locale", pannello: "ordinilocale" } ] },
    { id: "s19", nome: "Colazioni B&B: area del titolare", schede: [
      { id: "strutture", nome: "Strutture", pannello: "bbstrutture" },
      { id: "camere", nome: "Camere", pannello: "bbcamere" },
      { id: "offerte", nome: "Offerte", pannello: "bboff" },
      { id: "ordini-del-giorno", nome: "Ordini del giorno", pannello: "bbordini" },
      { id: "ricariche", nome: "Ricariche", pannello: "bbricariche" },
      { id: "incassi", nome: "Incassi", pannello: "bbincassi" },
      { id: "banco", nome: "Banco", pannello: "bbbanco" },
      { id: "impostazioni-bb", nome: "Impostazioni", pannello: "bbimpost" } ] },
    { id: "s20", nome: "Colazioni B&B: area dell'albergatore", schede: [
      { id: "area-albergatore", nome: "Area dell'albergatore", pannello: "bbalb" } ] },
    { id: "s21", nome: "Colazioni B&B: pagine pubbliche e dell'ospite", schede: [
      { id: "pagine-ospite", nome: "Pagine dell'ospite", pannello: "bbospite" } ] },
  ];
  const ricorda = (k, v) => { try { if (v === undefined) return localStorage.getItem(k); localStorage.setItem(k, v); } catch { return null; } };
  let sezioneAperta = null;
  // Sezioni con tabelle a colonne: la pagina si allarga (su telefono e tablet resta a una colonna)
  const SEZIONI_LARGHE = ["s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10", "s11", "s12", "s14", "s15", "s18", "s19", "s22"];
  // Cronologia delle schede aperte, per il pulsante «Indietro» della barra in alto
  const pila = [];
  // ── Impaginazione del vecchio sito: scheda del titolo (area, titolo, regola della pagina) ──
  function disegnaTestata(z, s) {
    const t = $("testata"); t.replaceChildren();
    document.querySelectorAll(".gc-assorbito").forEach((e) => e.classList.remove("gc-assorbito"));
    if (s.vuota) { t.hidden = true; return; }
    t.append(el("div", { class: "area" }, z.nome), el("h1", {}, s.nome));
    if (s.gruppo && window.innerWidth > 900) {
      const g = el("div", { class: "tabs gruppo", role: "group", "aria-label": "Viste di questa pagina" });
      z.schede.filter((x) => x.gruppo === s.gruppo && x.pannello).forEach((x) => { const b = el("button", { type: "button", class: x.id === s.id ? "on" : "" }, x.breve || x.nome); b.addEventListener("click", () => vaiNav(z.id + "/" + x.id)); g.append(b); });
      t.append(g);
    }
    // la prima riga di spiegazione del pannello (senza id: quelle con id si aggiornano da sole) passa nella scheda del titolo
    const p = document.getElementById("p-" + s.pannello);
    const intro = p && p.firstElementChild && p.firstElementChild.matches("p.muted") && !p.firstElementChild.id ? p.firstElementChild : null;
    if (intro && intro.textContent.trim()) { t.append(el("p", {}, intro.textContent.trim())); intro.classList.add("gc-assorbito"); }
    t.hidden = false;
  }
  // ── Navigazione GestionaleCloud: barra in alto con le 5 aree, menu laterale con le schede, barra in basso su telefono ──
  const AREE = [
    { id: "erp", nome: "ERP", sezioni: ["s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10"] },
    { id: "hr", nome: "HR", sezioni: ["s11", "s12", "s13", "s22"] },
    { id: "lotti", nome: "Lotti", sezioni: ["s14", "s15", "s16", "s17"] },
    { id: "menu", nome: "Menu", sezioni: ["s18"] },
    { id: "bb", nome: "B&B", sezioni: ["s19", "s20", "s21"] } ];
  // Menu dell'area ERP per lavoro da fare (tappa 3, 23/11/2026). Ogni voce è «sezione/scheda»: cambia solo dove si vede nel menu, non l'indirizzo.
  const MENU_ERP = [
    { nome: "Oggi", voci: ["s1/cose-da-guardare", "s1/dashboard", "s1/alert", "s1/inserisci", "s1/importa"] },
    { nome: "Fatture e fornitori", voci: ["s2/fatture", "s2/estere", "s2/emesse", "s2/righeacquisti", "s2/corrispettivi", "s2/fornitori", "s2/listini"] },
    { nome: "Soldi: cassa e banca", voci: ["s3/registrazioni", "s3/verificapn", "s3/conti", "s3/collegare", "s3/riconc", "s3/cassa", "s3/coerenza", "s3/assegni", "s3/pagare", "s3/cartepers", "s3/riconc-stipendi", "s3/riconc-documenti", "s3/bonifici", "s3/distinta-bonifici", "s3/paypal", "s3/regole-banca"] },
    { nome: "Tributi e fisco", voci: ["s5/tributi", "s5/avvisi", "s5/pagopa", "s6/f24", "s6/770", "s6/iva", "s6/inps", "s6/ritenute", "s6/calendario", "s3/pacchetto"] },
    { nome: "Contabilità", voci: ["s4/bilancio", "s4/piano-dei-conti", "s4/finanziaria", "s4/controllomese", "s4/dividendi", "s4/analitiche", "s4/beni"] },
    { nome: "Documenti e posta", voci: ["s2/archivio", "s2/atti", "s2/protocollo", "s2/posta", "s2/posta-parole", "s3/estratti-tutti"] },
    { nome: "Noleggi e veicoli", voci: ["s8/fascicoli-noleggio", "s8/auto-e-conducenti", "s8/verbali-dei-noleggi"] },
    { nome: "Controlli e assistenza", voci: ["s9/controlli-e-consulente"] },
    { nome: "Impostazioni", voci: ["s10/utenti", "s10/collegamenti", "s10/sistema", "s10/fonti-dati", "s10/mittenti"] } ];
  const areaDi = (zid) => AREE.find((x) => x.sezioni.includes(zid)) || AREE[0];
  const inizioArea = (x) => (x.id === "erp" ? "s1/cose-da-guardare" : x.sezioni[0]);
  // le schede costruite; se una sezione non ne ha ancora, quelle segnaposto
  const schedeVisibili = (z) => { if (z.tutte) return z.schede; const c = z.schede.filter((x) => x.pannello); return c.length ? c : z.schede; };
  function chiudiMenu() { $("menu-velo").hidden = true; $("menu-lat").classList.remove("aperto"); }
  function apriMenu() { $("menu-velo").hidden = false; $("menu-lat").classList.add("aperto"); }
  function vaiNav(h) { chiudiMenu(); if ($("v-elenco").hidden) mostra("v-elenco"); vaiA(h); }
  function disegnaNavigazione(z, s) {
    const area = areaDi(z.id);
    const tl = $("toplinks"); tl.replaceChildren();
    AREE.forEach((x) => {
      const l = el("a", { href: "#/" + inizioArea(x) }, x.nome);
      if (x === area) { l.className = "active"; l.setAttribute("aria-current", "page"); }
      l.addEventListener("click", (ev) => { ev.preventDefault(); vaiNav(inizioArea(x)); });
      tl.append(l);
    });
    const m = $("menu-lat"); m.replaceChildren();
    const chiudi = el("button", { type: "button", class: "sec small" }, "Chiudi");
    chiudi.addEventListener("click", chiudiMenu);
    m.append(el("div", { class: "menu-tit" }, el("b", {}, area.nome), chiudi));
    const capoGruppo = new Set();
    const voce = (zz, ss) => {
      if (ss.gruppo) { if (capoGruppo.has(ss.gruppo)) return; capoGruppo.add(ss.gruppo); }   // una sola voce per gruppo (Assegni, Carnet, Registro)
      // una scheda nascosta (è una scheda interna di un'altra pagina) accende la voce che ha lo stesso pannello
      const attiva = zz.id === z.id && (ss.id === s.id || (ss.gruppo && ss.gruppo === s.gruppo) || (s.nascosta && ss.pannello === s.pannello));
      const a = el("a", { href: "#/" + zz.id + "/" + ss.id }, el("i", { class: "tiny-dot" }), ss.nome);
      if (attiva) { a.className = "active"; a.setAttribute("aria-current", "page"); }
      a.addEventListener("click", (ev) => { ev.preventDefault(); vaiNav(zz.id + "/" + ss.id); });
      m.append(a);
    };
    if (area.id === "erp") {
      // Area ERP per lavoro da fare; gli indirizzi (#/sN/scheda) restano quelli di prima.
      const usate = new Set(), cerca = (k) => { const [zid, sid] = k.split("/"), zz = SEZIONI.find((x) => x.id === zid), ss = zz && zz.schede.find((x) => x.id === sid && x.pannello); return zz && ss ? [zz, ss] : null; };
      MENU_ERP.forEach((g) => { const voci = g.voci.map(cerca).filter(Boolean); if (!voci.length) return; m.append(el("div", { class: "navgroup" }, g.nome)); voci.forEach(([zz, ss]) => { usate.add(zz.id + "/" + ss.id); voce(zz, ss); }); });
      // rete di sicurezza: una pagina nuova non elencata sopra non sparisce dal menu
      const altre = []; area.sezioni.forEach((zid) => { const zz = SEZIONI.find((x) => x.id === zid); if (zz) zz.schede.forEach((ss) => { if (ss.pannello && !ss.nascosta && !usate.has(zz.id + "/" + ss.id) && !(ss.gruppo && capoGruppo.has(ss.gruppo))) altre.push([zz, ss]); }); });
      if (altre.length) { m.append(el("div", { class: "navgroup" }, "Altre pagine")); altre.forEach(([zz, ss]) => voce(zz, ss)); }
    } else {
      area.sezioni.forEach((zid) => {
        const zz = SEZIONI.find((x) => x.id === zid); if (!zz) return;
        m.append(el("div", { class: "navgroup" }, zz.nome));
        schedeVisibili(zz).filter((ss) => !ss.nascosta).forEach((ss) => voce(zz, ss));
      });
    }
    m.append(el("div", { class: "sidefoot" }, "ImpresaSemplice", el("br"), "Ceraldi Group srl"));
    const att = m.querySelector("a.active");
    if (att) m.scrollTop = Math.max(0, att.offsetTop - 140);
    $("bb-area-nome").textContent = area.nome;
  }
  $("b-menu").addEventListener("click", apriMenu);
  $("menu-velo").addEventListener("click", chiudiMenu);
  document.addEventListener("keydown", (e) => { if (e.key === "Escape" && $("menu-lat").classList.contains("aperto")) chiudiMenu(); });
  $("brand-casa").addEventListener("click", (ev) => { ev.preventDefault(); vaiNav("s1/cose-da-guardare"); });
  $("bb-casa").addEventListener("click", (ev) => { ev.preventDefault(); vaiNav("s1/cose-da-guardare"); });
  $("bb-area").addEventListener("click", (ev) => { ev.preventDefault(); vaiNav(inizioArea(areaDi(sezioneAperta || "s1"))); });
  $("bb-menu").addEventListener("click", (ev) => { ev.preventDefault(); apriMenu(); });
  $("bb-prezzi").addEventListener("click", (ev) => { ev.preventDefault(); $("prezzi-fab").click(); });
  $("b-indietro").addEventListener("click", () => {
    if ($("v-elenco").hidden) { mostra("v-elenco"); return; }
    const prec = pila.length > 1 ? pila[pila.length - 2] : null;
    if (!prec) { sezione(SEZIONI[0].id); return; }
    pila.length -= 2; location.hash = "#/" + prec;
  });

  // Le 21 sezioni in un unico elenco a tendina, numerate come nella guida: meno confusione che 21 bottoni.
  function disegnaSezioni() {
    const n = $("sezioni"); n.replaceChildren();
    const sel = el("select", { id: "sezione-scelta", "aria-label": "Sezione del gestionale", style: "width:100%;font-size:1.05rem;padding:.6rem .8rem;border-radius:10px" });
    SEZIONI.forEach((z, i) => {
      const o = el("option", { value: z.id }, (i + 1) + ". " + z.nome);
      if (z.id === sezioneAperta) o.selected = true;
      sel.append(o);
    });
    sel.addEventListener("change", () => sezione(sel.value));
    n.append(sel);
  }

  // Indirizzo di ogni scheda: https://…/#/<sezione>/<scheda> (per esempio #/s14/magazzino). Si può copiare e incollare.
  // Pagine unite o spostate (tappa 3, 23/11/2026): i vecchi indirizzi continuano a funzionare.
  const INDIRIZZI_VECCHI = { "s1/stanze": "s1/cose-da-guardare", "s1/dafare": "s1/cose-da-guardare", "s9/cose-da-guardare": "s1/cose-da-guardare", "s3/pagopa": "s5/pagopa", "s8/costi-dei-noleggi": "s8/fascicoli-noleggio" };
  function apriDaIndirizzo() {
    const m = location.hash.match(/^#\/([a-z0-9-]+)(?:\/([a-z0-9-]+))?(?:\/([a-z0-9._-]+))?$/i); if (!m) return false;
    const alias = m[2] && INDIRIZZI_VECCHI[m[1] + "/" + m[2]]; if (alias) { m[1] = alias.split("/")[0]; m[2] = alias.split("/")[1]; }
    const z = SEZIONI.find((x) => x.id === m[1]); if (!z) return false;
    if (m[2] && z.schede.some((x) => x.id === m[2] && (x.pannello || x.vuota || z.tutte))) ricorda("scheda_" + z.id, m[2]);
    // terzo pezzo dell'indirizzo: pratica da aprire (#/s5/avvisi/396164: solo lettura, letto a freddo e a ogni hashchange); per le altre schede resta l'elemento da aprire (#/s14/archivio-dolce/r-156)
    pratica = null;
    if (m[2] && m[3] && PRATICHE_SCHEDE.includes(m[2]) && z.schede.some((x) => x.id === m[2])) pratica = { scheda: m[2], chiave: chiavePulita(m[3]), grezza: m[3] };
    else if (m[2] && m[3]) ricorda("apri_" + m[2], m[3]);
    sezione(z.id); return true;
  }
  window.addEventListener("hashchange", () => { if (!$("v-elenco").hidden) apriDaIndirizzo(); });
  function sezione(id) {
    const z = SEZIONI.find((x) => x.id === id) || SEZIONI[2];
    sezioneAperta = z.id; ricorda("sezione", z.id); disegnaSezioni();
    document.body.classList.toggle("larga", SEZIONI_LARGHE.includes(z.id));
    const n = $("schede"); n.replaceChildren();
    // Mostra solo le schede costruite (con pannello); i segnaposto restano nel codice finche' non si costruiscono.
    // Se una sezione non ha ancora schede costruite, mostra le sue come prima.
    const mostrate = schedeVisibili(z);
    const ricordata = ricorda("scheda_" + z.id);
    const s0 = mostrate.find((x) => x.id === ricordata) || z.schede.find((x) => x.id === ricordata && x.vuota) || mostrate[0];
    mostrate.filter((x) => !x.nascosta).forEach((s) => {
      const b = el("button", { type: "button", "data-scheda": s.id }, s.nome);
      b.addEventListener("click", () => scheda(z, s));
      n.append(b);
    });
    n.hidden = mostrate.filter((x) => !x.nascosta).length < 2;
    scheda(z, s0);
  }

  function scheda(z, s) {
    ricorda("scheda_" + z.id, s.id);
    if (pratica && pratica.scheda !== s.id) pratica = null;
    try { const h = "#/" + z.id + "/" + s.id + (chiavePratica(s.id) ? "/" + chiavePratica(s.id) : ""); if (location.hash !== h) history.replaceState(null, "", h); } catch { /* facoltativo */ }
    $("schede").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.scheda === s.id));
    disegnaNavigazione(z, s);
    { const k = z.id + "/" + s.id; if (pila[pila.length - 1] !== k) pila.push(k); }
    const pc = $("percorso");
    if (pc) {
      pc.replaceChildren();
      const parti = [["Gestionale", () => vaiA("s1/cose-da-guardare")], [z.nome, () => sezione(z.id)], [s.nome, null]];
      parti.forEach(([t, f], i) => {
        if (i) pc.append(el("span", { class: "sep", "aria-hidden": "true" }, "›"));
        if (f) { const b = el("button", { type: "button", class: "crumb" }, t); b.addEventListener("click", f); pc.append(b); }
        else pc.append(el("span", { class: "crumb-ora", "aria-current": "page" }, t));
      });
    }
    $("p-fatture").hidden = s.pannello !== "fatture";
    ["guardare", "cassa", "coerenza", "collegare", "assegni", "primanota", "inserisci", "importa", "dashboard", "alert", "corrispettivi", "righeacquisti", "atti", "protocollo", "emesse", "posta", "postaleggere", "verificapn", "riconc", "finanziaria", "controllomese", "bbstrutture", "bbbanco", "bboff", "bbricariche", "bbcamere", "bbordini", "bbincassi", "bbimpost", "bbalb", "bbospite", "cartaqr", "vetrina", "magazzino", "ricezionemerce", "produzione", "archivio", "collegamenti", "conducenti", "imphaccp", "homerep", "assegnicarnet", "assegniregistro", "archiviodolce", "archiviodoc", "controlli", "utentiacc", "sistema", "mutui", "allergeni", "etichette", "esterno", "ordini", "dapagare", "cartepers", "pacchetto", "fonti", "estrattitutti", "ritenute", "mittenti", "calendario", "bancov", "smaltimenti", "analitiche", "dipendenti", "lavmag", "scorte", "haccp", "fornitori", "banca", "stato", "f24", "tributi", "estere", "770", "cedolini", "fascpaghe", "docpers", "hrpresenze", "hrturni", "hrferie", "hrtimb", "hrmiss", "hrmens", "hrtfr", "hrf24", "hrcontr", "hrportale", "iva", "inps", "pagopa", "veicoli", "verbali", "paypal", "soci", "cartelle", "bonifici", "regolebanca", "riconcstip", "riconcdoc", "cataloghi", "ordinilocale", "bilancio", "pianoconti", "hrcontrolli", "associa", "prodotti", "ricette", "listini", "costiacq"].forEach((p) => $("p-" + p).hidden = s.pannello !== p);
    $("p-vuota").hidden = !s.vuota;
    disegnaTestata(z, s);
    avviso("");
    const chiaveNonValida = pratica && pratica.scheda === s.id && !pratica.chiave; if (chiaveNonValida) pratica = null;
    const caricatori = { guardare: caricaGuardare, fonti: caricaFonti, pacchetto: caricaPacchetto, estere: caricaEstere, tributi: caricaTributi, f24: caricaF24, "770": carica770, cedolini: caricaCedolini, fascpaghe: caricaFascPaghe, docpers: caricaDocPers, hrpresenze: caricaHrPresenze, hrturni: caricaHrTurni, hrferie: caricaHrFerie, hrtimb: caricaHrTimb, hrmiss: caricaHrMiss, hrmens: caricaHrMens, hrtfr: caricaHrTfr, hrf24: caricaHrF24, hrcontr: caricaHrContr, hrportale: caricaHrPortale, iva: caricaIva, inps: caricaInps, pagopa: caricaPagopa, veicoli: caricaVeicoli, mutui: caricaMutui, archiviodoc: caricaArchivioDoc, archiviodolce: caricaArchivioDolce, assegnicarnet: caricaCarnet, collegamenti: caricaCollegamenti, conducenti: caricaConducenti, imphaccp: caricaImpHaccp, homerep: caricaHomeReparti, ricezionemerce: caricaRicezioneMerce, assegniregistro: caricaRegAssegni, controlli: caricaControlli, utentiacc: caricaUtentiAcc, sistema: caricaSistema, cartepers: caricaCartePers, estrattitutti: caricaEstrattiTutti, postaleggere: caricaPostaLeggere, calendario: caricaCalendario, mittenti: caricaMittenti, ritenute: caricaRitenute, verbali: caricaVerbali, paypal: caricaPaypal, soci: caricaSoci, cartelle: caricaCartelle, bonifici: caricaBonifici, regolebanca: caricaRegoleBanca, riconcstip: caricaRiconcStip, riconcdoc: caricaRiconcDoc, cataloghi: caricaCataloghi, ordinilocale: caricaOrdiniLocale, bilancio: caricaBilancio, pianoconti: caricaPianoConti, hrcontrolli: caricaHrControlli, associa: caricaAssocia, prodotti: caricaProdotti, ricette: caricaRicette, costiacq: caricaCostiAcquistati };
    if (s.vuota) disegnaVuota(s.vuota);
    else if (caricatori[s.pannello]) caricatori[s.pannello]();
    else if (s.pannello === "stato") caricaStato();
    else if (s.pannello === "banca") caricaBanca();
    else if (s.pannello === "cassa") caricaCassa();
    else if (s.pannello === "coerenza") caricaCoerenza();
    else if (s.pannello === "collegare") caricaCollegare();
    else if (s.pannello === "assegni") caricaAssegni();
    else if (s.pannello === "primanota") caricaPrimaNota();
    else if (s.pannello === "inserisci") caricaInserisci();
    else if (s.pannello === "importa") caricaImporta();
    else if (s.pannello === "dashboard") caricaDashboard();
    else if (s.pannello === "alert") caricaAlert();
    else if (s.pannello === "corrispettivi") caricaCorrispettivi();
    else if (s.pannello === "righeacquisti") caricaRigheAcquisti();
    else if (s.pannello === "listini") caricaListini();
    else if (s.pannello === "atti") caricaAtti();
    else if (s.pannello === "protocollo") caricaProtocollo();
    else if (s.pannello === "emesse") caricaEmesse();
    else if (s.pannello === "posta") caricaPosta();
    else if (s.pannello === "verificapn") caricaVerificaPN();
    else if (s.pannello === "riconc") caricaRiconc();
    else if (s.pannello === "finanziaria") caricaFinanziaria();
    else if (s.pannello === "controllomese") caricaControlloMensile();
    else if (s.pannello === "bbstrutture") caricaBbStrutture();
    else if (s.pannello === "bbbanco") caricaBbBanco();
    else if (s.pannello === "bboff") caricaBbOfferte();
    else if (s.pannello === "bbricariche") caricaBbRicariche();
    else if (s.pannello === "bbcamere") caricaBbCamere();
    else if (s.pannello === "bbordini") caricaBbOrdini();
    else if (s.pannello === "bbincassi") caricaBbIncassi();
    else if (s.pannello === "bbimpost") caricaBbImpost();
    else if (s.pannello === "bbalb") caricaBbAlb();
    else if (s.pannello === "bbospite") caricaBbOspite();
    else if (s.pannello === "cartaqr") caricaCartaQr();
    else if (s.pannello === "vetrina") caricaVetrina();
    else if (s.pannello === "magazzino") caricaMagazzino();
    else if (s.pannello === "produzione") caricaProduzione();
    else if (s.pannello === "archivio") caricaArchivio();
    else if (s.pannello === "allergeni") caricaAllergeni();
    else if (s.pannello === "etichette") caricaEtichette();
    else if (s.pannello === "fornitori") caricaFornitori();
    else if (s.pannello === "haccp") caricaHaccp();
    else if (s.pannello === "ordini") caricaOrdini(s.tab);
    else if (s.pannello === "dapagare") caricaDaPagare();
    else if (s.pannello === "bancov") caricaBancoV();
    else if (s.pannello === "smaltimenti") caricaSmaltimenti();
    else if (s.pannello === "analitiche") caricaAnalitiche();
    else if (s.pannello === "dipendenti") caricaDipendenti();
    else if (s.pannello === "lavmag") caricaLavMag();
    else if (s.pannello === "scorte") caricaScorte();
    else if (s.pannello === "esterno") mostraEsterno(s.esterno);
    else versoFatture(ricorda("fatture_verso") || "ricevuta");
    if (chiaveNonValida) avviso("Codice pratica non valido: servono da 5 a 25 tra lettere e cifre.");
  }

  // ── Inserisci: registrazione manuale in prima nota (RPC prima_nota_inserisci) ──
  let insVerso = "entrata", insLegato = false;
  const oggiIt = () => { const d = new Date(); return String(d.getDate()).padStart(2, "0") + "/" + String(d.getMonth() + 1).padStart(2, "0") + "/" + d.getFullYear(); };
  const dataIso = (s) => { const m = /^(\d{1,2})\/(\d{1,2})\/(\d{4})$/.exec(s || ""); if (!m) return null; const iso = m[3] + "-" + m[2].padStart(2, "0") + "-" + m[1].padStart(2, "0"); return isNaN(new Date(iso)) ? null : iso; };
  function insSetVerso(v) { insVerso = v; $("ins-entrata").classList.toggle("primary", v === "entrata"); $("ins-uscita").classList.toggle("primary", v === "uscita"); }
  function caricaInserisci() {
    if (!insLegato) {
      insLegato = true;
      $("ins-entrata").onclick = () => insSetVerso("entrata");
      $("ins-uscita").onclick = () => insSetVerso("uscita");
      $("ins-indietro").onclick = () => { location.hash = "#/s3/registrazioni"; };
      $("ins-salva").onclick = salvaInserimento;
    }
    if (!$("ins-data").value) $("ins-data").value = oggiIt();
    insUltimi();
    insSetVerso(insVerso);
  }
  async function salvaInserimento() {
    const iso = dataIso($("ins-data").value.trim());
    if (!iso) return avviso("Data non valida: scrivila come gg/mm/aaaa.");
    const importo = Number(String($("ins-importo").value).trim().replace(/\./g, "").replace(",", "."));
    if (!(importo > 0)) return avviso("Importo non valido: deve essere maggiore di zero.");
    const categoria = $("ins-categoria").value.trim(), descrizione = $("ins-descrizione").value.trim();
    if (!categoria) return avviso("Scrivi la categoria.");
    if (!descrizione) return avviso("Scrivi la descrizione.");
    const btn = $("ins-salva"); btn.disabled = true;
    const { data: id, error } = await db.rpc("prima_nota_inserisci", { p_registro: $("ins-registro").value, p_data: iso, p_verso: insVerso, p_importo: importo, p_metodo: $("ins-metodo").value || null, p_categoria: categoria, p_descrizione: descrizione });
    btn.disabled = false;
    if (error) return avviso("Non registrato: " + error.message);
    $("ins-importo").value = ""; $("ins-descrizione").value = "";
    avviso("Registrato in prima nota (numero " + id + ").", true);
    insUltimi();
  }
  // Ultime 5 registrazioni fatte a mano, con «Annulla» (audit area 1, 0575): la riga non si cancella, resta annullata.
  async function insUltimi() {
    const box = $("ins-ultimi"); if (!box) return;
    const r = await db.from("prima_nota").select("id,registro,data,importo,categoria,nota,creato_il").eq("fonte", "inserimento manuale del titolare").is("annullato_il", null).order("creato_il", { ascending: false }).limit(5);
    box.replaceChildren();
    if (r.error) { box.append(el("p", { class: "muted" }, "Non letto: " + r.error.message)); return; }
    if (!(r.data || []).length) { box.append(el("p", { class: "muted" }, "Nessuna registrazione a mano ancora.")); return; }
    box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) }, { t: "Registro", v: (x) => x.registro }, { t: "Importo", n: true, v: (x) => euro(x.importo) },
      { t: "Che cosa", forte: true, v: (x) => (x.categoria ? x.categoria + " · " : "") + (x.nota || "") },
      { t: "", az: true, v: (x) => pulsanteGC("Annulla", async (b) => {
        if (!confirm("Annullare questa registrazione? Resta nell'elenco come annullata.")) return;
        b.disabled = true; const a = await db.rpc("prima_nota_annulla_manuale", { p_id: x.id, p_motivo: null });
        if (a.error) { avviso("Non annullata: " + a.error.message); b.disabled = false; return; }
        avviso(a.data === "annullata" ? "Registrazione annullata." : "Questa registrazione non si può annullare da qui.", a.data === "annullata"); insUltimi();
      }) },
    ], r.data));
  }
  // ── Importa: fatture XML / ZIP (stessa funzione fatture-carica, con esito per file) ──
  let imLegato = false;
  function caricaImporta() {
    if (!imLegato) { imLegato = true; $("im-avvia").onclick = importaFatture; }
  }
  async function importaFatture() {
    const files = [...$("im-file").files]; const out = $("im-esito"); const btn = $("im-avvia");
    if (!files.length) { out.textContent = "Scegli almeno un file XML o ZIP."; return; }
    btn.disabled = true; out.textContent = "Preparo i file…";
    try {
      const voci = [];
      for (const f of files) {
        if (/\.zip$/i.test(f.name)) {
          if (!window.JSZip) throw new Error("lettore ZIP non caricato: ricaricate la pagina");
          const z = await window.JSZip.loadAsync(await f.arrayBuffer());
          for (const nome of Object.keys(z.files)) { if (z.files[nome].dir || !/\.xml$/i.test(nome)) continue; voci.push({ nome: nome.split("/").pop(), leggi: () => z.files[nome].async("arraybuffer") }); }
        } else voci.push({ nome: f.name, leggi: () => f.arrayBuffer() });
      }
      if (!voci.length) { out.textContent = "Nessun file XML trovato."; return; }
      const conteggio = {}; const problemi = []; let fatti = 0;
      for (let i = 0; i < voci.length; i += 4) {
        const gruppo = await Promise.all(voci.slice(i, i + 4).map(async (v) => ({ nome: v.nome, base64: bytesInBase64(await v.leggi()) })));
        const r = await chiamaFunzione("fatture-carica", { file: gruppo });
        (r.esiti || []).forEach((e) => { conteggio[e.esito] = (conteggio[e.esito] || 0) + 1; if (!["letto", "gia_presente"].includes(e.esito) && e.motivo) problemi.push(e.nome + ": " + e.motivo); });
        fatti += gruppo.length; out.textContent = "Letti " + fatti + " di " + voci.length + "…";
      }
      out.textContent = voci.length + " file: " + Object.entries(conteggio).map(([k, n]) => n + " " + k.replace(/_/g, " ")).join(", ") + "." + (problemi.length ? " Da vedere: " + problemi.slice(0, 5).join(" · ") : "");
    } catch (err) { out.textContent = "Non riuscito: " + err.message; }
    btn.disabled = false;
  }

  // ── Dashboard e Alert (sola lettura: funzioni dashboard_riepilogo e alert_riepilogo) ──
  const soldi = (n) => "€ " + Number(n || 0).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  function vaiAPannello(pannello) {
    for (const sez of SEZIONI) for (const sc of sez.schede || []) if (sc.pannello === pannello) { location.hash = "#/" + sez.id + "/" + sc.id; return; }
    avviso("Pagina non trovata nel menu: " + pannello);
  }
  async function caricaDashboard() {
    const box = $("db-box"); box.textContent = "Carico…";
    const r = await db.rpc("dashboard_riepilogo");
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const d = r.data || {}; box.textContent = "";
    const pn = d.prima_nota_2026 || [], fs = d.fatture_stati || {};
    box.append(cifreGC([
      ["Fatture ricevute 2026", String(d.fatture_ricevute_2026 ?? 0)],
      ["Chiusure di cassa 2026", String(d.corrispettivi_2026 ?? 0)]
    ]));
    box.append(el("h2", {}, "Prima nota 2026"));
    if (!pn.length) box.append(el("p", { class: "muted" }, "Nessuna registrazione dal 01/01/2026."));
    else box.append(tabellaGC([
      { t: "Registro", forte: true, v: (x) => x.registro },
      { t: "Righe", n: true, v: (x) => x.righe },
      { t: "Entrate", n: true, v: (x) => soldi(x.entrate) },
      { t: "Uscite", n: true, v: (x) => soldi(x.uscite) },
    ], pn));
    box.append(el("h2", {}, "Stato dei pagamenti delle fatture 2026"));
    if (!Object.keys(fs).length) box.append(el("p", { class: "muted" }, "Nessuna fattura."));
    else box.append(tabellaGC([
      { t: "Stato", forte: true, v: ([k]) => k === "storico_pagata_da_verificare" ? "Pagamento da verificare" : k.replace(/_/g, " ") },
      { t: "Fatture", n: true, v: ([, n]) => el("b", {}, String(n)) },
    ], Object.entries(fs).sort((a, b) => b[1] - a[1])));
    const b = el("button", { type: "button", class: "btn" }, "Vedi gli alert (" + (d.alert ?? 0) + ")");
    b.onclick = () => vaiAPannello("alert");
    box.append(el("div", { class: "row", style: "margin-top:8px" }, b));
  }
  const CODE_DOCUMENTI_ALERT = new Set(["scarti_documenti", "letti_documenti"]);
  const RIGHE_DOCUMENTI_ALERT = 25;
  let caricamentoDocumentiAlert = 0;

  async function mostraDocumentiAlert(sezione, voce, inizio = 0) {
    const richiesta = ++caricamentoDocumentiAlert;
    sezione.hidden = false;
    const chiudi = pulsanteGC("Chiudi elenco", () => {
      ++caricamentoDocumentiAlert;
      sezione.hidden = true;
    }, "btn small");
    const stato = el("p", { role: "status", class: "muted" }, "Carico i documenti…");
    sezione.replaceChildren(el("h2", {}, voce.titolo), chiudi, stato);
    if (!inizio) sezione.scrollIntoView({ block: "start" });

    const { data: documenti, error } = await db.from("documenti_alert_lettura")
      .select("id,nome_file,tipo,motivo")
      .eq("coda", voce.pannello)
      .order("letto_il", { ascending: false, nullsFirst: false })
      .order("id")
      .range(inizio, inizio + RIGHE_DOCUMENTI_ALERT);
    if (richiesta !== caricamentoDocumentiAlert || !sezione.isConnected) return;
    if (error) {
      stato.textContent = "Impossibile caricare i documenti. Riprova.";
      return;
    }
    if (!documenti.length) {
      stato.textContent = "Nessun documento in attesa.";
      return;
    }
    const visibili = documenti.slice(0, RIGHE_DOCUMENTI_ALERT);
    stato.textContent = "Documenti " + (inizio + 1) + "–" + (inizio + visibili.length);
    sezione.append(tabellaGC([
      { t: "File", forte: true, v: (x) => x.nome_file || "—" },
      { t: "Tipo", v: (x) => (x.tipo || "—").replace(/_/g, " ") },
      { t: "Motivo", v: (x) => x.motivo || (voce.pannello === "letti_documenti" ? "Senza categoria" : "Motivo non disponibile") },
      { t: "Azione", az: true, v: (x) => pulsanteGC("Apri documento", () => apriDocumento(x.id), "btn small") }
    ], visibili));
    const comandi = el("div", { class: "row" });
    if (inizio > 0) comandi.append(pulsanteGC("Precedenti", () => mostraDocumentiAlert(sezione, voce, inizio - RIGHE_DOCUMENTI_ALERT), "btn small"));
    if (documenti.length > RIGHE_DOCUMENTI_ALERT) comandi.append(pulsanteGC("Successivi", () => mostraDocumentiAlert(sezione, voce, inizio + RIGHE_DOCUMENTI_ALERT), "btn small"));
    if (comandi.childElementCount) sezione.append(comandi);
  }

  async function caricaAlert() {
    const box = $("al-box"); box.textContent = "Carico…";
    const r = await db.rpc("alert_riepilogo");
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessun alert aperto.")); return; }
    const ordine = { alta: 0, media: 1, bassa: 2 };
    const documenti = el("section", { class: "card", "aria-label": "Documenti da verificare" });
    documenti.hidden = true;
    const apriAvviso = (voce) => CODE_DOCUMENTI_ALERT.has(voce.pannello)
      ? mostraDocumentiAlert(documenti, voce)
      : vaiAPannello(voce.pannello);
    box.append(tabellaGC([
      { t: "Gravità", v: (x) => etichettaGC(x.gravita, x.gravita === "alta" ? "rosso" : x.gravita === "media" ? "giallo" : "neutro") },
      { t: "Alert", forte: true, v: (x) => x.titolo },
      { t: "Dettaglio", v: (x) => x.dettaglio },
      { t: "Quantità", n: true, v: (x) => x.quantita },
      { t: "Azione", az: true, v: (x) => pulsanteGC("Apri", () => apriAvviso(x), "btn small") },
    ], righe.sort((a, b) => (ordine[a.gravita] ?? 9) - (ordine[b.gravita] ?? 9)), { classe: (x) => x.gravita === "alta" ? "rosso" : x.gravita === "media" ? "giallo" : "" }));
    box.append(documenti);
  }

  // ── Corrispettivi e righe acquisti (sola lettura) ──
  async function caricaCorrispettivi() {
    const box = $("cor-box"); box.textContent = "Carico…";
    const r = await db.from("corrispettivi").select("data,progressivo,dispositivo,venduto,imposta,pagato_contanti,pagato_elettronico,non_riscosso,resi,annulli").gte("data", "2026-01-01").order("data", { ascending: false }).limit(400);
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    const somma = (k) => righe.reduce((t, x) => t + Number(x[k] || 0), 0);
    box.append(cifreGC([["Venduto dal 2026", soldi(somma("venduto"))], ["IVA", soldi(somma("imposta"))], ["Contanti", soldi(somma("pagato_contanti"))], ["Elettronico", soldi(somma("pagato_elettronico"))]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessuna chiusura dal 2026.")); return; }
    box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data), forte: true },
      { t: "N.", v: (x) => x.progressivo ?? "–" },
      { t: "Cassa", v: (x) => x.dispositivo || "" },
      { t: "Venduto", n: true, v: (x) => soldi(x.venduto) },
      { t: "IVA", n: true, v: (x) => soldi(x.imposta) },
      { t: "Contanti", n: true, v: (x) => soldi(x.pagato_contanti) },
      { t: "Elettronico", n: true, v: (x) => soldi(x.pagato_elettronico) },
    ], righe));
  }
  let raRichiesta = 0, raTimer;
  const RA_PAGINA = 100;
  function caricaRigheAcquisti() {
    const cerca = $("ra-cerca");
    cerca.oninput = () => {
      raRichiesta++;
      clearTimeout(raTimer);
      $("ra-box").textContent = "Cerco…";
      raTimer = setTimeout(() => caricaPaginaAcquisti(0), 250);
    };
    clearTimeout(raTimer);
    return caricaPaginaAcquisti(0);
  }
  async function caricaPaginaAcquisti(inizio) {
    const richiesta = ++raRichiesta;
    const box = $("ra-box"); box.textContent = "Carico…";
    const testo = $("ra-cerca").value.trim();
    let query = db.from("fatture_righe").select("id,descrizione,quantita,unita_misura,prezzo_unitario,prezzo_totale,aliquota_iva,fatture!inner(verso)").eq("fatture.verso", "ricevuta");
    if (testo) query = query.ilike("descrizione", "%" + testo.replace(/[\\%_]/g, "\\$&") + "%");
    const r = await query.order("id", { ascending: false }).range(inizio, inizio + RA_PAGINA);
    if (richiesta !== raRichiesta) return;
    if (r.error) { box.textContent = "Lettura non riuscita: " + r.error.message; return; }
    const righe = r.data || [], sel = righe.slice(0, RA_PAGINA);
    box.replaceChildren();
    if (inizio || righe.length > RA_PAGINA) {
      const nav = el("div", { class: "row" });
      if (inizio) nav.append(pulsanteGC("Precedenti", () => caricaPaginaAcquisti(inizio - RA_PAGINA), "small sec"));
      if (sel.length) nav.append(el("span", {}, "Righe " + (inizio + 1) + "–" + (inizio + sel.length)));
      if (righe.length > RA_PAGINA) nav.append(pulsanteGC("Successive", () => caricaPaginaAcquisti(inizio + RA_PAGINA), "small sec"));
      box.append(nav);
    }
    if (!sel.length) { box.append(el("p", { class: "muted" }, "Nessuna riga.")); return; }
    box.append(tabellaGC([
      { t: "Descrizione", v: (x) => x.descrizione, forte: true },
      { t: "Quantità", n: true, v: (x) => x.quantita ?? "" },
      { t: "UM", v: (x) => x.unita_misura || "" },
      { t: "Prezzo", n: true, v: (x) => x.prezzo_unitario === null || x.prezzo_unitario === undefined ? "" : soldi(x.prezzo_unitario) },
      { t: "IVA", n: true, v: (x) => x.aliquota_iva === null || x.aliquota_iva === undefined ? "–" : x.aliquota_iva + "%" },
      { t: "Totale", n: true, v: (x) => soldi(x.prezzo_totale) },
    ], sel));
  }

  // ── Listini dei fornitori (sola lettura): vista listini_elenco, migrazioni 0253-0260. Prezzi indicativi, non pagati. ──
  let liTutti = [], liNomi = [];
  const prezzoListino = (v) => v === null || v === undefined ? "—" : Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 4 }) + " €";
  // Costi dei prodotti acquistati e rivenduti (vista prodotti_acquistati_costi, migrazioni 0277, 0287, 0291)
  let caTutti = [];
  async function caricaCostiAcquistati() {
    const box = $("ca-box"); box.textContent = "Carico…";
    const r = await db.from("prodotti_acquistati_costi").select("*").order("nome_nostro").limit(500);
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    caTutti = r.data || [];
    if (!$("ca-cerca").dataset.legato) { $("ca-cerca").dataset.legato = "1"; $("ca-cerca").addEventListener("input", disegnaCostiAcquistati); $("ca-filtro").addEventListener("change", disegnaCostiAcquistati); }
    disegnaCostiAcquistati();
  }
  function disegnaCostiAcquistati() {
    const box = $("ca-box"); box.textContent = "";
    const q = norm2($("ca-cerca").value.trim()), fl = $("ca-filtro").value;
    const vis = caTutti.filter((x) => (!q || norm2(x.nome_nostro + " " + (x.prodotto || "")).includes(q)) && (fl === "tutti" || (fl === "banco" ? x.collegato_al_banco : x.prezzo_da_controllare)));
    const conPrezzo = caTutti.filter((x) => x.costo_pezzo !== null && !x.prezzo_da_controllare);
    box.append(cifreGC([["Prodotti acquistati", String(caTutti.length)], ["Con costo a pezzo", String(conPrezzo.length)], ["Collegati al banco", String(caTutti.filter((x) => x.collegato_al_banco).length)], ["Prezzo da controllare", String(caTutti.filter((x) => x.prezzo_da_controllare).length)]]));
    if (!vis.length) { box.append(el("p", { class: "muted" }, "Nessun prodotto con questa scelta.")); return; }
    const e2 = (v) => v === null || v === undefined ? "" : new Intl.NumberFormat("it-IT", { style: "currency", currency: "EUR", minimumFractionDigits: 2, maximumFractionDigits: 3 }).format(Number(v));
    box.append(tabellaGC([
      { t: "Prodotto acquistato", forte: true, v: (x) => x.nome_nostro },
      { t: "Peso pezzo", n: true, v: (x) => x.grammi_pezzo ? prNum(x.grammi_pezzo) + " g" : "" },
      { t: "Prezzo al kg", n: true, v: (x) => x.prezzo_kg === null ? "" : e2(x.prezzo_kg) + (x.prezzo_da_controllare ? " ⚠" : "") },
      { t: "Costo a pezzo", n: true, v: (x) => x.prezzo_da_controllare ? "da controllare" : (x.costo_pezzo === null ? "nessun prezzo" : e2(x.costo_pezzo)) },
      { t: "Prodotto del banco", v: (x) => x.prodotto || "" },
      { t: "Prezzo banco", n: true, v: (x) => e2(x.prezzo_banco) },
      { t: "Margine", n: true, v: (x) => x.margine_pct === null || x.prezzo_da_controllare ? "" : e2(x.margine_eur) + " (" + prNum(x.margine_pct) + "%)" },
      { t: "Prezzo del", v: (x) => x.prezzo_del ? data(x.prezzo_del) : "" },
    ], vis));
  }
  async function caricaListini() {
    const box = $("li-box"); box.textContent = "Carico…";
    const r = await tutteLePagine(() => db.from("listini_elenco").select("id,fornitore,fornitore_key,partita_iva,data_listino,codice,descrizione,prezzo,unita_ordine,categoria,sottocategoria,iva_pct,nome_nostro_id,nome_nostro,nome_nostro_stato,prezzo_base,unita_base,base_nota").order("descrizione").order("id"));
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    liTutti = r.data || [];
    if (!liNomi.length) { const nn = await db.from("nomi_nostri").select("id,nome").order("nome"); liNomi = nn.data || []; }
    const fs = $("li-forn"), prima = fs.value; fs.replaceChildren(el("option", { value: "" }, "Tutti i fornitori"));
    const per = new Map(); liTutti.forEach((x) => per.set(x.fornitore_key, { n: x.fornitore, c: ((per.get(x.fornitore_key) || {}).c || 0) + 1 }));
    [...per.entries()].sort((a, b) => a[1].n.localeCompare(b[1].n)).forEach(([k, v]) => fs.append(el("option", { value: k }, v.n + " (" + v.c + ")")));
    if ([...fs.options].some((o) => o.value === prima)) fs.value = prima;
    const cs = $("li-cat"), primaC = cs.value; cs.replaceChildren(el("option", { value: "" }, "Tutte le categorie"));
    [...new Set(liTutti.map((x) => x.categoria).filter(Boolean))].sort().forEach((c) => cs.append(el("option", { value: c }, c)));
    if ([...cs.options].some((o) => o.value === primaC)) cs.value = primaC;
    if (!$("li-cerca").dataset.legato) {
      $("li-cerca").dataset.legato = "1";
      $("li-cerca").addEventListener("input", disegnaListini); fs.addEventListener("change", disegnaListini); cs.addEventListener("change", disegnaListini); $("li-conf").addEventListener("change", disegnaListini); $("li-nn").addEventListener("change", disegnaListini);
    }
    disegnaListini();
  }
  function disegnaListini() {
    const box = $("li-box"); box.textContent = "";
    const q = $("li-cerca").value.trim().toLowerCase(), fk = $("li-forn").value, cat = $("li-cat").value, conf = $("li-conf").checked, nnf = $("li-nn").value;
    const base = liTutti.filter((x) => (!cat || x.categoria === cat) && (!nnf || (nnf === "coll" ? x.nome_nostro_id : nnf === "prop" ? x.nome_nostro_stato === "proposto" : !x.nome_nostro_id)) && (!q || (String(x.descrizione || "") + " " + String(x.codice || "")).toLowerCase().includes(q)));
    if (conf) {
      // Confronto: stesso codice del catalogo in più listini. Il confronto vale solo se l'unità d'ordine è la stessa.
      const gr = new Map(); base.forEach((x) => { if (x.codice) { if (!gr.has(x.codice)) gr.set(x.codice, []); gr.get(x.codice).push(x); } });
      const gruppi = [...gr.values()].filter((g) => new Set(g.map((x) => x.fornitore_key)).size > 1 && (!fk || g.some((x) => x.fornitore_key === fk)))
        .map((g) => { const pr = g.map((x) => Number(x.prezzo)).filter((v) => v > 0); const min = Math.min(...pr), max = Math.max(...pr); return { g, min, max, spread: min > 0 ? (max - min) / min : 0, stessaUnita: new Set(g.map((x) => x.unita_ordine || "")).size === 1 }; })
        .sort((a, b) => b.spread - a.spread);
      if (!gruppi.length) { box.append(el("p", { class: "muted" }, "Nessun prodotto presente in più listini con questa ricerca.")); return; }
      box.append(el("p", { class: "muted" }, gruppi.length + " prodotti presenti in più listini, dal più diverso al più simile. Se le unità d'ordine non coincidono il confronto non è attendibile."));
      gruppi.slice(0, 80).forEach(({ g, min, max, spread, stessaUnita }) => {
        const c = el("div", { class: "card" });
        c.append(el("b", {}, g[0].descrizione), el("div", { class: "muted" }, g[0].codice + (stessaUnita ? "" : " · unità d'ordine diverse")));
        if (stessaUnita) c.append(el("span", { class: "tag " + (spread > 0.15 ? "giallo" : "info") }, "differenza " + Math.round(spread * 100) + "% tra il più basso e il più alto"));
        else c.append(el("span", { class: "tag giallo" }, "confronto non attendibile"));
        [...g].sort((a, b) => Number(a.prezzo) - Number(b.prezzo)).forEach((x) => {
          const piuBasso = stessaUnita && Number(x.prezzo) === min && max > min;
          c.append(el("div", { class: "kv" }, el("span", {}, x.fornitore + (x.unita_ordine ? " · " + x.unita_ordine : "")), el("b", {}, prezzoListino(x.prezzo) + (piuBasso ? " ✓ più basso" : ""))));
        });
        box.append(c);
      });
      if (gruppi.length > 80) box.append(el("p", { class: "muted" }, "Mostrati 80 prodotti su " + gruppi.length + ": restringi la ricerca."));
      return;
    }
    const sel = base.filter((x) => !fk || x.fornitore_key === fk);
    if (!sel.length) { box.append(el("p", { class: "muted" }, "Nessuna riga con questa scelta.")); return; }
    // Prezzo migliore: il più basso tra i fornitori dello stesso prodotto (stesso codice del catalogo e stessa unità d'ordine),
    // calcolato su tutti i listini e non solo sulle righe filtrate. Si segna solo se i fornitori sono almeno due e i prezzi diversi.
    const chiaveConfronto = (x) => x.codice ? x.codice + "|" + (x.unita_ordine || "") : null;
    const perProdotto = new Map();
    liTutti.forEach((x) => { const k = chiaveConfronto(x), v = Number(x.prezzo); if (!k || !(v > 0)) return;
      const g = perProdotto.get(k) || { min: v, max: v, forn: new Set() }; g.min = Math.min(g.min, v); g.max = Math.max(g.max, v); g.forn.add(x.fornitore_key); perProdotto.set(k, g); });
    const migliore = new Map(); perProdotto.forEach((g, k) => { if (g.forn.size > 1 && g.max > g.min) migliore.set(k, g.min); });
    if (migliore.size) box.append(el("p", { class: "muted" }, el("b", { class: "prezzo-migliore" }, "In verde"), " il prezzo più basso tra i fornitori dello stesso prodotto (stesso codice e stessa unità d'ordine)."));
    box.append(el("p", { class: "muted" }, sel.length + " righe" + (sel.length > 150 ? ": mostrate le prime 150, restringi la ricerca." : ".")));
    box.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => { const t = el("span", {}, x.descrizione);
        if (x.categoria) t.append(etichettaGC(x.categoria, "neutro"));
        if (x.nome_nostro_id) t.append(etichettaGC("→ " + x.nome_nostro + (x.nome_nostro_stato === "confermato" ? "" : " (da confermare)"), x.nome_nostro_stato === "confermato" ? "fatto" : "giallo"));
        return t; } },
      { t: "Fornitore", v: (x) => x.fornitore },
      { t: "Codice", v: (x) => x.codice || "" },
      { t: "Ordine", v: (x) => [x.unita_ordine ? "ordine " + x.unita_ordine : "", x.iva_pct ? "IVA " + x.iva_pct + "%" : ""].filter(Boolean).join(" · ") },
      { t: "Listino", v: (x) => x.data_listino ? data(x.data_listino) : "2026" },
      { t: "Prezzo", n: true, v: (x) => { const m = migliore.get(chiaveConfronto(x));
        return m !== undefined && Number(x.prezzo) === m ? el("b", { class: "prezzo-migliore", title: "Prezzo più basso tra i fornitori di questo prodotto" }, prezzoListino(x.prezzo)) : el("b", {}, prezzoListino(x.prezzo)); } },
    ], sel.slice(0, 150), { dettaglio: (x, det) => dettaglioListino(x, det) }));
  }
  // Dettaglio di una riga: collegamento al nome nostro (proposta o scelta del titolare) e prezzo base per unità (kg, l, pz) usato dalle ricette.
  function dettaglioListino(x, det) {
    det.replaceChildren();
    if (x.prezzo_base !== null && x.prezzo_base !== undefined) det.append(el("p", { class: "msg info" }, "Prezzo base: " + prezzoListino(x.prezzo_base) + " per " + (x.unita_base === "pz" ? "pezzo" : x.unita_base) + (x.base_nota ? " (" + x.base_nota + ")" : "") + ". Le ricette lo usano solo se manca il prezzo di fattura, e lo segnano «da listino»."));
    else if (x.nome_nostro_id) det.append(el("p", { class: "msg" }, "Collegata, ma senza prezzo base: le ricette non possono usarla. " + (x.base_nota || "")));
    const sel = el("select", { "aria-label": "Nome nostro" }, el("option", { value: "" }, "— scegli il nome nostro —"));
    liNomi.forEach((n) => sel.append(el("option", { value: n.id }, n.nome))); if (x.nome_nostro_id) sel.value = x.nome_nostro_id;
    const pb = el("input", { type: "text", inputmode: "decimal", placeholder: "Prezzo per kg, l o pezzo (facoltativo)", "aria-label": "Prezzo base", autocomplete: "off" });
    const un = el("select", { "aria-label": "Unità del prezzo base" }, el("option", { value: "" }, "unità"), el("option", { value: "kg" }, "€/kg"), el("option", { value: "l" }, "€/l"), el("option", { value: "pz" }, "€/pezzo"));
    if (x.unita_base) un.value = x.unita_base;
    const salva = async (nome, stato) => {
      const v = pb.value.trim() === "" ? null : Number(pb.value.replace(",", "."));
      if (v !== null && (Number.isNaN(v) || !un.value)) { avviso("Scrivi un numero e scegli l'unità del prezzo base."); return; }
      const { error } = await db.rpc("listino_collega", { p_riga: x.id, p_nome: nome, p_stato: stato, p_prezzo_base: v, p_unita_base: v === null ? null : un.value });
      if (error) { avviso("Non salvato: " + error.message); return; }
      avviso("Collegamento salvato.", true); await caricaListini();
    };
    const b1 = el("button", { type: "button", class: "small" }, x.nome_nostro_id && x.nome_nostro_stato === "proposto" ? "Conferma il collegamento" : "Collega");
    b1.addEventListener("click", () => { if (!sel.value) { avviso("Scegli il nome nostro."); return; } salva(sel.value, "confermato"); });
    const r = el("div", { class: "row" }, sel, pb, un); b1.style.margin = ".6rem .5rem 0 0"; det.append(r, b1);
    if (x.nome_nostro_id) { const b2 = el("button", { type: "button", class: "small sec" }, "Togli il collegamento"); b2.style.marginTop = ".6rem"; b2.addEventListener("click", () => salva(null, "confermato")); det.append(b2); }
  }

  // ── Atti amministrativi (sola lettura) ──
  async function caricaAtti() {
    const box = $("at-box"); box.textContent = "Carico…";
    const r = await db.from("avvisi").select("tipo,per,testo,scadenza,stato,chiuso_il").order("scadenza", { ascending: true, nullsFirst: false }).limit(300);
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessun atto.")); return; }
    box.append(tabellaGC([
      { t: "Atto", forte: true, v: (x) => (x.tipo || "atto") + (x.per ? " · " + x.per : "") },
      { t: "Descrizione", v: (x) => x.testo || "" },
      { t: "Scadenza", v: (x) => x.scadenza ? data(x.scadenza) : "senza scadenza" },
      { t: "Stato", v: (x) => x.chiuso_il ? etichettaGC("chiuso", "fatto") : etichettaGC(x.stato || "aperto", x.scadenza && x.scadenza < new Date().toISOString().slice(0, 10) ? "rosso" : "giallo") },
    ], righe));
  }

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

  // ── Verifica prima nota (sola lettura) ──
  async function caricaVerificaPN() {
    const box = $("vp-box"); box.textContent = "Carico…";
    const r = await tutteLePagine(() => db.from("prima_nota").select("id,registro,data,importo,riferimento,nota,fattura_id,movimento_id").is("annullato_il", null).gte("data", "2026-01-01").order("data", { ascending: false }).order("id"));
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    const gruppi = {};
    righe.forEach((x) => { const k = x.registro + "|" + x.data + "|" + x.importo; (gruppi[k] = gruppi[k] || []).push(x); });
    const doppioni = Object.values(gruppi).filter((g) => g.length > 1);
    const sole = righe.filter((x) => !x.fattura_id && !x.movimento_id);
    box.append(cifreGC([["Registrazioni controllate", String(righe.length)], ["Possibili doppioni", String(doppioni.length)], ["Senza fattura né movimento", String(sole.length)]]));
    if (doppioni.length) {
      box.append(el("h2", {}, "Possibili doppioni (stessa data, registro e importo)"));
      box.append(tabellaGC([
        { t: "Data", forte: true, v: (g) => data(g[0].data) },
        { t: "Registro", v: (g) => g[0].registro },
        { t: "Importo", n: true, v: (g) => el("b", {}, soldi(g[0].importo)) },
        { t: "Registrazioni", v: (g) => g.map((x) => "n. " + x.id + " · " + (x.riferimento || x.nota || "senza descrizione")).join("  |  ") },
      ], doppioni.slice(0, 50), { classe: () => "giallo" }));
    }
    if (sole.length) {
      box.append(el("h2", {}, "Da collegare o confermare"));
      box.append(tabellaGC([
        { t: "N.", n: true, v: (x) => x.id },
        { t: "Data", forte: true, v: (x) => data(x.data) },
        { t: "Registro", v: (x) => x.registro },
        { t: "Nota", v: (x) => x.nota || "" },
        { t: "Importo", n: true, v: (x) => el("b", {}, soldi(x.importo)) },
      ], sole.slice(0, 50)));
    }
  }

  // ── Riconciliazione banca (sola lettura) ──
  // Riconciliazione banca (rifatta il 19/11/2026): ogni movimento dal 2026 ha una spiegazione da solo (vista banca_movimenti_spiegati:
  // fattura, prima nota, F24, PayPal, incasso POS, commissioni, stipendi). Si mostrano solo quelli senza spiegazione, raggruppati per tipo.
  const gruppoMovimento = (d) => {
    const t = String(d || "").replace(/\s+/g, " ").trim();
    let m;
    const senzaNumeri = (x) => x.split(" ").filter((w) => !/\d/.test(w)).join(" ").slice(0, 32).trim();
    if ((m = t.match(/^VS\.DISP\. RIF\. \S+ FAVORE (.+)$/i))) return "Bonifici a " + senzaNumeri(m[1]);
    if ((m = t.match(/^BON\.DA (.+)$/i))) return "Bonifici da " + senzaNumeri(m[1]);
    if (/^VERSAMENTO CONTANTI/i.test(t)) return "Versamenti di contanti";
    if (/^VOSTRO ASSEGNO/i.test(t)) return "Assegni emessi";
    return t.replace(/[0-9]{4,}.*/, "").slice(0, 32).trim() || "Altro";
  };
  async function caricaRiconc() {
    const box = $("rc-box"); box.textContent = "Carico…";
    // S1 dell'audit (0577): prima chiedeva 6.000 righe in una volta e ne riceveva 1.000 (limite del server): 1.000 movimenti e 163 da chiarire contro 2.032 e 360. Ora legge a pagine.
    const [r, verifiche] = await Promise.all([
      tutteLePagine(() => db.from("banca_movimenti_spiegati").select("id,data_contabile,importo,descrizione,spiegazione").order("data_contabile", { ascending: false }).order("id")),
      tutteLePagine(() => db.from("banca_verifiche_elenco").select("*").order("data_contabile", { ascending: false }).order("collegamento_id")),
    ]);
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || [], aperti = righe.filter((x) => !x.spiegazione);
    box.textContent = "";
    box.append(cifreGC([["Movimenti dal 2026", String(righe.length)], ["Spiegati", String(righe.length - aperti.length)], ["Da chiarire", String(aperti.length)]]));
    // «Come si legge»: che cosa vuol dire «spiegato» e quanti ne spiega ogni regola
    const conteggio = {}; righe.forEach((x) => { if (x.spiegazione) conteggio[x.spiegazione] = (conteggio[x.spiegazione] || 0) + 1; });
    const aiuto = el("div", { class: "card", hidden: "" });
    aiuto.append(el("p", {}, "Ogni movimento della banca deve avere un motivo. Il gestionale lo cerca da solo; qui restano solo quelli senza motivo."),
      el("p", { class: "muted" }, "Spiegati da: " + Object.entries(conteggio).sort((a, b) => b[1] - a[1]).map(([k, n]) => k + " " + n).join(" · ") + "."),
      el("p", { class: "muted" }, "Per chiarirne uno: collega la fattura da «Da collegare», oppure scrivilo in prima nota. I bonifici a un fornitore senza fattura collegata sono pagamenti da abbinare."));
    const bt = el("button", { type: "button", class: "small sec" }, "Come si legge");
    bt.addEventListener("click", () => { aiuto.hidden = !aiuto.hidden; bt.textContent = aiuto.hidden ? "Come si legge" : "Nascondi"; });
    box.append(el("div", { class: "row" }, bt), aiuto);
    if (verifiche.error) {
      box.append(el("p", { class: "avviso" }, "Verifiche documentali non disponibili: " + verifiche.error.message));
    } else if (verifiche.data.length) {
      const esiti = { documentato: "Documentata", confermato_titolare: "Confermata dal titolare", ripartizione_da_verificare: "Quota da verificare" };
      const daVerificare = verifiche.data.filter((v) => v.esito === "ripartizione_da_verificare").length;
      box.append(el("h3", {}, "Verifica delle quote fattura"), el("p", { class: "muted" },
        "Quote con riscontro registrato: " + verifiche.data.length + ". Ripartizioni da verificare: " + daVerificare + ". Apri la riga per consultare le prove."));
      box.append(tabellaGC([
        { t: "Fattura", forte: true, v: (v) => v.denominazione + " · " + v.numero },
        { t: "Data addebito", v: (v) => data(v.data_contabile) },
        { t: "Quota fattura", n: true, v: (v) => euro(v.quota) },
        { t: "Movimento banca", n: true, v: (v) => euro(v.importo_banca) },
        { t: "Imputazione", v: (v) => esiti[v.esito] || v.esito },
      ], verifiche.data, { dettaglio: (v, td) => {
        const d = el("div", { class: "fp-dett" }, el("p", {}, v.motivazione),
          el("p", {}, "Movimento " + v.movimento_id + " · " + v.descrizione),
          el("p", {}, (v.provvisorio ? "Lista movimenti provvisoria" : "Estratto conto") + " · " + (v.estratto || "Documento") + " · riga " + v.riga));
        const prova = (url, titolo) => d.append(el("a", { href: url, target: "_blank", rel: "noopener noreferrer" }, titolo), " ");
        if (v.fattura_drive_id) prova("https://drive.google.com/open?id=" + encodeURIComponent(v.fattura_drive_id), "Fattura originale");
        if (v.estratto_drive_id) prova("https://drive.google.com/open?id=" + encodeURIComponent(v.estratto_drive_id), "Estratto originale");
        if (v.lista_banca_url && v.lista_banca_url.startsWith("https://drive.google.com/")) prova(v.lista_banca_url, "Apri lista movimenti BPM");
        if (v.messaggio_url && v.messaggio_url.startsWith("https://mail.google.com/")) prova(v.messaggio_url, "Comunicazione e allegati");
        td.replaceChildren(d);
      } }));
    }
    if (!aperti.length) { box.append(el("p", { class: "muted" }, "Tutti i movimenti hanno una spiegazione.")); return; }
    const gruppi = new Map();
    aperti.forEach((x) => { const g = gruppoMovimento(x.descrizione); if (!gruppi.has(g)) gruppi.set(g, []); gruppi.get(g).push(x); });
    const lista = [...gruppi.entries()].map(([nome, mov]) => ({ nome, mov, netto: mov.reduce((t, x) => t + Number(x.importo), 0), lordo: mov.reduce((t, x) => t + Math.abs(Number(x.importo)), 0) }))
      .sort((a, b) => b.lordo - a.lordo);
    box.append(tabellaGC([
      { t: "Da chiarire", forte: true, v: (g) => g.nome },
      { t: "Movimenti", n: true, v: (g) => g.mov.length },
      { t: "Importo", n: true, v: (g) => el("b", {}, soldi(g.netto)) },
    ], lista.slice(0, 60), { classe: () => "giallo", dettaglio: (g, det) => {
      det.replaceChildren(tabellaGC([
        { t: "Data", forte: true, v: (x) => data(x.data_contabile) },
        { t: "Descrizione", v: (x) => x.descrizione || "" },
        { t: "Importo", n: true, v: (x) => soldi(x.importo) },
      ], g.mov.slice(0, 100)));
    } }));
    if (lista.length > 60) box.append(el("p", { class: "muted" }, "Mostrati 60 gruppi su " + lista.length + "."));
  }


  // ── Fatture emesse (sola lettura) ──
  async function caricaEmesse() {
    const box = $("em-box"); box.textContent = "Carico…";
    const r = await tutteLePagine(() => db.from("fatture_emesse")
      .select("id,numero,data,tipo_documento,cessionario_nome,cessionario_piva,importo_totale,soggetto_id")
      .order("data", { ascending: false }).order("numero", { ascending: false }).order("id"));
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    const tot = righe.reduce((t, x) => t + Number(x.importo_totale || 0), 0);
    box.append(cifreGC([["Totale emesso", soldi(tot)], ["Fatture", String(righe.length)]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessuna fattura emessa.")); return; }
    const colonne = [
      { t: "Numero", v: (x) => x.numero, forte: true },
      { t: "Data", v: (x) => data(x.data) },
      { t: "Cliente", v: (x) => x.cessionario_nome || "" },
      { t: "Tipo", v: (x) => { const s = el("span", {}); if (x.tipo_documento) s.append(el("span", { class: "tag neutro" }, x.tipo_documento)); if (x.data < "2026-01-01") s.append(el("span", { class: "tag giallo" }, "storico")); return s; } },
      { t: "Totale", n: true, v: (x) => soldi(x.importo_totale) },
    ];
    const elenco = el("div", {});
    let pagina = 0;
    function mostraPagina() {
      const dimensione = 100;
      const pagine = Math.ceil(righe.length / dimensione);
      const inizio = pagina * dimensione;
      elenco.replaceChildren(tabellaGC(colonne, righe.slice(inizio, inizio + dimensione)));
      if (pagine > 1) {
        const precedente = pulsanteGC("Precedente", () => { pagina--; mostraPagina(); });
        const successiva = pulsanteGC("Successiva", () => { pagina++; mostraPagina(); });
        precedente.disabled = pagina === 0;
        successiva.disabled = pagina + 1 === pagine;
        elenco.append(el("div", { class: "azioni" }, precedente,
          el("span", { "aria-live": "polite" }, "Pagina " + (pagina + 1) + " di " + pagine), successiva));
      }
    }
    mostraPagina();
    box.append(elenco);
    // Clienti (22/11/2026): stanno nell'anagrafica unica (soggetti); qui il quadro per cliente, letto dalle stesse fatture
    const gruppi = new Map();
    righe.forEach((x) => { const k = x.soggetto_id || "n:" + (x.cessionario_nome || ""); const g = gruppi.get(k) || { nome: x.cessionario_nome || "", piva: x.cessionario_piva || "", n: 0, tot: 0, ultima: "", collegato: !!x.soggetto_id }; g.n++; g.tot += Number(x.importo_totale || 0); if (!g.ultima || x.data > g.ultima) g.ultima = x.data; gruppi.set(k, g); });
    const clienti = [...gruppi.values()].sort((a, b) => b.tot - a.tot);
    box.append(el("h3", { style: "margin:16px 0 6px" }, "Clienti (" + clienti.length + ")"), tabellaGC([
      { t: "Cliente", v: (x) => x.nome, forte: true },
      { t: "Partita IVA", v: (x) => x.piva || "" },
      { t: "Fatture", n: true, v: (x) => String(x.n) },
      { t: "Totale emesso", n: true, v: (x) => soldi(x.tot) },
      { t: "Ultima", v: (x) => data(x.ultima) },
      { t: "Anagrafica", v: (x) => (x.collegato ? etichettaGC("in anagrafica", "fatto") : etichettaGC("manca partita IVA o codice fiscale", "giallo")) },
    ], clienti));
  }

  // Stato della lettura della posta (funzione posta_stato): quanti messaggi mancano, quando finisce, cosa è bloccato.
  const POSTA_STATO = { "-1": "in lavorazione", "-2": "da riprovare", "-3": "bloccato" };
  async function caricaPostaStato() {
    const box = $("po-stato"); box.replaceChildren();
    const r = await db.rpc("posta_stato");
    if (r.error) { box.append(el("p", { class: "muted" }, "Stato della lettura non disponibile: " + r.error.message)); return; }
    const d = r.data || {}, num0 = (v) => (v === null || v === undefined ? "—" : Number(v).toLocaleString("it-IT"));
    const ora = (iso) => (iso ? new Date(iso).toLocaleString("it-IT", { day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }) : "—");
    const storico = d.fase !== "giornaliera";
    box.append(el("details", { class: "card" }, el("summary", { style: "font-weight:700;cursor:pointer" }, (storico ? "Lettura di tutto lo storico" : "Lettura giornaliera") + (storico ? " · mancano " + num0(d.rimasti) + " messaggi" : "")),
      cifreGC([["Messaggi che mancano", num0(d.rimasti)], ["Messaggi trovati", num0(d.trovati)], ["Letti finora", num0(d.messaggi_letti)], ["Allegati caricati", num0(d.allegati_caricati)]]),
      el("p", {}, storico && d.rimasti > 0 ? (d.ore_alla_fine ? "Al ritmo di " + num0(d.ultima_ora) + " messaggi all'ora finisce fra circa " + (d.ore_alla_fine < 1.5 ? "1 ora" : Math.round(d.ore_alla_fine) + " ore") + "." : "Appena parte il prossimo giro si calcola quando finisce.")
        : storico && d.storico_completato_il ? "Storico finito il " + ora(d.storico_completato_il) + "." : storico ? "Il conteggio dei messaggi non è ancora completo." : "Ogni giro rilegge gli ultimi 2 giorni."),
      el("p", { class: "muted" }, "Ultimo giro: " + ora(d.ultimo_giro) + " · cartella: " + (d.casella || "—") + " · in sola lettura.")));
    const note = [];
    if (d.in_lavorazione) note.push(d.in_lavorazione + " in lavorazione");
    if (d.da_riprovare) note.push(d.da_riprovare + " da riprovare");
    if (d.bloccati) note.push(d.bloccati + (d.bloccati === 1 ? " bloccato" : " bloccati"));
    if (d.da_leggere_in_drive) note.push(d.da_leggere_in_drive + " file ancora in «00 DA LEGGERE»");
    if (storico) (d.pronta_giornaliera ? box : (box.querySelector("details") || box)).append(el("div", { class: d.pronta_giornaliera ? "msg ok" : "msg" }, d.pronta_giornaliera ? "Lo storico è finito e tutto è letto e catalogato: si può passare alla lettura giornaliera (lo decide il titolare)." : "La lettura giornaliera non può partire ancora" + (note.length ? ": " + note.join(", ") + "." : (d.rimasti > 0 ? ": mancano ancora messaggi." : "."))));
    if ((d.problemi || []).length) box.append(el("div", { class: "card" }, el("h2", { style: "margin-top:0" }, "Messaggi con problemi"), tabellaGC([
      { t: "Mittente", forte: true, v: (x) => x.mittente },
      { t: "Stato", v: (x) => etichettaGC(POSTA_STATO[String(x.stato)] || String(x.stato), x.stato === -3 ? "rosso" : "giallo") },
      { t: "Ultimo tentativo", v: (x) => ora(x.letto_il) },
    ], d.problemi)));
  }
  // ── Posta in arrivo: mittenti attendibili (sola lettura) ──
  let poLegato = false;
  async function caricaPosta() {
    if (!poLegato) {
      poLegato = true;
      $("po-leggi").onclick = async () => {
        const b = $("po-leggi"), out = $("po-esito"); b.disabled = true; out.textContent = "Leggo la posta…";
        try {
          const r = await chiamaFunzione("posta-leggi", {});
          out.textContent = r.esito === "ok" ? ("Messaggi nuovi: " + r.messaggi_nuovi + " · allegati caricati: " + r.allegati_caricati + " · già letti: " + r.gia_letti + (r.errori && r.errori.length ? " · errori: " + r.errori.length : "")) : (r.messaggio || r.esito || "Non riuscito");
        } catch (err) { out.textContent = "Non riuscito: " + err.message; }
        b.disabled = false;
      };
    }
    caricaPostaStato();
    const box = $("po-box"); box.textContent = "Carico…";
    const r = await db.from("mittenti_attendibili").select("email,tipo,descrizione,canale,destinazione,attivo").eq("attivo", true).order("tipo");
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    box.append(el("p", { class: "muted", style: "margin:4px 0" }, "Mittenti attendibili: " + righe.length));
    box.append(tabellaGC([
      { t: "Mittente", v: (x) => x.descrizione || x.email, forte: true },
      { t: "Email", v: (x) => x.email },
      { t: "Va in", v: (x) => x.destinazione || "–" },
      { t: "Tipo", v: (x) => el("span", { class: "tag neutro" }, x.tipo) },
    ], righe));
  }

  // ── Posta da leggere (21/11/2026, migrazione 0560): messaggi scattati dalle parole chiave, con allegati e giudizio ──
  async function caricaPostaLeggere() {
    avviso("");
    const c = $("pl-corpo"); c.replaceChildren(el("p", { class: "muted" }, "Carico…"));
    const [m, al, rg, st, sc] = await Promise.all([
      tutteLePagine(() => db.from("posta_da_leggere").select("*").order("data", { ascending: false }).order("message_id"), 1500),
      db.from("posta_allegati_conteggi").select("giudizio,n"),   // solo i conteggi (0671); gli allegati di un messaggio si leggono quando lo si apre
      db.from("posta_regole").select("*").order("area").order("parola").limit(500),
      db.from("impostazioni_leggibili").select("chiave,valore").like("chiave", "posta_parole%"),
      db.from("posta_mittenti_scartati").select("*").order("id")]);
    if (m.error) { c.replaceChildren(el("p", { class: "muted" }, "Lettura non riuscita: " + m.error.message)); return; }
    const mess = (m.data || []).filter((x) => !String(x.message_id).startsWith("errore-uid-")), contaAll = new Map((al.data || []).map((x) => [x.giudizio, Number(x.n)])), regole = rg.data || [];
    const imp = {}; (st.data || []).forEach((x) => { imp[x.chiave] = x.valore; });
    const dataBr = (iso) => (iso ? new Date(iso).toLocaleDateString("it-IT", { day: "2-digit", month: "2-digit", year: "numeric" }) : "—");
    const giudizio = { da_elaborare: ["da elaborare", "fatto"], da_cestinare: ["da cestinare", "giallo"], da_valutare: ["da leggere", "info"] };
    const conta = (g) => contaAll.get(g) || 0;
    c.replaceChildren();
    c.append(cifreGC([["Messaggi da leggere", String(mess.filter((x) => x.stato === "da_leggere").length)], ["Messaggi trovati", String(mess.length)],
      ["Allegati da elaborare", String(conta("da_elaborare"))], ["Allegati da cestinare", String(conta("da_cestinare"))], ["Allegati ancora da leggere", String(conta("da_valutare"))]]));
    const ora = (iso) => (iso ? new Date(iso).toLocaleString("it-IT", { day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }) : "—");
    const esito = el("p", { class: "muted" }, "Fase: " + (imp.posta_parole_fase === "giornaliera" ? "ultimi 3 giorni" : "tutta la posta") + " · trovati da Gmail: " + (imp.posta_parole_trovati || "—") + " · ancora da prendere: " + (imp.posta_parole_rimasti || "—") + " · ultimo giro: " + ora(imp.posta_parole_ultimo_giro));
    const bottone = pulsanteGC("Cerca nella posta adesso", async (b) => {
      b.disabled = true; esito.textContent = "Cerco…";
      try { const r = await chiamaFunzione("posta-parole", {}); esito.textContent = r.esito === "ok" ? ("Messaggi nuovi: " + r.messaggi_nuovi + " · allegati scaricati: " + r.allegati_scaricati + " · rimasti: " + r.rimasti + (r.errori && r.errori.length ? " · errori: " + r.errori.length : "")) : (r.messaggio || r.esito); }
      catch (err) { esito.textContent = "Non riuscito: " + err.message; }
      b.disabled = false;
    }, "btn primary");

    // Filtri
    const aree = [...new Set(regole.map((x) => x.area))].sort();
    const fArea = el("select", {}, el("option", { value: "" }, "Tutte le aree"), ...aree.map((a) => el("option", { value: a }, a)));
    const fStato = el("select", {}, el("option", { value: "da_leggere" }, "Da leggere"), el("option", { value: "letto" }, "Letti"), el("option", { value: "collegato" }, "Collegati"), el("option", { value: "ignorato" }, "Ignorati"), el("option", { value: "" }, "Tutti"));
    const fTesto = el("input", { type: "search", placeholder: "Cerca nell'oggetto o nel mittente" });
    c.append(el("div", { class: "row" }, bottone, fArea, fStato, fTesto), esito);
    const lista = el("div"); c.append(lista);
    function disegna() {
      lista.replaceChildren();
      const t = fTesto.value.trim().toLowerCase();
      const f = mess.filter((x) => (!fArea.value || (x.aree || []).includes(fArea.value)) && (!fStato.value || x.stato === fStato.value)
        && (!t || ((x.oggetto || "") + " " + (x.mittente || "")).toLowerCase().includes(t)));
      if (!f.length) { lista.append(el("p", { class: "muted" }, "Nessun messaggio con questi filtri.")); return; }
      lista.append(tabellaGC([
        { t: "Data", v: (x) => dataBr(x.data) },
        { t: "Da", forte: true, v: (x) => x.mittente || "" },
        { t: "Oggetto", v: (x) => x.oggetto || "(senza oggetto)" },
        { t: "Perché è qui", v: (x) => ((x.regole || []).length ? (x.regole || []).slice(0, 4).join(", ") : (x.nota || "trovato da Gmail")) },
        { t: "Allegati", v: (x) => (x.n_allegati ? x.n_allegati + (x.allegati_da_cestinare ? " (" + x.allegati_da_cestinare + " da cestinare)" : "") : "") },
        { t: "Stato", v: (x) => etichettaGC({ da_leggere: "da leggere", letto: "letto", collegato: "collegato", ignorato: "ignorato" }[x.stato] || x.stato, x.stato === "da_leggere" ? "rosso" : "neutro") },
      ], f, { dettaglio: async (x, box) => {
        box.replaceChildren(el("p", { class: "muted" }, "Carico il testo…"));
        const r = await db.from("posta_messaggi").select("testo,nota,regole,aree").eq("message_id", x.message_id).limit(1);
        box.replaceChildren();
        const d = (r.data || [])[0] || {};
        box.append(el("p", { class: "muted" }, "Aree: " + ((d.aree || []).join(", ") || "—") + " · parole: " + ((d.regole || []).join(", ") || "—") + (d.nota ? " · " + d.nota : "")));
        box.append(el("pre", { style: "white-space:pre-wrap;max-height:22rem;overflow:auto;margin:.4rem 0" }, d.testo || "(il messaggio non ha testo)"));
        const al2 = await db.from("posta_allegati").select("id,nome,dimensione,drive_id,giudizio,motivo").eq("message_id", x.message_id).order("id"), ll = al2.data || [];
        if (ll.length) box.append(tabellaGC([
          { t: "Allegato", forte: true, v: (y) => y.nome }, { t: "Giudizio", v: (y) => etichettaGC(...(giudizio[y.giudizio] || [y.giudizio, "neutro"])) },
          { t: "Motivo", v: (y) => y.motivo || "" },
          { t: "", az: true, v: (y) => (y.drive_id ? el("a", { href: "https://drive.google.com/file/d/" + encodeURIComponent(y.drive_id) + "/view", target: "_blank", rel: "noopener" }, "Apri") : "") },
        ], ll));
        const cambia = async (stato, b) => { b.disabled = true; const u = await db.from("posta_messaggi").update({ stato }).eq("message_id", x.message_id); if (u.error) { avviso("Non riuscito: " + u.error.message); b.disabled = false; return; } x.stato = stato; disegna(); };
        box.append(el("div", { class: "row" }, pulsanteGC("Segna come letto", (b) => cambia("letto", b)), pulsanteGC("Ignora", (b) => cambia("ignorato", b)), pulsanteGC("Rimetti da leggere", (b) => cambia("da_leggere", b))));
      } }));
    }
    [fArea, fStato, fTesto].forEach((e) => e.addEventListener(e === fTesto ? "input" : "change", disegna));
    disegna();

    // Parole chiave: si accendono, si spengono e si aggiungono senza toccare il codice (una parola non si cancella)
    const parole = el("div", { class: "card" }, el("h3", { style: "margin:.2rem 0" }, "Parole che la posta cerca (" + regole.filter((x) => x.attiva).length + " attive su " + regole.length + ")"),
      el("p", { class: "muted" }, "«Solo oggetto» = la parola si cerca solo nell'oggetto (per parole corte o comuni, come CU o rata). Per cambiare l'elenco: accendi o spegni, oppure aggiungi una parola."));
    const nuova = el("input", { type: "text", placeholder: "nuova parola o frase" });
    const nArea = el("select", {}, ...aree.map((a) => el("option", { value: a }, a)), el("option", { value: "Altro" }, "Altro"));
    const nSolo = el("label", {}, el("input", { type: "checkbox" }), " solo oggetto");
    parole.append(el("div", { class: "row" }, nuova, nArea, nSolo, pulsanteGC("Aggiungi", async (b) => {
      const v = nuova.value.trim().toLowerCase(); if (!v) return; b.disabled = true;
      const r = await db.from("posta_regole").insert({ parola: v, area: nArea.value, solo_oggetto: nSolo.firstChild.checked });
      if (r.error) { avviso("Non riuscito: " + (r.error.code === "23505" ? "questa parola c'è già" : r.error.message)); b.disabled = false; return; }
      caricaPostaLeggere();
    })));
    parole.append(tabellaGC([
      { t: "Parola", forte: true, v: (x) => x.parola }, { t: "Area", v: (x) => x.area }, { t: "Dove", v: (x) => (x.solo_oggetto ? "solo oggetto" : "oggetto e testo") },
      { t: "Stato", az: true, v: (x) => pulsanteGC(x.attiva ? "Attiva: spegni" : "Spenta: accendi", async (b) => {
        b.disabled = true; const r = await db.from("posta_regole").update({ attiva: !x.attiva }).eq("id", x.id);
        if (r.error) { avviso("Non riuscito: " + r.error.message); b.disabled = false; return; } x.attiva = !x.attiva; b.textContent = x.attiva ? "Attiva: spegni" : "Spenta: accendi"; b.disabled = false;
      }) },
    ], regole));
    c.append(parole);

    // Mittenti scartati: la ricerca li esclude, per accorciare la lista (si riattivano con un tocco; niente si cancella)
    const scarti = sc.data || [];
    const bloccoScarti = el("div", { class: "card" }, el("h3", { style: "margin:.2rem 0" }, "Mittenti scartati (" + scarti.filter((x) => x.attivo).length + " attivi)"),
      el("p", { class: "muted" }, "La ricerca non prende i messaggi di questi mittenti: sono avvisi automatici. Per riprenderli, spegni lo scarto. Per scartare un mittente nuovo, scrivi l'indirizzo (nome@sito.it) o il dominio (sito.it)."));
    const nuovoScarto = el("input", { type: "text", placeholder: "indirizzo o dominio da scartare" }), motivoScarto = el("input", { type: "text", placeholder: "perché (facoltativo)" });
    bloccoScarti.append(el("div", { class: "row" }, nuovoScarto, motivoScarto, pulsanteGC("Scarta", async (b) => {
      const v = nuovoScarto.value.trim().toLowerCase(); if (!v) return; b.disabled = true;
      const r = await db.from("posta_mittenti_scartati").insert({ mittente: v, motivo: motivoScarto.value.trim() || null });
      if (r.error) { avviso("Non riuscito: " + (r.error.code === "23505" ? "questo mittente è già nella lista" : r.error.message)); b.disabled = false; return; }
      caricaPostaLeggere();
    })));
    if (scarti.length) bloccoScarti.append(tabellaGC([
      { t: "Mittente", forte: true, v: (x) => x.mittente }, { t: "Perché", v: (x) => x.motivo || "" },
      { t: "Stato", az: true, v: (x) => pulsanteGC(x.attivo ? "Scartato: riprendi" : "Ripreso: scarta", async (b) => {
        b.disabled = true; const r = await db.from("posta_mittenti_scartati").update({ attivo: !x.attivo }).eq("id", x.id);
        if (r.error) { avviso("Non riuscito: " + r.error.message); b.disabled = false; return; } x.attivo = !x.attivo; b.textContent = x.attivo ? "Scartato: riprendi" : "Ripreso: scarta"; b.disabled = false;
      }) },
    ], scarti));
    c.append(bloccoScarti);
  }

  // ── Finanziaria e Controllo mensile (sola lettura) ──
  async function caricaFinanziaria() {
    const box = $("fi-box"); box.textContent = "Carico…";
    const r = await db.rpc("finanziaria_riepilogo");
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const d = r.data || {}; box.textContent = "";
    box.append(cifreGC([["Saldo complessivo dal 2026", soldi(d.saldo_totale)]]));
    const regs = d.registri || [];
    if (regs.length) box.append(tabellaGC([
      { t: "Registro", forte: true, v: (x) => x.registro },
      { t: "Entrate", n: true, v: (x) => soldi(x.entrate) },
      { t: "Uscite", n: true, v: (x) => soldi(x.uscite) },
      { t: "Saldo", n: true, v: (x) => el("b", { class: Number(x.saldo) < 0 ? "neg" : "" }, soldi(x.saldo)) },
    ], regs));
  }
  // Controllo mensile completo (0592): lo stesso mese raccontato da corrispettivi, POS, conto SumUp, cassa e versamenti. Non risolve nulla: mostra e dà un esito.
  const ESITO_CM = { chiuso: ["Chiuso", "fatto"], verificare: ["Da verificare", "giallo"], intervento: ["Intervento", "rosso"], nessun_dato: ["Nessun dato", "info"] };
  const cmChip = (e, extra) => etichettaGC((ESITO_CM[e] || [e, "info"])[0] + (extra ? " · " + extra : ""), (ESITO_CM[e] || [e, "info"])[1]);
  async function caricaControlloMensile() {
    const box = $("cm-box"); box.textContent = "Carico…";
    const r = await db.from("controllo_mensile_mesi").select("*").order("mese", { ascending: false }).limit(60);
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessun mese dal 2026.")); return; }
    const tot = (k) => righe.reduce((t, x) => t + Number(x[k] || 0), 0);
    box.append(cifreGC([["Venduto 2026", soldi(tot("venduto"))], ["Contanti (senza annulli)", soldi(tot("contanti"))], ["Elettronico (XML)", soldi(tot("elettronico_xml"))], ["POS incassato", soldi(tot("pos_totale"))], ["Versamenti in banca", soldi(tot("versamenti"))], ["Vendite POS SumUp lorde da riscontrare", soldi(tot("sumup_credito_aperto"))]]));
    box.append(el("p", { class: "muted" }, "Registratore: «Intervento» se XML e POS presentano uno scarto al centesimo, «Da verificare» se mancano corrispettivi con POS. SumUp: «Intervento» se manca un accredito che il resoconto dovrebbe coprire, «Da verificare» se esistono vendite senza riscontro per PID e importo. Cassa: «Da verificare» se il saldo a fine mese è negativo (entrate o versamenti non registrati). I contanti della cassa sono quelli dei corrispettivi, quindi coincidono per costruzione. Tocca un mese per vedere i giorni."));
    box.append(tabellaGC([
      { t: "Mese", forte: true, v: (x) => nomeMese(x.mese + "-01") },
      { t: "Registratore", v: (x) => cmChip(x.esito_registratore, Number(x.giorni_da_verificare) ? x.giorni_da_verificare + " gg" : Number(x.giorni_senza_corrispettivo) ? x.giorni_senza_corrispettivo + " senza corr." : "") },
      { t: "Conto SumUp", v: (x) => cmChip(x.esito_sumup, Number(x.sumup_credito_aperto) ? soldi(x.sumup_credito_aperto) + " aperti" : "") },
      { t: "Cassa", v: (x) => (x.giorni_con_corrispettivo === 0 ? cmChip("nessun_dato") : Number(x.saldo_cassa_fine) < 0 ? cmChip("verificare", "saldo " + soldi(x.saldo_cassa_fine)) : cmChip("chiuso", "saldo " + soldi(x.saldo_cassa_fine))) },
      { t: "Venduto", n: true, v: (x) => soldi(x.venduto) }, { t: "Contanti", n: true, v: (x) => soldi(x.contanti) },
      { t: "Elettronico XML", n: true, v: (x) => soldi(x.elettronico_xml) }, { t: "POS", n: true, v: (x) => soldi(x.pos_totale) },
      { t: "Diff. XML − POS", n: true, v: (x) => el("b", { class: Number(x.differenza_pos) !== 0 ? "neg" : "" }, soldi(x.differenza_pos)) },
      { t: "Versamenti", n: true, v: (x) => soldi(x.versamenti) },
      { t: "Annulli / non riscosso", n: true, v: (x) => [Number(x.annulli) ? "annulli " + soldi(x.annulli) : "", Number(x.non_riscosso) ? "non riscosso " + soldi(x.non_riscosso) : ""].filter(Boolean).join(" · ") },
    ], righe, { dettaglio: async (x, d) => {
      d.replaceChildren(el("p", { class: "muted" }, "Carico i giorni…"));
      const fineMese = new Date(Date.UTC(Number(x.mese.slice(0,4)), Number(x.mese.slice(5,7)), 1)).toISOString().slice(0,10);
      const [g, vs] = await Promise.all([db.from("controllo_mensile_giorni").select("*").gte("data", x.mese + "-01").lt("data", fineMese).order("data"),
        db.from("prima_nota_cassa_libro").select("data,dettaglio,uscita,nota").eq("tipo", "versamento").gte("data", x.mese + "-01").lt("data", fineMese).order("data")]);
      d.replaceChildren(); if (g.error) { d.append(el("p", { class: "muted" }, "Lettura non riuscita: " + g.error.message)); return; }
      d.append(cifreGC([["Documenti commerciali", String(x.documenti ?? 0)], ["SumUp incassato", importoDocumentato(x.sumup_incassato)], ["SumUp accreditato", importoDocumentato(x.sumup_accreditato)], ["Commissioni SumUp", importoDocumentato(x.sumup_commissioni)], ["POS Numia", importoDocumentato(x.pos_numia)], ["Giorni uniti dalla chiusura", String(x.giorni_uniti ?? 0)]]));
      d.append(tabellaGC([
        { t: "Giorno", forte: true, v: (y) => data(y.data) },
        { t: "Esito POS", v: (y) => { if (!y.esito_pos) return ""; const [t, c] = ESITO_COERENZA[y.esito_pos] || [y.esito_pos, ""]; return etichettaGC(t, c || "fatto"); } },
        { t: "Venduto", n: true, v: (y) => (y.venduto === null ? "" : soldi(y.venduto)) }, { t: "Contanti", n: true, v: (y) => (y.contanti === null ? "" : soldi(y.contanti)) },
        { t: "Elettronico XML", n: true, v: (y) => (y.elettronico_xml == null ? "XML assente" : soldi(y.elettronico_xml)) },
        { t: "POS", n: true, v: (y) => (y.pos_totale === null || y.pos_totale === undefined ? "" : soldi(y.pos_totale) + (Number(y.sumup) && Number(y.numia) ? " (Numia + SumUp)" : Number(y.sumup) ? " (SumUp)" : "")) },
        { t: "Differenza", n: true, v: (y) => (y.differenza_pos === null || y.differenza_pos === undefined ? "" : soldi(y.differenza_pos)) },
        { t: "Versamento", n: true, v: (y) => (y.versamento === null ? "" : soldi(y.versamento)) },
        { t: "Accredito SumUp", v: (y) => (!y.sumup_stato ? "" : y.sumup_stato === "accreditato" ? etichettaGC(soldi(y.sumup_accreditato), "fatto") : y.sumup_stato === "mancante" ? etichettaGC("mancante", "rosso") : etichettaGC("in attesa", "giallo")) },
        { t: "Saldo cassa", n: true, v: (y) => (y.saldo_cassa === null ? "" : el("span", { class: Number(y.saldo_cassa) < 0 ? "neg" : "" }, soldi(y.saldo_cassa))) },
      ], g.data || []));
      if (!vs.error && (vs.data || []).length) { d.append(el("h3", { style: "margin:.6rem 0 .2rem" }, "Versamenti in banca del mese")); d.append(tabellaGC([{ t: "Data", forte: true, v: (y) => data(y.data) }, { t: "Importo", n: true, v: (y) => soldi(y.uscita) }, { t: "Estratto", v: (y) => y.nota || "" }], vs.data)); }
    } }));
  }

  function versoFatture(v) {
    verso = v; ricorda("fatture_verso", v);
    $("fat-verso").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.verso === v));
    caricaMesi();
  }

  function disegnaVuota(v) {
    const c = el("div", { class: "card vuota" });
    c.append(el("h1", {}, v.titolo));
    const dl = el("dl");
    [["Cosa ci sarà", v.cosa], ["Da dove vengono i dati", v.fonte], ["A che punto è", v.stato]].forEach(([a, b]) => dl.append(el("dt", {}, a), el("dd", {}, b)));
    c.append(dl);
    $("p-vuota").replaceChildren(c);
  }

  $("fat-verso").querySelectorAll("button").forEach((b) => b.addEventListener("click", () => versoFatture(b.dataset.verso)));
  $("mese-cassa").addEventListener("change", caricaMeseCassa);
  $("mese-coerenza").addEventListener("change", disegnaCoerenza);
  $("f24-anno").addEventListener("change", disegnaF24); $("f24-cerca").addEventListener("input", disegnaF24);
  $("d770-anno").addEventListener("change", disegna770); $("d770-filtro").addEventListener("change", disegna770);

  // Spiegazioni dietro un tasto (titolare, 19/11/2026: «troppe info all'occhio distraggono»).
  // In ogni pagina i paragrafi grigi lunghi e la legenda dei colori non stanno più in vista: un solo tasto «Come si legge» li apre.
  (function nascondiSpiegazioni() {
    document.querySelectorAll('[id^="p-"]').forEach((pannello) => {
      const gruppi = new Map();
      pannello.querySelectorAll("p.muted, .ced-leg").forEach((p) => {
        if (p.id || p.hidden) return;
        if (p.textContent.trim().length < 90) return;
        const g = p.parentElement; if (!gruppi.has(g)) gruppi.set(g, []); gruppi.get(g).push(p);
      });
      gruppi.forEach((lista, genitore) => {
        const b = el("button", { type: "button", class: "small sec spiega-b" }, "Come si legge");
        lista.forEach((p) => { p.hidden = true; });
        b.addEventListener("click", () => { const apri = lista[0].hidden; lista.forEach((p) => { p.hidden = !apri; }); b.textContent = apri ? "Nascondi" : "Come si legge"; });
        const riga = el("div", { class: "spiega-r" }, el("div", { class: "row" }, b)); lista.forEach((p) => riga.append(p));
        genitore.insertBefore(riga, genitore.firstChild);
      });
    });
  })();
  document.addEventListener("click", (ev) => { if (window.innerWidth > 900) return; const p = ev.target.closest && ev.target.closest("#v-elenco p.muted, #v-elenco .msg"); if (p && !ev.target.closest("a, button")) p.classList.toggle("esteso"); });
  $("ced-anno").addEventListener("change", disegnaCedolini);
  $("as-modo").querySelectorAll("button").forEach((b) => b.addEventListener("click", () => modoAssocia(b.dataset.modo)));
  $("as-stato").addEventListener("change", caricaFornitoriLotti); $("as-cerca-f").addEventListener("input", disegnaFornitoriLotti);
  $("as-cerca-p").addEventListener("input", disegnaCoda); $("diz-cerca").addEventListener("input", disegnaDizionario);
  document.querySelectorAll(".indietro-elenco").forEach((b) => b.addEventListener("click", () => mostra("v-elenco")));
  $("b-indietro-conto").addEventListener("click", () => contoAperto ? apriConto(contoAperto) : mostra("v-elenco"));
  $("e-cerca").addEventListener("input", disegnaMovimenti);
  $("b-aggiorna").addEventListener("click", caricaStato);
  $("mese").addEventListener("change", caricaMese);
  // Il browser può compilare da solo le caselle di ricerca con l'email salvata dell'accesso: filtrerebbe tutte le fatture e la lista sembrerebbe vuota.
  document.querySelectorAll('input[type="search"]').forEach((i) => { i.setAttribute("autocomplete", "off"); i.setAttribute("name", "ricerca_" + (i.id || "campo")); i.setAttribute("data-lpignore", "true"); i.setAttribute("data-form-type", "other"); });
  function ricercaPulita(i) { const v = i.value.trim(); if (/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v)) { i.value = ""; return ""; } return v; }
  $("cerca").addEventListener("input", disegna);
  $("b-indietro-dett").addEventListener("click", () => mostra("v-elenco"));
  $("esci").addEventListener("click", async () => { await db.auth.signOut(); });

  $("f-accesso").addEventListener("submit", async (e) => {
    e.preventDefault(); avviso(""); $("b-entra").disabled = true;
    const { error } = await db.auth.signInWithPassword({ email: $("email").value.trim(), password: $("pw").value });
    $("b-entra").disabled = false;
    if (error) avviso(error.message.includes("confirmed") ? "L'email non è ancora confermata: toccate il link arrivato per posta." : "Accesso non riuscito: email o password non corrette.");
  });
  $("b-registra").addEventListener("click", async () => {
    avviso("");
    if (!$("f-accesso").reportValidity()) return;
    $("b-registra").disabled = true;
    const { error } = await db.auth.signUp({ email: $("email").value.trim(), password: $("pw").value, options: { emailRedirectTo: location.origin } });
    $("b-registra").disabled = false;
    if (error) avviso("Creazione non riuscita: " + error.message);
    else avviso("Vi ho mandato un'email di conferma. Toccate il link, poi tornate qui ed entrate.", true);
  });

  $("b-dimenticata").addEventListener("click", async () => {
    avviso("");
    const mail = $("email").value.trim();
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(mail)) { avviso("Scrivete prima l'email nella casella, poi toccate «Password dimenticata»."); return; }
    $("b-dimenticata").disabled = true;
    const { error } = await db.auth.resetPasswordForEmail(mail, { redirectTo: location.origin });
    $("b-dimenticata").disabled = false;
    if (error) avviso("Non sono riuscito a mandare l'email: " + error.message);
    else avviso("Se l'email è quella dell'accesso, vi è arrivato un link: toccatelo per scegliere la nuova password. Controllate anche la posta indesiderata.", true);
  });
  $("f-nuova-pw").addEventListener("submit", async (e) => {
    e.preventDefault(); avviso("");
    if ($("pw-nuova").value !== $("pw-nuova2").value) { avviso("Le due password non sono uguali. Riscrivetele."); return; }
    $("b-salva-pw").disabled = true;
    const { error } = await db.auth.updateUser({ password: $("pw-nuova").value });
    $("b-salva-pw").disabled = false;
    if (error) { avviso("Password non cambiata: " + error.message); return; }
    inRecupero = false; $("c-nuova-pw").hidden = true; $("c-accesso").hidden = false; $("f-nuova-pw").reset();
    history.replaceState(null, "", location.pathname);
    avviso("Password cambiata. Siete dentro.", true);
    mostra("v-elenco"); setTimeout(() => { if (!apriDaIndirizzo()) { ricorda("scheda_s1", "cose-da-guardare"); sezione("s1"); } }, 0);
  });

  db.auth.onAuthStateChange((evento, sessione) => {
    if (inRecupero && (evento === "PASSWORD_RECOVERY" || sessione)) {
      mostra("v-accesso"); $("c-accesso").hidden = true; $("c-nuova-pw").hidden = false; $("esci").hidden = true;
      return;
    }
    if (sessione) { mostra("v-elenco"); setTimeout(() => { if (!apriDaIndirizzo()) { ricorda("scheda_s1", "cose-da-guardare"); sezione("s1"); } }, 0); }
    else mostra("v-accesso");
  });
  db.auth.getSession().then(({ data: s }) => { if (!s.session) mostra("v-accesso"); });
  // Controllo delle righe documentate nei versamenti F24
  {
    const pannello = $("f24-controllo-ravvedimento");
    const annoF24 = $("f24-anno");
    const area = $("f24-controllo-righe");
    const filtroEsiti = $("f24-controllo-esito");
    const cercaTributo = $("f24-controllo-cerca");
    const moduloStima = $("f24-controllo-stima");
    const esitoStima = $("f24-stima-esito");
    let righeControllo = [], descrizioniControllo = new Map(), richiesta = 0;
    const visualizzaImporto = (n) => n == null ? "—" : euro(n);
    const classeEsito = (esito) => {
      if (/nei termini|corrispondenti|Accessorio associato/.test(esito)) return "fatto";
      if (/carente|differenza a debito|non riscontrato/.test(esito)) return "rosso";
      if (/verificare|eccesso|attribuire|da associare/.test(esito)) return "giallo";
      return "neutro";
    };

    function mostraDettaglioFiscale(r, cella) {
      const dettaglio = el("div", { class: "fp-dett" });
      dettaglio.append(el("p", {}, r.prova + " · Protocollo " + r.protocollo));
      if (r.scadenza) dettaglio.append(el("p", {}, "Scadenza " + data(r.scadenza) +
        " · " + r.fonte_scadenza + (Number(r.giorni) > 0 ? " · Ritardo " + r.giorni + " giorni" : "")));
      if (r.termine_dichiarazione) dettaglio.append(el("p", {}, "Termine ordinario " + r.dichiarazione + " · " + data(r.termine_dichiarazione)));
      if (r.fascia) dettaglio.append(el("p", {}, r.fascia +
        (r.percentuale == null ? "" : " · Sanzione " + Number(r.percentuale).toLocaleString("it-IT", { maximumFractionDigits: 6 }) + "%")));
      if (r.sanzione_attesa != null || r.interessi_attesi != null) {
        dettaglio.append(tabellaGC([
          { t: "Voce", v: (x) => x.voce },
          { t: "Importo atteso", n: true, v: (x) => visualizzaImporto(x.atteso) },
          { t: "Versato sulla riga", n: true, v: (x) => visualizzaImporto(x.versato) },
        ], [
          { voce: "Sanzione", atteso: r.sanzione_attesa, versato: r.esito.startsWith("Ravvedimento di gruppo") ? null : r.sanzione_versata },
          { voce: "Interessi", atteso: r.interessi_attesi, versato: r.interessi_versati },
        ]));
      }
      if (r.accessori?.length) dettaglio.append(el("p", {}, r.accessori.map((a) =>
        a.codice + " " + f24DescrizioneVoce({ ...a, sezione: r.sezione, categoria: a.tipo }, descrizioniControllo) + " " + euro(a.importo)).join(" · ")));
      if (r.mancante != null) dettaglio.append(el("p", {}, "Differenza da verificare " + euro(r.mancante)));
      if (r.nota) dettaglio.append(el("p", {}, r.nota));
      const origine = f24Anno.find((f) => f.id === r.f24_id);
      if (origine?.drive_id) dettaglio.append(skOriginale(origine, "Apri la prova del versamento"));
      cella.replaceChildren(dettaglio);
    }

    function disegnaControlloFiscale() {
      const q = cercaTributo.value.trim().toLowerCase();
      const scelta = filtroEsiti.value;
      const viste = righeControllo.filter((r) =>
        (!q || [r.codice, r.riferimento, r.protocollo, r.ente, f24DescrizioneVoce(r, descrizioniControllo)].some((x) => String(x || "").toLowerCase().includes(q))) &&
        (!scelta || (scelta === "ravvedimento" ? /Ravvedimento|Accessorio|Sanzione cumulativa/.test(r.esito)
          : scelta === "ritardo" ? Number(r.giorni) > 0 : /verificare|differenza|non riscontrato|carente|attribuire|da associare/.test(r.esito))));
      area.replaceChildren(el("p", { class: "muted" }, viste.length + " righe"));
      if (!viste.length) {
        area.append(el("p", {}, "Nessuna riga con questi filtri."));
        return;
      }
      area.append(tabellaGC([
        { t: "Versamento", v: (x) => data(x.data_versamento) },
        { t: "Codice", forte: true, v: (x) => x.codice },
        { t: "Descrizione", v: (x) => f24DescrizioneVoce(x, descrizioniControllo) },
        { t: "Riferimento", v: (x) => [x.sezione, x.ente, [x.mese, x.anno].filter(Boolean).join("/")].filter(Boolean).join(" · ") },
        { t: "Debito", n: true, v: (x) => x.debito > 0 ? euro(x.debito) : "—" },
        { t: "Credito", n: true, v: (x) => x.credito > 0 ? euro(x.credito) : "—" },
        { t: "Controllo", v: (x) => etichettaGC(x.esito, classeEsito(x.esito)) },
      ], viste, { dettaglio: mostraDettaglioFiscale }));
    }

    async function caricaControlloFiscale() {
      const corrente = ++richiesta;
      const anno = Number(annoF24.value);
      if (!anno) return;
      area.textContent = "Carico il controllo dei versamenti…";
      const r = await tutteLePagine(() => db.rpc("f24_controllo_versamenti", { p_anno: anno }));
      if (corrente !== richiesta || !pannello.open) return;
      if (r.error) {
        area.replaceChildren(el("p", { class: "msg" }, "Lettura non riuscita. " + r.error.message),
          pulsanteGC("Riprova", caricaControlloFiscale, "small sec"));
        return;
      }
      const righe = r.data || [];
      const descrizioni = await f24CaricaDescrizioni(righe);
      if (corrente !== richiesta || !pannello.open) return;
      righeControllo = righe;
      descrizioniControllo = descrizioni;
      disegnaControlloFiscale();
    }

    pannello.addEventListener("toggle", () => { if (pannello.open) caricaControlloFiscale(); });
    annoF24.addEventListener("change", () => { if (pannello.open) caricaControlloFiscale(); });
    cercaTributo.addEventListener("input", disegnaControlloFiscale);
    filtroEsiti.addEventListener("change", disegnaControlloFiscale);
    moduloStima.addEventListener("submit", async (evento) => {
      evento.preventDefault();
      const valori = new FormData(moduloStima);
      const scadenza = valori.get("scadenza");
      const versamento = valori.get("versamento");
      const termine = valori.get("dichiarazione") || null;
      if (versamento <= scadenza) {
        esitoStima.textContent = "La data prevista è entro la scadenza.";
        return;
      }
      const bottone = moduloStima.querySelector("button");
      bottone.disabled = true;
      esitoStima.textContent = "Calcolo…";
      const r = await db.rpc("f24_ravvedimento_verifica", {
        p_capitale: Number(valori.get("capitale")), p_scadenza: scadenza, p_versamento: versamento,
        p_perfezionamento: versamento, p_termine: termine, p_termine_successivo: null,
      });
      bottone.disabled = false;
      if (r.error || !r.data?.length) {
        esitoStima.textContent = "Calcolo non disponibile per queste date.";
        return;
      }
      const x = r.data[0];
      esitoStima.replaceChildren(el("p", {}, x.fascia), el("p", {}, "Sanzione " + visualizzaImporto(x.sanzione) +
        " · Interessi " + visualizzaImporto(x.interessi)));
    });
  }
})();
