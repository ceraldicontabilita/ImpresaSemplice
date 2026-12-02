  // ── Lotti · Magazzino (FIFO) ──
  let mgArt = [], mgSaldi = [], mgTab = "giacenze", mgFiltro = "tutti", mgCarrello = [];
  const giorniDa = (d) => Math.floor((Date.now() - new Date(d + "T12:00:00").getTime()) / 86400000);
  let mgNumeroLettura = 0;
  async function caricaMagazzino({ mantieniConta = false } = {}) {
    const lettura = ++mgNumeroLettura;
    avviso("");
    const [ar, ca, mo, saldi] = await Promise.all([
      tutteLePagine(() => db.from("magazzino_articoli").select("*").order("descrizione").order("soggetto_id").order("chiave").order("unita").order("nome_nostro_id")),
      db.from("ordini_carrello").select("*").is("ordine_id", null).is("rimossa_il", null).order("id"),
      db.from("magazzino_movimenti").select("id,creato_il,tipo,quantita,unita,origine,operatore,riga:fatture_righe(descrizione)").order("creato_il", { ascending: false }).limit(60),
      tutteLePagine(() => db.from("magazzino_saldi_canonici").select("*").order("nome_nostro").order("nome_nostro_id").order("unita_saldo").order("formato")),
    ]);
    if (lettura !== mgNumeroLettura) return;
    const errore = ar.error || ca.error || mo.error || saldi.error; if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    mgArt = ar.data || []; mgSaldi = saldi.data || []; mgCarrello = ca.data || [];
    $("mg-n").textContent = new Set(mgSaldi.map(x => x.nome_nostro_id)).size; $("mg-car").textContent = mgCarrello.length; $("mg-sc").textContent = mgArt.filter((x) => giorniDa(x.prima_data) > 30).length; $("mg-da").textContent = mgArt.filter((x) => !x.nome_nostro_id).length;
    if (mgTab === "giacenze" || mgTab === "forniture") {
      if (mantieniConta) aggiornaSaldiTabellaMagazzino();
      else disegnaMagazzino();
    }
    disegnaMgCarrello();
    const m = $("lista-mg-mov"); m.replaceChildren();
    (mo.data || []).forEach((x) => { const r = el("div", { class: "inv" + (x.tipo === "storno" ? " giallo" : "") }); r.append(el("span", { class: "f" }, (x.riga && x.riga.descrizione) || "–"), el("span", { class: "a" }, (x.tipo === "storno" ? "+" : "−") + Number(x.quantita) + " " + (x.unita || "")));
      r.append(el("span", { class: "m", style: "grid-column:1/-1" }, new Date(x.creato_il).toLocaleString("it-IT") + " · " + x.origine + " · " + (x.operatore || ""))); m.append(r); });
    if (!(mo.data || []).length) m.append(el("p", { class: "muted" }, "Nessun movimento ancora."));
  }
  function mostraTabMg(t) {
    mgTab = t; $("mg-tab").querySelectorAll("button").forEach((b) => b.classList.toggle("on", b.dataset.t === t));
    $("mg-giacenze").hidden = t !== "giacenze" && t !== "forniture"; $("mg-carrello").hidden = t !== "carrello"; $("mg-movimenti").hidden = t !== "movimenti";
    $("mg-conta").hidden = t !== "conta";
    if (t !== "conta" && mgContaDaAggiornare) aggiornaMagazzinoDopoConta();
    else if (t === "giacenze" || t === "forniture") disegnaMagazzino();
    if (t === "conta") caricaNomiContaMagazzino();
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
      const celleConta = [];
      l.append(tabellaGC([
        {t:"Nome canonico",forte:true,v:({saldo}) => saldo.nome_nostro},
        {t:"Giacenza totale",n:true,v:({saldo}) => saldoInTabellaMagazzino(saldo,true)},
        {t:"Giacenza reale",v:({saldo}) => cellaContaMagazzino(saldo,celleConta)},
        {t:"Fornitori",n:true,v:({saldo}) => String(saldo.fornitori)},
        {t:"Lotti",n:true,v:({saldo}) => String(saldo.lotti)},
        {t:"Azioni",az:true,v:({saldo},apri) => el("div", {class:"row"},
          pulsanteGC("Vedi forniture",apri,"small sec"),
          pulsanteGC("Invia alla lavagna",() => apriLavagnaDaMagazzino(saldo),"small sec"))}
      ],conFonti.slice(0,80),{dettaglio:({fonti},det) => {
        det.replaceChildren();
        if (fonti.length) tabellaFornitureMagazzino(fonti,det);
        else det.append(el("p",{class:"muted"},"Ricarica il magazzino per aggiornare le forniture."));
      }}));
      caricaContaInTabella(celleConta);
      if (conFonti.length>80) l.append(el("p",{class:"muted"},"Mostrati 80 saldi su " + conFonti.length + ". Restringi la ricerca."));
      return;
    }
    const vis = mgArt.filter(corrisponde);
    if (!vis.length) { l.append(el("p", { class: "muted" }, mgArt.length ? "Nessun articolo con questa scelta." : "Il magazzino è vuoto: nasce dalle fatture di fornitori «merce» dal 1° settembre 2026.")); return; }
    tabellaFornitureMagazzino(vis,l);
  }
  function tabellaFornitureMagazzino(vis,l) {
    const celleConta = [];
    l.append(tabellaGC([
      { t: "Prodotto", forte: true, v: (x) => { const t = el("span", {}, x.descrizione), vecchio = giorniDa(x.prima_data);
        if (vecchio > 30) t.append(el("span", { class: "tag giallo", title: "Il lotto più vecchio ha oltre 30 giorni" }, "lotto di " + vecchio + " giorni"));
        if (Number(x.in_carrello) > 0) t.append(etichettaGC("nel carrello: " + prNum(x.in_carrello), "info"));
        if (!x.nome_nostro) t.append(etichettaGC("senza nome nostro", "neutro"));
        return t; } },
      { t: "Fornitore", v: (x) => x.fornitore },
      { t: "Lotti", v: (x) => x.lotti + (x.lotti === 1 ? " lotto" : " lotti") + " dal " + data(x.prima_data) + " al " + data(x.ultima_data) },
      { t: "Ultimo prezzo", n: true, v: (x) => x.ultimo_prezzo ? euro(x.ultimo_prezzo) + (x.unita ? " / " + x.unita : "") : "" },
      { t: "Giacenza", n: true, v: (x) => saldoInTabellaMagazzino(x,false) },
      { t: "Giacenza reale", v: (x) => cellaContaMagazzino(x,celleConta) },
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
    caricaContaInTabella(celleConta);
    if (vis.length > 80) l.append(el("p", { class: "muted" }, "Mostrati 80 su " + vis.length + ": restringi la ricerca."));
  }
  $("mg-cerca").addEventListener("input", () => { clearTimeout(mgTimer); mgTimer = setTimeout(disegnaMagazzino, 250); });
  let mgTimer = null;

  function chiaveSaldoMagazzino(x, canonico) {
    return JSON.stringify(canonico
      ? ["prodotto",x.nome_nostro_id,x.unita_saldo,x.formato]
      : ["fornitura",x.soggetto_id,x.chiave,x.unita,x.nome_nostro_id]);
  }

  function saldoInTabellaMagazzino(x, canonico) {
    const suffisso = " " + ((canonico ? x.unita_saldo : x.unita) || "") +
      (canonico && x.formato ? " · formato da verificare" : "");
    return el("b",{"data-mg-saldo":chiaveSaldoMagazzino(x,canonico),"data-mg-unita":suffisso},prNum(x.giacenza)+suffisso);
  }

  function aggiornaSaldiTabellaMagazzino() {
    const saldi = new Map([
      ...mgSaldi.map(x => [chiaveSaldoMagazzino(x,true),x.giacenza]),
      ...mgArt.map(x => [chiaveSaldoMagazzino(x,false),x.giacenza]),
    ]);
    $("lista-mg").querySelectorAll("[data-mg-saldo]").forEach(campo => {
      campo.textContent = prNum(saldi.get(campo.dataset.mgSaldo) ?? 0) + campo.dataset.mgUnita;
    });
  }

  function cellaContaMagazzino(x, celle) {
    const box = el("div",{class:"mg-conta-in-linea"},el("small",{class:"muted"},"Caricamento…"));
    celle.push({box,righe:lista(x.righe).map(String)});
    return box;
  }

  async function caricaContaInTabella(celle) {
    const ids = [...new Set(celle.flatMap(c => c.righe))];
    const richieste = [];
    for (let i=0; i<ids.length; i+=150) {
      richieste.push(db.from("magazzino_lotti")
        .select("riga_id,descrizione,fornitore,numero,data_fattura,lotto_fornitore,unita,giacenza")
        .in("riga_id",ids.slice(i,i+150)));
    }
    try {
      const risultati = await Promise.all(richieste);
      if (risultati.some(r => r.error)) throw new Error("Lettura non riuscita");
      const lotti = new Map(risultati.flatMap(r => (r.data || []).map(x => [String(x.riga_id),x])));
      for (const {box,righe} of celle) {
        if (!box.isConnected) continue;
        const disponibili = righe.map(id => lotti.get(id)).filter(Boolean);
        box.replaceChildren(...disponibili.map(x => disegnaContaLotto({...x},true).card));
        if (!disponibili.length) box.textContent = "Nessun lotto disponibile";
      }
    } catch {
      for (const cella of celle) if (cella.box.isConnected) {
        cella.box.replaceChildren(pulsanteGC("Riprova",() => caricaContaInTabella([cella]),"small sec"));
      }
    }
  }

  let mgAttesaSaldi;
  function ricaricaSaldiDopoContaInline() {
    clearTimeout(mgAttesaSaldi);
    mgAttesaSaldi = setTimeout(() => {
      mgContaDaAggiornare = false;
      caricaMagazzino({mantieniConta:true});
    },300);
  }

  // Le categorie sono per orientarsi nella conta. Le associazioni di fattura restano nel dizionario.
  const mgCategorieConta = [
    ["Pane, colazione e salati", /^(?:baby calise|caruso|ciambell|coda d.aragosta|cornett|croissant|crostin|gran cornett|pizz|sfogliatell|sof(i|ì)a|sandwich|saltimbocc|pan[ei]|panuozz|palatell|piadin|mini piadin|rosett|tappi|tartellet|cannol|buccia cannolo)\b|^(?:ciambell|cornett|croissant|sfogliatell|tartellet|panuozz)\w+/],
    ["Pasticceria e gelateria", /\b(?:cacao|cioccolat\w*|nutella|crem\w*|candit\w*|arom\w*|essenz\w*|vanigli\w*|glasse?|fondant|gelatin\w*|topping|variegat\w*|marzapan\w*|sciropp\w*|gelat[oi]|sorbett\w*|farcitur\w*|decorazion\w*|colorant\w*|pannacrema|semicandit\w*|glucosio|destrosio|miele|dolcificant\w*|confettur\w*|deliziosa|biscott\w*|savoiard\w*|lievit\w*|migliorator\w*)\b|^basi? .*pasticceria/],
    ["Pesce", /\b(?:tonno|pesce|acciugh\w*|salmone|baccala|alici)\b/],
    ["Carne e salumi", /\b(?:carne|suino|bovino|pollo|tacchino|salum\w*|salame|bacon|bresaola|capicollo|cicciol\w*|guanciale|pancetta|mortadella|prosciutto|salsiccia|soppressata|speck|wurstel|wurst|porchetta|macinat\w*|cervellatina)\b/],
    ["Uova e latticini", /\b(?:uov\w*|album\w*|tuorl\w*|panna|latt[ei]|burro|yogurt|budino|ricott\w*|mascarpone|formagg\w*|gorgonzola|mozzarell\w*|pecorin\w*|parm[ei]g\w*|emmental\w*|caciotta|feta|fontina|fiordilatte|fior di latte|grana|granapadano|scamorza|provol\w*|philadelphia|cream cheese|sottilette)\b/],
    ["Frutta, verdura e legumi", /\b(?:frutt\w*|aglio|cipoll\w*|pomodor\w*|aranc\w*|limon\w*|fragol\w*|amarena|amarene|visciol\w*|albicocc\w*|ananas|anguria|avocado|banan\w*|carciof\w*|carot\w*|cavol\w*|ceci|cetriol\w*|ciliegi\w*|fagiol\w*|friariell\w*|funghi|insalat\w*|kiwi|lime|mandarin\w*|mango|mel\w*|mirtill\w*|patat\w*|peperon\w*|pere|pesc\w*|pisell\w*|pompelm\w*|prugn\w*|radicchio|rucola|scarol\w*|sedano|spinaci|uva|uvett\w*|zucc\w*|brocco\w*|scalogno)\b/],
    ["Farine, pasta e cereali", /\b(?:farin\w*|pasta|riso|semola|amido|fecola|grano|mais|orzo|gnocchi|bucatini|fettuccine|mezzani|penne|rigatoni|spaghetti|ziti|pangrattato)\b/],
    ["Condimenti e dispensa", /\b(?:zuccher\w*|olio|aceto|sale|pepe|peperoncino|arachi\w*|mandorl\w*|nocciol\w*|pistacch\w*|pinol\w*|sesamo|semi|capperi|condiment\w*|sals[ae]|olive|dad[oi]|ketchup|maionese|pesto|basilico|cannella|cumino|origano|prezzemolo|rosmarino|salvia|zafferano|zenzero|strutto|sugna|margarina|bicarbonato)\b/],
    ["Bevande e caffè", /\b(?:acqua|caffe|bevande?|vino|birra|succo|tisan\w*|te|rum|strega)\b/],
    ["Materiali e monouso", /\b(?:monouso|bocchett\w*|sacchett\w*|carta da forno|sac a poche)\b/],
  ];

  function mgCategoriaProdotto(nome) {
    const chiave = norm2(nome);
    if (/^(?:latte di mandorla|bevanda|succo|orzo solubile)\b/.test(chiave)) return "Bevande e caffè";
    return mgCategorieConta.find(([,regola]) => regola.test(chiave))?.[0] || "Altri prodotti";
  }

  let mgNomiConta = null, mgLetturaConta = null, mgSelezioneConta = null, mgContaDaAggiornare = false;
  const mgTentativiConta = new Map();
  const mgNumConta = new Intl.NumberFormat("it-IT", { maximumFractionDigits: 5 });
  const mgOrdinaConta = new Intl.Collator("it", { sensitivity:"base", numeric:true });

  async function aggiornaMagazzinoDopoConta() {
    clearTimeout(mgAttesaSaldi);
    mgContaDaAggiornare = false;
    await caricaMagazzino();
  }

  async function caricaNomiContaMagazzino() {
    if (mgNomiConta === null) {
      if (mgLetturaConta) return;
      $("mg-conta-totale").textContent = "Caricamento prodotti…";
      mgLetturaConta = Promise.all([
        tutteLePagine(() => db.from("nomi_nostri").select("id,nome").order("nome").order("id")),
        tutteLePagine(() => db.from("magazzino_lotti").select("riga_id,descrizione,fornitore,unita")
          .is("nome_nostro_id",null).order("riga_id")),
      ]);
      try {
        const [canonici, senzaNome] = await mgLetturaConta;
        const errore = canonici.error || senzaNome.error;
        if (errore) throw errore;
        const forniture = new Map();
        for (const l of senzaNome.data || []) {
          const chiave = JSON.stringify([l.descrizione,l.fornitore,l.unita]);
          if (!forniture.has(chiave)) forniture.set(chiave,{nome:l.descrizione,fornitore:l.fornitore,righe:[],categoria:"Da associare"});
          forniture.get(chiave).righe.push(l.riga_id);
        }
        mgNomiConta = [...(canonici.data || []).map(p => ({...p,categoria:mgCategoriaProdotto(p.nome)})), ...forniture.values()];
        mgNomiConta.sort((a,b) => mgOrdinaConta.compare(a.nome,b.nome));
        const opzioni = [...new Set(mgNomiConta.map(p=>p.categoria))].sort(mgOrdinaConta.compare);
        for (const c of opzioni) $("mg-conta-categoria").append(el("option",{value:c},c));
      } catch (e) {
        $("mg-conta-totale").textContent = "Prodotti non disponibili: " + e.message;
        return;
      } finally { mgLetturaConta = null; }
    }
    disegnaRicercaContaMagazzino();
  }

  function disegnaRicercaContaMagazzino() {
    if (!mgNomiConta) return;
    const cerca = norm2(ricercaPulita($("mg-conta-cerca")));
    const categoria = $("mg-conta-categoria").value;
    const perCategoria = $("mg-conta-ordine").value === "categoria";
    const prodotti = mgNomiConta.filter(p => (!categoria || p.categoria===categoria) &&
      norm2(p.nome + " " + (p.fornitore || "")).includes(cerca));
    if (perCategoria) prodotti.sort((a,b) => mgOrdinaConta.compare(a.categoria,b.categoria) || mgOrdinaConta.compare(a.nome,b.nome));
    const box = $("mg-conta-risultati");
    $("mg-conta-totale").textContent = prodotti.length ? prodotti.length + (prodotti.length===1?" prodotto":" prodotti") : "Nessun prodotto trovato.";
    const frammento = document.createDocumentFragment();
    let gruppo;
    for (const p of prodotti) {
      if (perCategoria && gruppo!==p.categoria) {
        gruppo=p.categoria;
        frammento.append(el("h3",{class:"mg-conta-gruppo"},gruppo));
      }
      const attivo = mgSelezioneConta && (p.id ? p.id===mgSelezioneConta.id : p.righe[0]===mgSelezioneConta.righe?.[0]);
      const b = el("button",{type:"button",class:"mg-conta-prodotto", "aria-pressed":String(Boolean(attivo))},
        el("b",{},p.nome), el("small",{},p.fornitore || p.categoria));
      b.addEventListener("click",() => apriContaMagazzino(p,b));
      frammento.append(b);
    }
    box.replaceChildren(frammento);
  }

  for (const id of ["mg-conta-cerca","mg-conta-categoria","mg-conta-ordine"]) {
    $(id).addEventListener(id==="mg-conta-cerca" ? "input" : "change",disegnaRicercaContaMagazzino);
  }

  function apriContaMagazzino(prodotto, bottone) {
    mgSelezioneConta = prodotto;
    if (mgTab !== "conta") mostraTabMg("conta");
    else if (bottone) {
      $("mg-conta-risultati").querySelector('[aria-pressed="true"]')?.setAttribute("aria-pressed","false");
      bottone.setAttribute("aria-pressed","true");
    }
    caricaLottiContaMagazzino(prodotto);
    const lotti = $("mg-conta-lotti");
    lotti.focus({preventScroll:true});
    if (window.matchMedia("(max-width: 760px)").matches) lotti.scrollIntoView({block:"start"});
  }

  async function caricaLottiContaMagazzino(prodotto) {
    const box = $("mg-conta-lotti");
    const titolo = el("h3",{},prodotto.nome);
    box.replaceChildren(titolo,el("p",{class:"muted"},"Caricamento dei lotti…"));
    const lotti = await tutteLePagine(() => {
      const q = db.from("magazzino_lotti")
        .select("riga_id,descrizione,fornitore,numero,data_fattura,lotto_fornitore,unita,giacenza")
        .order("data_fattura",{ascending:false}).order("riga_id",{ascending:false});
      return prodotto.id ? q.eq("nome_nostro_id",prodotto.id) : q.in("riga_id",prodotto.righe);
    });
    if (mgSelezioneConta!==prodotto) return;
    box.replaceChildren(titolo);
    if (lotti.error) { box.append(el("p",{role:"alert"},lotti.error.message)); return; }
    const righe = lotti.data || [];
    if (!righe.length) {
      box.append(el("p",{class:"muted"},"Per questo prodotto non risultano lotti da contare."));
      return;
    }
    const liste = righe.map(x=>disegnaContaLotto(x));
    box.append(...liste.map(l=>l.card));
    if (document.activeElement===box) liste.find(l=>l.qta)?.qta.focus({preventScroll:true});
    caricaUltimeConte(liste);
  }

  async function caricaUltimeConte(liste) {
    const perRiga = new Map(liste.filter(l=>l.ultima).map(l=>[String(l.riga),l.ultima]));
    if (!perRiga.size) return;
    const r = await db.from("magazzino_conteggi").select("riga_id,contata,unita,contato_il")
      .in("riga_id",[...perRiga.keys()]).order("contato_il",{ascending:false}).limit(Math.max(100,perRiga.size*5));
    if (r.error) return;
    for (const c of r.data || []) {
      const campo = perRiga.get(String(c.riga_id));
      if (!campo) continue;
      perRiga.delete(String(c.riga_id));
      if (campo.isConnected && !campo.textContent) {
        campo.textContent="Ultima conta: "+mgNumConta.format(Number(c.contata))+" "+c.unita+
          " · "+new Date(c.contato_il).toLocaleString("it-IT");
      }
    }
  }

  function disegnaContaLotto(x, inLinea = false) {
    const saldo = el(inLinea ? "small" : "p",{class:"mg-conta-saldo"});
    const aggiornaSaldo = () => { saldo.textContent="Giacenza: "+mgNumConta.format(Number(x.giacenza))+" "+(x.unita || ""); };
    aggiornaSaldo();
    const fattura = "Fattura "+x.numero+" del "+data(x.data_fattura);
    const card = inLinea
      ? el("div",{class:"mg-conta-inline-lotto"},el("small",{class:"muted",title:x.fornitore+" · "+fattura},x.lotto_fornitore || fattura),saldo)
      : el("section",{class:"card mg-conta-lotto"},
        el("b",{},x.lotto_fornitore || "Fattura "+x.numero),
        el("p",{class:"muted"},x.descrizione+" · "+x.fornitore+" · "+fattura),saldo);
    if (!x.unita) {
      card.append(el("p",{class:"muted"},"Unità da verificare"));
      return {card,riga:x.riga_id};
    }
    const form = el("form",{class:"mg-conta-form"});
    const qta = el("input",{type:"text",inputmode:"decimal",required:true,autocomplete:"off", "data-mg-quantita":"", placeholder:"Quantità"});
    const nota = el("input",{type:"text",maxlength:"200",autocomplete:"off"});
    const b = el("button",{type:"submit",class:"btn"},"Conferma quantità contata");
    const zero = pulsanteGC("Scrivi 0",()=>{ qta.value="0"; qta.focus(); },"small sec");
    const esito = el("p",{role:"status",class:"lavoro-intero"});
    const ultima = el("small",{class:"muted"});
    const note = el("details",{},el("summary",{},"Aggiungi nota"),el("label",{},"Nota facoltativa",nota));
    if (inLinea) {
      qta.setAttribute("aria-label","Giacenza reale "+x.descrizione+" · "+(x.lotto_fornitore || fattura)+" ("+x.unita+")");
      qta.placeholder = x.unita;
      b.textContent = "Salva";
      b.className = "btn small sec";
      form.append(el("div",{class:"mg-conta-inline-comandi"},qta,b),esito);
      card.append(form);
    } else {
      form.append(el("div",{class:"row mg-conta-comandi"},el("label",{},"Quantità contata ("+x.unita+")",qta),zero,b),note,esito);
      card.append(form,ultima);
    }
    form.addEventListener("submit",async e => {
      e.preventDefault();
      if (b.disabled) return;
      const valore = qta.value.trim().replace(",",".");
      if (!/^\d{1,11}(?:\.\d{1,5})?$/.test(valore)) {
        esito.textContent="Inserisci la quantità contata, anche zero."; qta.focus(); return;
      }
      const contata = Number(valore);
      const testo = nota.value.trim();
      const comando = JSON.stringify([x.riga_id,x.giacenza,contata,testo]);
      if (!mgTentativiConta.has(comando)) mgTentativiConta.set(comando,crypto.randomUUID());
      const chiave = mgTentativiConta.get(comando);
      const avanza = form.contains(document.activeElement);
      b.disabled=qta.disabled=nota.disabled=zero.disabled=true;
      esito.textContent="";
      try {
        const { data:j,error } = await db.rpc("magazzino_conta_fisica",{
          p_riga:x.riga_id,p_attesa:x.giacenza,p_contata:contata,p_nota:testo,p_chiave:chiave
        });
        if (error) { esito.textContent=error.message; return; }
        if (j.esito==="giacenza_cambiata") {
          mgTentativiConta.delete(comando);
          x.giacenza=j.giacenza; aggiornaSaldo();
          esito.textContent="La giacenza del lotto è cambiata. Controlla il saldo prima di confermare.";
          mgContaDaAggiornare=true;
          if (inLinea) ricaricaSaldiDopoContaInline();
          return;
        }
        if (j.esito!=="ok") {
          const messaggi={pezzi_interi:"Per questo lotto inserisci un numero intero di pezzi.",
            rettifica_non_rappresentabile:"La differenza supera la precisione dei movimenti. Verifica la quantità del lotto.",
            lotto_non_disponibile:"Il lotto non è più disponibile per la conta."};
          esito.textContent=messaggi[j.esito] || "Controlla la quantità e il lotto.";
          return;
        }
        mgTentativiConta.delete(comando);
        x.giacenza=j.giacenza; aggiornaSaldo();
        mgContaDaAggiornare=true;
        const differenza=Number(j.differenza);
        const qtaTesto=mgNumConta.format(Number(j.giacenza))+" "+x.unita;
        esito.textContent="Conta registrata: "+qtaTesto+
          (differenza ? " ("+(differenza>0?"+":"")+mgNumConta.format(differenza)+" "+x.unita+")" : ".");
        ultima.textContent="Ultima conta: "+qtaTesto+" · "+new Date().toLocaleString("it-IT");
        qta.value=nota.value=""; note.open=false;
        if (inLinea) ricaricaSaldiDopoContaInline();
        if (card.isConnected && avanza && document.activeElement===document.body) {
          const contenitore = $(inLinea ? "lista-mg" : "mg-conta-lotti");
          const campi=[...contenitore.querySelectorAll("[data-mg-quantita]")];
          campi.slice(campi.indexOf(qta)+1).find(c=>!c.disabled && c.getClientRects().length)?.focus();
        } else if (!inLinea && mgTab!=="conta") aggiornaMagazzinoDopoConta();
      } catch {
        esito.textContent="Collegamento interrotto. Riprova con la stessa quantità.";
      } finally { b.disabled=qta.disabled=nota.disabled=zero.disabled=false; }
    });
    return {card,qta,ultima,riga:x.riga_id};
  }
