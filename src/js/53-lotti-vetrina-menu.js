  // ── Lotti · Vetrina Menu ──
  // Vetrina Menu: solo ciò che i clienti vedono (niente basi e ingredienti, «nascosto») e solo i prodotti a cui manca un prezzo:
  // quando il prezzo è salvato la riga sparisce (richiesta del titolare, 19/11/2026), così non si scorre sempre la stessa lista.
  const manca_prezzo = (x) => x.senza_prezzo || x.manca_tavolo || x.manca_banco;
  async function caricaVetrina() {
    avviso("");
    const r = await tutteLePagine(() => db.from("menu_vetrina").select(COLONNE_VETRINA).neq("visibilita", "nascosto").order("categoria", { nullsFirst: false }).order("nome").order("id"));
    if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const d = r.data || [];
    const conta = () => { $("vt-n").textContent = d.length; $("vt-sp").textContent = d.filter((x) => x.senza_prezzo).length; $("vt-mt").textContent = d.filter((x) => x.manca_tavolo).length; $("vt-sf").textContent = d.filter((x) => x.senza_foto).length; };
    conta();
    const l = $("lista-vt"); l.replaceChildren();
    const vuoto = () => { if (!l.querySelector(".riga-prezzi")) l.replaceChildren(el("p", { class: "muted" }, d.length ? "Tutti i prezzi del Menu sono inseriti." : "Nessun prodotto nel Menu: aggiungilo da Menu › Prodotti o da una ricetta.")); };
    d.filter(manca_prezzo).forEach((x) => {
      const riga = rigaPrezzi(x, (n) => {
        Object.assign(x, n); conta();
        if (!manca_prezzo(x)) setTimeout(() => { riga.remove(); vuoto(); }, 700);
      });
      const problemi = [x.senza_prezzo ? "Nessun prezzo" : null, x.manca_tavolo ? "Prezzo tavolo da definire" : null, x.manca_banco ? "Prezzo banco da definire" : null].filter(Boolean);
      if (problemi.length) riga.append(el("div", { class: "esito", style: "color:var(--warn)" }, problemi.join(" · ")));
      l.append(riga);
    });
    vuoto();
  }

