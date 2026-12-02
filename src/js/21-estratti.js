  // ── Estratti (20/11/2026): vista estratti_documenti, per società e mese crescente, con PDF da scaricare ──
  let bpmAnteprima = null;
  let bpmInCorso = false;
  const bpmFile = $("bpm-file"), bpmForm = $("bpm-form"), bpmConferma = $("bpm-conferma");
  const bpmStato = $("bpm-esito"), bpmRighe = $("bpm-anteprima"), bpmLeggi = $("bpm-leggi");

  function azzeraImportazioneBpm() {
    bpmAnteprima = null; bpmStato.textContent = ""; bpmRighe.replaceChildren();
    bpmConferma.hidden = true;
  }
  bpmFile.addEventListener("change", azzeraImportazioneBpm);
  bpmForm.addEventListener("submit", (ev) => { ev.preventDefault(); inviaPdfBpm("leggi"); });
  bpmConferma.addEventListener("click", () => inviaPdfBpm("importa"));

  async function inviaPdfBpm(azione) {
    const file = bpmFile.files[0];
    if (!file || bpmInCorso || (azione === "importa" && !bpmAnteprima)) return;
    if (azione === "leggi") azzeraImportazioneBpm();
    bpmInCorso = true;
    [bpmFile, bpmLeggi, bpmConferma].forEach((e) => { e.disabled = true; });
    bpmStato.textContent = azione === "leggi" ? "Leggo il PDF e verifico il saldo…" : "Registro i movimenti…";
    try {
      const form = new FormData();
      form.append("file", file);
      form.append("azione", azione);
      if (azione === "importa") {
        form.append("sha", bpmAnteprima.sha);
        form.append("attesi", String(bpmAnteprima.nuovi));
      }
      const { data: r, error } = await db.functions.invoke("movimenti-bpm-importa", { body: form });
      if (error) {
        const risposta = typeof error.context?.json === "function" ? await error.context.json().catch(() => null) : null;
        throw new Error(risposta?.errore || "Importazione non disponibile. Riprova.");
      }
      if (!r || r.errore) throw new Error(r?.errore || "Importazione non disponibile.");
      if (r.stato === "pronto" && azione === "leggi") {
        bpmAnteprima = r;
        bpmStato.textContent = "Conto …" + r.conto + " · " + data(r.dal) + " – " + data(r.al) +
          " · Saldo verificato " + euro(r.saldo_pdf) + ". " + r.nuovi + " nuovi, " + r.esistenti + " già presenti.";
        bpmRighe.replaceChildren();
        if (r.righe.length) bpmRighe.append(el("details", {}, el("summary", {},
          r.nuovi > r.righe.length ? "Vedi i primi " + r.righe.length + " movimenti nuovi" : "Vedi i movimenti nuovi"),
          tabellaGC([{t: "Data", v: (x) => data(x.dc)}, {t: "Movimento", v: (x) => x.descr}, {t: "Importo", n: true, v: (x) => euro(x.imp)}], r.righe)));
        bpmConferma.textContent = r.nuovi ? "Registra movimenti" : "Archivia il PDF";
        bpmConferma.hidden = false;
      } else {
        azzeraImportazioneBpm();
        if (r.stato === "importato") {
          bpmStato.textContent = r.nuovi + " nuovi movimenti registrati. " + r.esistenti +
            " già presenti. Saldo " + euro(r.saldo_calcolato) + ". Originale archiviato.";
          bpmRighe.append(el("p", {}, el("a", {href: "#/s3/registrazioni"}, "Prima nota"), " · ",
            el("a", {href: "#/s3/collegare"}, "Da collegare"), " · ",
            el("a", {href: "archivio-originali.html"}, "Archivio originali")));
          bpmForm.reset();
          if (!$("p-estrattitutti").hidden) await caricaEstrattiTutti();
        } else {
          bpmStato.textContent = r.messaggio || "Verifica il PDF e rileggilo.";
          if (r.saldo_calcolato != null && r.saldo_pdf != null) {
            bpmStato.textContent += " PDF " + euro(r.saldo_pdf) + " · calcolato " + euro(r.saldo_calcolato) + ".";
          }
        }
      }
    } catch (e) {
      azzeraImportazioneBpm();
      bpmStato.textContent = e.message || "Importazione non disponibile.";
    } finally {
      [bpmFile, bpmLeggi, bpmConferma].forEach((e) => { e.disabled = false; });
      bpmInCorso = false;
    }
  }

  async function apriOriginaleStorage(percorso, nome, scarica) {
    const finestra = scarica ? null : window.open("", "_blank");
    try {
      const r = await db.storage.from("archivio-originali").createSignedUrl(percorso, 90, scarica ? {download: nome} : {});
      if (r.error || !r.data?.signedUrl) throw new Error("Originale non disponibile.");
      if (finestra) { finestra.opener = null; finestra.location.href = r.data.signedUrl; }
      else { const a = el("a", {href: r.data.signedUrl, rel: "noopener"}); a.click(); }
    } catch (e) {
      if (finestra) finestra.close();
      avviso(e.message || "Originale non disponibile.");
    }
  }

  let richiestaEstratti = 0;
  async function caricaEstrattiTutti() {
    const richiesta = ++richiestaEstratti;
    avviso("");
    const [{ data: d, error }, originali] = await Promise.all([
      tutteLePagine(() => db.from("estratti_documenti").select("*").order("societa").order("mese").order("al").order("gruppo").order("conto").order("tipo").order("documento_id")),
      tutteLePagine(() => db.from("documenti").select("id,sha256").eq("sottotipo", "lista_movimenti_bpm").order("id")),
    ]);
    if (richiesta !== richiestaEstratti) return;
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    const righe = d || [], c = $("et-corpo");
    const archiviati = new Map((originali.data || []).map((x) => [x.id, "altri/" + x.sha256 + ".pdf"]));
    const ids = [...new Set(righe.map((x) => x.documento_id).filter(Boolean))];
    for (let i = 0; i < ids.length; i += 100) {
      const copie = await db.from("documenti_originali_storage")
        .select("documento_id,percorso").in("documento_id", ids.slice(i, i + 100)).eq("stato", "verificato");
      if (richiesta !== richiestaEstratti) return;
      if (copie.error) { avviso("Stato degli originali verificati temporaneamente non disponibile."); break; }
      for (const copia of copie.data || []) archiviati.set(copia.documento_id, copia.percorso);
    }
    c.replaceChildren();
    const conPdf = (x) => archiviati.has(x.documento_id) || x.drive_id;
    const senza = righe.filter((x) => !conPdf(x)).length;
    c.append(cifreGC([["Estratti", String(righe.length)], ["Con PDF", String(righe.length - senza)], ["Senza PDF", String(senza)]]));
    // Genera estratto conto PayPal del mese, dai dati contabili (movimenti PayPal + fatture pagate associate): funzione paypal_estratto_mese
    const gen = el("details", { class: "card" }, el("summary", { style: "font-weight:700;cursor:pointer" }, "Genera estratto conto PayPal"),
      el("p", { class: "muted" }, "Sceglie un mese e crea un documento dai dati del gestionale: ogni pagamento PayPal con l'addebito sul conto BPM e la fattura pagata (o il motivo se non c'è). Si stampa o si salva in PDF."));
    const adesso = new Date(), meseSel = el("select", { id: "et-mese" });
    for (let a = adesso.getFullYear(), m = adesso.getMonth() + 1; a > 2023 || (a === 2023 && m >= 2); m--) { if (m === 0) { m = 12; a--; } meseSel.append(el("option", { value: a + "-" + String(m).padStart(2, "0") }, ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"][m - 1] + " " + a)); }
    const rigaGen = el("div", { class: "row" }, meseSel, pulsanteGC("Genera estratto conto PayPal", () => generaEstrattoPaypal(meseSel.value)));
    gen.append(rigaGen); c.append(gen);
    const soc = [...new Set(righe.map((x) => x.gruppo + "|" + x.societa))];
    const filtro = el("div", { class: "row" });
    const sel = el("select", {}, el("option", { value: "" }, "Tutte le società"), ...soc.map((k) => el("option", { value: k }, k.split("|")[1] === k.split("|")[0] ? k.split("|")[1] : k.split("|")[1] + " (" + k.split("|")[0] + ")")));
    const anno = el("select", {}, el("option", { value: "" }, "Tutti gli anni"), ...[...new Set(righe.map((x) => String(x.mese).slice(0, 4)))].sort().reverse().map((a) => el("option", { value: a }, a)));
    const soloSenza = el("label", {}, el("input", { type: "checkbox" }), " solo senza PDF");
    filtro.append(sel, anno, soloSenza); c.append(filtro);
    const lista = el("div"); c.append(lista, gen);
    const url = (id, scarica) => scarica ? "https://drive.google.com/uc?export=download&id=" + encodeURIComponent(id) : "https://drive.google.com/file/d/" + encodeURIComponent(id) + "/view";
    function disegna() {
      lista.replaceChildren();
      const f = righe.filter((x) => (!sel.value || x.gruppo + "|" + x.societa === sel.value) && (!anno.value || String(x.mese).startsWith(anno.value)) && (!soloSenza.firstChild.checked || !conPdf(x)));
      const per = new Map(); f.forEach((x) => { const k = x.gruppo + "|" + x.societa; if (!per.has(k)) per.set(k, []); per.get(k).push(x); });
      if (!per.size) { lista.append(el("p", { class: "muted" }, "Nessun estratto con questi filtri.")); return; }
      per.forEach((rr, k) => {
        const det = el("details", {}); if (sel.value || per.size === 1) det.open = true;
        det.append(el("summary", {}, el("b", {}, k.split("|")[1]), (k.split("|")[1] === k.split("|")[0] ? "" : " · " + k.split("|")[0]) + " · " + rr.length + " estratti" + (rr.some((x) => !conPdf(x)) ? " · " + rr.filter((x) => !conPdf(x)).length + " senza PDF" : "")));
        det.append(tabellaGC([
          { t: "Mese", forte: true, v: (x) => String(x.mese).slice(0, 7).split("-").reverse().join("/") },
          { t: "Periodo", v: (x) => data(x.dal) + " – " + data(x.al) },
          { t: "Documento", v: (x) => x.tipo + " · " + x.conto },
          { t: "Dati letti", v: (x) => x.dettaglio },
          { t: "PDF", az: true, v: (x) => archiviati.has(x.documento_id)
            ? el("span", {}, pulsanteGC("Scarica", () => apriOriginaleStorage(archiviati.get(x.documento_id), x.nome_file, true)), " ",
              pulsanteGC("Apri", () => apriOriginaleStorage(archiviati.get(x.documento_id), x.nome_file, false), "small sec"))
            : x.drive_id
              ? el("span", {}, el("a", { class: "btn small", href: url(x.drive_id, true), target: "_blank", rel: "noopener" }, "Scarica"), " ",
                el("a", { class: "btn small sec", href: url(x.drive_id, false), target: "_blank", rel: "noopener" }, "Apri"))
              : etichettaGC("PDF non disponibile", "giallo") },
        ], rr));
        lista.append(det);
      });
    }
    [sel, anno, soloSenza].forEach((e) => e.addEventListener("change", disegna)); disegna();
  }

  // Documento «Estratto conto PayPal» del mese, dai dati contabili (20/11/2026): tutto arriva da paypal_estratto_documento(anno, mese)
  async function generaEstrattoPaypal(valore) {
    avviso("");
    const [anno, mese] = valore.split("-").map(Number);
    const w = window.open("", "_blank");
    const { data: doc, error } = await db.rpc("paypal_estratto_documento", { p_anno: anno, p_mese: mese });
    if (error) { if (w) w.close(); avviso("Lettura non riuscita: " + error.message); return; }
    const righe = (doc && doc.righe) || [], conto = (doc && doc.conto) || {}, uff = doc && doc.ufficiale;
    if (!righe.length) { if (w) w.close(); avviso("Nessun movimento PayPal in questo mese."); return; }
    const NOMI = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"];
    const h = (t) => String(t === null || t === undefined ? "" : t).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    const n2 = (v) => Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
    const dd = (iso) => (iso ? String(iso).slice(8, 10) + "/" + String(iso).slice(5, 7) + "/" + String(iso).slice(0, 4) : "");
    const TRASF = /^(non riconosciuto|codice T0403|Trasferimento)/i;
    const tipoEt = (t) => /^Bonifico bancario sul conto/i.test(t) ? "Caricamento dal conto BPM (Bonifico bancario sul conto PayPal)" : /^Conversione di valuta/i.test(t) ? "Conversione di valuta" : TRASF.test(t) ? "Trasferimento avviato dall'utente" : /^Versamento generico con carta/i.test(t) ? "Versamento generico con carta" : t;
    const fattTxt = (f) => "<b>" + h(f.fornitore) + "</b> n. " + h(f.numero) + " del " + dd(f.data) + ", totale " + n2(f.totale) + " " + h(f.valuta) + (f.estera ? " - fattura estera (" + h(f.iva) + "), inversione contabile" : "");
    const paid = [], senza = [], pagopaL = [], tot = {};
    const corpo = righe.map((x) => {
      const ff = x.fatture || [], imp = Number(x.importo), tar = Number(x.tariffa || 0);
      const t = tot[x.valuta] || (tot[x.valuta] = { inv: 0, ric: 0, trasfAdd: 0, dep: 0, tar: 0, trasf: 0 });
      if (/^Pagamento/i.test(x.tipo)) { if (imp < 0) t.inv += imp; else t.ric += imp; }
      else if (TRASF.test(x.tipo)) t.trasfAdd += imp;
      else if (/^(Bonifico bancario sul conto|Versamento generico con carta|Rimborso|Accredito)/i.test(x.tipo)) t.dep += imp;
      else if (/^Conversione/i.test(x.tipo)) t.trasf += imp;
      t.tar += tar;
      let fcol = ff.map(fattTxt).join("<br>");
      const pp = x.pagopa || [];
      if (ff.length) ff.forEach((f) => paid.push({ f, ora: x.ora, imp: n2(imp) + " " + x.valuta }));
      else if (pp.length) {
        fcol = "<b>Pagamento di verbale PagoPA</b> (non è una fattura): " + pp.map((g) => (g.verbale ? "verbale " + h(g.verbale) : h(g.oggetto || "ricevuta senza numero")) + (g.targa ? ", targa " + h(g.targa) : "") + (g.ente ? ", " + h(g.ente) : "") + (g.conducente ? ", conducente " + h(g.conducente) : "") + " (" + n2(g.importo) + " + " + n2(g.commissione) + " di commissione = " + n2(g.totale) + ")").join(" / ") + (pp.length > 1 ? "<br>Due ricevute con stesso importo e data: da abbinare." : "") + "<br>Ricevuta PagoPA già registrata.";
        pagopaL.push({ ora: x.ora, a: x.descrizione, imp: n2(imp) + " " + x.valuta, d: pp.map((g) => (g.verbale || g.oggetto || "senza numero") + (g.targa ? " " + g.targa : "") + (g.conducente ? " (" + g.conducente + ")" : "")).join(" / ") });
      }
      else if (x.senza_fattura) { fcol = /fattura/i.test(x.senza_fattura) ? h(x.senza_fattura.charAt(0).toUpperCase() + x.senza_fattura.slice(1)) : "Nessuna fattura: " + h(x.senza_fattura); senza.push({ ora: x.ora, a: x.descrizione, imp: n2(imp) + " " + x.valuta, m: x.senza_fattura }); }
      if (x.nota) fcol += (fcol ? "<br>" : "") + "<b>" + h(x.nota) + "</b>";
      const banca = x.banca_mov ? "BPM " + dd(x.banca_data) + ": " + n2(Math.abs(x.banca_importo)) + " (mov. " + x.banca_mov + ")" + ((x.banca_descr || "").match(/SDD CORE: (\S+)/) ? "<br>Mandato SDD " + h((x.banca_descr.match(/SDD CORE: (\S+)/) || [])[1]) : "") : "";
      return "<tr><td>" + h(x.ora) + "</td><td>" + h(tipoEt(x.tipo)) + "</td><td>" + (x.descrizione === tipoEt(x.tipo) ? "" : h(x.descrizione)) + (x.email ? "<br><small>" + h(x.email) + "</small>" : "") + "</td><td>" + h(x.valuta) + "</td><td class=n>" + n2(imp) + "</td><td class=n>" + n2(tar) + "</td><td class=n>" + n2(imp - tar) + "</td><td>" + h(x.transaction_id) + "</td><td>" + banca + "</td><td>" + fcol + "</td></tr>";
    }).join("");
    const valute = Object.keys(tot);
    const rigaAtt = (et, k) => "<tr><td>" + et + "</td>" + valute.map((v) => "<td class=n>" + n2(tot[v][k]) + "</td>").join("") + "</tr>";
    const sIni = uff ? n2(uff.saldo_iniziale) : null, sFin = uff ? n2(uff.saldo_finale) : null;
    const eur = tot.EUR ? (tot.EUR.inv + tot.EUR.ric + tot.EUR.trasfAdd + tot.EUR.dep + tot.EUR.trasf - tot.EUR.tar) : 0;
    const quadra = uff && righe.length === Number(uff.movimenti) && Math.abs(eur - (Number(uff.saldo_finale) - Number(uff.saldo_iniziale))) < 0.005;
    const riepAtt = '<table style="width:auto"><thead><tr><th>Riepilogo attività</th>' + valute.map((v) => "<th>" + h(v) + "</th>").join("") + "</tr></thead><tbody>"
      + "<tr><td>Saldo disponibile iniziale</td>" + valute.map((v) => "<td class=n>" + (uff && v === "EUR" ? sIni : "n.d.") + "</td>").join("") + "</tr>"
      + rigaAtt("Pagamenti ricevuti", "ric") + rigaAtt("Pagamenti inviati", "inv") + rigaAtt("Trasferimenti e addebiti", "trasfAdd") + rigaAtt("Depositi e accrediti", "dep") + rigaAtt("Tariffe", "tar") + rigaAtt("Trasferimenti (conversioni di valuta)", "trasf")
      + "<tr><td>Saldo disponibile finale</td>" + valute.map((v) => "<td class=n>" + (uff && v === "EUR" ? sFin : "n.d.") + "</td>").join("") + "</tr></tbody></table>";
    const paidRighe = paid.map((p) => "<tr><td>" + h(p.f.fornitore) + "</td><td>" + h(p.f.numero) + "</td><td>" + dd(p.f.data) + "</td><td class=n>" + n2(p.f.totale) + " " + h(p.f.valuta) + "</td><td>" + h(String(p.ora).slice(0, 10)) + "</td><td class=n>" + h(p.imp) + "</td></tr>").join("");
    const pagopaRighe = pagopaL.map((p2) => "<tr><td>" + h(String(p2.ora).slice(0, 10)) + "</td><td>" + h(p2.a) + "</td><td class=n>" + h(p2.imp) + "</td><td>" + h(p2.d) + "</td></tr>").join("");
    const senzaRighe = senza.map((s2) => "<tr><td>" + h(String(s2.ora).slice(0, 10)) + "</td><td>" + h(s2.a) + "</td><td class=n>" + h(s2.imp) + "</td><td>" + h(s2.m) + "</td></tr>").join("");
    const titolo = "Estratto conto PayPal - " + NOMI[mese - 1] + " " + anno;
    const rif = (e, v) => "<tr><th>" + e + "</th><td>" + v + "</td></tr>";
    const riferimenti = '<table class="rif" style="width:auto"><tbody>'
      + rif("Codice conto commerciante", h(conto.codice_conto_commerciante || "")) + rif("ID PayPal", h(conto.id_paypal || ""))
      + rif("Intestatario", h((conto.intestatario || "") + ", " + (conto.indirizzo || "")))
      + rif("Gestore", h((conto.gestore || "") + ", " + (conto.sede_gestore || "") + ". " + (conto.registro_imprese_gestore || "")))
      + rif("Addebito sul conto Banco BPM", doc.mandato_sdd ? "Mandato SEPA (SDD): " + h(doc.mandato_sdd) + " - PayPal Europe S.à r.l. et Cie, S.C.A." : "nessun addebito SDD nel mese")
      + rif("Periodo", "dal 01/" + String(mese).padStart(2, "0") + "/" + anno + " al " + new Date(anno, mese, 0).getDate() + "/" + String(mese).padStart(2, "0") + "/" + anno)
      + rif("Estratto ufficiale PayPal", uff ? h(uff.nome_file) + (uff.drive_id ? ' - <a href="https://drive.google.com/file/d/' + encodeURIComponent(uff.drive_id) + '/view">apri su Drive</a>' : "") + "<br>" + (quadra ? "<b>Coerente</b>: " + righe.length + " movimenti come nell'estratto ufficiale e saldo finale = saldo iniziale + movimenti." : "<b>ATTENZIONE: non coincide</b> con l'estratto ufficiale (movimenti " + righe.length + " contro " + uff.movimenti + "): da controllare.") : "non ancora caricato: i movimenti vengono dalle API PayPal")
      + "</tbody></table>";
    const html = '<!doctype html><html lang="it"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>' + h(titolo) + '</title><style>'
      + '@page{size:A4 landscape;margin:10mm}body{font-family:Arial,Helvetica,sans-serif;font-size:10.5px;color:#111;margin:12px}h1{font-size:18px;margin:0 0 4px}h3{font-size:13px;margin:14px 0 4px}p{margin:3px 0}small{color:#444}'
      + 'table{border-collapse:collapse;width:100%;margin:4px 0}th,td{border:1px solid #999;padding:3px 5px;vertical-align:top;text-align:left}th{background:#1f4e78;color:#fff}td.n{text-align:right;white-space:nowrap}'
      + '.rif th{background:#dde8f3;color:#111;white-space:nowrap}.verde th{background:#e2efda;color:#111}.giallo th{background:#fff2cc;color:#111}.az{margin:10px 0}.az button{font-size:16px;padding:10px 16px}@media print{.az{display:none}}</style></head><body>'
      + '<div class="az"><button onclick="window.print()">Stampa / Salva come PDF</button></div>'
      + '<h1>' + h(titolo) + ' con le fatture pagate</h1><p>Generato il ' + new Date().toLocaleDateString("it-IT") + ' dal gestionale ImpresaSemplice, dai dati contabili.</p>' + riferimenti
      + '<p>Non è il PDF ufficiale di PayPal: è l\'estratto fatto dai dati contabili del gestionale (movimenti PayPal, addebiti sul conto Banco BPM, fatture collegate). Per ogni pagamento si vede l\'addebito sul conto BPM e la fattura pagata; se non c\'è la fattura è scritto il motivo.</p>'
      + '<h3>Riepilogo</h3>' + riepAtt
      + '<h3>Cronologia transazioni</h3><table><thead><tr><th>Data e ora</th><th>Descrizione</th><th>Nome \\ Email</th><th>Val.</th><th>Lordo</th><th>Tariffa</th><th>Netto</th><th>ID PayPal</th><th>Addebito in banca (BPM)</th><th>Fattura pagata / nota</th></tr></thead><tbody>' + corpo + '</tbody></table>'
      + '<h3>Fatture pagate con PayPal in questo mese: ' + paid.length + '</h3>' + (paid.length ? '<table class="verde"><thead><tr><th>Fornitore</th><th>Numero</th><th>Data fattura</th><th>Totale fattura</th><th>Pagata il</th><th>Importo PayPal</th></tr></thead><tbody>' + paidRighe + '</tbody></table>' : '<p>Nessuna fattura collegata.</p>')
      + '<h3>Pagamenti di verbali e tributi PagoPA (ricevute già registrate): ' + pagopaL.length + '</h3>' + (pagopaL.length ? '<table class="verde"><thead><tr><th>Pagato il</th><th>Tramite</th><th>Importo</th><th>Verbale, targa e conducente</th></tr></thead><tbody>' + pagopaRighe + '</tbody></table>' : '<p>Nessuno.</p>')
      + '<h3>Pagamenti PayPal senza fattura collegata: ' + senza.length + '</h3>' + (senza.length ? '<table class="giallo"><thead><tr><th>Pagato il</th><th>A chi</th><th>Importo</th><th>Perché senza fattura</th></tr></thead><tbody>' + senzaRighe + '</tbody></table>' : '<p>Tutti i pagamenti hanno una fattura.</p>')
      + '<p><small>' + h((conto.gestore || "") + ", " + (conto.sede_gestore || "") + ". " + (conto.registro_imprese_gestore || "")) + '</small></p></body></html>';
    const url = URL.createObjectURL(new Blob([html], { type: "text/html;charset=utf-8" }));
    if (w) { w.location.href = url; avviso("Documento aperto in una nuova scheda: usa «Stampa / Salva come PDF»."); }
    else { const c = $("et-corpo"); c.prepend(el("p", {}, el("a", { class: "btn", href: url, target: "_blank", rel: "noopener" }, "Apri l'estratto di " + NOMI[mese - 1] + " " + anno))); avviso("Il browser ha bloccato la nuova scheda: tocca «Apri l'estratto»."); }
  }

