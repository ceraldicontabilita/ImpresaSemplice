  // ── Atti amministrativi ──────────────────────────────────────────────────
  const NOMI_ATTI = {
    fattura_estera_integrazione: "Integrazione fattura estera",
    fattura_estera_pagamento: "Pagamento fattura estera",
    ravvedimento_tributo: "Ravvedimento tributo",
  };
  const nomeAtto = (tipo) => NOMI_ATTI[tipo] || (tipo ? tipo.replace(/_/g, " ").replace(/^./, (c) => c.toUpperCase()) : "Atto");
  const attoChiuso = (x) => Boolean(x.chiuso_il || x.stato === "chiuso");

  function oggettoAtto(x) {
    const testo = String(x.testo || "").replace(/\s+/g, " ").trim();
    // In elenco basta il riferimento. Il testo registrato è leggibile per intero nel dettaglio.
    const anteprima = testo.split(/\s+(?:Ricezione|Trattamento e scadenza)\b/i)[0];
    const breve = anteprima.length > 110 ? anteprima.slice(0, 110).replace(/\s+\S*$/, "").trim() + "…" : anteprima;
    return breve || nomeAtto(x.tipo);
  }

  async function caricaAtti() {
    const box = $("at-box");
    box.textContent = "Carico…";
    const r = await tutteLePagine(() => db.from("avvisi").select("id,tipo,per,testo,scadenza,stato,chiuso_il,documento_id")
      .order("scadenza", { ascending: true, nullsFirst: false }).order("id"));
    if (r.error) { box.textContent = "Atti non disponibili. Riprova a caricare la pagina."; return; }
    const atti = r.data || [];
    const stati = $("at-stato"), tipi = $("at-tipo"), ricerca = $("at-cerca");
    const tipoScelto = tipi.value;
    const categorie = [...new Set(atti.map((x) => x.tipo).filter(Boolean))].sort((a, b) => nomeAtto(a).localeCompare(nomeAtto(b), "it"));
    tipi.replaceChildren(el("option", { value: "" }, "Tutti i tipi"),
      ...categorie.map((tipo) => el("option", { value: tipo }, nomeAtto(tipo))));
    if (categorie.includes(tipoScelto)) tipi.value = tipoScelto;

    const disegna = () => {
      const cerca = ricerca.value.trim().toLocaleLowerCase("it");
      const oggi = new Intl.DateTimeFormat("sv-SE", { timeZone: "Europe/Rome" }).format(new Date());
      const righe = atti.filter((x) => {
        const filtroStato = stati.value === "tutti" || (stati.value === "chiusi") === attoChiuso(x);
        const filtroTipo = !tipi.value || x.tipo === tipi.value;
        const testo = [nomeAtto(x.tipo), x.testo, x.per].join(" ").toLocaleLowerCase("it");
        return filtroStato && filtroTipo && (!cerca || testo.includes(cerca));
      });
      if (!righe.length) {
        box.replaceChildren(el("p", { class: "muted", role: "status" }, "Nessun atto per questi filtri."));
        return;
      }
      box.replaceChildren(tabellaGC([
        { t: "Oggetto", v: (x, apri) => {
          const b = pulsanteGC(oggettoAtto(x), apri, "atti-oggetto");
          b.setAttribute("data-gc-dettaglio", "");
          b.setAttribute("aria-expanded", "false");
          return b;
        } },
        { t: "Tipo", v: (x) => nomeAtto(x.tipo) },
        { t: "Scadenza", v: (x) => el("span", { class: "atti-data" }, x.scadenza ? data(x.scadenza) : "—") },
        { t: "Stato", v: (x) => attoChiuso(x) ? etichettaGC("Chiuso", "fatto") :
          x.scadenza && x.scadenza < oggi ? etichettaGC("Scaduto", "rosso") : etichettaGC("Da seguire", "giallo") },
      ], righe, {
        dettaglio: (x, cella) => cella.replaceChildren(
          el("div", { class: "atti-dettaglio" },
            x.per ? el("p", {}, el("strong", {}, "In carico a "), x.per) : null,
            el("p", {}, x.testo || "Nessuna descrizione registrata."),
            x.documento_id ? pulsanteGC("Apri scheda documento", () => apriDocumento(x.documento_id)) : null)),
      }));
    };
    stati.onchange = disegna;
    tipi.onchange = disegna;
    ricerca.oninput = disegna;
    disegna();
  }

