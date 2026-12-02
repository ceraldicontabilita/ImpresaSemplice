  // ── Vendite al banco: mandati − venduti = scarto ──
  let bvRicette = [], bvLotti = [], bvRichiesta = 0, bvComando = null, bvDisponibilitaData = null;
  async function caricaBancoV() {
    avviso(""); if (!$("bv-data").value) $("bv-data").value = oggiRoma();
    const r = await db.from("ricette").select("id,nome,semilavorato,nascosta").order("nome").limit(800); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    bvRicette = (r.data || []).filter((x) => !x.semilavorato && !x.nascosta);
    await disegnaBancoV();
  }
  async function disegnaBancoV() {
    bvDisponibilitaData = null;
    const richiesta = ++bvRichiesta, d = $("bv-data").value, l = $("bv-lista"), invio = $("bv-invio"), bottone = $("bv-apri-invio");
    l.replaceChildren();
    invio.hidden = true;
    bottone.disabled = true;
    if (!d) return;
    l.append(el("p", { class: "registro-nota", role: "status" }, "Caricamento delle disponibilità…"));
    const [r, inv, gi, al, co] = await Promise.all([
      db.from("banco_giornata_elenco").select("*").eq("data", d).order("ricetta"),
      db.from("banco_invii").select("*").eq("data", d).is("annullato_il", null).order("id"),
      db.from("banco_lotti_disponibili").select("*").lte("data_produzione",d).gt("disponibile",0).order("data_produzione").order("produzione_id"),
      db.from("banco_invio_lotti").select("invio_id,quantita,invio:banco_invii!inner(data),produzione:produzioni(lotto_codice,scadenza,scadenza_stato)").eq("invio.data",d),
      db.from("banco_vendite_registrate").select("ricetta_id,unita,consegnati").eq("data",d)
    ]);
    if (richiesta !== bvRichiesta || d !== $("bv-data").value) return;
    l.replaceChildren();
    const errore = r.error || inv.error || gi.error || al.error || co.error;
    if (errore) { bvLotti = []; l.append(el("p", { class: "msg", role: "status" }, "Giornata e disponibilità non leggibili. " + errore.message)); return; }
    bvDisponibilitaData=d;
    bvLotti=(gi.data || []).filter(x=>!x.scadenza || x.scadenza>=d);
    const idDisponibili = new Set(bvLotti.filter((x) => ["pz", "kg"].includes(x.unita)).map((x) => x.ricetta_id));
    const prodottiDisponibili = bvRicette.filter((x) => idDisponibili.has(x.id));
    $("bv-ricette").replaceChildren(...prodottiDisponibili.map((x) => el("option", { value: x.nome })));
    bottone.disabled = !prodottiDisponibili.length;
    invio.hidden = bottone.disabled || !invio.open;
    const riserve=el("details",{},el("summary",{},"Disponibilità in riserve e lotti finiti"));
    riserve.append(el("p",{class:"muted"},"Il passaggio usa i lotti più vecchi della stessa ricetta e unità. Gli ingredienti sono già stati scaricati in produzione. Le quantità non vengono convertite."));
    if (!bvLotti.length) riserve.append(el("p",{class:"muted"},"Nessun lotto disponibile alla data scelta. Registra prima la produzione effettiva in riserve."));
    else riserve.append(tabellaGC([
      {t:"Prodotto",v:x=>(bvRicette.find(r=>r.id===x.ricetta_id)||{}).nome||"Ricetta"},
      {t:"Lotto",v:x=>x.lotto_codice},{t:"Disponibile",v:x=>prNum(x.disponibile)+" "+x.unita},
      {t:"Scadenza",v:x=>x.scadenza || "Da definire: verifica prima del passaggio"}
    ],bvLotti));
    l.append(riserve);
    if (!(r.data || []).length) l.append(el("p", { class: "registro-nota" }, "Nessun prodotto mandato al banco in questa data. Le produzioni con destinazione Banco appaiono qui dopo il salvataggio."));
    if (!prodottiDisponibili.length) l.append(el("p", { class: "msg" }, "Nessun prodotto trasferibile dalle riserve in questa data."));
    const consegne = new Map((co.data || []).map((x) => [x.ricetta_id + "/" + x.unita, Number(x.consegnati)]));
    (r.data || []).forEach((x) => {
      const consegnati = consegne.get(x.ricetta_id + "/" + x.unita) || 0;
      const c = el("div", { class: "inv" + (x.chiuso ? "" : " giallo") }); c.append(el("span", { class: "f" }, x.ricetta), el("span", { class: "a" }, prNum(x.mandati) + " " + x.unita + " mandati"));
      if (x.chiuso) c.append(el("span", { class: "m", style: "grid-column:1/-1" }, "Venduti " + prNum(x.venduti) + " · scarto " + prNum(x.scarto) + " " + x.unita + (x.mandati > 0 ? " (" + Math.round((x.scarto / x.mandati) * 100) + "%)" : "") + (x.nota ? " · " + x.nota : "")));
      if (consegnati > 0) c.append(el("span", { class: "m", style: "grid-column:1/-1" }, prNum(consegnati) + " " + x.unita + " già consegnati tramite Menu e B&B"));
      const q = el("input", { type: "text", inputmode: "decimal", value: x.chiuso ? prNum(x.venduti) : consegnati > 0 ? prNum(consegnati) : "", placeholder: "Venduti", "aria-label": "Venduti", style: "width:100px;min-height:40px" });
      const reg = async (n) => { const { data: j, error } = await db.rpc("banco_chiusura_registra", { p_data: d, p_ricetta: x.ricetta_id, p_unita: x.unita, p_venduti: n, p_nota: null }); if (error) { avviso(error.message); return; } avviso("Registrato: venduti " + prNum(j.venduti) + ", scarto " + prNum(j.scarto) + " " + x.unita + ".", true); await disegnaBancoV(); };
      const b = el("button", { type: "button", class: "small" }, x.chiuso ? "Correggi" : "Registra venduti"); b.addEventListener("click", () => { const n = Number(q.value.replace(",", ".")); if (q.value.trim() === "" || !(n >= 0)) { avviso("Scrivi quanti ne hai venduti."); return; } reg(n); });
      const t = el("button", { type: "button", class: "small sec" }, "Tutti venduti"); t.addEventListener("click", () => reg(Number(x.mandati)));
      c.append(el("div", { class: "row", style: "grid-column:1/-1;justify-content:flex-start;align-items:center" }, q, el("span", { class: "m" }, x.unita), b, t)); l.append(c);
    });
    (inv.data || []).forEach((x) => { const nm = (bvRicette.find((y) => y.id === x.ricetta_id) || { nome: "prodotto" }).nome; const c = el("div", { class: "m" }, "Passaggio manuale: " + nm + " · " + prNum(x.quantita) + " " + x.unita + " (" + x.origine + ") "); const a = el("button", { type: "button", class: "small sec" }, "Annulla"); a.addEventListener("click", async () => { const m = window.prompt("Perché annulli il passaggio?"); if (!m || !m.trim()) return; const { error } = await db.rpc("banco_invio_annulla", { p_id: x.id, p_motivo: m }); if (error) { avviso(error.message); return; } await disegnaBancoV(); }); const legami=(al.data||[]).filter(y=>String(y.invio_id)===String(x.id));
      if (legami.length) c.append(el("span",{}," Lotti: "+legami.map(y=>(y.produzione?.lotto_codice || "—")+" · "+prNum(y.quantita)+" "+x.unita).join("; ")+" "));
      else c.append(el("span",{}," Lotto non associato (storico) "));
      c.append(a); l.append(c); });
  }
  $("bv-apri-invio").addEventListener("click", () => {
    const invio = $("bv-invio");
    invio.hidden = false;
    invio.open = true;
    $("bv-cerca").focus();
  });
  $("bv-data").addEventListener("change", disegnaBancoV);
  $("bv-oggi").addEventListener("click", () => { $("bv-data").value = oggiRoma(); disegnaBancoV(); });
  $("bv-ieri").addEventListener("click", () => { const d = new Date(oggiRoma() + "T12:00:00"); d.setDate(d.getDate() - 1); $("bv-data").value = d.toISOString().slice(0, 10); disegnaBancoV(); });
  $("bv-manda").addEventListener("click", async () => {
    const x = bvRicette.find((y) => y.nome.toLowerCase() === $("bv-cerca").value.trim().toLowerCase()); const n = Number($("bv-q").value.replace(",", "."));
    if (!x) { avviso("Scegli il prodotto dall'elenco."); return; } if (!Number.isFinite(n) || !(n > 0)) { avviso("Scrivi la quantità."); return; }
    const payload={p_ricetta:x.id,p_quantita:n,p_unita:$("bv-u").value,p_data:$("bv-data").value,p_origine:"riserve"};
    if(bvDisponibilitaData!==payload.p_data) {avviso("Attendi il caricamento dei lotti oppure ricarica la giornata.");return;}
    const impronta=JSON.stringify(payload);
    if (!bvComando || bvComando.impronta!==impronta) bvComando={impronta,chiave:crypto.randomUUID()};
    const candidati=bvLotti.filter(y=>y.ricetta_id===x.id && y.unita===payload.p_unita);
    if (!candidati.length) { avviso("Nessun lotto disponibile per il prodotto e l’unità scelti."); return; }
    if (candidati.some(y=>!y.scadenza) && !confirm("Alcuni lotti hanno scadenza da definire. Hai verificato che il prodotto possa essere trasferito al banco?")) return;
    const bottone=$("bv-manda"); if(bottone.disabled) return; bottone.disabled=true;
    try {
      const {data:esito,error}=await db.rpc("banco_invia",{...payload,p_chiave:bvComando.chiave});
      if(error) {avviso(error.message);return;}
      bvComando=null; $("bv-cerca").value="";$("bv-q").value="";
      avviso(esito?.esito==="gia_annullato" ? "Questo passaggio era già stato annullato: nessun nuovo trasferimento." : "Passaggio registrato con i lotti finiti. Nessun secondo scarico degli ingredienti.",true);
      await disegnaBancoV();
    } catch(e) {avviso("Esito non ricevuto: riprova con gli stessi dati. "+e.message);}
    finally {bottone.disabled=false;}
  });

