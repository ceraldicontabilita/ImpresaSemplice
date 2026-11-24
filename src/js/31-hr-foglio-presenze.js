  // ── HR: Foglio presenze ──
  // Foglio del titolare (tabella presenze, scritta con presenza_imposta) e stampe di controllo dello studio paghe (presenze_consulente_ultimo, lette dai PDF).
  const HP_VOCI = [["presente", "P"], ["assente", "A"], ["ferie", "F"], ["permesso", "Pe"], ["permesso non retribuito", "PnR"], ["malattia", "M"], ["ROL", "ROL"], ["chiuso", "Ch"], ["riposo settimanale", "Ri"], ["festività non lavorata", "Fn"], ["assenza ingiustificata", "Ai"]];
  const HP_VISTE = [["foglio", "Foglio"], ["studio", "Foglio dello studio"], ["confronto", "Confronto"], ["malattie", "Malattie del mese"], ["permessi", "Permessi del mese"], ["saldi", "Ferie e permessi"], ["invii", "Invii al consulente"], ["codici", "Codici dello studio"]];
  const HP_G = ["D", "L", "M", "M", "G", "V", "S"];
  let hpVista = "foglio", hpPers = [], hpMie = new Map(), hpStu = new Map(), hpCodici = [], hpInvii = [], hpSel = null, hpTutti = false;
  const hpIdx = (v) => HP_VOCI.findIndex((x) => x[0] === v);
  const hpMese = () => { const v = $("hp-mese").value; return /^\d{4}-\d{2}$/.test(v) ? v : hrOggi().slice(0, 7); };
  const hpGiorni = (m) => new Date(Number(m.slice(0, 4)), Number(m.slice(5, 7)), 0).getDate();
  const hpData = (m, g) => m + "-" + String(g).padStart(2, "0");
  const hpOre = (o) => (o ? String(o).replace(/,00$/, "").replace(/,(\d)0$/, ",$1") : "");
  async function caricaHrPresenze() {
    avviso("");
    if (!$("hp-mese").value) $("hp-mese").value = hrOggi().slice(0, 7);
    const m = hpMese(), da = m + "-01", a = hpData(m, hpGiorni(m));
    const [pe, mi, st, co, iv] = await Promise.all([
      db.from("anagrafica_collaboratori").select("id,nominativo,attivo,assunzione,cessazione").order("nominativo").limit(500),
      tutteLePagine(() => db.from("presenze").select("dipendente_id,data,voce,nota").gte("data", da).lte("data", a).order("data").order("id")),
      tutteLePagine(() => db.from("presenze_consulente_ultimo").select("*").gte("data", da).lte("data", a).order("data").order("dipendente_id")),
      db.from("presenze_codici").select("*").order("codice"),
      db.from("presenze_invii").select("*").order("inviato_il", { ascending: false }).limit(60),
    ]);
    const err = pe.error || mi.error || st.error || co.error || iv.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    hpMie = new Map((mi.data || []).filter((x) => x.voce).map((x) => [x.dipendente_id + "|" + x.data, x]));
    hpStu = new Map((st.data || []).map((x) => [x.dipendente_id + "|" + x.data, x]));
    hpCodici = co.data || []; hpInvii = iv.data || [];
    const conDati = new Set([...hpMie.keys(), ...hpStu.keys()].map((k) => k.split("|")[0]));
    hpPers = (pe.data || []).filter((x) => conDati.has(x.id) || ((!x.assunzione || x.assunzione <= a) && (x.attivo || !x.cessazione || x.cessazione >= da)));
    hpPers.sort((x, y) => (x.attivo === y.attivo ? (x.nominativo < y.nominativo ? -1 : 1) : x.attivo ? -1 : 1));
    disegnaHrPresenze();
  }
  function disegnaHrPresenze() {
    const t = $("hp-tabs"); t.replaceChildren();
    HP_VISTE.forEach(([k, n]) => { const b = el("button", { type: "button", class: k === hpVista ? "on" : "" }, n); b.addEventListener("click", () => { hpVista = k; hpSel = null; disegnaHrPresenze(); }); t.append(b); });
    $("hp-ed").replaceChildren(); const box = $("hp-corpo"); box.replaceChildren();
    ({ foglio: hpFoglio, studio: hpStudio, confronto: hpConfronto, malattie: hpMalattie, permessi: hpPermessi, saldi: hpSaldi, invii: hpInviiVista, codici: hpCodiciVista })[hpVista](hpMese(), box);
  }
  function hpLegenda() { const l = el("div", { class: "hp-leg" }); HP_VOCI.forEach(([v, c], i) => l.append(el("span", { class: "hp-v" + i }, c + " = " + v))); const d = el("details", { style: "margin:6px 0" }, el("summary", { style: "min-height:44px;display:flex;align-items:center;font-weight:700;cursor:pointer" }, "Che cosa significano le sigle"), l); return d; }
  function hpGriglia(m, cella, intestaPersona) {
    const n = hpGiorni(m), w = el("div", { class: "hp-gw" }), tb = el("table", { class: "hp-grid" });
    const h = el("tr", {}, el("th", { class: "hp-n" }, "Persona"));
    for (let g = 1; g <= n; g++) { const wd = new Date(Number(m.slice(0, 4)), Number(m.slice(5, 7)) - 1, g).getDay(); h.append(el("th", {}, String(g), el("br"), HP_G[wd])); }
    tb.append(el("thead", {}, h)); const body = el("tbody", {});
    hpPers.forEach((p) => { const r = el("tr", {}, el("td", { class: "hp-n" }, intestaPersona ? intestaPersona(p) : p.nominativo));
      for (let g = 1; g <= n; g++) { const wd = new Date(Number(m.slice(0, 4)), Number(m.slice(5, 7)) - 1, g).getDay(); r.append(el("td", wd === 0 ? { class: "hp-fine" } : {}, cella(p, hpData(m, g)))); }
      body.append(r); });
    tb.append(body); w.append(tb); return w;
  }
  function hpFoglio(m, box) {
    box.append(hpLegenda());
    if (!hpPers.length) { box.append(el("p", { class: "muted" }, "Nessuna persona in questo mese.")); return; }
    box.append(hpGriglia(m, (p, d) => {
      const x = hpMie.get(p.id + "|" + d), i = x ? hpIdx(x.voce) : -1;
      const b = el("button", { type: "button", class: "hp-c" + (i >= 0 ? " hp-v" + i : "") + (hpSel && hpSel.dip === p.id && hpSel.data === d ? " sel" : ""), "aria-label": p.nominativo + " " + d + (x ? " " + x.voce : " vuoto"), title: x && x.nota ? x.nota : "" }, i >= 0 ? HP_VOCI[i][1] : "");
      b.addEventListener("click", () => { hpSel = { dip: p.id, data: d, nome: p.nominativo }; disegnaHrPresenze(); hpEditor(); });
      return b; }));
    if (hpSel) hpEditor();
  }
  function hpEditor() {
    const box = $("hp-ed"); box.replaceChildren(); if (!hpSel) return;
    const x = hpMie.get(hpSel.dip + "|" + hpSel.data); let voce = x ? x.voce : "";
    const nota = el("input", { type: "text", placeholder: "Nota (facoltativa)", value: x && x.nota ? x.nota : "", "aria-label": "Nota" });
    const fino = el("input", { type: "date", value: hpSel.data, min: hpSel.data, "aria-label": "Fino al giorno" });
    const vv = el("div", { class: "hp-vv" }), bt = [];
    const agg = () => bt.forEach((b) => b.classList.toggle("on", b.dataset.v === voce));
    HP_VOCI.forEach(([v, c], i) => { const b = el("button", { type: "button", "data-v": v, class: "hp-v" + i }, c + " · " + v); b.addEventListener("click", () => { voce = v; agg(); }); bt.push(b); vv.append(b); });
    const vuota = el("button", { type: "button", "data-v": "", class: "sec" }, "Svuota la cella"); vuota.addEventListener("click", () => { voce = ""; agg(); }); bt.push(vuota); vv.append(vuota); agg();
    const salva = el("button", { type: "button" }, "Salva"), annulla = el("button", { type: "button", class: "sec" }, "Annulla");
    annulla.addEventListener("click", () => { hpSel = null; disegnaHrPresenze(); });
    salva.addEventListener("click", async () => {
      salva.disabled = true; let er;
      if (fino.value && fino.value > hpSel.data) { const r = await db.rpc("presenza_imposta_periodo", { p_dip: hpSel.dip, p_dal: hpSel.data, p_al: fino.value, p_voce: voce }); er = r.error; }
      else { const r = await db.rpc("presenza_imposta", { p_dip: hpSel.dip, p_data: hpSel.data, p_voce: voce, p_nota: nota.value }); er = r.error; }
      if (er) { salva.disabled = false; avviso("Non salvato: " + er.message); return; }
      hpSel = null; await caricaHrPresenze();
    });
    box.append(el("div", { class: "hp-ed" }, el("b", {}, hpSel.nome + " · " + hrData(hpSel.data)), vv,
      el("div", { class: "hp-forma" }, el("label", {}, "Stessa voce fino al giorno (facoltativo)"), fino, el("label", {}, "Nota"), nota),
      el("div", { class: "row", style: "margin-top:10px" }, salva, annulla)));
    box.scrollIntoView({ block: "nearest" });
  }
  // cella dello studio: codice se c'è, altrimenti le ore lavorate
  const hpSigla = (x) => (x ? (x.codice || hpOre(x.ore) || "·") : "");
  function hpStudio(m, box) {
    const conStudio = hpPers.filter((p) => [...hpStu.keys()].some((k) => k.startsWith(p.id + "|")));
    $("hp-ed").replaceChildren();
    if (!conStudio.length) { box.append(el("p", { class: "muted" }, "Per questo mese non ci sono stampe di controllo dello studio paghe.")); return; }
    box.append(el("p", { class: "muted" }, "Come scritto nelle stampe di controllo dello studio: il codice del giustificativo (per esempio FE, RL) oppure le ore lavorate. Tocca una cella per aprire il PDF originale."));
    const salvo = hpPers; hpPers = conStudio;
    box.append(hpGriglia(m, (p, d) => { const x = hpStu.get(p.id + "|" + d), b = el("button", { type: "button", class: "hp-c" + (x && x.codice ? " hp-v2" : ""), title: x ? x.riga : "" }, hpSigla(x));
      if (x && x.drive_id) b.addEventListener("click", () => window.open("https://drive.google.com/file/d/" + encodeURIComponent(x.drive_id) + "/view", "_blank", "noopener")); else b.disabled = true; return b; }));
    hpPers = salvo;
  }
  function hpConfronto(m, box) {
    const mappa = new Map(hpCodici.map((c) => [c.codice, c])), n = hpGiorni(m), righe = [], cont = { uguali: 0, diversi: 0, soloTuo: 0, soloStudio: 0, daSpiegare: 0, senzaVoce: 0 };
    hpPers.forEach((p) => { for (let g = 1; g <= n; g++) { const d = hpData(m, g), o = hpMie.get(p.id + "|" + d), s = hpStu.get(p.id + "|" + d); if (!o && !s) continue;
      const sv = s ? (s.codice ? (mappa.get(s.codice) || {}).voce || null : "presente") : null; let esito, tipo;
      if (o && !s) { esito = "Solo nel tuo foglio"; tipo = "soloTuo"; } else if (!o && s) { esito = "Solo nello studio"; tipo = "soloStudio"; }
      else if (s.codice && !sv) { const k = mappa.get(s.codice); if (k && k.certo) { esito = "Codice dello studio senza voce corrispondente (" + (k.descrizione || s.codice) + ")"; tipo = "senzaVoce"; } else { esito = "Codice dello studio non ancora spiegato"; tipo = "daSpiegare"; } } else if (sv === o.voce) { esito = "Uguale"; tipo = "uguali"; } else { esito = "Diverso"; tipo = "diversi"; }
      cont[tipo]++; if (tipo !== "uguali" && (tipo !== "soloStudio" || hpTutti)) righe.push({ p: p.nominativo, d, o: o ? o.voce : "", s: s ? [s.codice, hpOre(s.ore)].filter(Boolean).join(" ") : "", sv, esito, tipo, drive: s ? s.drive_id : null }); } });
    box.append(cifreGC([["Uguali", String(cont.uguali)], ["Diversi", String(cont.diversi)], ["Solo nel tuo foglio", String(cont.soloTuo)], ["Solo nello studio", String(cont.soloStudio)], ["Codici senza voce", String(cont.senzaVoce + cont.daSpiegare)]]));
    if (cont.daSpiegare) box.append(el("div", { class: "msg" }, "Alcuni codici dello studio non hanno ancora un significato: scrivilo nella scheda «Codici dello studio»."));
    const lab = el("label", { style: "display:flex;align-items:center;gap:8px;margin:6px 0;font-size:1rem" }), cb = el("input", { type: "checkbox", style: "width:auto;min-height:0" });
    cb.checked = hpTutti; cb.addEventListener("change", () => { hpTutti = cb.checked; disegnaHrPresenze(); }); lab.append(cb, "Mostra anche i giorni presenti solo nello studio"); box.append(lab);
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Niente da confrontare in questo mese con questi filtri.")); return; }
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.p }, { t: "Giorno", v: (x) => hrData(x.d) },
      { t: "Il tuo foglio", v: (x) => x.o || "—" }, { t: "Studio", v: (x) => x.s ? x.s + (x.sv && x.sv !== "presente" ? " (" + x.sv + ")" : "") : "—" },
      { t: "Esito", v: (x) => etichettaGC(x.esito, x.tipo === "diversi" ? "rosso" : x.tipo === "daSpiegare" ? "giallo" : "info") },
      { t: "Originale", az: true, v: (x) => (x.drive ? fpLink(x.drive, "Apri stampa") : "") },
    ], righe));
  }
  function hpMalattie(m, box) {
    const per = new Map();
    hpMie.forEach((x, k) => { if (x.voce === "malattia") { const id = k.split("|")[0]; if (!per.has(id)) per.set(id, []); per.get(id).push(x.data); } });
    const nomi = new Map(hpPers.map((p) => [p.id, p.nominativo])), righe = [...per.entries()].map(([id, g]) => ({ p: nomi.get(id) || id, n: g.length, g: g.sort() })).sort((a, b) => (a.p < b.p ? -1 : 1));
    box.append(cifreGC([["Persone con malattia", String(righe.length)], ["Giorni di malattia", String(righe.reduce((t, x) => t + x.n, 0))]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessun giorno di malattia nel foglio di questo mese.")); return; }
    box.append(tabellaGC([{ t: "Persona", forte: true, v: (x) => x.p }, { t: "Giorni", n: true, v: (x) => x.n }, { t: "Quali", v: (x) => x.g.map((d) => Number(d.slice(8))).join(", ") }], righe));
  }
  function hpRiepilogo(m) {
    const nomi = new Map(hpPers.map((p) => [p.id, p.nominativo])), per = new Map();
    hpMie.forEach((x, k) => { if (!x.voce || x.voce === "presente") return; const id = k.split("|")[0]; if (!per.has(id)) per.set(id, new Map()); const mm = per.get(id); if (!mm.has(x.voce)) mm.set(x.voce, []); mm.get(x.voce).push(Number(x.data.slice(8))); });
    if (!per.size) return "";
    const righe = ["Presenze " + nomeMese(m + "-01") + " - Ceraldi Group", ""];
    [...per.entries()].sort((a, b) => ((nomi.get(a[0]) || "") < (nomi.get(b[0]) || "") ? -1 : 1)).forEach(([id, mm]) => { righe.push(nomi.get(id) || id); mm.forEach((g, v) => righe.push("  " + v + ": " + g.sort((a, b) => a - b).join(", "))); });
    return righe.join("\n");
  }
  // Permessi del mese (0583): il sistema propone 6 ore a settimana per persona (si può cambiare per persona); il foglio non si segna inviato se mancano.
  const hpNum = (x) => (x === null || x === undefined ? "—" : String(Math.round(Number(x) * 100) / 100).replace(".", ","));
  const hpNumIn = (v) => Number(String(v).replace(",", "."));
  async function hpPermessi(m, box) {
    if (m < "2026-11") { box.append(el("p", { class: "muted" }, "I permessi del mese si registrano da novembre 2026. Per i mesi prima valgono i cedolini.")); return; }
    box.append(el("p", { class: "muted" }, "Carico i permessi…"));
    const pr = await db.rpc("permessi_proponi", { p_mese: m + "-01" });
    if (pr.error) { box.replaceChildren(); avviso("Proposta non riuscita: " + pr.error.message); return; }
    const { data: righe, error } = await db.from("permessi_mensili_elenco").select("*").eq("mese", m + "-01").order("nominativo");
    box.replaceChildren(); if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    const daConf = (righe || []).filter((x) => x.ore_confermate === null || x.ore_confermate === undefined).length;
    box.append(el("p", { class: "muted" }, "Ogni mese il sistema propone per ogni persona 6 ore a settimana di permesso (puoi cambiarle per persona). Il foglio di " + nomeMese(m + "-01") + " non si segna inviato finché tutti i permessi non sono confermati."));
    box.append(cifreGC([["Persone", String((righe || []).length)], ["Da confermare", String(daConf)]]));
    if (daConf) box.append(pulsanteGC("Conferma tutti come proposti", async (b) => { b.disabled = true; const r = await db.rpc("permessi_conferma_mese", { p_mese: m + "-01" }); if (r.error) { avviso("Non confermato: " + r.error.message); b.disabled = false; return; } avviso("Permessi confermati.", true); disegnaHrPresenze(); }));
    const num = (v, step) => { const i = el("input", { type: "number", step: step || "0.5", min: "0", style: "width:90px" }); i.value = v; return i; };
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.nominativo },
      { t: "Ore a settimana", az: true, v: (x) => { const i = num(x.ore_settimana); return el("span", { style: "display:flex;gap:6px;align-items:center" }, i, pulsanteGC("Salva", async (b) => { b.disabled = true; const r = await db.rpc("permessi_regola_imposta", { p_dipendente: x.dipendente_id, p_ore_settimana: hpNumIn(i.value) }); if (r.error) { avviso("Non salvato: " + r.error.message); b.disabled = false; return; } avviso("Ore a settimana salvate.", true); disegnaHrPresenze(); }, "small sec")); } },
      { t: "Ore del mese", az: true, v: (x) => { const i = num(x.ore_confermate ?? x.ore_proposte); return el("span", { style: "display:flex;gap:6px;align-items:center" }, i, pulsanteGC("Conferma", async (b) => { b.disabled = true; const r = await db.rpc("permessi_imposta", { p_dipendente: x.dipendente_id, p_mese: m + "-01", p_ore: hpNumIn(i.value) }); if (r.error) { avviso("Non confermato: " + r.error.message); b.disabled = false; return; } avviso("Permessi confermati.", true); disegnaHrPresenze(); }, "small")); } },
      { t: "Stato", v: (x) => etichettaGC(x.ore_confermate === null || x.ore_confermate === undefined ? "Da confermare" : "Confermato (" + hpNum(x.ore_confermate) + " h)", x.ore_confermate === null || x.ore_confermate === undefined ? "giallo" : "fatto") },
    ], righe || []));
  }
  // Ferie e permessi: saldo dell'ultimo cedolino (riquadro «Ratei») meno quello che si registra dopo. Il cedolino successivo riparte da zero.
  async function hpSaldi(m, box) {
    box.append(el("p", { class: "muted" }, "Carico i saldi…"));
    const { data: righe, error } = await db.from("ferie_permessi_saldi").select("*").order("nominativo");
    box.replaceChildren(); if (error) { avviso("Lettura non riuscita: " + error.message); return; }
    box.append(el("p", { class: "muted" }, "Ferie (giorni) e permessi (ore) si leggono solo dal cedolino. Dopo l'ultimo cedolino si tolgono le ferie segnate nel foglio presenze e i permessi confermati. Quando arriva il cedolino nuovo, il conteggio riparte da quello."));
    const ora = (saldo, tolti) => (saldo === null || saldo === undefined ? "—" : hpNum(Number(saldo) - Number(tolti || 0)));
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.nominativo },
      { t: "Ultimo cedolino", v: (x) => (x.anno ? nomeMese(x.anno + "-" + String(x.mese).padStart(2, "0") + "-01") : "nessuno") },
      { t: "Ferie nel cedolino (gg)", n: true, v: (x) => hpNum(x.ferie_saldo_gg) },
      { t: "Ferie godute dopo", n: true, v: (x) => (x.ferie_saldo_gg === null || x.ferie_saldo_gg === undefined ? "—" : hpNum(x.ferie_godute_dopo)) },
      { t: "Ferie ora (gg)", n: true, forte: true, v: (x) => ora(x.ferie_saldo_gg, x.ferie_godute_dopo) },
      { t: "Permessi nel cedolino (ore)", n: true, v: (x) => hpNum(x.permessi_saldo_ore) },
      { t: "Permessi confermati dopo", n: true, v: (x) => (x.permessi_saldo_ore === null || x.permessi_saldo_ore === undefined ? "—" : hpNum(x.permessi_confermati_dopo)) },
      { t: "Permessi ora (ore)", n: true, forte: true, v: (x) => ora(x.permessi_saldo_ore, x.permessi_confermati_dopo) },
    ], righe || []));
    if ((righe || []).some((x) => x.ferie_saldo_gg === null || x.ferie_saldo_gg === undefined)) box.append(el("p", { class: "muted" }, "«—» = il cedolino non ha il riquadro dei ratei (per esempio i soci o chi è appena entrato)."));
  }
  function hpInviiVista(m, box) {
    const testo = el("textarea", { "aria-label": "Riepilogo da inviare" }); testo.value = hpRiepilogo(m);
    const canale = el("select", { "aria-label": "Come lo mandi" }, ...["email", "WhatsApp", "di persona", "altro"].map((c) => el("option", { value: c }, c)));
    const copia = el("button", { type: "button", class: "sec" }, "Copia il riepilogo"), segna = el("button", { type: "button" }, "Segna come inviato");
    copia.addEventListener("click", async () => { try { await navigator.clipboard.writeText(testo.value); avviso(""); copia.textContent = "Copiato"; } catch { testo.select(); avviso("Copia non riuscita: seleziona il testo e copialo a mano."); } });
    segna.addEventListener("click", async () => {
      if (!confirm("Segnare il foglio di " + nomeMese(m + "-01") + " come inviato al consulente?")) return;
      const r = await db.rpc("presenze_invio_registra", { p_mese: m + "-01", p_canale: canale.value, p_nota: null }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrPresenze();
    });
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, "Riepilogo di " + nomeMese(m + "-01")), el("p", { class: "muted" }, testo.value ? "Solo le voci diverse da «presente»: ferie, malattie, permessi… Il sistema non spedisce nulla: copia il testo e mandalo, poi segna l'invio." : "Il foglio di questo mese non ha ancora voci: niente da inviare."),
      testo, el("label", {}, "Come lo mandi"), canale, el("div", { class: "row", style: "margin-top:10px" }, copia, segna)));
    box.append(el("h2", {}, "Invii già fatti"));
    if (!hpInvii.length) { box.append(el("p", { class: "muted" }, "Nessun invio registrato.")); return; }
    box.append(tabellaGC([{ t: "Mese", forte: true, v: (x) => nomeMese(String(x.mese).slice(0, 7) + "-01") }, { t: "Inviato il", v: (x) => new Date(x.inviato_il).toLocaleString("it-IT", { day: "2-digit", month: "2-digit", year: "numeric", hour: "2-digit", minute: "2-digit" }) }, { t: "Come", v: (x) => x.canale || "—" }], hpInvii));
  }
  function hpCodiciVista(m, box) {
    box.append(el("p", { class: "muted" }, "I codici che lo studio paghe scrive nelle stampe di controllo. Il significato è la legenda stampata in fondo ai cedolini dello studio; il Confronto lo usa. Se un codice non ha ancora un significato, scegli tu la voce e tocca «Conferma»."));
    box.append(tabellaGC([
      { t: "Codice", forte: true, v: (c) => c.codice },
      { t: "Scritto nei cedolini", v: (c) => c.descrizione || "—" },
      { t: "Voce del foglio", v: (c) => { const sel = el("select", { "aria-label": "Voce per il codice " + c.codice }, el("option", { value: "" }, c.certo ? "Nessuna voce corrispondente" : "Non so"), ...HP_VOCI.map(([v]) => el("option", { value: v }, v))); sel.value = c.voce || ""; sel.dataset.codice = c.codice; return sel; } },
      { t: "Stato", v: (c) => (c.certo ? etichettaGC("Dai cedolini", "fatto") : c.voce ? etichettaGC("Probabile", "giallo") : etichettaGC("Da spiegare", "giallo")) },
      { t: "Azione", az: true, v: (c) => pulsanteGC("Conferma", async (b) => { const sel = b.closest("tr").querySelector("select"); if (!sel.value && !c.certo) { avviso("Scegli prima che cosa significa il codice " + c.codice + "."); return; } const r = await db.rpc("presenza_codice_imposta", { p_codice: c.codice, p_voce: sel.value, p_certo: true }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrPresenze(); }, "small sec") },
    ], hpCodici));
  }
  $("hp-mese").addEventListener("change", () => { hpSel = null; caricaHrPresenze(); });
  const hpSposta = (d) => { const [a, mm] = hpMese().split("-").map(Number), n = new Date(a, mm - 1 + d, 1); $("hp-mese").value = n.getFullYear() + "-" + String(n.getMonth() + 1).padStart(2, "0"); hpSel = null; caricaHrPresenze(); };
  $("hp-prec").addEventListener("click", () => hpSposta(-1)); $("hp-succ").addEventListener("click", () => hpSposta(1));

