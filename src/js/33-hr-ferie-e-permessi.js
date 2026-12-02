  // ── HR: Ferie e permessi ──
  const HF_TIPI = ["ferie", "permesso", "permesso non retribuito", "ROL", "malattia"];
  const HF_VISTE = [["calendario", "Calendario"], ["richieste", "Richieste"], ["nuova", "Nuova richiesta"], ["anno", "Riepilogo anno"]];
  let hfVista = "calendario", hfPers = [], hfRich = [], hfPres = new Map(), hfSoloAttesa = true, hfAnno = null;
  const hfMese = () => { const v = $("hf-mese").value; return /^\d{4}-\d{2}$/.test(v) ? v : hrOggi().slice(0, 7); };
  const hfGiorniTra = (dal, al) => Math.round((new Date(al + "T12:00:00") - new Date(dal + "T12:00:00")) / 86400000) + 1;
  async function caricaHrFerie() {
    avviso("");
    if (!$("hf-mese").value) $("hf-mese").value = hrOggi().slice(0, 7);
    const m = hfMese(), da = m + "-01", a = hpData(m, hpGiorni(m));
    const [pe, ri, pr] = await Promise.all([
      db.from("anagrafica_collaboratori").select("id,nominativo,attivo").order("nominativo").limit(500),
      tutteLePagine(() => db.from("richieste_assenza").select("*").order("creata_il", { ascending: false }).order("id")),
      tutteLePagine(() => db.from("presenze").select("dipendente_id,data,voce").gte("data", da).lte("data", a).order("data").order("id")),
    ]);
    const err = pe.error || ri.error || pr.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    hfPers = pe.data || []; hfRich = ri.data || [];
    hfPres = new Map((pr.data || []).filter((x) => x.voce && x.voce !== "presente").map((x) => [x.dipendente_id + "|" + x.data, x.voce]));
    disegnaHrFerie();
  }
  function disegnaHrFerie() {
    const t = $("hf-tabs"); t.replaceChildren();
    HF_VISTE.forEach(([k, n]) => { const attesa = k === "richieste" ? hfRich.filter((x) => x.stato === "in attesa").length : 0; const b = el("button", { type: "button", class: k === hfVista ? "on" : "" }, n + (attesa ? " (" + attesa + ")" : "")); b.addEventListener("click", () => { hfVista = k; disegnaHrFerie(); }); t.append(b); });
    $("hf-barra").hidden = hfVista !== "calendario";
    const box = $("hf-corpo"); box.replaceChildren();
    ({ calendario: hfCalendario, richieste: hfRichieste, nuova: hfNuova, anno: hfAnnoVista })[hfVista](box);
  }
  const hfNome = (id) => { const x = hfPers.find((p) => p.id === id) || {}; return x.nominativo || "—"; };
  function hfCalendario(box) {
    const m = hfMese(), n = hpGiorni(m);
    const delMese = hfRich.filter((x) => x.dal <= hpData(m, n) && x.al >= m + "-01");
    const attesa = delMese.filter((x) => x.stato === "in attesa");
    if (!hfPres.size && !delMese.some((x) => ["in attesa", "approvata"].includes(x.stato))) {
      box.append(el("div", { class: "msg" },
        el("strong", {}, "Nessuna assenza a calendario per " + nomeMese(m + "-01") + ". "),
        pulsanteGC("Inserisci richiesta", () => { hfVista = "nuova"; disegnaHrFerie(); })));
      return;
    }
    box.append(el("p",{class:"muted"},"Le richieste orarie approvate compaiono nel Foglio presenze e nel riepilogo come dettaglio separato; le ore del periodo non sono replicate ogni giorno."), hpLegenda(), el("p", { class: "muted" }, "Il «?» è una richiesta ancora da approvare."));
    if (!hfPers.length) { box.append(el("p", { class: "muted" }, "Nessuna persona in forza.")); return; }
    const salvo = hpPers; hpPers = hfPers.filter(p=>p.attivo || [...hfPres.keys()].some(k=>k.startsWith(p.id + "|")) || hfRich.some(x=>x.dipendente_id===p.id && x.dal<=hpData(m,n) && x.al>=m+"-01"));
    box.append(hpGriglia(m, (p, d) => {
      const v = hfPres.get(p.id + "|" + d), i = v ? hpIdx(v) : -1, inAttesa = attesa.find((x) => x.dipendente_id === p.id && x.dal <= d && x.al >= d);
      const b = el("button", { type: "button", class: "hp-c" + (i >= 0 ? " hp-v" + i : ""), style: inAttesa && i < 0 ? "border:2px dashed var(--warn)" : "", disabled: "" }, i >= 0 ? HP_VOCI[i][1] : inAttesa ? "?" : "");
      const orarie = hfRich.filter(x=>x.stato==="approvata" && x.ore && x.dipendente_id===p.id && x.dal<=d && x.al>=d); if(orarie.length)b.append(el("small",{},"h"));
      b.title = inAttesa ? "richiesta in attesa: " + inAttesa.tipo : (v || "") + orarie.map(x=>" · " + x.tipo + " " + x.ore + " ore per il periodo " + x.dal + " – " + x.al).join(""); return b; }));
    const legenda = box.querySelector("details"); if (legenda) box.append(legenda);
    hpPers = salvo;
  }
  function hfRichieste(box) {
    const lab = el("label", { style: "display:flex;align-items:center;gap:8px;margin:6px 0;font-size:1rem" }), cb = el("input", { type: "checkbox", style: "width:auto;min-height:0" });
    cb.checked = hfSoloAttesa; cb.addEventListener("change", () => { hfSoloAttesa = cb.checked; disegnaHrFerie(); }); lab.append(cb, "Solo le richieste in attesa"); box.append(lab);
    const lista = hfRich.filter((x) => !hfSoloAttesa || x.stato === "in attesa");
    if (!lista.length) { box.append(el("p", { class: "muted" }, hfSoloAttesa ? "Nessuna richiesta in attesa." : "Nessuna richiesta.")); return; }
    const scrivi = async (fn, args) => { const r = await db.rpc(fn, args); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrFerie(); };
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => hfNome(x.dipendente_id) },
      { t: "Tipo", v: (x) => x.tipo + (x.ore ? " · " + x.ore + " h" : "") },
      { t: "Periodo", v: (x) => (x.dal === x.al ? hrData(x.dal) : hrData(x.dal) + " - " + hrData(x.al)) + " (" + hfGiorniTra(x.dal, x.al) + (hfGiorniTra(x.dal, x.al) === 1 ? " giorno)" : " giorni)") },
      { t: "Motivo", v: (x) => x.motivo || "—" },
      { t: "Stato", v: (x) => etichettaGC(x.revocata_il ? "revocata" : x.stato, x.stato === "approvata" ? "fatto" : x.stato === "in attesa" ? "giallo" : "neutro") },
      { t: "Azioni", az: true, v: (x) => { const w = el("span", {}); if (x.stato === "approvata") { w.append(pulsanteGC("Revoca", () => { const motivo=prompt("Motivo della revoca. Le sole presenze ancora collegate saranno ripristinate; la rettifica comparirà nel riepilogo del consulente.", ""); if(motivo===null)return;if(!motivo.trim()){avviso("Scrivi il motivo della revoca.");return;} scrivi("richiesta_assenza_revoca",{p_id:x.id,p_motivo:motivo}); }, "small sec")); return w; } if (x.stato !== "in attesa") return el("span",{class:"muted"},x.revoca_motivo || x.nota_decisione || "—");
        w.append(pulsanteGC("Approva", () => { if (confirm("Approvi " + x.tipo + " di " + hfNome(x.dipendente_id) + " dal " + hrData(x.dal) + " al " + hrData(x.al) + "? " + (x.ore ? "Le ore restano nel dettaglio delle richieste; non sostituiscono la giornata." : "I giorni si scrivono anche nel Foglio presenze, se non ci sono conflitti."))) scrivi("richiesta_assenza_decidi", { p_id: x.id, p_approva: true, p_nota: null }); }, "small"), " ",
          pulsanteGC("Rifiuta", () => { const n = prompt("Perché la rifiuti? (facoltativo)", ""); if (n === null) return; scrivi("richiesta_assenza_decidi", { p_id: x.id, p_approva: false, p_nota: n }); }, "small sec"), " ",
          pulsanteGC("Annulla", () => { if (confirm("Annullare questa richiesta?")) scrivi("richiesta_assenza_annulla", { p_id: x.id }); }, "small sec")); return w; } },
    ], lista));
  }
  function hfNuova(box) {
    let tipo = "ferie";
    const pers = el("select", { "aria-label": "Persona" }, el("option", { value: "" }, "Scegli una persona"), ...hfPers.filter(p=>p.attivo).map((p) => el("option", { value: p.id }, p.nominativo)));
    const dal = el("input", { type: "date", value: hrOggi(), "aria-label": "Dal" }), al = el("input", { type: "date", value: hrOggi(), "aria-label": "Al" });
    const ore = el("input", { type: "text", inputmode: "decimal", placeholder: "Per esempio 2,5", autocomplete: "off", "aria-label": "Ore" }), motivo = el("input", { type: "text", placeholder: "Facoltativo", autocomplete: "off", "aria-label": "Motivo" });
    const appr = el("input", { type: "checkbox", style: "width:auto;min-height:0" }), giorni = el("p", { class: "muted" });
    const oreBox = el("div", {}, el("label", {}, "Ore (facoltativo, per i permessi)"), ore);
    const vv = el("div", { class: "hp-vv" }), bt = [];
    const agg = () => { bt.forEach((b) => b.classList.toggle("on", b.dataset.v === tipo)); oreBox.hidden = !(tipo === "permesso" || tipo === "permesso non retribuito" || tipo === "ROL"); };
    const calc = () => { giorni.textContent = dal.value && al.value && al.value >= dal.value ? "Giorni: " + hfGiorniTra(dal.value, al.value) : "Controlla le date."; };
    HF_TIPI.forEach((t) => { const b = el("button", { type: "button", "data-v": t, class: "hp-v" + hpIdx(t) }, t); b.addEventListener("click", () => { tipo = t; agg(); }); bt.push(b); vv.append(b); });
    dal.addEventListener("change", () => { if (al.value < dal.value) al.value = dal.value; calc(); }); al.addEventListener("change", calc); agg(); calc();
    const salva = el("button", { type: "button" }, "Salva la richiesta");
    salva.addEventListener("click", async () => {
      if (!pers.value) { avviso("Scegli la persona."); return; } if (!dal.value || !al.value || al.value < dal.value) { avviso("Controlla le date."); return; }
      const h = !oreBox.hidden && ore.value.trim() ? Number(ore.value.replace(",", ".")) : null; if (h !== null && !(Number.isFinite(h) && h > 0 && h <= 24 * hfGiorniTra(dal.value, al.value))) { avviso("Le ore non sono valide."); return; }
      if (appr.checked && !confirm(h ? "Approvi le ore per il periodo indicato? Compariranno in presenze come richiesta oraria separata, senza inventare una distribuzione giornaliera." : "Approvi la richiesta e colleghi i giorni al Foglio presenze? Eventuali conflitti bloccano il salvataggio.")) return;
      salva.disabled = true; const r = await db.rpc("richiesta_assenza_crea", { p_dip: pers.value, p_tipo: tipo, p_dal: dal.value, p_al: al.value, p_ore: h, p_motivo: motivo.value, p_approva: appr.checked });
      if (r.error) { salva.disabled = false; avviso("Non salvata: " + r.error.message); return; } hfVista = "richieste"; hfSoloAttesa = !appr.checked; await caricaHrFerie();
    });
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, "Nuova richiesta"), el("label", {}, "Persona"), pers, el("label", {}, "Che cosa"), vv,
      el("div", { class: "hp-barra" }, el("div", {}, el("label", {}, "Dal"), dal), el("div", {}, el("label", {}, "Al"), al)), giorni, oreBox, el("label", {}, "Motivo"), motivo,
      el("label", { style: "display:flex;align-items:center;gap:8px;margin-top:10px" }, appr, "Già approvata: scrivila subito nel Foglio presenze"), el("div", { class: "row", style: "margin-top:10px" }, salva)));
  }
  async function hfAnnoVista(box) {
    const anno = hfAnno || Number(hrOggi().slice(0, 4)); hfAnno = anno;
    const inp = el("input", { type: "text", inputmode: "numeric", value: String(anno), maxlength: "4", "aria-label": "Anno", style: "max-width:120px" });
    inp.addEventListener("change", () => { const v = Number(inp.value); if (v >= 2000 && v <= 2100) { hfAnno = v; disegnaHrFerie(); } });
    box.append(el("div", { class: "hp-barra" }, el("div", { style: "flex:0 0 140px" }, el("label", {}, "Anno"), inp)));
    const voci = ["ferie", "malattia", "assente", "chiuso", "permesso", "permesso non retribuito", "ROL", "assenza ingiustificata"];
    const q = await tutteLePagine(() => db.from("presenze").select("dipendente_id,data,voce").gte("data", anno + "-01-01").lte("data", anno + "-12-31").in("voce", voci).order("data").order("id"));
    if (q.error) { avviso("Lettura non riuscita: " + q.error.message); return; }
    const per = new Map(); q.data.forEach((x) => { if (!per.has(x.dipendente_id)) per.set(x.dipendente_id, {}); const o = per.get(x.dipendente_id); o[x.voce] = (o[x.voce] || 0) + 1; });
    const righe = [...per.entries()].map(([id, o]) => ({ nome: hfNome(id), o })).sort((a, b) => (a.nome < b.nome ? -1 : 1));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nel Foglio presenze del " + anno + " non ci sono ancora ferie, malattie o permessi.")); return; }
    box.append(tabellaGC([{ t: "Persona", forte: true, v: (x) => x.nome }, ...voci.map((v) => ({ t: v === "permesso non retribuito" ? "Perm. non retr." : v === "assenza ingiustificata" ? "Ass. ingiust." : v, n: true, v: (x) => x.o[v] || "—" }))], righe));
  }
  $("hf-mese").addEventListener("change", caricaHrFerie);
  const hfSposta = (d) => { const [a, mm] = hfMese().split("-").map(Number), n = new Date(a, mm - 1 + d, 1); $("hf-mese").value = n.getFullYear() + "-" + String(n.getMonth() + 1).padStart(2, "0"); caricaHrFerie(); };
  $("hf-prec").addEventListener("click", () => hfSposta(-1)); $("hf-succ").addEventListener("click", () => hfSposta(1));

