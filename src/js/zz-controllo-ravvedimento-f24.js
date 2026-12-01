  // Controllo delle righe documentate nei versamenti F24
  {
    const pannello = $("f24-controllo-ravvedimento");
    const annoF24 = $("f24-anno");
    const area = $("f24-controllo-righe");
    const filtroEsiti = $("f24-controllo-esito");
    const cercaTributo = $("f24-controllo-cerca");
    const moduloStima = $("f24-controllo-stima");
    const esitoStima = $("f24-stima-esito");
    let righeControllo = [], descrizioniControllo = new Map(), richiesta = 0;
    const visualizzaImporto = (n) => n == null ? "—" : euro(n);
    const classeEsito = (esito) => {
      if (/nei termini|corrispondenti|Accessorio associato/.test(esito)) return "fatto";
      if (/carente|differenza a debito|non riscontrato/.test(esito)) return "rosso";
      if (/verificare|eccesso|attribuire|da associare/.test(esito)) return "giallo";
      return "neutro";
    };

    function mostraDettaglioFiscale(r, cella) {
      const dettaglio = el("div", { class: "fp-dett" });
      dettaglio.append(el("p", {}, r.prova + " · Protocollo " + r.protocollo));
      if (r.scadenza) dettaglio.append(el("p", {}, "Scadenza " + data(r.scadenza) +
        " · " + r.fonte_scadenza + (Number(r.giorni) > 0 ? " · Ritardo " + r.giorni + " giorni" : "")));
      if (r.termine_dichiarazione) dettaglio.append(el("p", {}, "Termine ordinario " + r.dichiarazione + " · " + data(r.termine_dichiarazione)));
      if (r.fascia) dettaglio.append(el("p", {}, r.fascia +
        (r.percentuale == null ? "" : " · Sanzione " + Number(r.percentuale).toLocaleString("it-IT", { maximumFractionDigits: 6 }) + "%")));
      if (r.sanzione_attesa != null || r.interessi_attesi != null) {
        dettaglio.append(tabellaGC([
          { t: "Voce", v: (x) => x.voce },
          { t: "Importo atteso", n: true, v: (x) => visualizzaImporto(x.atteso) },
          { t: "Versato sulla riga", n: true, v: (x) => visualizzaImporto(x.versato) },
        ], [
          { voce: "Sanzione", atteso: r.sanzione_attesa, versato: r.esito.startsWith("Ravvedimento di gruppo") ? null : r.sanzione_versata },
          { voce: "Interessi", atteso: r.interessi_attesi, versato: r.interessi_versati },
        ]));
      }
      if (r.accessori?.length) dettaglio.append(el("p", {}, r.accessori.map((a) =>
        a.codice + " " + f24DescrizioneVoce({ ...a, sezione: r.sezione, categoria: a.tipo }, descrizioniControllo) + " " + euro(a.importo)).join(" · ")));
      if (r.mancante != null) dettaglio.append(el("p", {}, "Differenza da verificare " + euro(r.mancante)));
      if (r.nota) dettaglio.append(el("p", {}, r.nota));
      const origine = f24Anno.find((f) => f.id === r.f24_id);
      if (origine?.drive_id) dettaglio.append(skOriginale(origine, "Apri la prova del versamento"));
      cella.replaceChildren(dettaglio);
    }

    function disegnaControlloFiscale() {
      const q = cercaTributo.value.trim().toLowerCase();
      const scelta = filtroEsiti.value;
      const viste = righeControllo.filter((r) =>
        (!q || [r.codice, r.riferimento, r.protocollo, r.ente, f24DescrizioneVoce(r, descrizioniControllo)].some((x) => String(x || "").toLowerCase().includes(q))) &&
        (!scelta || (scelta === "ravvedimento" ? /Ravvedimento|Accessorio|Sanzione cumulativa/.test(r.esito)
          : scelta === "ritardo" ? Number(r.giorni) > 0 : /verificare|differenza|non riscontrato|carente|attribuire|da associare/.test(r.esito))));
      area.replaceChildren(el("p", { class: "muted" }, viste.length + " righe"));
      if (!viste.length) {
        area.append(el("p", {}, "Nessuna riga con questi filtri."));
        return;
      }
      area.append(tabellaGC([
        { t: "Versamento", v: (x) => data(x.data_versamento) },
        { t: "Codice", forte: true, v: (x) => x.codice },
        { t: "Descrizione", v: (x) => f24DescrizioneVoce(x, descrizioniControllo) },
        { t: "Riferimento", v: (x) => [x.sezione, x.ente, [x.mese, x.anno].filter(Boolean).join("/")].filter(Boolean).join(" · ") },
        { t: "Debito", n: true, v: (x) => x.debito > 0 ? euro(x.debito) : "—" },
        { t: "Credito", n: true, v: (x) => x.credito > 0 ? euro(x.credito) : "—" },
        { t: "Controllo", v: (x) => etichettaGC(x.esito, classeEsito(x.esito)) },
      ], viste, { dettaglio: mostraDettaglioFiscale }));
    }

    async function caricaControlloFiscale() {
      const corrente = ++richiesta;
      const anno = Number(annoF24.value);
      if (!anno) return;
      area.textContent = "Carico il controllo dei versamenti…";
      const r = await tutteLePagine(() => db.rpc("f24_controllo_versamenti", { p_anno: anno }));
      if (corrente !== richiesta || !pannello.open) return;
      if (r.error) {
        area.replaceChildren(el("p", { class: "msg" }, "Lettura non riuscita. " + r.error.message),
          pulsanteGC("Riprova", caricaControlloFiscale, "small sec"));
        return;
      }
      const righe = r.data || [];
      const descrizioni = await f24CaricaDescrizioni(righe);
      if (corrente !== richiesta || !pannello.open) return;
      righeControllo = righe;
      descrizioniControllo = descrizioni;
      disegnaControlloFiscale();
    }

    pannello.addEventListener("toggle", () => { if (pannello.open) caricaControlloFiscale(); });
    annoF24.addEventListener("change", () => { if (pannello.open) caricaControlloFiscale(); });
    cercaTributo.addEventListener("input", disegnaControlloFiscale);
    filtroEsiti.addEventListener("change", disegnaControlloFiscale);
    moduloStima.addEventListener("submit", async (evento) => {
      evento.preventDefault();
      const valori = new FormData(moduloStima);
      const scadenza = valori.get("scadenza");
      const versamento = valori.get("versamento");
      const termine = valori.get("dichiarazione") || null;
      if (versamento <= scadenza) {
        esitoStima.textContent = "La data prevista è entro la scadenza.";
        return;
      }
      const bottone = moduloStima.querySelector("button");
      bottone.disabled = true;
      esitoStima.textContent = "Calcolo…";
      const r = await db.rpc("f24_ravvedimento_verifica", {
        p_capitale: Number(valori.get("capitale")), p_scadenza: scadenza, p_versamento: versamento,
        p_perfezionamento: versamento, p_termine: termine, p_termine_successivo: null,
      });
      bottone.disabled = false;
      if (r.error || !r.data?.length) {
        esitoStima.textContent = "Calcolo non disponibile per queste date.";
        return;
      }
      const x = r.data[0];
      esitoStima.replaceChildren(el("p", {}, x.fascia), el("p", {}, "Sanzione " + visualizzaImporto(x.sanzione) +
        " · Interessi " + visualizzaImporto(x.interessi)));
    });
  }
