  // ── HR: Missioni ──
  let hmPers = [], hmLista = [], hmSoloAperte = true, hmMod = null;
  async function caricaHrMiss() {
    avviso("");
    const [pe, mi] = await Promise.all([db.from("anagrafica_collaboratori").select("id,nominativo,attivo").order("nominativo").limit(500), db.from("missioni").select("*").order("dal", { ascending: false }).order("id", { ascending: false }).limit(500)]);
    const err = pe.error || mi.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    hmPers = pe.data || []; hmLista = mi.data || []; disegnaHrMiss();
  }
  const hmNome = (id) => { const x = hmPers.find((p) => p.id === id) || {}; return x.nominativo || "—"; };
  function disegnaHrMiss() {
    const box = $("hm-corpo"); box.replaceChildren(); const m = hmMod;
    box.append(el("p", {class:"muted"}, "Le missioni salvate compaiono nel Foglio presenze e nel riepilogo per il consulente. Le programmate restano da confermare; le concluse sono distinte dalle annullate."), pulsanteGC("Apri presenze e riepilogo",()=>vaiA("s11/presenze"),"sec"));
    const pers = el("select", { "aria-label": "Persona" }, el("option", { value: "" }, "Scegli una persona"), ...hmPers.filter((p) => p.attivo || (m && m.dipendente_id === p.id)).map((p) => el("option", { value: p.id }, p.nominativo))); pers.value = m ? m.dipendente_id : "";
    const dove = el("input", { type: "text", value: m ? m.destinazione : "", placeholder: "Per esempio Roma, fiera", autocomplete: "off", "aria-label": "Dove" }), motivo = el("input", { type: "text", value: m && m.motivo ? m.motivo : "", placeholder: "Facoltativo", autocomplete: "off", "aria-label": "Motivo" });
    const dal = el("input", { type: "date", value: m ? m.dal : hrOggi(), "aria-label": "Dal" }), al = el("input", { type: "date", value: m ? m.al : hrOggi(), "aria-label": "Al" });
    const spese = el("input", { type: "text", inputmode: "decimal", value: m && m.spese !== null ? String(m.spese).replace(".", ",") : "", placeholder: "Euro, facoltativo", autocomplete: "off", "aria-label": "Spese" }), nota = el("input", { type: "text", value: m && m.nota ? m.nota : "", placeholder: "Facoltativa", autocomplete: "off", "aria-label": "Nota" });
    dal.addEventListener("change", () => { if (al.value < dal.value) al.value = dal.value; });
    const salva = el("button", { type: "button" }, m ? "Salva le modifiche" : "Salva la missione");
    salva.addEventListener("click", async () => {
      if (!pers.value) { avviso("Scegli la persona."); return; } if (!dove.value.trim()) { avviso("Scrivi dove va."); return; } if (!dal.value || !al.value || al.value < dal.value) { avviso("Controlla le date."); return; }
      const sp = spese.value.trim() ? Number(spese.value.replace(",", ".")) : null; if (sp !== null && !(sp >= 0)) { avviso("Le spese non sono valide."); return; }
      salva.disabled = true; const r = await db.rpc("missione_salva", { p_id: m ? m.id : null, p_dip: pers.value, p_dal: dal.value, p_al: al.value, p_destinazione: dove.value, p_motivo: motivo.value, p_spese: sp, p_nota: nota.value });
      if (r.error) { salva.disabled = false; avviso("Non salvata: " + r.error.message); return; } hmMod = null; await caricaHrMiss();
    });
    const riga = el("div", { class: "row", style: "margin-top:10px" }, salva); if (m) { const an = el("button", { type: "button", class: "sec" }, "Lascia stare"); an.addEventListener("click", () => { hmMod = null; disegnaHrMiss(); }); riga.append(an); }
    const modulo = el("details", {class:"card modulo-compatto", id:"hm-modulo"}, el("summary",{},m ? "Modifica la missione" : "Nuova missione"));
    modulo.open = Boolean(m);
    modulo.append(el("div", { class: "hp-forma card" }, el("label", {}, "Persona"), pers, el("label", {}, "Dove"), dove,
      el("div", { class: "hp-barra" }, el("div", {}, el("label", {}, "Dal"), dal), el("div", {}, el("label", {}, "Al"), al)), el("label", {}, "Motivo"), motivo, el("label", {}, "Spese (euro)"), spese, el("label", {}, "Nota"), nota, riga));
    box.append(modulo);
    const lab = el("label", { style: "display:flex;align-items:center;gap:8px;margin:6px 0;font-size:1rem" }), cb = el("input", { type: "checkbox", style: "width:auto;min-height:0" });
    cb.checked = hmSoloAperte; cb.addEventListener("change", () => { hmSoloAperte = cb.checked; disegnaHrMiss(); }); lab.append(cb, "Solo le missioni programmate"); box.append(lab);
    const lista = hmLista.filter((x) => !hmSoloAperte || x.stato === "programmata");
    if (!lista.length) { box.append(el("p", { class: "muted" }, hmSoloAperte ? "Nessuna missione programmata." : "Nessuna missione.")); return; }
    const stato = async (x, s) => { const r = await db.rpc("missione_stato", { p_id: x.id, p_stato: s }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrMiss(); };
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => hmNome(x.dipendente_id) }, { t: "Dove", v: (x) => x.destinazione }, { t: "Periodo", v: (x) => (x.dal === x.al ? hrData(x.dal) : hrData(x.dal) + " - " + hrData(x.al)) },
      { t: "Motivo", v: (x) => x.motivo || "—" }, { t: "Spese", n: true, v: (x) => (x.spese !== null && x.spese !== undefined ? euro(x.spese) : "—") },
      { t: "Stato", v: (x) => etichettaGC(x.stato, x.stato === "conclusa" ? "fatto" : x.stato === "programmata" ? "info" : "neutro") },
      { t: "Azioni", az: true, v: (x) => { const w = el("span", {}); w.append(pulsanteGC("Modifica", () => { hmMod = x; disegnaHrMiss(); window.scrollTo({ top: 0 }); }, "small sec"));
        if (x.stato === "programmata") w.append(" ", pulsanteGC("Conclusa", () => stato(x, "conclusa"), "small"));
        if (x.stato !== "annullata") w.append(" ", pulsanteGC("Annulla", () => { if (confirm("Annullare questa missione? Se è già stata comunicata, invia al consulente il riepilogo aggiornato.")) stato(x, "annullata"); }, "small sec")); return w; } },
    ], lista));
  }
