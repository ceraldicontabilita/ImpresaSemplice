  // ── Posta in arrivo: mittenti attendibili (sola lettura) ──
  let poLegato = false;
  async function caricaPosta() {
    if (!poLegato) {
      poLegato = true;
      $("po-leggi").onclick = async () => {
        const b = $("po-leggi"), out = $("po-esito"); b.disabled = true; out.textContent = "Leggo la posta…";
        try {
          const r = await chiamaFunzione("posta-leggi", {});
          out.textContent = r.esito === "ok" ? ("Messaggi nuovi: " + r.messaggi_nuovi + " · allegati caricati: " + r.allegati_caricati + " · già letti: " + r.gia_letti + (r.errori && r.errori.length ? " · errori: " + r.errori.length : "")) : (r.messaggio || r.esito || "Non riuscito");
        } catch (err) { out.textContent = "Non riuscito: " + err.message; }
        b.disabled = false;
      };
    }
    caricaPostaStato();
    const box = $("po-box"); box.textContent = "Carico…";
    const r = await db.from("mittenti_attendibili").select("email,tipo,descrizione,canale,destinazione,attivo").eq("attivo", true).order("tipo");
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    box.append(el("p", { class: "muted", style: "margin:4px 0" }, "Mittenti attendibili: " + righe.length));
    box.append(tabellaGC([
      { t: "Mittente", v: (x) => x.descrizione || x.email, forte: true },
      { t: "Email", v: (x) => x.email },
      { t: "Va in", v: (x) => x.destinazione || "–" },
      { t: "Tipo", v: (x) => el("span", { class: "tag neutro" }, x.tipo) },
    ], righe));
  }

