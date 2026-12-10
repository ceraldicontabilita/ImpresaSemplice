  // ── Previsione di cassa: le uscite note ordinate per scadenza, con il saldo che resterebbe (logica «operazioni previste» di Dolibarr) ──
  async function caricaPrevisione() {
    const box = $("pc-box"); box.textContent = "Carico…";
    const r = await tutteLePagine(() => db.from("previsione_cassa").select("*").order("scadenza", { ascending: true }));
    if (r.error) { box.textContent = "Lettura non riuscita: " + r.error.message; return; }
    const oggi = new Date().toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
    const righe = (r.data || []).filter((x) => x.scadenza).map((x) => ({ ...x, importo: Number(x.importo) || 0, scaduta: x.scadenza < oggi }));
    const dentro = (g) => righe.filter((x) => !x.scaduta && x.scadenza <= new Date(Date.now() + g * 86400000).toLocaleDateString("sv-SE"));
    const somma = (a) => a.reduce((t, x) => t + x.importo, 0);
    const scadute = righe.filter((x) => x.scaduta);
    let saldoEstratto = null; const qe = await db.from("estratti_quadratura").select("saldo_finale,data_fine,provvisorio,conto_id").order("data_fine", { ascending: false }).limit(1);
    if (!qe.error && qe.data && qe.data[0]) saldoEstratto = qe.data[0];
    let saldo0 = saldoEstratto ? Number(saldoEstratto.saldo_finale) : null; try { const v = localStorage.getItem("pc_saldo"); if (v !== null && v !== "" && !saldoEstratto) saldo0 = Number(v); } catch (e) { /* senza memoria locale */ }
    box.replaceChildren();
    box.append(cifreGC([["Già scadute", soldi(somma(scadute)) + " · " + scadute.length, () => { const e = document.getElementById("pc-tab"); if (e) e.scrollIntoView(); }], ["Entro 30 giorni", soldi(somma(dentro(30)))], ["Entro 60 giorni", soldi(somma(dentro(60)))], ["Entro 90 giorni", soldi(somma(dentro(90)))]]));
    const inp = el("input", { type: "number", step: "0.01", value: saldo0 === null ? "" : String(saldo0), placeholder: "es. 12000", "aria-label": "Saldo del conto oggi" });
    const tab = el("div", { id: "pc-tab" });
    const disegna = () => {
      const s = inp.value === "" ? null : Number(inp.value); try { if (!saldoEstratto) localStorage.setItem("pc_saldo", inp.value); } catch (e) { /* ok */ }
      let corrente = s;
      tab.replaceChildren(tabellaGC([
        { t: "Scadenza", v: (x) => data(x.scadenza) + (x.scaduta ? " · scaduta" : "") },
        { t: "Cosa", v: (x) => x.origine, forte: true },
        { t: "Dettaglio", v: (x) => x.titolo || "" },
        { t: "Uscita", n: true, v: (x) => soldi(x.importo) },
        { t: "Saldo dopo", n: true, v: (x) => { if (corrente === null) return "—"; corrente -= x.importo; return el("b", { style: corrente < 0 ? "color:#b3261e" : "" }, soldi(corrente)); } },
      ], righe, { clic: (x) => { if (x.tipo === "fattura") apriFatturaDelLotto(x.riferimento); else if (x.tipo === "mutui") location.hash = "#/s4/beni"; else location.hash = "#/s5/tributi"; }, classe: (x) => (x.scaduta ? "giallo" : "") }));
    };
    inp.addEventListener("input", disegna);
    box.append(el("label", {}, (saldoEstratto ? "Saldo di partenza: ultimo estratto, " + soldi(saldoEstratto.saldo_finale) + " al " + data(saldoEstratto.data_fine) + (saldoEstratto.provvisorio ? " (provvisorio)" : "") + ". Puoi scriverne un altro:" : "Saldo del conto oggi (scrivilo tu)"), inp));
    box.append(el("p", { class: "muted" }, "Elenco di tutte le uscite note ordinate per scadenza: fatture da pagare, rate dei mutui, tributi. Le righe già scadute sono in giallo e sono incluse. Non comprende stipendi e uscite non ancora registrate. Tocca una riga per aprire il documento."), tab);
    disegna();
  }
