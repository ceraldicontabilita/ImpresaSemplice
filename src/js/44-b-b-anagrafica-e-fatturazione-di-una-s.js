  // ── B&B · anagrafica e fatturazione di una struttura ──
  function editorAnagrafica(st) {
    const ex = bbExtra[st.struttura_id] || {};
    const d = el("details", { style: "grid-column:1/-1" });
    d.append(el("summary", {}, "Dati e fatturazione"));
    const campi = [
      ["referente", "Referente", st.referente, "text", null],
      ["telefono", "Telefono (WhatsApp)", st.telefono, "tel", null],
      ["email", "Email", st.email, "email", null],
      ["partita_iva", "Partita IVA", st.partita_iva, "text", "numeric"],
      ["codice_destinatario", "Codice destinatario (7 caratteri)", ex.codice_destinatario, "text", null],
      ["pec", "PEC", ex.pec, "email", null],
      ["indirizzo", "Indirizzo", st.indirizzo, "text", null],
      ["note", "Note", ex.note, "text", null],
    ];
    const f = {};
    const g = el("div", { class: "inv", style: "grid-template-columns:1fr 1fr" });
    campi.forEach(([k, etichetta, v, tipo, modo]) => {
      const a = { type: tipo, placeholder: etichetta, "aria-label": etichetta, value: v || "" };
      if (modo) a.inputmode = modo;
      if (k === "indirizzo" || k === "note") a.style = "grid-column:1/-1";
      f[k] = el("input", a); g.append(f[k]);
    });
    const salva = el("button", { class: "btn small", type: "button", style: "grid-column:1/-1" }, "Salva i dati");
    salva.addEventListener("click", async () => {
      salva.disabled = true;
      const a = await db.rpc("bb_struttura_aggiorna_anagrafica", { p_id: st.struttura_id, p_referente: f.referente.value, p_email: f.email.value, p_telefono: f.telefono.value,
        p_partita_iva: f.partita_iva.value, p_indirizzo: f.indirizzo.value, p_note: f.note.value });
      if (a.error) { avviso("Dati non salvati: " + a.error.message); salva.disabled = false; return; }
      const b = await db.rpc("bb_struttura_fiscali", { p_id: st.struttura_id, p_codice_destinatario: f.codice_destinatario.value, p_pec: f.pec.value });
      if (b.error) { avviso("Dati non salvati: " + b.error.message); salva.disabled = false; return; }
      avviso("Dati salvati.", true);
      await caricaBbStrutture();
    });
    g.append(salva);
    d.append(g, el("p", { class: "muted" }, "Codice destinatario e PEC servono per la fattura della struttura. La regola su fattura o scontrino delle ricariche è in attesa della commercialista."));
    return d;
  }

  const bbOraIt = (iso) => iso ? new Date(iso).toLocaleString("it-IT", { timeZone: "Europe/Rome", day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }) : "";
  const bbOggi = () => new Date().toLocaleDateString("sv-SE", { timeZone: "Europe/Rome" });
  const bbNaturale = (a, b) => String(a).localeCompare(String(b), "it", { numeric: true });
  const bbCopia = async (testo, bottone) => { try { await navigator.clipboard.writeText(testo); if (bottone) bottone.textContent = "Copiato"; } catch { window.prompt("Copia il testo", testo); } };

