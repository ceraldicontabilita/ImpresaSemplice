  // ── 770 ───────────────────────────────────────────────────────────────────
  let dich770 = [];
  const COLORE_770 = { "pagato": "info", "in ritardo, ravveduto": "giallo", "in ritardo senza ravvedimento": "rosso", "non versato": "rosso", "F24 non trovato": "rosso", "F24 con periodo diverso": "giallo", "F24 non ancora scaricato": "" };
  async function carica770() {
    const { data: d, error } = await db.from("dichiarazioni_770_elenco").select("*").order("anno_imposta", { ascending: false }).order("data_invio");
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    dich770 = d || [];
    const anni = [...new Set(dich770.map((x) => x.anno_imposta))];
    const sel = $("d770-anno"); const prima = sel.value; sel.replaceChildren();
    anni.forEach((a) => { const n = dich770.filter((x) => x.anno_imposta === a).reduce((s, x) => s + Number(x.da_guardare), 0); sel.append(el("option", { value: a }, "Imposta " + a + " (770/" + (a + 1) + ")" + (n ? " · " + n + " da guardare" : ""))); });
    if (prima && anni.map(String).includes(prima)) sel.value = prima;
    await disegna770();
  }
  async function disegna770() {
    const a = Number($("d770-anno").value); if (!a) return;
    const l = $("d770-dich"); l.replaceChildren();
    const dichiarazioni = dich770.filter((x) => x.anno_imposta === a);
    if (dichiarazioni.length) l.append(tabellaGC([
      { t: "Dichiarazione", forte: true, v: (x) => { const t = el("span", {}, "Dichiarazione " + x.identificativo); if (Number(x.da_guardare)) t.append(etichettaGC(x.da_guardare + " da guardare", "rosso")); return t; } },
      { t: "Invio", v: (x) => data(x.data_invio) },
      { t: "Quadri", v: (x) => x.quadri || "" },
      { t: "Righi", n: true, v: (x) => x.righi },
      { t: "Pagati", n: true, v: (x) => x.pagati },
    ], dichiarazioni, { classe: (x) => Number(x.da_guardare) ? "rosso" : "" }));
    let q = db.from("controllo_770").select("*").eq("anno_imposta", a).eq("sostituito", false).order("anno").order("mese").order("tributo").order("identificativo").order("quadro").order("modulo").order("n");
    if ($("d770-filtro").value === "guardare") q = q.neq("esito", "pagato");
    const { data: d, error } = await tutteLePagine(() => q);
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    const lr = $("d770-righi"); lr.replaceChildren();
    if (!(d || []).length) { lr.append(el("p", { class: "muted" }, "Nessun rigo da guardare per quest'anno.")); return; }
    lr.append(tabellaGC([
      { t: "Tributo", forte: true, v: (x) => { const b = el("button", { type: "button", class: "small sec", title: "Apri la dichiarazione inviata" }, x.tributo + " · " + String(x.mese).padStart(2, "0") + "/" + x.anno + " ›"); b.addEventListener("click", () => apri770Dichiarazione(x)); return b; } },
      { t: "Esito", v: (x) => etichettaGC(x.esito, COLORE_770[x.esito] || "neutro") },
      { t: "Scadenza", v: (x) => data(x.scadenza) },
      { t: "Nel 770", v: (x) => (x.data_versamento ? "versato il " + data(x.data_versamento) : "nessun versamento") + (x.ravvedimento ? " (ravvedimento)" : "") },
      { t: "F24", v: (x) => x.f24_data ? "F24 del " + data(x.f24_data) + " " + euro(x.f24_importo) + (x.data_diversa ? " · data diversa dal 770" : "") + (x.importo_diverso ? " · importo diverso" : "") + (x.f24_metodo && x.f24_metodo !== "stesso periodo e importo" ? " · " + x.f24_metodo : "") : "" },
      { t: "Importo", n: true, v: (x, apri) => { const b = el("button", { type: "button", class: "small sec", title: "Tocca per vedere la quietanza" }, (x.versato === null ? "ritenute " + euro(x.ritenute) : euro(x.versato)) + " ›"); b.addEventListener("click", apri); return b; } },
    ], d, { classe: (x) => { const c = COLORE_770[x.esito] || ""; return c === "rosso" || c === "giallo" ? c : ""; }, dettaglio: dettaglio770 }));
  }
  // Tocco sul codice tributo: apre su Drive il PDF del quadro del 770 inviato che contiene il rigo
  async function apri770Dichiarazione(x) {
    const { data: qd, error } = await db.from("d770_quadri").select("documento_id, dichiarazioni_770!inner(identificativo)").eq("quadro", x.quadro).eq("modulo", x.modulo).eq("dichiarazioni_770.identificativo", x.identificativo).limit(1);
    if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    const doc = (qd || [])[0] && qd[0].documento_id;
    const { data: pos } = doc ? await db.from("documenti_posizioni").select("drive_id").eq("documento_id", doc).limit(1) : { data: [] };
    const id = (pos || [])[0] && pos[0].drive_id;
    if (!id) { avviso("Il file della dichiarazione non è collegato a Drive."); return; }
    window.open("https://drive.google.com/file/d/" + encodeURIComponent(id) + "/view", "_blank", "noopener");
  }
  // Tocco sull'importo: tutte le quietanze dello stesso tributo e periodo, con il PDF su Drive
  async function dettaglio770(x, box) {
    box.replaceChildren(el("p", { class: "muted" }, "Cerco le quietanze…"));
    let righeF = [];
    if (/^38/.test(x.tributo)) { if (x.f24_protocollo) { const { data: u } = await db.from("f24_unici").select("id,protocollo,data_versamento,documento_id").eq("protocollo", x.f24_protocollo); righeF = (u || []).map((f) => ({ f, debito: x.f24_importo })); } }
    else {
      const { data: rr, error } = await db.from("f24_righe").select("f24_id,debito").eq("codice", x.tributo).eq("mese", x.mese).eq("anno", x.anno).gt("debito", 0);
      if (error) { box.replaceChildren(el("p", { class: "msg" }, "Lettura non riuscita: " + error.message)); return; }
      const ids = [...new Set((rr || []).map((r) => r.f24_id))];
      const { data: u } = ids.length ? await db.from("f24_unici").select("id,protocollo,data_versamento,documento_id").in("id", ids) : { data: [] };
      const per = new Map((u || []).map((f) => [f.id, f]));
      righeF = (rr || []).filter((r) => per.has(r.f24_id)).map((r) => ({ f: per.get(r.f24_id), debito: r.debito })).sort((a, b) => String(a.f.data_versamento).localeCompare(String(b.f.data_versamento)));
    }
    const docs = righeF.map((r) => r.f.documento_id).filter(Boolean);
    const { data: pos } = docs.length ? await db.from("documenti_posizioni").select("documento_id,drive_id").in("documento_id", docs) : { data: [] };
    const drive = new Map((pos || []).map((r) => [r.documento_id, r.drive_id]));
    box.replaceChildren();
    if (!righeF.length) { box.append(el("p", { class: "muted" }, "Nessuna quietanza trovata per questo tributo e periodo.")); return; }
    const tot = righeF.reduce((s, r) => s + Number(r.debito), 0);
    if (righeF.length > 1) box.append(el("p", {}, righeF.length + " versamenti per lo stesso tributo e periodo, in tutto " + euro(tot) + ". Questo rigo del 770 ne dichiara " + euro(x.versato === null ? x.ritenute : x.versato) + "."));
    righeF.forEach((r) => {
      const c = el("div", { class: "card", style: "margin:.3rem 0" });
      c.append(el("div", {}, "Quietanza " + r.f.protocollo + " · versata il " + data(r.f.data_versamento) + " · " + euro(r.debito)));
      const id = drive.get(r.f.documento_id);
      if (id) c.append(el("a", { href: "https://drive.google.com/file/d/" + encodeURIComponent(id) + "/view", target: "_blank", rel: "noopener", class: "m" }, "Apri la quietanza su Drive ›"));
      else c.append(el("div", { class: "muted" }, "Il file della quietanza non è collegato a Drive."));
      box.append(c);
    });
  }

