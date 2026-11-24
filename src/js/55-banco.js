  // ── Banco: lettura del QR ospite ──
  let bancoOccupato = false, bancoVideo = null, bancoCicli = 0;
  async function caricaBbBanco() {
    avviso("");
    const letture = await db.from("bb_voucher").select("codice,camera,importo,servizio,supplemento,usato_il,struttura:bb_strutture(nome)").eq("stato", "usato").order("usato_il", { ascending: false }).limit(30);
    const l = $("lista-bn"); l.replaceChildren();
    if (letture.error) { avviso("Lettura non riuscita: " + letture.error.message); return; }
    if ((letture.data || []).length) l.append(tabellaGC([
      { t: "Struttura", forte: true, v: (x) => (x.struttura && x.struttura.nome) || "–" },
      { t: "Camera", v: (x) => x.camera + (x.servizio === "tavolo" ? " · al tavolo" : "") },
      { t: "Quando", v: (x) => new Date(x.usato_il).toLocaleString("it-IT") },
      { t: "Codice", v: (x) => x.codice },
      { t: "Importo", n: true, v: (x) => el("b", {}, euro(x.importo)) },
    ], letture.data));
    if (!(letture.data || []).length) l.append(el("p", { class: "muted" }, "Nessuna lettura ancora."));
    $("bn-camera").hidden = !("BarcodeDetector" in window) || !(navigator.mediaDevices && navigator.mediaDevices.getUserMedia);
  }
  function mostraAsportoBanco(a) {
    const box = $("bn-esito"); box.style.display = "grid";
    if (a.esito === "sconosciuto") { box.className = "inv rosso"; box.replaceChildren(el("span", { class: "f" }, "QR non riconosciuto"), el("span", { class: "m", style: "grid-column:1/-1" }, "Controlla il codice e riprova.")); return; }
    const quando = a.giorno ? new Date(a.giorno + "T12:00:00").toLocaleDateString("it-IT") + " " + String(a.ora).slice(0, 5) : "";
    if (a.esito !== "ordinato") {
      box.className = "inv giallo"; box.replaceChildren(el("span", { class: "f" }, ({ consegnato: "Asporto già ritirato", annullato: "Ordine annullato", non_ritirato: "Ordine scaduto (non ritirato)" })[a.esito] || a.esito),
        el("span", { class: "m", style: "grid-column:1/-1" }, (a.struttura || "") + " · ritiro " + quando + " · nessun credito scalato adesso")); return;
    }
    box.className = "inv"; box.replaceChildren(el("span", { class: "f" }, "Asporto · " + (a.struttura || "")), el("span", { class: "a" }, euro(a.impegnato)), el("span", { class: "m", style: "grid-column:1/-1" }, "Ritiro " + quando + ". Indica quanto viene consegnato (di default tutto):"));
    const campi = [];
    a.righe.forEach((r) => {
      const i = el("input", { type: "text", inputmode: "numeric", value: String(r.quantita), "aria-label": "Quantità consegnata di " + r.nome, style: "width:90px" });
      const riga = el("div", { style: "grid-column:1/-1;display:flex;gap:8px;align-items:center" }, el("span", { style: "flex:1" }, r.nome + " · " + euro(r.prezzo) + " (ordinati " + r.quantita + ")"), i);
      box.append(riga); campi.push([r, i]);
    });
    const tot = el("span", { class: "m", style: "grid-column:1/-1" }); box.append(tot);
    const q = ([r, i]) => Math.min(r.quantita, Math.max(0, Math.floor(Number(i.value) || 0)));
    const calcola = () => { const t = campi.reduce((x, c) => x + q(c) * Number(c[0].prezzo), 0); tot.textContent = "Si addebita " + euro(t) + " su " + euro(a.impegnato) + (t < Number(a.impegnato) ? " · la differenza torna nel credito dell'albergo" : ""); };
    campi.forEach((c) => c[1].addEventListener("input", calcola)); calcola();
    const ok = el("button", { type: "button", class: "btn", style: "grid-column:1/-1" }, "Conferma la consegna");
    ok.addEventListener("click", async () => {
      ok.disabled = true;
      try {
        const x = await chiamaFunzione("bb-banco", { azione: "asporto_consegna", codice: a.codice, consegnate: campi.map((c) => ({ riga_id: c[0].id, quantita: q(c) })) });
        box.className = "inv"; box.replaceChildren(el("span", { class: "f" }, x.esito === "consegnato" ? "✔ Consegnato" : "Già gestito"),
          el("span", { class: "m", style: "grid-column:1/-1" }, x.esito === "consegnato" ? "Addebitati " + euro(x.addebitato) + (x.tornano > 0 ? " · tornano " + euro(x.tornano) + " nel credito (l'albergatore è avvisato)" : "") : "Questo ordine era già stato consegnato: nessun addebito in più."));
      } catch (err) { avviso("Consegna non riuscita: " + err.message); ok.disabled = false; }
    });
    box.append(ok);
  }
  async function leggiBanco(codice) {
    if (bancoOccupato) return; bancoOccupato = true;
    const box = $("bn-esito"); box.style.display = "grid"; box.className = "inv"; box.replaceChildren(el("span", { class: "f" }, "Leggo…"));
    try {
      if (/^BBA:/i.test(codice.trim())) { mostraAsportoBanco(await chiamaFunzione("bb-banco", { azione: "asporto_apri", codice })); bancoOccupato = false; $("bn-codice").value = ""; return; }
      const e = await chiamaFunzione("bb-banco", { codice });
      if (e.esito === "sconosciuto") { const a = await chiamaFunzione("bb-banco", { azione: "asporto_apri", codice }); if (a.esito !== "sconosciuto") { mostraAsportoBanco(a); bancoOccupato = false; $("bn-codice").value = ""; return; } }
      const nomeStr = (e.struttura || "") + (e.camera ? " · camera " + e.camera : "") + (e.scelta ? " · " + e.scelta : "");
      if (e.esito === "consumato") { box.className = "inv"; box.replaceChildren(el("span", { class: "f" }, "✔ Consegna: " + (e.scelta || "la colazione")), el("span", { class: "a" }, euro(e.importo)), el("span", { class: "m", style: "grid-column:1/-1" }, nomeStr + " · credito scalato")); }
      else if (e.esito === "usato") { box.className = "inv giallo"; box.replaceChildren(el("span", { class: "f" }, "Già usato"), el("span", { class: "m", style: "grid-column:1/-1" }, nomeStr + " · questo QR non vale più: nessun credito scalato")); }
      else if (e.esito === "annullato") { box.className = "inv giallo"; box.replaceChildren(el("span", { class: "f" }, "QR annullato"), el("span", { class: "m", style: "grid-column:1/-1" }, nomeStr + " · l'albergatore lo ha annullato: non consegnare")); }
      else { box.className = "inv rosso"; box.replaceChildren(el("span", { class: "f" }, "QR non riconosciuto"), el("span", { class: "m", style: "grid-column:1/-1" }, "Controlla il codice e riprova.")); }
    } catch (err) { box.className = "inv rosso"; box.replaceChildren(el("span", { class: "f" }, "Lettura non riuscita"), el("span", { class: "m", style: "grid-column:1/-1" }, err.message)); }
    $("bn-codice").value = ""; bancoOccupato = false;
    await caricaBbBanco();
  }
  $("bn-pin-salva").addEventListener("click", async () => {
    const pin = $("bn-pin").value.trim(); if (!/^\d{6}$/.test(pin)) { avviso("Il PIN è di 6 cifre."); return; }
    const { error } = await db.rpc("bb_banco_imposta_pin", { p_pin: pin });
    if (error) { avviso("PIN non impostato: " + error.message); return; }
    $("bn-pin").value = ""; avviso("PIN del banco impostato. I tablet già collegati devono rimetterlo.");
  });
  $("bn-leggi").addEventListener("click", () => { const c = $("bn-codice").value.trim(); if (c) leggiBanco(c); });
  $("bn-codice").addEventListener("keydown", (e) => { if (e.key === "Enter") $("bn-leggi").click(); });
  function fermaFotocamera() { if (bancoVideo) { bancoVideo.getTracks().forEach((t) => t.stop()); bancoVideo = null; } $("bn-video").hidden = true; $("bn-camera").textContent = "Leggi con la fotocamera"; }
  $("bn-camera").addEventListener("click", async () => {
    if (bancoVideo) { fermaFotocamera(); return; }
    try {
      bancoVideo = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "environment" } });
      const v = $("bn-video"); v.srcObject = bancoVideo; v.hidden = false; await v.play(); $("bn-camera").textContent = "Chiudi la fotocamera";
      const rilevatore = new BarcodeDetector({ formats: ["qr_code"] });
      const ciclo = async () => {
        if (!bancoVideo) return;
        try { const r = await rilevatore.detect(v); if (r.length && !bancoOccupato) { const testo = r[0].rawValue || ""; if (/^BB[QA]:/i.test(testo)) { fermaFotocamera(); await leggiBanco(testo); return; } } } catch { /* riprova */ }
        setTimeout(ciclo, 250);
      };
      ciclo();
    } catch (e) { avviso("Fotocamera non disponibile: " + e.message + ". Puoi scrivere il codice a mano."); fermaFotocamera(); }
  });

