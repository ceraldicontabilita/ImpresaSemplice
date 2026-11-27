  // ── Atti amministrativi (sola lettura) ──
  async function caricaAtti() {
    const box = $("at-box"); box.textContent = "Carico…";
    const r = await db.from("avvisi").select("tipo,per,testo,scadenza,stato,chiuso_il").order("scadenza", { ascending: true, nullsFirst: false }).limit(300);
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessun atto.")); return; }
    box.append(tabellaGC([
      { t: "Atto", forte: true, v: (x) => (x.tipo || "atto") + (x.per ? " · " + x.per : "") },
      { t: "Descrizione", v: (x) => x.testo || "" },
      { t: "Scadenza", v: (x) => x.scadenza ? data(x.scadenza) : "senza scadenza" },
      { t: "Stato", v: (x) => x.chiuso_il ? etichettaGC("chiuso", "fatto") : etichettaGC(x.stato || "aperto", x.scadenza && x.scadenza < new Date().toISOString().slice(0, 10) ? "rosso" : "giallo") },
    ], righe));
  }

