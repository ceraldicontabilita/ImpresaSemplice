  // ── B&B · ordini del giorno (asporto da preparare, QR ospite) ──
  async function caricaBbOrdini() {
    avviso("");
    if (!$("bo-giorno").value) $("bo-giorno").value = oggiRoma();
    const giorno = $("bo-giorno").value;
    const ms = new Date(giorno + "T12:00:00Z").getTime();
    const da = new Date(ms - 36 * 3600000).toISOString(), a = new Date(ms + 36 * 3600000).toISOString();
    const [as, va, us] = await Promise.all([
      db.from("bb_asporto").select("codice,ora,stato,impegnato,addebitato,nota,struttura:bb_strutture(nome),righe:bb_asporto_righe(nome,quantita,consegnata,consumi:banco_consumi(esito))").eq("giorno", giorno).order("ora"),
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
      c.append(el("span", { class: "m", style: "grid-column:1/-1" }, lista(o.righe).map((r) => (r.consegnata !== null && r.consegnata !== undefined ? r.consegnata + "/" : "") + r.quantita + "× " + r.nome + ([].concat(r.consumi || []).some((x) => x.esito === "da_collegare") ? " · scorta da associare" : "")).join(", ") + (o.nota ? " · " + o.nota : "")));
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
  $("bo-oggi").addEventListener("click", () => { $("bo-giorno").value = oggiRoma(); caricaBbOrdini(); });

