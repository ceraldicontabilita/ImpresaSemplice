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
