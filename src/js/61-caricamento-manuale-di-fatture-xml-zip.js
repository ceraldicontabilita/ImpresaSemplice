  // ── Caricamento manuale di fatture XML / ZIP (funzione fatture-carica) ──
  const bytesInBase64 = (buf) => { let b = ""; const u = new Uint8Array(buf); for (let i = 0; i < u.length; i += 0x8000) b += String.fromCharCode.apply(null, u.subarray(i, i + 0x8000)); return btoa(b); };
  $("fc-avvia").addEventListener("click", async () => {
    const files = [...$("fc-file").files]; const out = $("fc-esito");
    if (!files.length) { out.textContent = "Scegli almeno un file XML o ZIP."; return; }
    $("fc-avvia").disabled = true; out.textContent = "Preparo i file…";
    try {
      const voci = [];
      for (const f of files) {
        if (/\.zip$/i.test(f.name)) {
          if (!window.JSZip) throw new Error("lettore ZIP non caricato: ricaricate la pagina");
          const z = await window.JSZip.loadAsync(await f.arrayBuffer());
          for (const nome of Object.keys(z.files)) { if (z.files[nome].dir || !/\.xml$/i.test(nome)) continue; voci.push({ nome: nome.split("/").pop(), leggi: () => z.files[nome].async("arraybuffer") }); }
        } else voci.push({ nome: f.name, leggi: () => f.arrayBuffer() });
      }
      if (!voci.length) { out.textContent = "Nessun file XML trovato."; $("fc-avvia").disabled = false; return; }
      const nuoveImpronte = new Set();
      const conteggio = {}; const problemi = []; let fatti = 0;
      for (let i = 0; i < voci.length; i += 4) {
        const gruppo = await Promise.all(voci.slice(i,i+4).map(async v => {
          const bytes = await v.leggi();
          const digest = new Uint8Array(await crypto.subtle.digest("SHA-256",bytes));
          const impronta = Array.from(digest,b => b.toString(16).padStart(2,"0")).join("");
          return {nome:v.nome,base64:bytesInBase64(bytes),impronta};
        }));
        const r = await chiamaFunzione("fatture-carica", {file:gruppo.map(({nome,base64}) => ({nome,base64}))});
        (r.esiti || []).forEach((e, indice) => {
          conteggio[e.esito] = (conteggio[e.esito] || 0) + 1;
          if (e.esito === "letto" && gruppo[indice]) nuoveImpronte.add(gruppo[indice].impronta);
          if (!["letto","gia_presente"].includes(e.esito) && e.motivo) problemi.push(e.nome + ": " + e.motivo);
        });
        fatti += gruppo.length; out.textContent = "Letti " + fatti + " di " + voci.length + "…";
      }
      out.textContent = voci.length + " file: " + Object.entries(conteggio).map(([k, n]) => n + " " + k.replace(/_/g, " ")).join(", ") + "." + (problemi.length ? " Da vedere: " + problemi.slice(0, 5).join(" · ") + (problemi.length > 5 ? " (+" + (problemi.length - 5) + ")" : "") : "");
      await caricaMesi();
      if (nuoveImpronte.size) {
        const {data:pendenti,error} = await db.rpc("lotti_pendenti_import",{p_impronte:[...nuoveImpronte]});
        if (error) out.append(" Impossibile verificare i prodotti da decidere. Apri Fornitori e dizionario.");
        else if (lista(pendenti).length) {
          const apri = pulsanteGC("Decidi i prodotti di queste fatture (" + pendenti.length + ")", () => {
            asImportati = new Set(pendenti);
            ricorda("associa_modo","prodotti"); location.hash = "#/s14/associa";
          }, "small");
          out.append(" ",apri);
        }
      }
    } catch (err) { out.textContent = "Non riuscito: " + err.message; }
    $("fc-avvia").disabled = false;
  });

