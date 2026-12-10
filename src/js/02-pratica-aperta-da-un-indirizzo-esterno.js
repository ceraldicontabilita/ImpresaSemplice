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
        const comando = tr.querySelector("[data-gc-dettaglio]");
        const statoDett = (aperto) => {
          dtr.hidden = !aperto;
          tr.classList.toggle("aperta", aperto);
          if (comando) comando.setAttribute("aria-expanded", String(aperto));
        };
        apriDett = () => {
          const apri = dtr.hidden;
          if (apri) opz.dettaglio(x, dtd);
          statoDett(apri);
        };
        tr.addEventListener("click", (e) => { if (!dentro(e)) apriDett(); });
        if ((opz.aperta && opz.aperta(x)) || (unicaP && x === unicaP)) { const pa = praticaAttiva; praticaAttiva = null; try { opz.dettaglio(x, dtd); } finally { praticaAttiva = pa; } statoDett(true); }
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
    // voce = [etichetta, valore, apri]: con «apri» tutta la carta è un collegamento ai dati che compongono il numero
    voci.forEach(([e, v, apri], i) => {
      const c = el("div", i === 0 ? { class: "hero" } : {}, el("span", {}, e), el("b", {}, v));
      if (apri) { c.classList.add("clic"); c.setAttribute("role", "link"); c.tabIndex = 0; c.addEventListener("click", apri); c.addEventListener("keydown", (ev) => { if (ev.key === "Enter" || ev.key === " ") { ev.preventDefault(); apri(); } }); }
      box.append(c);
    });
    return box;
  }

  // Vista ASSO Software: la funzione restituisce l'XML originale da Storage, il browser applica il foglio di stile.
  function mostraAsso(driveId, box, documentoId) { return mostraXml(driveId, box, true, documentoId); }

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

  async function mostraXml(driveId, box, usaAsso, documentoId) {
    box.replaceChildren(el("p", { class: "muted" }, "Carico il documento…"));
    try {
      const { data: s } = await db.auth.getSession();
      if (!s.session) throw new Error("sessione scaduta: riaccedete");
      const r = await fetch(URL_DB + "/functions/v1/fattura-xml?" + (documentoId ? "documento_id=" + encodeURIComponent(documentoId) : "drive_id=" + encodeURIComponent(driveId)), {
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
    $("d-iva").closest(".card").querySelector("h2").textContent = "IVA";
    const t = $("d-testa"); t.replaceChildren();
    t.append(el("h1", {}, f.denominazione));
    t.append(el("p", { class: "muted" }, "P.IVA " + (f.partita_iva || "non indicata") + (f.codice_fiscale && f.codice_fiscale !== f.partita_iva ? " · C.F. " + f.codice_fiscale : "")));
    t.append(el("p", {}, (f.nota_credito ? "Nota di credito" : "Fattura") + " n. " + f.numero + " del " + data(f.data) + " (" + f.tipo_documento + ")"));
    const g = el("div", { class: "tot" });
    [["Importo" + (f.totale_scritto ? "" : " (da riepilogo IVA)"), euro(f.importo)], ["Imponibile", euro(f.imponibile)], ["IVA", euro(f.imposta)], ["Ritenuta", f.ritenuta === null ? "nessuna" : euro(f.ritenuta)]]
      .forEach(([a, b]) => { const d = el("div"); d.append(el("span", {}, a), el("b", {}, b)); g.append(d); });
    t.append(g);
    if (f.causale) t.append(el("p", { class: "muted" }, "Causale: " + f.causale));
    if (f.documento_id || f.drive_id) {
      const vista = el("div", { class: "asso-vista" });
      const bottone = el("button", { class: "btn", type: "button" }, "Vedi come ASSO Software");
      bottone.addEventListener("click", () => mostraAsso(f.drive_id, vista, f.documento_id));
      t.append(bottone, vista, el("a", { class: "muted", target: "_blank", rel: "noopener", href: originaleArchivioDocumentoUrl(f.documento_id, f.drive_id) }, "Apri originale"));
    }
    else t.append(el("p", { class: "muted" }, "Originale da recuperare in archivio."));
    t.append(el("p", { class: "muted" }, "File: " + f.nome_file));

    const ddt = el("div", { class: "muted" });
    if (f.verso === "ricevuta") t.append(ddt);
    const [r, i, d] = await Promise.all([
      db.from("fatture_righe").select("*").eq("fattura_id", f.id).order("numero_linea"),
      db.from("fatture_iva").select("*").eq("fattura_id", f.id).order("aliquota_iva"),
      f.verso === "ricevuta" ? db.from("fatture").select("ddt_xml").eq("id", f.id).maybeSingle() : null,
    ]);
    if (d && ddt.isConnected) {
      const riferimenti = d.data?.ddt_xml;
      if (Array.isArray(riferimenti) && riferimenti.length) {
        const lista = el("ul", {});
        riferimenti.forEach(x => lista.append(el("li", {},
          x.numero + (x.data ? " del " + data(x.data) : "") + (x.righe?.length ? " · righe " + x.righe.join(", ") : ""))));
        ddt.append(el("b", {}, "DDT indicati nella fattura"), lista);
      } else {
        ddt.textContent = Array.isArray(riferimenti) ? "L’XML non indica DDT." : "DDT dell’XML da verificare.";
      }
    }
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
    if (x.documento_id || x.drive_id) t.append(el("a", { class: "btn", target: "_blank", rel: "noopener", href: originaleArchivioDocumentoUrl(x.documento_id, x.drive_id) }, "Apri estratto originale"));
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
  let cassaAnno = null;
  const cassaEuro = (v) => v !== null && v !== undefined && v !== "" && Number.isFinite(Number(v)) ? euro(v) : "Da verificare";
  async function disegnaRiportoCassa() {
    const box = $("cs-riporto"); box.replaceChildren();
    const anno = cassaAnno, dal = anno + "-01-01", al = (anno + 1) + "-01-01";
    const [r, g] = await Promise.all([db.from("cassa_riporti").select("*").eq("anno", anno).is("annullato_il", null).limit(1), db.from("cassa_saldo_giornaliero").select("data,saldo").gte("data", dal).lt("data", al).order("data", { ascending: false }).limit(1)]);
    if (anno !== cassaAnno) return;
    if (r.error || g.error) { box.append(el("p", { class: "muted" }, "Saldo di cassa non letto: " + (r.error || g.error).message)); return; }
    const rip = (r.data || [])[0], ultimo = (g.data || [])[0];
    const anni = [...new Set([Number(oggiRoma().slice(0,4)), Number(oggiRoma().slice(0,4))+1, anno, ...mesiCassa.map(x=>Number(x.mese.slice(0,4)))])].filter(x=>x>=2026).sort((a,b)=>b-a);
    const scegli = el("select", { "aria-label": "Esercizio di cassa" }, ...anni.map(a=>el("option", {value:String(a)}, String(a)))); scegli.value=String(anno);
    scegli.addEventListener("change",()=>{ cassaAnno=Number(scegli.value); aggiornaMesiCassa(); disegnaRiportoCassa(); });
    const barra=el("div", {class:"row"},el("label",{},"Esercizio ",scegli),el("span",{},"Iniziale: "+(rip?cassaEuro(rip.importo):"da indicare")),el("strong",{},"Saldo: "+(ultimo?cassaEuro(ultimo.saldo):"non calcolabile")));
    box.append(barra);
    const dettagli=el("details",{}); dettagli.append(el("summary",{},"Saldo iniziale e fonte del riporto"));
    const inp=el("input",{type:"text",inputmode:"decimal","aria-label":"Saldo iniziale verificato",value:rip?String(rip.importo).replace(".",","):""});
    const nota=el("input",{type:"text","aria-label":"Fonte del saldo iniziale",placeholder:"Fonte del saldo verificato (obbligatoria)"});
    dettagli.append(el("p",{class:"muted"},"Ogni esercizio richiede un saldo iniziale verificato. Il saldo dell’anno precedente non viene riportato automaticamente. Se mancano il riporto o il riscontro degli incassi contanti, il saldo resta da verificare."),el("div",{class:"row"},el("label",{},"Saldo al 01/01/"+anno+" € ",inp),nota,pulsanteGC("Salva il riporto",async(b)=>{
      const v=Number(inp.value.replace(",",".")); if(!inp.value.trim()||!Number.isFinite(v)||nota.value.trim().length<3){avviso("Indica il saldo e la sua fonte verificata.");return;}
      b.disabled=true;const x=await db.rpc("cassa_riporto_imposta",{p_anno:anno,p_importo:v,p_nota:nota.value.trim()});b.disabled=false;
      if(x.error){avviso(x.error.message);return;} avviso("Riporto dell’esercizio "+anno+" salvato. Il valore precedente resta nello storico.",true);disegnaRiportoCassa();
    },"btn small")));
    box.append(dettagli);
  }
  function aggiornaMesiCassa() {
    const sel=$("mese-cassa"), corrente=sel.value;
    const mesi=mesiCassa.filter(m=>Number(m.mese.slice(0,4))===cassaAnno);
    sel.replaceChildren(...mesi.map(m=>el("option",{value:m.mese},nomeMese(m.mese)+(m.da_verificare?" · "+m.da_verificare+" da verificare":""))));
    if(mesi.some(m=>m.mese===corrente))sel.value=corrente;
    if(!mesi.length){sel.append(el("option",{value:""},"Nessun corrispettivo nell’esercizio"));$("lista-chiusure").replaceChildren();["cs-venduto","cs-contanti","cs-pos","cs-chiusure"].forEach(id=>$(id).textContent="–");return;}
    caricaMeseCassa();
  }
  async function caricaCassa() {
    if (cassaAnno === null) cassaAnno = Number(oggiRoma().slice(0, 4));
    avviso("");
    const {data:d,error}=await db.from("corrispettivi_mesi").select("*").order("mese",{ascending:false});
    if(error){avviso("Lettura non riuscita: "+error.message);return;}
    mesiCassa=(d||[]).filter(m=>/^\d{4}-(0[1-9]|1[0-2])$/.test(String(m.mese||"")));
    aggiornaMesiCassa(); await disegnaRiportoCassa();
  }
  async function caricaMeseCassa() {
    const m = $("mese-cassa").value; if (!/^\d{4}-\d{2}/.test(m)) return;
    const a = Number(m.slice(0, 4)), me = Number(m.slice(5, 7));
    const fine = new Date(Date.UTC(a, me, 0)).toISOString().slice(0, 10);
    const r = mesiCassa.find((x) => x.mese === m) || {};
    $("cs-venduto").textContent = cassaEuro(r.venduto); $("cs-chiusure").textContent = (r.chiusure ?? "–") + " in " + (r.giorni ?? "–") + " giorni";
    $("cs-contanti").textContent = cassaEuro(r.contanti); $("cs-pos").textContent = cassaEuro(r.elettronico);
    $("cs-nota").textContent = (r.storico ? "Anno precedente al 2026: dato storico, solo per confronto. " : "") + (r.da_verificare ? r.da_verificare + " chiusure da confrontare con lo scontrino." : "");
    const copia = await listaCopia({ nome: "corrispettivi_q", lista: "corrispettivi", tabella: "corrispettivi_elenco", colData: "data", colChiave: "id" });
    if (copia.error) { avviso("Lettura non riuscita: " + copia.error.message); return; }
    const tutte = copia.data.filter((x) => x.data && x.data >= m + "-01" && x.data <= fine);
    // Fatture emesse del giorno (0589): accanto al corrispettivo, con il numero in evidenza; il pulsante apre la fattura. «Già nel corrispettivo» = scontrino scritto nella causale (numero di chiusura dell'RT).
    const fe = await db.from("fatture_emesse_corrispettivo").select("*").limit(500);
    const feMap = new Map(); (fe.data || []).filter((f) => f.corrispettivo_id).forEach((f) => { if (!feMap.has(f.corrispettivo_id)) feMap.set(f.corrispettivo_id, []); feMap.get(f.corrispettivo_id).push(f); });
    const FE_ESITO = { nel_corrispettivo: ["già nel corrispettivo", "fatto"], in_piu: ["in più del corrispettivo", "giallo"], da_decidere: ["da decidere", "giallo"], da_verificare: ["scontrino non trovato", "rosso"] };
    const feBottone = (f) => { const b = el("button", { class: "btn small sec", type: "button", title: "Fattura emessa il " + data(f.data_fattura) + (f.cliente ? " a " + f.cliente : "") }, "Fattura ", el("mark", { style: "background:#ffe08a;font-weight:700;padding:0 4px;border-radius:3px" }, f.numero), " · " + euro(f.totale));
      if (f.documento_id || f.drive_id) b.addEventListener("click", () => mostraAsso(f.drive_id, el("span"), f.documento_id)); else b.disabled = true; return b; };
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
        { t: "XML", az: true, v: (c, apri) => (c.documento_id || c.drive_id) ? pulsanteGC("Vedi XML", apri) : "" },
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
        if (c.documento_id || c.drive_id) mostraXml(c.drive_id, det, false, c.documento_id);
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

