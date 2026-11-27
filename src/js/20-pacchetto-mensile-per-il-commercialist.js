  // ── Pacchetto mensile per il commercialista (21/11/2026): sette elenchi del mese, ognuno scaricabile in Excel (CSV), tutto in un ZIP ──
  const pkUrlDrive = (id, scarica) => scarica ? "https://drive.google.com/uc?export=download&id=" + encodeURIComponent(id) : "https://drive.google.com/file/d/" + encodeURIComponent(id) + "/view";
  const pkPlaceholder = /^\s*causale aggiuntiva descrizione\s*$/i; // etichetta del campo nelle ricevute, non è una causale
  const pkCsv = (colonne, righe) => {
    const cella = (v) => { if (v === null || v === undefined) return ""; const t = typeof v === "number" ? String(v).replace(".", ",") : String(v); return /[;"\n\r]/.test(t) ? '"' + t.replace(/"/g, '""') + '"' : t; };
    return "﻿" + [colonne.map((c) => cella(c[0])).join(";"), ...righe.map((r) => colonne.map((c) => cella(c[1](r))).join(";"))].join("\r\n");
  };
  const pkScarica = (nome, contenuto, tipo) => { const b = contenuto instanceof Blob ? contenuto : new Blob([contenuto], { type: tipo || "text/csv;charset=utf-8" }); const u = URL.createObjectURL(b); const a = el("a", { href: u, download: nome }); document.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(u), 4000); };
  async function caricaPacchetto() {
    avviso("");
    const inp = $("pk-mese");
    if (!inp.value) { const o = new Date(); o.setDate(1); o.setMonth(o.getMonth() - 1); inp.value = o.getFullYear() + "-" + String(o.getMonth() + 1).padStart(2, "0"); inp.addEventListener("change", caricaPacchetto); }
    const m = inp.value, da = m + "-01", a = new Date(Date.UTC(Number(m.slice(0, 4)), Number(m.slice(5, 7)), 0)).toISOString().slice(0, 10);
    const corpo = $("pk-corpo"); corpo.replaceChildren(el("p", { class: "muted" }, "Carico gli elenchi di " + nomeMese(da) + "…")); $("pk-cifre").replaceChildren(); $("pk-zip").replaceChildren();
    const q = (t) => db.from(t).select("*");
    const [es, cs, as, bo, fe, rm, rf, f2] = await Promise.all([
      q("estratti_documenti").gte("mese", da).lte("mese", a).order("societa").order("conto").limit(500),
      tutteLePagine(() => q("prima_nota_cassa_libro").gte("data", da).lte("data", a).order("seq")),
      q("assegni_registro").or("and(data_emissione.gte." + da + ",data_emissione.lte." + a + "),and(data_addebito.gte." + da + ",data_addebito.lte." + a + ")").order("numero").limit(1000),
      tutteLePagine(() => q("pacchetto_bonifici_emessi").gte("data", da).lte("data", a).order("data").order("importo", { ascending: false }).order("conto").order("beneficiario").order("tipo").order("descrizione_estratto")),
      q("fatture_estere_elenco").gte("data_ricezione", da).lte("data_ricezione", a).order("data_ricezione").limit(500),
      q("ritenute_mese").eq("anno", Number(m.slice(0, 4))).eq("mese", Number(m.slice(5, 7))).limit(5),
      q("ritenute_fatture").eq("anno_pagamento", Number(m.slice(0, 4))).eq("mese_pagamento", Number(m.slice(5, 7))).order("data").limit(1000),
      q("f24_elenco").gte("data_versamento", da).lte("data_versamento", a).order("data_versamento").limit(500),
    ]);
    const err = [es, cs, as, bo, fe, rm, rf, f2].find((x) => x.error); if (err) { corpo.replaceChildren(); avviso("Lettura non riuscita: " + err.error.message); return; }
    const d = (x) => (x ? data(String(x).slice(0, 10)) : "");
    const ritM = (rm.data || [])[0] || null;
    const causaleBon = (x) => x.causale_estratto || (x.causale_ricevuta && !pkPlaceholder.test(x.causale_ricevuta) ? x.causale_ricevuta : "");
    const fonteCau = (x) => (x.causale_estratto ? "estratto conto" : x.causale_ricevuta && !pkPlaceholder.test(x.causale_ricevuta) ? "ricevuta del bonifico" : x.nessuna_causale_nell_estratto ? "nessuna causale nell'estratto (NOTPROVIDE)" : "non letta");
    const sezioni = [
      { k: "estratti", file: "01_estratti.csv", titolo: "Estratti del mese (PDF originali)", righe: es.data || [], nota: "Estratti dei conti, delle carte e dei circuiti (PayPal, SumUp, POS) del mese. Il PDF si scarica dal Drive.",
        col: [["Società", (x) => x.societa], ["Conto", (x) => x.conto], ["Tipo", (x) => x.tipo], ["Dal", (x) => d(x.dal)], ["Al", (x) => d(x.al)], ["File", (x) => x.nome_file], ["Link PDF", (x) => (x.drive_id ? pkUrlDrive(x.drive_id, true) : "non su Drive")]],
        azione: (x) => (x.drive_id ? el("a", { class: "btn small", href: pkUrlDrive(x.drive_id, true), target: "_blank", rel: "noopener" }, "Scarica") : etichettaGC("PDF non su Drive", "giallo")) },
      { k: "cassa", file: "02_prima_nota_cassa.csv", titolo: "Prima nota cassa", righe: cs.data || [], nota: "Corrispettivi in contanti, pagamenti in cassa e versamenti in banca, con il saldo progressivo.",
        col: [["Data", (x) => d(x.data)], ["Tipo", (x) => x.tipo], ["Fornitore", (x) => x.fornitore], ["Dettaglio", (x) => x.dettaglio], ["Entrata", (x) => Number(x.entrata) || ""], ["Uscita", (x) => Number(x.uscita) || ""], ["Saldo", (x) => Number(x.saldo)], ["Nota", (x) => x.nota]] },
      { k: "assegni", file: "03_assegni_con_fatture.csv", titolo: "Assegni con le fatture collegate", righe: as.data || [], nota: "Assegni emessi o addebitati nel mese, con le fatture che pagano.",
        col: [["Numero", (x) => x.numero], ["Emesso il", (x) => d(x.data_emissione)], ["Addebitato il", (x) => d(x.data_addebito)], ["Beneficiario", (x) => x.beneficiario || x.fornitore], ["Importo", (x) => Number(x.importo)], ["Fatture collegate", (x) => x.fatture], ["Stato in banca", (x) => x.stato_bancario], ["Causale", (x) => x.causale]] },
      { k: "bonifici", file: "04_bonifici_emessi.csv", titolo: "Bonifici emessi con beneficiario e causale", righe: bo.data || [], nota: "Dall'estratto conto BPM e dal resoconto SumUp. La causale è quella scritta nell'estratto; se manca, quella della ricevuta (con la fonte). Mai dedotta dal nome.",
        col: [["Data", (x) => d(x.data)], ["Conto", (x) => x.conto], ["Beneficiario", (x) => x.beneficiario], ["Importo", (x) => Number(x.importo)], ["Tipo", (x) => x.tipo], ["Causale", causaleBon], ["Fonte della causale", fonteCau], ["Riga dell'estratto", (x) => x.descrizione_estratto]],
        azione: (x) => (x.drive_id ? el("a", { class: "btn small sec", href: pkUrlDrive(x.drive_id, false), target: "_blank", rel: "noopener" }, "Ricevuta") : "") },
      { k: "estere", file: "05_fatture_estere.csv", titolo: "Fatture estere arrivate nel mese", righe: fe.data || [], nota: "Lette dalla posta elettronica (data della mail) o dal nome del file; la colonna «Come» dice quale.",
        col: [["Ricevuta il", (x) => d(x.data_ricezione)], ["Come", (x) => x.fonte_ricezione], ["Fornitore", (x) => x.fornitore], ["Paese", (x) => x.paese], ["Numero", (x) => x.numero], ["Data fattura", (x) => d(x.data)], ["Valuta", (x) => x.valuta], ["Totale", (x) => Number(x.totale)], ["Pagamento", (x) => x.pagamento]],
        azione: (x) => (x.drive_id ? el("a", { class: "btn small sec", href: pkUrlDrive(x.drive_id, false), target: "_blank", rel: "noopener" }, "Apri") : "") },
      { k: "ritenute", file: "06_ritenute_da_pagare.csv", titolo: "Ritenute del mese", righe: rf.data || [], nota: ritM
        ? "Dovuto nel modello o nel 770: " + euro(ritM.dovuto_f24) + " · " + ritM.esito
          + (ritM.versato_f24 != null ? " · importo con quietanza " + euro(ritM.versato_f24) : " · nessuna quietanza abbinata")
          + (ritM.scadenza ? " · scadenza " + d(ritM.scadenza) + " (" + ritM.fonte_scadenza + ")" : "")
        : "Nessuna ritenuta raggruppata nel mese di pagamento selezionato.",
        col: [["Fattura", (x) => x.numero], ["Data", (x) => d(x.data)], ["Fornitore", (x) => x.fornitore], ["Imponibile", (x) => Number(x.imponibile)], ["Ritenuta", (x) => Number(x.ritenuta)], ["Netto da pagare", (x) => Number(x.netto_da_pagare)], ["Pagata il", (x) => d(x.pagata_il)]] },
      { k: "f24", file: "07_f24_pagati.csv", titolo: "F24 pagati nel mese", righe: f2.data || [], nota: "Deleghe versate nel mese, con il PDF originale.",
        col: [["Versato il", (x) => d(x.data_versamento)], ["Protocollo", (x) => x.protocollo], ["Modello", (x) => x.modello], ["Saldo", (x) => Number(x.saldo)], ["Totale debito", (x) => Number(x.totale_debito)], ["Totale credito", (x) => Number(x.totale_credito)], ["Righe", (x) => x.righe], ["Link PDF", (x) => (x.drive_id ? pkUrlDrive(x.drive_id, true) : "")]],
        azione: (x) => (x.drive_id ? el("a", { class: "btn small", href: pkUrlDrive(x.drive_id, true), target: "_blank", rel: "noopener" }, "Scarica") : "") },
    ];
    $("pk-cifre").append(cifreGC(sezioni.map((z) => [z.titolo.split(" (")[0], String(z.righe.length)])));
    $("pk-zip").append(pulsanteGC("Scarica tutto (ZIP)", async (b) => {
      if (!window.JSZip) { avviso("Lettore ZIP non caricato: ricarica la pagina."); return; }
      b.disabled = true; try {
        const z = new window.JSZip();
        z.file("00_LEGGIMI.txt", "Pacchetto mensile " + nomeMese(da) + " - Ceraldi Group\r\nGenerato il " + new Date().toLocaleString("it-IT") + "\r\n\r\n" + sezioni.map((x) => x.file + ": " + x.titolo + " (" + x.righe.length + ")").join("\r\n") + "\r\n\r\nGli estratti e gli F24 sono PDF originali su Drive: i link sono nei file 01 e 07.\r\n");
        sezioni.forEach((x) => z.file(x.file, pkCsv(x.col, x.righe)));
        pkScarica("pacchetto_" + m + ".zip", await z.generateAsync({ type: "blob" }), "application/zip");
      } catch (e) { avviso("ZIP non creato: " + e.message); } b.disabled = false;
    }));
    corpo.replaceChildren();
    sezioni.forEach((z) => {
      const det = el("details", {}); det.open = z.righe.length > 0 && z.righe.length <= 40;
      det.append(el("summary", {}, el("b", {}, z.titolo), " · " + z.righe.length));
      det.append(el("p", { class: "muted" }, z.nota));
      det.append(el("div", { class: "row", style: "margin:4px 0" }, pulsanteGC("Scarica Excel (CSV)", () => pkScarica(z.file, pkCsv(z.col, z.righe)), "small sec")));
      if (!z.righe.length) det.append(el("p", { class: "muted" }, "Nessuna riga in questo mese."));
      else {
        const colonne = z.col.map((c) => ({ t: c[0], n: /^(Importo|Entrata|Uscita|Saldo|Totale|Ritenuta|Imponibile|Netto|Righe)/.test(c[0]), v: (x) => { const v = c[1](x); return typeof v === "number" ? euro(v) : v; } }));
        if (z.azione) colonne.push({ t: "", az: true, v: (x) => z.azione(x) });
        det.append(tabellaGC(colonne.filter((c) => c.t !== "Link PDF" && c.t !== "Riga dell'estratto" || c.az), z.righe.slice(0, 300)));
        if (z.righe.length > 300) det.append(el("p", { class: "muted" }, "Mostrate le prime 300 righe: il file Excel le contiene tutte."));
      }
      corpo.append(det);
    });
  }
