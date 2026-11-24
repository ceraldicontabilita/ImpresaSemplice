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
  let raTutte = [];
  async function caricaRigheAcquisti() {
    const box = $("ra-box"); box.textContent = "Carico…";
    const r = await db.from("fatture_righe").select("fattura_id,numero_linea,descrizione,quantita,unita_misura,prezzo_unitario,prezzo_totale,aliquota_iva").order("id", { ascending: false }).limit(500);
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    raTutte = r.data || [];
    if (!$("ra-cerca").dataset.legato) { $("ra-cerca").dataset.legato = "1"; $("ra-cerca").oninput = disegnaRigheAcquisti; }
    disegnaRigheAcquisti();
  }
  function disegnaRigheAcquisti() {
    const box = $("ra-box"); box.textContent = "";
    const q = $("ra-cerca").value.trim().toLowerCase();
    const sel = raTutte.filter((x) => !q || String(x.descrizione || "").toLowerCase().includes(q));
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

