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

