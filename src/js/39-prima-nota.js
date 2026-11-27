  // ── Prima nota: registri Cassa, Banca, SumUp come libri con saldo progressivo (21/11/2026, come la vecchia prima nota) e Carte ──
  // Righe dalla più recente, raggruppate per giorno; il saldo si calcola nelle viste prima_nota_cassa_libro / _banca_libro / _sumup_libro (migrazione 0557).
  const NOTA_REGISTRO = {
    cassa: "Cassa: corrispettivi in contanti (entrate), pagamenti in contanti dichiarati e versamenti in banca (uscite). Saldo = riporto del 01/01/2026 più le righe. Tocca una riga per il dettaglio.",
    banca: "Conto Banco BPM 5462: tutti i movimenti dell'estratto conto, con fornitore e fattura quando sono collegati. Il saldo progressivo comprende anche le liste movimenti provvisorie acquisite. Le vendite dei registri POS si consultano per circuito.",
    sumup: "Conto SumUp: versamenti SumUp, giroconti verso la banca e bonifici a dipendenti e fornitori da estratto.",
    carta: "Pagamenti con carta (Nexi/BNL), dichiarati dal titolare. L'addebito in banca non si conta una seconda volta.",
    provvisori: "Fatture senza prova di pagamento: non entrano in nessun saldo. Il metodo è quello scritto nell'anagrafica del fornitore, mai quello dell'XML. Tocca una riga per decidere.",
  };
  const LIBRI_PN = { cassa: "prima_nota_cassa_libro", banca: "prima_nota_banca_libro", sumup: "prima_nota_sumup_libro" };
  const PRIMO_MESE_PN = { cassa: "2026-01", banca: "2026-01", sumup: "2026-08" };
  const ESITO_PN = { riconciliato: ["Riconciliato", ""], dichiarato: ["Dichiarato", ""], da_verificare: ["Da verificare", "giallo"] };
  let primaNota = [], primaNotaScarti = [], pnRegPrec = null, pnSequenza = 0;
  async function caricaPrimaNota() {
    avviso("");
    const [pn, sc] = await Promise.all([
      tutteLePagine(() => db.from("prima_nota").select("id,registro,data,importo,esito,nota,riferimento,metodo,fattura:fatture(numero,soggetto:soggetti(denominazione))").is("annullato_il", null).order("data", { ascending: false, nullsFirst: false }).order("id")),
      db.from("prima_nota_scarti").select("motivo,dettaglio,report_id").is("risolto_il", null).order("report_id").limit(1000),
    ]);
    const errore = pn.error || sc.error;
    if (errore) { avviso("Lettura non riuscita: " + errore.message); return; }
    primaNota = pn.data || []; primaNotaScarti = sc.data || [];
    disegnaPrimaNota();
  }
  const segnoEuro = (n) => (Number(n) >= 0 ? "+" : "-") + euro(Math.abs(Number(n)));
  function mesiLibro(reg) {
    const limite = reg === "cassa" || reg === "banca" ? "2026-12" : "9999-12";
    const oggi = oggiRoma(), out = [];
    const ultimo = oggi.slice(0, 7) < limite ? oggi.slice(0, 7) : limite;
    let a = Number(ultimo.slice(0, 4)), m = Number(ultimo.slice(5, 7));
    for (let i = 0; i < 400; i++) { const k = a + "-" + String(m).padStart(2, "0"); out.push(k); if (k <= PRIMO_MESE_PN[reg]) break; m--; if (m === 0) { m = 12; a--; } }
    return out;
  }
  function scartiPrimaNota() {
    const sc = $("lista-pn-scarti"); sc.replaceChildren();
    const gruppi = {};
    primaNotaScarti.forEach((x) => { (gruppi[x.motivo] = gruppi[x.motivo] || []).push(x.dettaglio); });
    Object.entries(gruppi).forEach(([motivo, lista]) => {
      const d = el("details", {});
      d.append(el("summary", {}, motivo + " (" + lista.length + ")"), el("p", { class: "muted", style: "overflow-wrap:anywhere" }, lista.join(" · ")));
      sc.append(d);
    });
    if (!primaNotaScarti.length) sc.append(el("p", { class: "muted" }, "Nessuna riga in attesa."));
  }
