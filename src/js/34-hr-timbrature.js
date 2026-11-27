  // ── HR: Timbrature ──
  const HB_VISTE = [["giorno", "Timbrature del giorno"], ["mese", "Ore del mese"], ["nuova", "Nuova timbratura"], ["sedi", "Sedi"]];
  let hbVista = "giorno", hbPers = [], hbSedi = [], hbTimb = [], hbSedeMod = null;
  const hbGiorno = () => { const v = $("hb-giorno").value; return /^\d{4}-\d{2}-\d{2}$/.test(v) ? v : hrOggi(); };
  const hbOraTxt = (iso) => new Date(iso).toLocaleTimeString("it-IT", { hour: "2-digit", minute: "2-digit" });
  const hbFmt = (min) => Math.floor(min / 60) + " h " + String(min % 60).padStart(2, "0") + " min";
  function hbCalcola(ev) {
    let tot = 0, aperto = null, inc = 0;
    ev.forEach((e) => { const t = new Date(e.momento).getTime(); if (e.tipo === "entrata") { if (aperto !== null) inc++; aperto = t; } else if (aperto !== null) { tot += t - aperto; aperto = null; } else inc++; });
    if (aperto !== null) inc++; return { min: Math.round(tot / 60000), inc };
  }
  async function caricaHrTimb() {
    avviso("");
    if (!$("hb-giorno").value) $("hb-giorno").value = hrOggi();
    const g = hbGiorno(), m = g.slice(0, 7);
    const da = hbVista === "mese" ? new Date(m + "-01T00:00:00") : new Date(g + "T00:00:00"), a = hbVista === "mese" ? new Date(Number(m.slice(0, 4)), Number(m.slice(5, 7)), 1) : new Date(da.getTime() + 86400000);
    const [pe, se, ti] = await Promise.all([
      db.from("anagrafica_collaboratori").select("id,nominativo,attivo").order("nominativo").limit(500),
      db.from("sedi").select("*").order("nome"),
      tutteLePagine(() => db.from("timbrature").select("*").eq("annullata", false).gte("momento", da.toISOString()).lt("momento", a.toISOString()).order("momento").order("id")),
    ]);
    const err = pe.error || se.error || ti.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    hbPers = pe.data || []; hbSedi = se.data || []; hbTimb = ti.data || [];
    disegnaHrTimb();
  }
  function disegnaHrTimb() {
    const t = $("hb-tabs"); t.replaceChildren();
    HB_VISTE.forEach(([k, n]) => { const b = el("button", { type: "button", class: k === hbVista ? "on" : "" }, n); b.addEventListener("click", () => { const rico = (k === "mese") !== (hbVista === "mese"); hbVista = k; if (rico) caricaHrTimb(); else disegnaHrTimb(); }); t.append(b); });
    const box = $("hb-corpo"); box.replaceChildren();
    ({ giorno: hbGiornoVista, mese: hbMeseVista, nuova: hbNuova, sedi: hbSediVista })[hbVista](box);
  }
  const hbNome = (id) => { const x = hbPers.find((p) => p.id === id) || {}; return x.nominativo || "—"; };
  function hbGruppi() { const per = new Map(); hbTimb.forEach((x) => { if (!per.has(x.dipendente_id)) per.set(x.dipendente_id, []); per.get(x.dipendente_id).push(x); }); return per; }
  function hbGiornoVista(box) {
    const per = hbGruppi(), righe = [...per.entries()].map(([id, ev]) => ({ id, nome: hbNome(id), ev, ...hbCalcola(ev) })).sort((a, b) => (a.nome < b.nome ? -1 : 1));
    box.append(cifreGC([["Persone che hanno timbrato", String(righe.length)], ["Fuori raggio", String(hbTimb.filter((x) => x.fuori_raggio).length)]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessuna timbratura in questo giorno.")); return; }
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.nome },
      { t: "Timbrature", v: (x) => x.ev.map((e) => hbOraTxt(e.momento) + (e.tipo === "entrata" ? " ▶" : " ■")).join("  ") },
      { t: "Ore", v: (x) => hbFmt(x.min) },
      { t: "Esito", v: (x) => { const w = el("span", {}); if (x.inc) w.append(etichettaGC("Incompleta", "giallo")); if (x.ev.some((e) => e.fuori_raggio)) w.append(etichettaGC("Fuori raggio", "rosso")); return w.childNodes.length ? w : etichettaGC("A posto", "fatto"); } },
    ], righe, { dettaglio: (x, td) => {
      td.replaceChildren(); const d = el("div", { class: "fp-dett" });
      x.ev.forEach((e) => { const sede = hbSedi.find((s) => s.id === e.sede_id);
        d.append(el("p", {}, hbOraTxt(e.momento) + " · " + e.tipo + (sede ? " · " + sede.nome : "") + (e.distanza_m !== null && e.distanza_m !== undefined ? " · a " + e.distanza_m + " m" : "") + " · " + e.fonte + (e.nota ? " · " + e.nota : "") + " ", e.fuori_raggio ? etichettaGC("Fuori raggio", "rosso") : null, " ",
          pulsanteGC("Annulla", async () => { const n = prompt("Perché annulli questa timbratura?", ""); if (n === null) return; const r = await db.rpc("timbratura_annulla", { p_id: e.id, p_nota: n }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrTimb(); }, "small sec"))); });
      td.append(d); } }));
  }
  function hbMeseVista(box) {
    const m = hbGiorno().slice(0, 7), per = new Map();
    hbTimb.forEach((x) => { const id = x.dipendente_id, g = new Date(x.momento); const k = g.getFullYear() + "-" + String(g.getMonth() + 1).padStart(2, "0") + "-" + String(g.getDate()).padStart(2, "0"); if (!per.has(id)) per.set(id, new Map()); const gg = per.get(id); if (!gg.has(k)) gg.set(k, []); gg.get(k).push(x); });
    const righe = [...per.entries()].map(([id, gg]) => { let min = 0, inc = 0; gg.forEach((ev) => { const c = hbCalcola(ev); min += c.min; inc += c.inc; }); return { nome: hbNome(id), giorni: gg.size, min, inc }; }).sort((a, b) => (a.nome < b.nome ? -1 : 1));
    box.append(el("h2", {}, "Ore di " + nomeMese(m + "-01")), cifreGC([["Ore totali", hbFmt(righe.reduce((t, x) => t + x.min, 0))], ["Persone", String(righe.length)]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessuna timbratura in questo mese.")); return; }
    box.append(tabellaGC([{ t: "Persona", forte: true, v: (x) => x.nome }, { t: "Giorni", n: true, v: (x) => x.giorni }, { t: "Ore", n: true, v: (x) => hbFmt(x.min) }, { t: "Da controllare", v: (x) => (x.inc ? etichettaGC(x.inc + " incomplete", "giallo") : "—") }], righe));
  }
  function hbPosizione(lat, lon, stato) {
    const b = el("button", { type: "button", class: "sec" }, "Usa la mia posizione");
    b.addEventListener("click", () => { if (!navigator.geolocation) { avviso("Questo telefono non dà la posizione."); return; } stato.textContent = "Cerco la posizione…";
      navigator.geolocation.getCurrentPosition((p) => { lat.value = p.coords.latitude.toFixed(6); lon.value = p.coords.longitude.toFixed(6); stato.textContent = "Posizione presa (precisione circa " + Math.round(p.coords.accuracy) + " m)."; }, () => { stato.textContent = "Posizione non disponibile: scrivi le coordinate a mano."; }, { enableHighAccuracy: true, timeout: 15000 }); });
    return b;
  }
  const hbNum = (v) => (String(v).trim() ? Number(String(v).replace(",", ".")) : null);
  function hbNuova(box) {
    let tipo = "entrata";
    const pers = el("select", { "aria-label": "Persona" }, el("option", { value: "" }, "Scegli una persona"), ...hbPers.filter((p) => p.attivo).map((p) => el("option", { value: p.id }, p.nominativo)));
    const adesso = new Date(); const ora = adesso.getFullYear() + "-" + String(adesso.getMonth() + 1).padStart(2, "0") + "-" + String(adesso.getDate()).padStart(2, "0") + "T" + String(adesso.getHours()).padStart(2, "0") + ":" + String(adesso.getMinutes()).padStart(2, "0");
    const quando = el("input", { type: "datetime-local", value: ora, "aria-label": "Quando" }), nota = el("input", { type: "text", placeholder: "Per esempio: ha dimenticato di timbrare", autocomplete: "off", "aria-label": "Nota" });
    const sede = el("select", { "aria-label": "Sede" }, el("option", { value: "" }, "Nessuna sede"), ...hbSedi.filter((x) => x.attiva).map((x) => el("option", { value: x.id }, x.nome)));
    const lat = el("input", { type: "text", inputmode: "decimal", placeholder: "Latitudine", "aria-label": "Latitudine" }), lon = el("input", { type: "text", inputmode: "decimal", placeholder: "Longitudine", "aria-label": "Longitudine" }), st = el("p", { class: "muted" });
    const vv = el("div", { class: "hp-vv" }), bt = [], agg = () => bt.forEach((b) => b.classList.toggle("on", b.dataset.v === tipo));
    ["entrata", "uscita"].forEach((t) => { const b = el("button", { type: "button", "data-v": t }, t); b.addEventListener("click", () => { tipo = t; agg(); }); bt.push(b); vv.append(b); }); agg();
    const salva = el("button", { type: "button" }, "Salva la timbratura");
    salva.addEventListener("click", async () => {
      if (!pers.value) { avviso("Scegli la persona."); return; } if (!quando.value) { avviso("Scegli giorno e ora."); return; }
      salva.disabled = true; const r = await db.rpc("timbratura_registra", { p_dip: pers.value, p_momento: new Date(quando.value).toISOString(), p_tipo: tipo, p_nota: nota.value, p_sede: sede.value || null, p_lat: hbNum(lat.value), p_lon: hbNum(lon.value) });
      if (r.error) { salva.disabled = false; avviso("Non salvata: " + r.error.message); return; } $("hb-giorno").value = quando.value.slice(0, 10); hbVista = "giorno"; await caricaHrTimb();
    });
    box.append(el("div", { class: "hp-forma card" }, el("b", {}, "Nuova timbratura (correzione del titolare)"), el("label", {}, "Persona"), pers, el("label", {}, "Che cosa"), vv, el("label", {}, "Giorno e ora"), quando,
      el("label", {}, "Sede (facoltativa)"), sede, el("label", {}, "Posizione (facoltativa: serve per la distanza dalla sede)"), el("div", { class: "hp-barra" }, el("div", {}, lat), el("div", {}, lon)), hbPosizione(lat, lon, st), st, el("label", {}, "Nota"), nota, el("div", { class: "row", style: "margin-top:10px" }, salva)));
  }
  function hbSediVista(box) {
    const m = hbSedeMod, nome = el("input", { type: "text", value: m ? m.nome : "", placeholder: "Per esempio Laboratorio", autocomplete: "off", "aria-label": "Nome della sede" }),
      lat = el("input", { type: "text", inputmode: "decimal", value: m && m.lat !== null ? String(m.lat) : "", placeholder: "Latitudine", "aria-label": "Latitudine" }), lon = el("input", { type: "text", inputmode: "decimal", value: m && m.lon !== null ? String(m.lon) : "", placeholder: "Longitudine", "aria-label": "Longitudine" }),
      raggio = el("input", { type: "text", inputmode: "numeric", value: m && m.raggio_m ? String(m.raggio_m) : "", placeholder: "Metri, per esempio 100", "aria-label": "Raggio ammesso in metri" }), st = el("p", { class: "muted" });
    const salva = el("button", { type: "button" }, m ? "Salva le modifiche" : "Aggiungi la sede");
    salva.addEventListener("click", async () => {
      const r = hbNum(raggio.value); if (r !== null && !(r >= 10 && r <= 5000)) { avviso("Il raggio va da 10 a 5000 metri."); return; }
      const x = await db.rpc("sede_salva", { p_id: m ? m.id : null, p_nome: nome.value, p_lat: hbNum(lat.value), p_lon: hbNum(lon.value), p_raggio: r, p_attiva: m ? m.attiva : true });
      if (x.error) { avviso("Non salvata: " + x.error.message); return; } hbSedeMod = null; await caricaHrTimb();
    });
    const form = el("div", { class: "hp-forma card" }, el("b", {}, m ? "Modifica la sede" : "Nuova sede"), el("label", {}, "Nome"), nome, el("div", { class: "hp-barra" }, el("div", {}, el("label", {}, "Latitudine"), lat), el("div", {}, el("label", {}, "Longitudine"), lon)), hbPosizione(lat, lon, st), st,
      el("label", {}, "Raggio ammesso (metri)"), raggio, el("div", { class: "row", style: "margin-top:10px" }, salva));
    if (m) { const an = el("button", { type: "button", class: "sec" }, "Lascia stare"); an.addEventListener("click", () => { hbSedeMod = null; disegnaHrTimb(); }); form.lastChild.append(an); }
    box.append(form);
    if (!hbSedi.length) { box.append(el("p", { class: "muted" }, "Nessuna sede: scrivi la prima. Stai nel posto di lavoro e tocca «Usa la mia posizione».")); return; }
    box.append(tabellaGC([
      { t: "Sede", forte: true, v: (x) => x.nome }, { t: "Posizione", v: (x) => (x.lat !== null && x.lon !== null ? x.lat + ", " + x.lon : "—") }, { t: "Raggio", n: true, v: (x) => (x.raggio_m ? x.raggio_m + " m" : "—") },
      { t: "Stato", v: (x) => etichettaGC(x.attiva ? "In uso" : "Non in uso", x.attiva ? "fatto" : "giallo") },
      { t: "Azioni", az: true, v: (x) => { const w = el("span", {}); w.append(pulsanteGC("Modifica", () => { hbSedeMod = x; disegnaHrTimb(); }, "small"), " ", pulsanteGC(x.attiva ? "Metti non in uso" : "Rimetti in uso", async () => { const r = await db.rpc("sede_salva", { p_id: x.id, p_nome: x.nome, p_lat: x.lat, p_lon: x.lon, p_raggio: x.raggio_m, p_attiva: !x.attiva }); if (r.error) { avviso("Non salvato: " + r.error.message); return; } await caricaHrTimb(); }, "small sec")); return w; } },
    ], hbSedi));
  }
  $("hb-giorno").addEventListener("change", caricaHrTimb);
  const hbSposta = (n) => { const d = new Date(hbGiorno() + "T12:00:00"); d.setDate(d.getDate() + n); $("hb-giorno").value = d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0"); caricaHrTimb(); };
  $("hb-prec").addEventListener("click", () => hbSposta(-1)); $("hb-succ").addEventListener("click", () => hbSposta(1));

