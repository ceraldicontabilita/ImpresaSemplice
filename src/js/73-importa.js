  // ── Importa: fatture XML / ZIP (stessa funzione fatture-carica, con esito per file) ──
  let imLegato = false;
  function caricaImporta() {
    if (!imLegato) { imLegato = true; $("im-avvia").onclick = importaFatture; }
  }
  async function importaFatture() {
    const files = [...$("im-file").files]; const out = $("im-esito"); const btn = $("im-avvia");
    if (!files.length) { out.textContent = "Scegli almeno un file XML o ZIP."; return; }
    btn.disabled = true; out.textContent = "Preparo i file…";
    try {
      const voci = [];
      for (const f of files) {
        if (/\.zip$/i.test(f.name)) {
          if (!window.JSZip) throw new Error("lettore ZIP non caricato: ricaricate la pagina");
          const z = await window.JSZip.loadAsync(await f.arrayBuffer());
          for (const nome of Object.keys(z.files)) { if (z.files[nome].dir || !/\.xml$/i.test(nome)) continue; voci.push({ nome: nome.split("/").pop(), leggi: () => z.files[nome].async("arraybuffer") }); }
        } else voci.push({ nome: f.name, leggi: () => f.arrayBuffer() });
      }
      if (!voci.length) { out.textContent = "Nessun file XML trovato."; return; }
      const conteggio = {}; const problemi = []; let fatti = 0;
      for (let i = 0; i < voci.length; i += 4) {
        const gruppo = await Promise.all(voci.slice(i, i + 4).map(async (v) => ({ nome: v.nome, base64: bytesInBase64(await v.leggi()) })));
        const r = await chiamaFunzione("fatture-carica", { file: gruppo });
        (r.esiti || []).forEach((e) => { conteggio[e.esito] = (conteggio[e.esito] || 0) + 1; if (!["letto", "gia_presente"].includes(e.esito) && e.motivo) problemi.push(e.nome + ": " + e.motivo); });
        fatti += gruppo.length; out.textContent = "Letti " + fatti + " di " + voci.length + "…";
      }
      out.textContent = voci.length + " file: " + Object.entries(conteggio).map(([k, n]) => n + " " + k.replace(/_/g, " ")).join(", ") + "." + (problemi.length ? " Da vedere: " + problemi.slice(0, 5).join(" · ") : "");
    } catch (err) { out.textContent = "Non riuscito: " + err.message; }
    btn.disabled = false;
  }

