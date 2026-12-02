  // Controllo delle righe documentate nei versamenti F24
  {
    const pannello = $("f24-controllo-ravvedimento");
    const annoF24 = $("f24-anno");
    const area = $("f24-controllo-righe");
    const filtroEsiti = $("f24-controllo-esito");
    const cercaTributo = $("f24-controllo-cerca");
    const moduloStima = $("f24-controllo-stima");
    const calcolatore = $("f24-calcolatore");
    const tributoStima = $("f24-stima-tributo");
    const esitoStima = $("f24-stima-esito");
    let righeControllo = [], descrizioniControllo = new Map(), richiesta = 0, richiestaStima = 0;
    const visualizzaImporto = (n) => n == null ? "—" : euro(n);
    const classeEsito = (esito) => {
      if (/nei termini|corrispondenti|Accessorio associato/.test(esito)) return "fatto";
      if (/carente|differenza a debito|non riscontrato/.test(esito)) return "rosso";
      if (/verificare|eccesso|attribuire|da associare/.test(esito)) return "giallo";
      return "neutro";
    };

    const numeroFiscale = (n, decimali = 6) => Number(n).toLocaleString("it-IT", { maximumFractionDigits: decimali });
    const aliquota = (n) => n == null ? "—" : numeroFiscale(n) + "%";
    const totale = (a, b) => a == null || b == null ? null : Number(a) + Number(b);
    const giorniFra = (dal, al) => Math.round((Date.parse(al) - Date.parse(dal)) / 86400000);
    const indicatore = (titolo, valore) => el("div", {}, el("span", {}, titolo), el("b", {}, valore));
    const oggiRoma = () => new Intl.DateTimeFormat("sv-SE", {
      timeZone: "Europe/Rome", year: "numeric", month: "2-digit", day: "2-digit",
    }).format(new Date());

    function confrontoRavvedimento(r) {
      const diGruppo = r.esito.startsWith("Ravvedimento di gruppo");
      const sanzioneVersata = diGruppo ? null : r.sanzione_versata;
      const capitale = Number(r.capitale);
      const confronti = [
        { voce: "Sanzione", atteso: r.sanzione_attesa, versato: sanzioneVersata, percentuale: r.percentuale,
          percentualeVersata: capitale > 0 && sanzioneVersata != null ? Number(sanzioneVersata) / capitale * 100 : null },
        { voce: "Interessi", atteso: r.interessi_attesi, versato: r.interessi_versati },
        { voce: "Totale accessori", atteso: totale(r.sanzione_attesa, r.interessi_attesi),
          versato: totale(sanzioneVersata, r.interessi_versati) },
      ];
      return tabellaGC([
        { t: "Voce", forte: true, v: (x) => x.voce },
        { t: "Calcolato", n: true, v: (x) => visualizzaImporto(x.atteso) +
          (x.percentuale == null ? "" : " · " + aliquota(x.percentuale)) },
        { t: "Versato da quietanza", n: true, v: (x) => visualizzaImporto(x.versato) +
          (x.percentualeVersata == null ? "" : " · " + numeroFiscale(x.percentualeVersata, 4) + "%") },
        { t: "Versato − calcolato", n: true, v: (x) => {
          if (x.atteso == null || x.versato == null) return "—";
          const delta = Math.round((Number(x.versato) - Number(x.atteso)) * 100) / 100;
          return (delta > 0 ? "+" : "") + euro(delta);
        } },
      ], confronti);
    }

    async function mostraInteressi(destinazione, capitale, scadenza, versamento) {
      const { data: periodi, error } = await db.rpc("f24_interessi_legali_periodi", {
        p_capitale: capitale, p_scadenza: scadenza, p_versamento: versamento,
      });
      if (error || !periodi?.length) {
        destinazione.textContent = "Dettaglio degli interessi non disponibile.";
        return;
      }
      destinazione.replaceChildren(tabellaGC([
        { t: "Dal", v: (x) => data(x.dal) },
        { t: "Al", v: (x) => data(x.al) },
        { t: "Giorni", n: true, v: (x) => x.giorni },
        { t: "Tasso legale annuo", n: true, v: (x) => x.tasso_percentuale == null ? "Non disponibile" : aliquota(x.tasso_percentuale) },
        { t: "Interessi del periodo", n: true, v: (x) => x.interessi == null ? "—" : numeroFiscale(x.interessi, 4) + " €" },
      ], periodi), el("p", { class: "muted" },
        "Gli interessi maturano dal giorno successivo alla scadenza fino al pagamento del tributo. Per ogni periodo si applica il suo tasso legale. Il totale è arrotondato dopo la somma."));
    }

    function preparaCalcolo(r) {
      richiestaStima++;
      moduloStima.reset();
      moduloStima.querySelector("button").disabled = false;
      moduloStima.elements.capitale.value = r.capitale;
      moduloStima.elements.scadenza.value = r.scadenza;
      moduloStima.elements.versamento.value = r.data_versamento;
      moduloStima.elements.perfezionamento.value = r.data_versamento > oggiRoma() ? r.data_versamento : oggiRoma();
      moduloStima.elements.dichiarazione.value = r.termine_dichiarazione || "";
      tributoStima.textContent = r.codice + " · " + f24DescrizioneVoce(r, descrizioniControllo);
      esitoStima.replaceChildren();
      calcolatore.open = true;
      moduloStima.elements.perfezionamento.focus();
      calcolatore.scrollIntoView({ block: "start" });
    }

    function mostraDettaglioFiscale(r, cella) {
      const dettaglio = el("div", { class: "fp-dett" });
      const esitoDichiarazione = r.termine_dichiarazione
        ? (r.data_versamento <= r.termine_dichiarazione ? "Versato entro il termine" : "Versato oltre il termine")
        : "Termine da verificare";
      dettaglio.append(el("h3", {}, r.codice + " · " + f24DescrizioneVoce(r, descrizioniControllo)),
        el("div", { class: "tot" },
          indicatore(r.credito > 0 && !(r.debito > 0) ? "Data compensazione" : "Pagamento del tributo", data(r.data_versamento)),
          indicatore("Scadenza effettiva", r.scadenza ? data(r.scadenza) : "Da verificare"),
          indicatore("Ritardo del tributo", r.giorni == null ? "—" : Math.max(Number(r.giorni), 0) + " giorni")));
      if (r.fonte_scadenza) dettaglio.append(el("p", { class: "muted" }, r.fonte_scadenza));
      if (r.dichiarazione) dettaglio.append(el("p", {}, el("strong", {}, "Dichiarazione " + r.dichiarazione + " · "),
        esitoDichiarazione + (r.termine_dichiarazione ? " del " + data(r.termine_dichiarazione) : "")));

      if (r.esito === "Ritardo · ravvedimento non riscontrato" && r.capitale > 0 && Number(r.debito) >= Number(r.capitale)) {
        dettaglio.append(el("p", {}, "La quietanza documenta il pagamento del tributo. Il controllo non rileva sanzione o interessi collegati."),
          pulsanteGC("Calcola sanzione e interessi a parte", () => preparaCalcolo(r), "small sec"));
      }

      if (r.sanzione_attesa != null || r.interessi_attesi != null) {
        dettaglio.append(el("h3", {}, "Confronto del ravvedimento"));
        if (r.fascia) dettaglio.append(el("p", {},
          r.accessori?.length ? "Fascia del ravvedimento · " + r.fascia : "Fascia calcolata alla data del tributo · " + r.fascia));
        if (r.capitale > 0) dettaglio.append(el("p", { class: "muted" }, "Base di calcolo " + euro(r.capitale)));
        dettaglio.append(confrontoRavvedimento(r));
      }

      if (r.capitale > 0 && r.giorni > 0 && r.fascia) {
        const periodi = el("div", {}, "Carico il dettaglio degli interessi…");
        const boxInteressi = el("details", {}, el("summary", {}, "Tassi e giorni degli interessi legali"), periodi);
        boxInteressi.addEventListener("toggle", () => {
          if (boxInteressi.open) mostraInteressi(periodi, r.capitale, r.scadenza, r.data_versamento);
        });
        dettaglio.append(boxInteressi);
      }

      dettaglio.append(el("h3", {}, "Quietanza e documenti"), el("p", {}, r.prova + " · Protocollo " + r.protocollo));
      if (r.accessori?.length) dettaglio.append(el("ul", {}, ...r.accessori.map((a) =>
        el("li", {}, a.codice + " · " + f24DescrizioneVoce({ ...a, sezione: r.sezione, categoria: a.tipo }, descrizioniControllo) + " · " + euro(a.importo)))));
      if (r.mancante != null) dettaglio.append(el("p", {}, "Accessori mancanti da verificare " + euro(r.mancante)));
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
        { t: "Importi", n: true, v: (x) => {
          const valori = [];
          if (x.debito > 0) valori.push(el("div", {}, "Debito " + euro(x.debito)));
          if (x.credito > 0) valori.push(el("div", {}, "Credito " + euro(x.credito)));
          return valori.length ? el("div", {}, ...valori) : "—";
        } },
        { t: "Ritardo", v: (x) => x.giorni == null ? "—" : Math.max(Number(x.giorni), 0) + " g" },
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
      const corrente = ++richiestaStima;
      const valori = new FormData(moduloStima);
      const capitale = Number(valori.get("capitale"));
      const scadenza = valori.get("scadenza");
      const perfezionamento = valori.get("perfezionamento");
      const giaVersato = Boolean(valori.get("versamento"));
      const versamento = valori.get("versamento") || perfezionamento;
      const termine = valori.get("dichiarazione") || null;
      const successivo = valori.get("successiva") || null;
      if (perfezionamento < versamento) {
        esitoStima.textContent = "La data prevista per sanzione e interessi deve essere uguale o successiva al pagamento del tributo.";
        return;
      }
      if (successivo && (!termine || successivo <= termine)) {
        esitoStima.textContent = "Il termine della dichiarazione successiva deve seguire quello della dichiarazione annuale.";
        return;
      }
      if (versamento <= scadenza) {
        esitoStima.textContent = "Il pagamento del tributo è entro la scadenza indicata.";
        return;
      }
      const bottone = moduloStima.querySelector("button");
      bottone.disabled = true;
      esitoStima.textContent = "Calcolo…";
      const r = await db.rpc("f24_ravvedimento_verifica", {
        p_capitale: capitale, p_scadenza: scadenza, p_versamento: versamento,
        p_perfezionamento: perfezionamento, p_termine: termine, p_termine_successivo: successivo,
      });
      if (corrente !== richiestaStima) return;
      bottone.disabled = false;
      if (r.error || !r.data?.length) {
        esitoStima.textContent = "Calcolo non disponibile per queste date.";
        return;
      }
      const x = r.data[0];
      const accessori = totale(x.sanzione, x.interessi);
      const periodi = el("div", {}, "Carico il dettaglio degli interessi…");
      esitoStima.replaceChildren(
        el("h3", {}, "Prospetto del ravvedimento"),
        el("p", {}, (giaVersato ? "Tributo pagato con " : "Ritardo previsto del tributo ") + giorniFra(scadenza, versamento) + " giorni di ritardo" +
          " · Perfezionamento dopo " + giorniFra(scadenza, perfezionamento) + " giorni · " + x.fascia),
        el("div", { class: "tot" },
          indicatore("Sanzione · " + aliquota(x.percentuale), visualizzaImporto(x.sanzione)),
          indicatore("Interessi legali", visualizzaImporto(x.interessi)),
          indicatore("Totale sanzione e interessi", visualizzaImporto(accessori))),
        el("p", {}, giaVersato ? "Tributo già versato " + euro(capitale) + " il " + data(versamento)
          : "Totale con il tributo " + visualizzaImporto(totale(capitale, accessori))),
        el("h3", {}, "Tassi e giorni degli interessi legali"), periodi);
      if (termine) esitoStima.append(el("p", {},
        "Dichiarazione " + data(termine) + " · tributo " + (versamento <= termine ? "entro" : "oltre") +
        " il termine · perfezionamento " + (perfezionamento <= termine ? "entro" : "oltre") + " il termine"));
      await mostraInteressi(periodi, capitale, scadenza, versamento);
    });
  }
