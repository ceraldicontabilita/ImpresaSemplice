  // ── Mittenti email attendibili (20/11/2026): sola lettura della tabella mittenti_attendibili ──
  async function caricaMittenti() {
    avviso(""); const r = await db.from("mittenti_attendibili").select("*").order("attivo", { ascending: false }).order("tipo").limit(300);
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const righe = r.data || [], c = $("mt-corpo"); c.replaceChildren();
    const incompleti = righe.filter((x) => x.attivo && /@$/.test(x.email));
    c.append(cifreGC([["Mittenti", String(righe.length)], ["Attivi", String(righe.filter((x) => x.attivo).length)], ["Non attivi", String(righe.filter((x) => !x.attivo).length)], ["Indirizzi da completare", String(incompleti.length)]]));
    if (!righe.length) { c.append(el("p", { class: "muted" }, "Nessun mittente.")); return; }
    c.append(tabellaGC([
      { t: "Indirizzo", forte: true, v: (x) => x.email }, { t: "Che cosa è", v: (x) => x.descrizione || "" }, { t: "Tipo", v: (x) => x.tipo || "" },
      { t: "Canale", v: (x) => x.canale || "" }, { t: "Va a finire in", v: (x) => x.destinazione || "" },
      { t: "Stato", v: (x) => (!x.attivo ? etichettaGC("non attivo", "giallo") : /@$/.test(x.email) ? etichettaGC("indirizzo da completare", "rosso") : etichettaGC("attivo", "fatto")) },
    ], righe, { classe: (x) => (!x.attivo ? "giallo" : /@$/.test(x.email) ? "rosso" : "") }));
  }

