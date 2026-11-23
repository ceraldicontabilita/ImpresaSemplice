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

