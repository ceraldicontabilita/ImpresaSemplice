  // ── Vendite al banco: mandati − venduti = scarto ──
  let bvRicette = [];
  async function caricaBancoV() {
    avviso(""); if (!$("bv-data").value) $("bv-data").value = oggiRoma();
    const r = await db.from("ricette").select("id,nome,semilavorato,nascosta").order("nome").limit(800); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    bvRicette = (r.data || []).filter((x) => !x.semilavorato && !x.nascosta); const dl = $("bv-ricette"); dl.replaceChildren(); bvRicette.forEach((x) => dl.append(el("option", { value: x.nome }))); await disegnaBancoV();
  }
  async function disegnaBancoV() {
    const d = $("bv-data").value; const l = $("bv-lista"); l.replaceChildren(); if (!d) return;
    const r = await db.from("banco_giornata_elenco").select("*").eq("data", d).order("ricetta"); if (r.error) { avviso("Lettura non riuscita: " + r.error.message); return; }
    const inv = await db.from("banco_invii").select("*").eq("data", d).is("annullato_il", null).order("id");
    if (!(r.data || []).length) l.append(el("p", { class: "muted" }, "Nessun invio al banco in questo giorno. Le produzioni «al banco» compaiono da sole; per il resto usa «Manda al banco»."));
    (r.data || []).forEach((x) => {
      const c = el("div", { class: "inv" + (x.chiuso ? "" : " giallo") }); c.append(el("span", { class: "f" }, x.ricetta), el("span", { class: "a" }, prNum(x.mandati) + " " + x.unita + " mandati"));
      if (x.chiuso) c.append(el("span", { class: "m", style: "grid-column:1/-1" }, "Venduti " + prNum(x.venduti) + " · scarto " + prNum(x.scarto) + " " + x.unita + (x.mandati > 0 ? " (" + Math.round((x.scarto / x.mandati) * 100) + "%)" : "") + (x.nota ? " · " + x.nota : "")));
      const q = el("input", { type: "text", inputmode: "decimal", value: x.chiuso ? prNum(x.venduti) : "", placeholder: "Venduti", "aria-label": "Venduti", style: "width:100px;min-height:40px" });
      const reg = async (n) => { const { data: j, error } = await db.rpc("banco_chiusura_registra", { p_data: d, p_ricetta: x.ricetta_id, p_unita: x.unita, p_venduti: n, p_nota: null }); if (error) { avviso(error.message); return; } avviso("Registrato: venduti " + prNum(j.venduti) + ", scarto " + prNum(j.scarto) + " " + x.unita + ".", true); await disegnaBancoV(); };
      const b = el("button", { type: "button", class: "small" }, x.chiuso ? "Correggi" : "Registra venduti"); b.addEventListener("click", () => { const n = Number(q.value.replace(",", ".")); if (q.value.trim() === "" || !(n >= 0)) { avviso("Scrivi quanti ne hai venduti."); return; } reg(n); });
      const t = el("button", { type: "button", class: "small sec" }, "Tutti venduti"); t.addEventListener("click", () => reg(Number(x.mandati)));
      c.append(el("div", { class: "row", style: "grid-column:1/-1;justify-content:flex-start;align-items:center" }, q, el("span", { class: "m" }, x.unita), b, t)); l.append(c);
    });
    (inv.data || []).forEach((x) => { const nm = (bvRicette.find((y) => y.id === x.ricetta_id) || { nome: "prodotto" }).nome; const c = el("div", { class: "m" }, "Passaggio manuale: " + nm + " · " + prNum(x.quantita) + " " + x.unita + " (" + x.origine + ") "); const a = el("button", { type: "button", class: "small sec" }, "Annulla"); a.addEventListener("click", async () => { const m = window.prompt("Perché annulli il passaggio?"); if (!m || !m.trim()) return; const { error } = await db.rpc("banco_invio_annulla", { p_id: x.id, p_motivo: m }); if (error) { avviso(error.message); return; } await disegnaBancoV(); }); c.append(a); l.append(c); });
  }
  $("bv-data").addEventListener("change", disegnaBancoV);
  $("bv-oggi").addEventListener("click", () => { $("bv-data").value = oggiRoma(); disegnaBancoV(); });
  $("bv-ieri").addEventListener("click", () => { const d = new Date(oggiRoma() + "T12:00:00"); d.setDate(d.getDate() - 1); $("bv-data").value = d.toISOString().slice(0, 10); disegnaBancoV(); });
  $("bv-manda").addEventListener("click", async () => {
    const x = bvRicette.find((y) => y.nome.toLowerCase() === $("bv-cerca").value.trim().toLowerCase()); const n = Number($("bv-q").value.replace(",", "."));
    if (!x) { avviso("Scegli il prodotto dall'elenco."); return; } if (!(n > 0)) { avviso("Scrivi la quantità."); return; }
    const { error } = await db.rpc("banco_invia", { p_ricetta: x.id, p_quantita: n, p_unita: $("bv-u").value, p_data: $("bv-data").value, p_origine: "riserve", p_chiave: crypto.randomUUID() });
    if (error) { avviso(error.message); return; } $("bv-cerca").value = ""; $("bv-q").value = ""; avviso("Mandato al banco.", true); await disegnaBancoV();
  });

