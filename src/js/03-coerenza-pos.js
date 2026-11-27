  let coerenzaGiorni = [];
  const ESITO_COERENZA = {
    quadra: ["Quadra", "fatto"], da_verificare: ["Da verificare", "rosso"],
    senza_corrispettivo: ["XML assente", "giallo"], pos_senza_xml: ["XML assente", "giallo"],
    chiusa_col_giorno_dopo: ["Possibile chiusura differita", "giallo"],
    fonte_bancaria_mancante: ["Copertura estratto da verificare", "giallo"],
  };
  function importoDocumentato(importo) {
    return importo == null ? "—" : euro(importo);
  }
  function totaleDocumentato(righe, campo) {
    const presenti = righe.filter((x) => x[campo] != null);
    return presenti.length ? euro(presenti.reduce((tot, x) => tot + Number(x[campo]), 0)) : "—";
  }
  function haImportoPos(x) {
    return x.numia_letto != null || x.sumup_letto != null || Boolean(Number(x.nexi) || Number(x.pagobancomat)) || Number(x.pos_giorni_uniti) > 0;
  }
  function tabellaCoerenza(giorni) {
    return tabellaGC([
      { t: "Giorno", forte: true, v: (x) => data(x.data) },
      { t: "Esito", v: (x) => etichettaGC(...(ESITO_COERENZA[x.esito] || [x.esito, "info"])) },
      { t: "Elettronico XML", n: true, v: (x) => x.xml_elettronico == null ? "XML assente" : euro(x.xml_elettronico) },
      { t: "Numia", n: true, v: (x) => importoDocumentato(x.numia_letto) },
      { t: "SumUp POS", n: true, v: (x) => importoDocumentato(x.sumup_letto) },
      { t: "Nexi / PagoBancomat", n: true, v: (x) => Number(x.nexi) || Number(x.pagobancomat) ? euro(Number(x.nexi) + Number(x.pagobancomat)) : "—" },
      { t: "POS confrontato", n: true, v: (x) => haImportoPos(x) ? euro(x.pos_totale) : "—" },
      { t: "Differenza", n: true, v: (x) => x.esito === "fonte_bancaria_mancante" ? "—" : importoDocumentato(x.differenza) },
      { t: "Dettaglio", v: (x) => x.esito === "chiusa_col_giorno_dopo" ? "Verificare la chiusura del " + data(x.prossima_chiusura_positiva) : Number(x.pos_giorni_uniti) > 0 ? "Il confronto include " + euro(x.pos_giorni_uniti) + " di POS precedente secondo la regola storica." : x.xml_elettronico == null ? "Occorre l’XML originale." : x.motivo },
    ], giorni);
  }
  async function disegnaCreditoSumup() {
    const box = $("co-sumup");
    const r = await tutteLePagine(() => db.from("pos_crediti_sumup").select("*").order("data", { ascending: false }));
    if (r.error) { box.textContent = "Lettura non riuscita: " + r.error.message; return; }
    const righe = r.data || [];
    box.replaceChildren(cifreGC([["Vendite POS lorde", totaleDocumentato(righe, "vendite")],
      ["Accrediti riscontrati sul conto SumUp", totaleDocumentato(righe, "accreditato")],
      ["Commissioni dai payout API", totaleDocumentato(righe, "commissione")],
      ["Vendite lorde da riscontrare", totaleDocumentato(righe, "credito_aperto")]]));
    box.append(tabellaGC([
      { t: "Vendite del", v: (x) => data(x.data) }, { t: "Lordo", n: true, v: (x) => euro(x.vendite) },
      { t: "Accredito documentato", n: true, v: (x) => importoDocumentato(x.accreditato) },
      { t: "Ultimo accredito abbinato", v: (x) => x.accreditato_il ? data(x.accreditato_il) : "—" },
      { t: "Commissioni documentate", n: true, v: (x) => importoDocumentato(x.commissione) },
      { t: "Vendite riscontrate", v: (x) => x.riscontrate + " / " + x.vendite_pos },
    ], righe));
  }
  async function caricaCoerenza() {
    avviso("");
    const [giorni, registri] = await Promise.all([
      tutteLePagine(() => db.from("coerenza_pos_giornaliera").select("*").order("data", { ascending: false })),
      tutteLePagine(() => db.from("pos_registri_giorni").select("data,circuito,importo").order("data").order("circuito")),
    ]);
    const errore = giorni.error || registri.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    const letti = new Map(registri.data.map((x) => [x.data + x.circuito, x.importo]));
    coerenzaGiorni = giorni.data.map((x) => ({ ...x, numia_letto: letti.get(x.data + "NUMIA"), sumup_letto: letti.get(x.data + "SUMUP") }));
    const copertura = ["NUMIA","SUMUP"].map((c) => {
      const date = registri.data.filter((x) => x.circuito === c).map((x) => x.data);
      return c + (date.length ? " dal " + data(date[0]) + " al " + data(date[date.length-1]) : " senza righe documentate");
    });
    $("co-copertura").textContent = copertura.join(" · ");
    const verificare = coerenzaGiorni.filter((x) => x.esito === "da_verificare" && x.data >= "2026-01-01");
    $("co-titolo-controllare").textContent = "Giorni da controllare · " + verificare.length;
    $("lista-da-controllare").replaceChildren(verificare.length ? tabellaCoerenza(verificare) : el("p", {}, "Nessuno scarto nel periodo."));
    const sel = $("mese-coerenza"), precedente = sel.value;
    const mesi = [...new Set(coerenzaGiorni.map((x) => x.data.slice(0,7)))];
    sel.replaceChildren(...mesi.map((m) => el("option", { value: m }, nomeMese(m))));
    if (mesi.includes(precedente)) sel.value = precedente;
    disegnaCoerenza();
    await disegnaCreditoSumup();
  }
  function disegnaCoerenza() {
    const giorni = coerenzaGiorni.filter((x) => x.data.startsWith($("mese-coerenza").value));
    $("co-xml").textContent = totaleDocumentato(giorni,"xml_elettronico");
    $("co-pos").textContent = giorni.some(haImportoPos) ? euro(giorni.reduce((n, x) => n + Number(x.pos_totale) - Number(x.pos_giorni_uniti),0)) : "—";
    $("co-da-verificare").textContent = giorni.filter((x) => x.esito === "da_verificare").length;
    $("co-nota").textContent = "Numia " + totaleDocumentato(giorni,"numia_letto") + " · SumUp POS al netto dei rimborsi " + totaleDocumentato(giorni,"sumup_letto") + " · Giorni senza XML " + giorni.filter((x) => x.xml_elettronico == null).length;
    $("lista-coerenza").replaceChildren(giorni.length ? tabellaCoerenza(giorni) : el("p", {}, "Nessun giorno disponibile."));
  }
