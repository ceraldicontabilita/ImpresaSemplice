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

