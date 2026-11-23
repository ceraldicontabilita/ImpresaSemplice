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
        const lav = (x.lavori || []).map((l) => { const nome = String(l).replace(/\s*\(spento\)\s*$/, ""), on = stato.get(x.chiave) ? stato.get(x.chiave).get(nome) : undefined; return etichettaGC(nome + (on === true ? " · attivo" : on === false ? " · spento" : ""), on === true ? "fatto" : on === false ? "giallo" : "info"); });
        [campo("Arriva da", x.arriva_da), campo("Cartella su Drive", x.cartella_drive), campo("Come si legge", x.si_legge_da)].forEach((n) => n && det.append(n));
        if (lav.length) det.append(el("p", { style: "margin:.25rem 0;display:flex;gap:4px;flex-wrap:wrap;align-items:center" }, el("b", {}, "Lavori: "), ...lav));
        [campo("Tabelle", x.tabelle), campo("Viste", x.viste), campo("Pagine", x.pagine), campo("Come si associa", x.associazione)].forEach((n) => n && det.append(n));
        box.append(det);
      });
    });
  }
