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
          if (["catturata", "rimborsata"].includes(r.stato)) riga.append(pulsanteGC("Riscontro in Prima nota", () => apriIncassoOrigine(null, r.id), "btn small sec"));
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

