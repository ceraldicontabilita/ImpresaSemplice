  // ── B&B · camere ──
  async function caricaBbCamere() {
    avviso("");
    const [st, ca] = await Promise.all([db.from("bb_strutture").select("id,nome").order("nome"), db.from("bb_camere").select("id,struttura_id,nome,ospiti,attiva,nota").order("nome")]);
    if (st.error || ca.error) { avviso("Lettura non riuscita: " + (st.error || ca.error).message); return; }
    const sel = $("bc-struttura"), prima = sel.value; sel.replaceChildren();
    (st.data || []).forEach((s) => sel.append(el("option", { value: s.id }, s.nome)));
    if (prima) sel.value = prima;
    const l = $("lista-bc"); l.replaceChildren();
    (st.data || []).forEach((s) => {
      const mie = (ca.data || []).filter((c) => c.struttura_id === s.id).sort((a, b) => bbNaturale(a.nome, b.nome));
      const box = el("div", { class: "inv", style: "grid-template-columns:1fr" });
      box.append(el("span", { class: "f" }, s.nome + " · " + mie.filter((c) => c.attiva).length + " camere attive"));
      mie.forEach((c) => {
        const r = el("div", { class: "m", style: "display:flex;gap:8px;align-items:center;justify-content:space-between;padding:4px 0" });
        const t = el("span", {}, "Camera " + c.nome + " · " + c.ospiti + " ospiti"); if (!c.attiva) t.append(el("span", { class: "tag" }, "disattivata"));
        const b = el("button", { class: "btn small", type: "button" }, c.attiva ? "Disattiva" : "Riattiva");
        b.addEventListener("click", async () => {
          const { error } = await db.rpc("bb_camera_attiva", { p_id: c.id, p_attiva: !c.attiva });
          if (error) { avviso("Non salvato: " + error.message); return; }
          await caricaBbCamere();
        });
        r.append(t, b); box.append(r);
      });
      if (!mie.length) box.append(el("span", { class: "m" }, "Nessuna camera: l'albergatore scrive la camera a mano."));
      l.append(box);
    });
    if (!(st.data || []).length) l.append(el("p", { class: "muted" }, "Nessuna struttura."));
  }
  $("bc-aggiungi").addEventListener("click", async () => {
    const nome = $("bc-nome").value.trim();
    if (!$("bc-struttura").value) { avviso("Scegli la struttura."); return; }
    if (!nome) { avviso("Scrivi la camera."); return; }
    const ospiti = parseInt($("bc-ospiti").value.trim(), 10) || 2;
    const { error } = await db.rpc("bb_camera_salva", { p_struttura: $("bc-struttura").value, p_nome: nome, p_ospiti: ospiti, p_nota: null });
    if (error) { avviso("Camera non salvata: " + error.message); return; }
    $("bc-nome").value = ""; $("bc-ospiti").value = "";
    await caricaBbCamere();
  });

