  // ── HR: 13ª e 14ª, TFR, Calcola F24 ──
  // Dati letti dai cedolini dello studio (tabella cedolini_voci, migrazione 0371): importi stampati, mai calcolati a mano.
  let cvRighe = null, cvNomi = new Map();
  async function cvCarica() {
    if (cvRighe) return true;
    const q = await tutteLePagine(() => db.from("cedolini_voci_elenco").select("*").order("anno").order("mese").order("nominativo").order("cedolino_id"));
    if (q.error) { avviso("Lettura non riuscita: " + q.error.message); return false; }
    // la persona si legge per id (dipendente_id): il nome si scrive dall'Anagrafica, non dal testo del cedolino (che in 125 casi manca)
    const an = await db.from("anagrafica_collaboratori").select("id,nominativo").limit(500), nomiAn = new Map((an.data || []).map((x) => [String(x.id), x.nominativo]));
    cvRighe = q.data; cvRighe.forEach((x) => { x.chiave = x.dipendente_id ? String(x.dipendente_id) : "n:" + (x.nominativo || ""); x.persona = nomiAn.get(String(x.dipendente_id)) || x.nominativo || "—"; });
    cvNomi = new Map(cvRighe.map((x) => [x.chiave, x.persona])); return true;
  }
  const cvNome = (k) => cvNomi.get(k) || "—", cvPerNome = (a, b) => (cvNome(a) < cvNome(b) ? -1 : cvNome(a) > cvNome(b) ? 1 : 0);
  const cvImp = (v) => (v === null || v === undefined ? "—" : euro(v));
  const cvMese = (r) => String(r.mese).padStart(2, "0") + "/" + r.anno;
  const cvApri = (r) => (r.drive_id ? fpLink(r.drive_id, "Apri cedolino") : "");
  // 13ª e 14ª
  async function caricaHrMens() {
    avviso(""); if (!(await cvCarica())) return;
    const anni = [...new Set(cvRighe.map((x) => x.anno))].sort((a, b) => b - a), sa = $("mn-anno"), pa = sa.value;
    sa.replaceChildren(...anni.map((a) => el("option", { value: String(a) }, String(a)))); if (pa && anni.map(String).includes(pa)) sa.value = pa;
    const sp = $("mn-persona"), pp = sp.value; sp.replaceChildren(el("option", { value: "" }, "Tutte le persone"), ...[...new Set(cvRighe.map((x) => x.chiave))].sort(cvPerNome).map((k) => el("option", { value: k }, cvNome(k)))); sp.value = pp;
    disegnaHrMens();
  }
  function disegnaHrMens() {
    const anno = Number($("mn-anno").value), pers = $("mn-persona").value, box = $("mn-corpo"); box.replaceChildren(); $("mn-cifre").replaceChildren();
    const righe = cvRighe.filter((x) => x.anno === anno && (!pers || x.chiave === pers));
    const per = new Map(); righe.forEach((x) => { if (!per.has(x.chiave)) per.set(x.chiave, []); per.get(x.chiave).push(x); });
    const lista = [...per.entries()].map(([k, r]) => ({ n: cvNome(k), r, t13: r.reduce((t, x) => t + Number(x.rateo_13 || 0), 0), t14: r.reduce((t, x) => t + Number(x.rateo_14 || 0), 0), ced13: r.filter((x) => x.tipo === "tredicesima") })).filter((x) => x.t13 || x.t14 || x.ced13.length).sort((a, b) => (a.n < b.n ? -1 : 1));
    $("mn-cifre").append(cifreGC([["13ª nel " + anno, euro(lista.reduce((t, x) => t + x.t13, 0))], ["14ª nel " + anno, euro(lista.reduce((t, x) => t + x.t14, 0))]]));
    if (!lista.length) { box.append(el("p", { class: "muted" }, "Nei cedolini del " + anno + " non ci sono voci di 13ª o 14ª.")); return; }
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.n },
      { t: "13ª", n: true, v: (x) => (x.t13 ? euro(x.t13) : "—") },
      { t: "14ª", n: true, v: (x) => (x.t14 ? euro(x.t14) : "—") },
      { t: "Mesi con la voce", v: (x) => x.r.filter((m) => m.rateo_13 || m.rateo_14).map((m) => String(m.mese).padStart(2, "0")).join(", ") || "—" },
    ], lista, { dettaglio: (x, td) => { td.replaceChildren(); const d = el("div", { class: "fp-dett" });
      x.r.filter((m) => m.rateo_13 || m.rateo_14 || m.tipo === "tredicesima").forEach((m) => d.append(el("p", {}, cvMese(m) + (m.tipo === "tredicesima" ? " · cedolino di tredicesima: netto " + cvImp(m.netto) : ": 13ª " + cvImp(m.rateo_13) + " · 14ª " + cvImp(m.rateo_14)) + " ", cvApri(m))));
      td.append(d); } }));
  }
  $("mn-anno").addEventListener("change", disegnaHrMens); $("mn-persona").addEventListener("change", disegnaHrMens);

  // TFR
  const TF_VISTE = [["situazione", "Situazione"], ["acconti", "Acconti già dati"], ["simulazione", "Simulazione"]];
  let tfVista = "situazione", tfPers = "", tfCed = "";
  const tfMaturato = (r) => Number(r.tfr_fondo || 0) + Number(r.tfr_rivalutazione || 0) - Number(r.tfr_imp_rival || 0) + Number(r.tfr_quota_anno || 0) - Number(r.tfr_anticipi || 0);
  async function caricaHrTfr() { avviso(""); if (!(await cvCarica())) return; disegnaHrTfr(); }
  function disegnaHrTfr() {
    const t = $("tf-tabs"); t.replaceChildren();
    TF_VISTE.forEach(([k, n]) => { const b = el("button", { type: "button", class: k === tfVista ? "on" : "" }, n); b.addEventListener("click", () => { tfVista = k; disegnaHrTfr(); }); t.append(b); });
    const box = $("tf-corpo"); box.replaceChildren();
    ({ situazione: tfSituazione, acconti: tfAcconti, simulazione: tfSimulazione })[tfVista](box);
  }
  const tfPerPersona = () => { const per = new Map(); cvRighe.forEach((x) => { if (!per.has(x.chiave)) per.set(x.chiave, []); per.get(x.chiave).push(x); }); return per; };
  function tfSituazione(box) {
    const righe = [...tfPerPersona().entries()].map(([k, r]) => { const n = cvNome(k); const ok = r.filter((x) => x.tfr_fondo !== null); const u = ok.length ? ok[ok.length - 1] : null, g = r.filter((x) => x.tfr_grezzo).pop(); return { n, u, g, ultimo: r[r.length - 1] }; }).filter((x) => x.u || x.g).sort((a, b) => (a.n < b.n ? -1 : 1));
    box.append(cifreGC([["Persone con il TFR letto", String(righe.filter((x) => x.u).length)], ["Maturato stimato (somma)", euro(righe.reduce((t, x) => t + (x.u ? tfMaturato(x.u) : 0), 0))]]));
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (x) => x.n },
      { t: "Letto sul cedolino di", v: (x) => (x.u ? cvMese(x.u) : "—") },
      { t: "Fondo 31/12", n: true, v: (x) => (x.u ? cvImp(x.u.tfr_fondo) : "—") },
      { t: "Rivalutazione", n: true, v: (x) => (x.u ? cvImp(x.u.tfr_rivalutazione) : "—") },
      { t: "Imposta riv.", n: true, v: (x) => (x.u ? cvImp(x.u.tfr_imp_rival) : "—") },
      { t: "Quota anno", n: true, v: (x) => (x.u ? cvImp(x.u.tfr_quota_anno) : "—") },
      { t: "Anticipi", n: true, v: (x) => (x.u ? cvImp(x.u.tfr_anticipi) : "—") },
      { t: "Maturato (stima)", n: true, v: (x) => (x.u ? el("b", {}, euro(tfMaturato(x.u))) : x.g ? etichettaGC("Non leggibile con sicurezza", "giallo") : "—") },
      { t: "Originale", az: true, v: (x) => (x.u ? cvApri(x.u) : x.g ? cvApri(x.ultimo) : "") },
    ], righe, { dettaglio: (x, td) => { td.replaceChildren(); const d = el("div", { class: "fp-dett" });
      if (!x.u && x.g) d.append(el("p", {}, "Importo del TFR non letto (nuovo assunto: nel cedolino ci sono meno di quattro numeri). Non serve: conta l'importo netto del cedolino, che è letto per tutti. Numeri visti: " + x.g.tfr_grezzo + "."));
      else d.append(el("p", {}, "Retribuzione utile per il TFR nel mese: " + cvImp(x.u.retr_utile_tfr) + "."));
      td.append(d); } }));
    box.append(el("p", { class: "muted" }, "Il blocco T.F.R. dei cedolini è stato controllato sul PDF (colonne: F.do 31/12, Rivalutaz., Imp.rival., Quota anno, TFR a fondi, Anticipi)."));
  }
  function tfAcconti(box) {
    const righe = []; tfPerPersona().forEach((r, k) => { const n = cvNome(k); const anni = new Map(); r.filter((x) => x.tfr_anticipi !== null).forEach((x) => { if (!anni.has(x.anno)) anni.set(x.anno, { n, anno: x.anno, importo: Number(x.tfr_anticipi), da: x }); anni.get(x.anno).importo = Number(x.tfr_anticipi); }); anni.forEach((o) => righe.push(o)); });
    righe.sort((a, b) => b.anno - a.anno || (a.n < b.n ? -1 : 1));
    box.append(cifreGC([["Anticipi registrati", String(righe.length)], ["Importo", euro(righe.reduce((t, x) => t + x.importo, 0))]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nei cedolini letti non risultano anticipi sul TFR.")); return; }
    box.append(tabellaGC([{ t: "Persona", forte: true, v: (x) => x.n }, { t: "Anno", n: true, v: (x) => x.anno }, { t: "Dal cedolino di", v: (x) => cvMese(x.da) }, { t: "Anticipi nell'anno", n: true, v: (x) => euro(x.importo) }, { t: "Originale", az: true, v: (x) => cvApri(x.da) }], righe));
  }
  function tfSimulazione(box) {
    const per = tfPerPersona(), nomi = [...per.keys()].sort(cvPerNome);
    const sp = el("select", { "aria-label": "Persona" }, el("option", { value: "" }, "Scegli una persona"), ...nomi.map((k) => el("option", { value: k }, cvNome(k)))); sp.value = tfPers;
    box.append(el("div", { class: "fp-filtri" }, el("div", {}, el("label", {}, "Persona"), sp)));
    const out = el("div", {}); box.append(out);
    const disegna = () => { out.replaceChildren(); tfPers = sp.value; if (!tfPers) { out.append(el("p", { class: "muted" }, "Scegli una persona: la simulazione parte dal suo ultimo cedolino e si può rifare su un mese passato.")); return; }
      const ok = per.get(tfPers).filter((x) => x.tfr_fondo !== null); if (!ok.length) { out.append(el("p", { class: "muted" }, "Per questa persona il TFR non è leggibile con sicurezza dai cedolini (vedi «Situazione»).")); return; }
      const sc = el("select", { "aria-label": "Mese del cedolino" }, ...ok.slice().reverse().map((x) => el("option", { value: x.cedolino_id }, cvMese(x)))); if (tfCed && ok.some((x) => x.cedolino_id === tfCed)) sc.value = tfCed; tfCed = sc.value;
      const r = ok.find((x) => x.cedolino_id === sc.value), restano = 12 - r.mese, mensile = r.retr_utile_tfr ? Number(r.retr_utile_tfr) / 13.5 : null;
      sc.addEventListener("change", () => { tfCed = sc.value; disegna(); });
      out.append(el("div", { class: "fp-filtri" }, el("div", {}, el("label", {}, "Situazione al cedolino di"), sc)));
      out.append(cifreGC([["Maturato a " + cvMese(r) + " (stima)", euro(tfMaturato(r))]]));
      out.append(tabellaGC([{ t: "Voce", forte: true, v: (x) => x[0] }, { t: "Importo", n: true, v: (x) => x[1] }], [["Fondo al 31/12 dell'anno prima", cvImp(r.tfr_fondo)], ["+ Rivalutazione", cvImp(r.tfr_rivalutazione)], ["− Imposta sulla rivalutazione", cvImp(r.tfr_imp_rival)], ["+ Quota dell'anno fino a questo mese", cvImp(r.tfr_quota_anno)], ["− Anticipi già dati", cvImp(r.tfr_anticipi)], ["= Maturato (stima)", euro(tfMaturato(r))]]));
      if (mensile !== null && restano > 0) out.append(el("div", { class: "msg ok" }, "Se il rapporto continua fino al 31/12/" + r.anno + ": circa " + euro(tfMaturato(r) + restano * mensile) + " (quota mensile circa " + euro(mensile) + " = retribuzione utile " + cvImp(r.retr_utile_tfr) + " ÷ 13,5, per " + restano + " mesi; senza altra rivalutazione)."));
      out.append(el("p", { class: "muted" }, "È una stima per orientarsi: la cifra vera la calcola il consulente alla cessazione.")); };
    sp.addEventListener("change", () => { tfCed = ""; disegna(); }); disegna();
  }

  // Calcola F24
  const XF_CODICI = [["1001", "Ritenute IRPEF"], ["1075", "Imposta sostitutiva"], ["3802", "Addizionale regionale"], ["3848", "Add. comunale (saldo)"], ["3847", "Add. comunale (acconto)"]];
  let xfVista = "confronto", xfStime = [], xfModelli = [];
  const xfMese = () => { const v = $("xf-mese").value; if (/^\d{4}-\d{2}$/.test(v)) return v; const d = new Date(); d.setDate(1); d.setMonth(d.getMonth() - 1); return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0"); };
  async function caricaHrF24() {
    avviso(""); if (!(await cvCarica())) return; if (!$("xf-mese").value) $("xf-mese").value = xfMese();
    const m = xfMese(), anno = Number(m.slice(0, 4)), mese = Number(m.slice(5, 7)), s = new Date(anno, mese, 1), ms = s.getFullYear() + "-" + String(s.getMonth() + 1).padStart(2, "0") + "-01";
    const [st, mo] = await Promise.all([db.from("calcola_f24_stime").select("*").eq("anno", anno).eq("mese", mese), db.from("calcola_f24_modelli").select("*").eq("mese_scadenza", ms)]);
    const err = st.error || mo.error; if (err) { avviso("Lettura non riuscita: " + err.message); return; }
    xfStime = st.data || []; xfModelli = mo.data || []; disegnaHrF24();
  }
  function disegnaHrF24() {
    const t = $("xf-tabs"); t.replaceChildren();
    [["confronto", "Stima e confronto"], ["persone", "Dettaglio per persona"]].forEach(([k, n]) => { const b = el("button", { type: "button", class: k === xfVista ? "on" : "" }, n); b.addEventListener("click", () => { xfVista = k; disegnaHrF24(); }); t.append(b); });
    const box = $("xf-corpo"); box.replaceChildren(); $("xf-cifre").replaceChildren();
    if (xfVista === "persone") xfPersone(box); else xfConfronto(box);
  }
  function xfConfronto(box) {
    const m = xfMese(), stime = new Map(xfStime.map((x) => [x.codice, x])), mod = new Map(xfModelli.map((x) => [x.codice, x]));
    const righe = XF_CODICI.map(([c, d]) => { const s = stime.get(c), f = mod.get(c), si = s && s.importo !== null ? Number(s.importo) : 0, fi = f ? Number(f.importo) : null; let esito, tipo;
      if (!f) { esito = si ? "F24 del consulente non ancora in archivio" : "—"; tipo = si ? "giallo" : "neutro"; } else if (Math.abs(si - fi) < 0.005) { esito = "Uguale"; tipo = "fatto"; }
      else if ((f.importi_modelli || []).some((v) => Math.abs(Number(v) - si) < 0.005)) { esito = "Uguale a un altro modello (il più recente è " + euro(fi) + ")"; tipo = "info"; }
      else { esito = "Differenza di " + euro(si - fi); tipo = "rosso"; }
      return { c, d, si, f, fi, esito, tipo, persone: s ? s.persone : 0 }; }).filter((x) => x.si || x.f);
    const tot = righe.reduce((a, x) => a + x.si, 0), totF = righe.reduce((a, x) => a + (x.fi || 0), 0);
    $("xf-cifre").append(cifreGC([["Stima di " + nomeMese(m + "-01"), euro(tot)], ["F24 del consulente", righe.some((x) => x.f) ? euro(totF) : "non in archivio"]]));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Per questo mese non ci sono ritenute lette dai cedolini.")); return; }
    box.append(tabellaGC([
      { t: "Voce", forte: true, v: (x) => x.c + " · " + x.d },
      { t: "Stima dai cedolini", n: true, v: (x) => euro(x.si) + (x.persone ? " (" + x.persone + " pers.)" : "") },
      { t: "F24 del consulente", n: true, v: (x) => (x.f ? euro(x.fi) + " · scade " + hrData(String(x.f.scadenza).slice(0, 10)) : "—") },
      { t: "Esito", v: (x) => etichettaGC(x.esito, x.tipo) },
      { t: "Originale", az: true, v: (x) => (x.f && x.f.drive_id ? fpLink(x.f.drive_id, "Apri F24") : "") },
    ], righe));
    const inps = stime.get("INPS lavoratore"); if (inps && inps.importo) box.append(el("p", { class: "muted" }, "Contributi INPS a carico dei lavoratori nei cedolini del mese (IVS e FIS): " + euro(inps.importo) + ". Il DM10 comprende anche la quota dell'azienda: lo calcola il consulente."));
    box.append(el("p", { class: "muted" }, "Nei mesi in cui qualcuno cessa possono esserci conguagli (addizionali, ritenute) che il consulente mette nell'F24 e che qui non si leggono: la differenza si vede nel «Dettaglio per persona»."));
  }
  function xfPersone(box) {
    const m = xfMese(), anno = Number(m.slice(0, 4)), mese = Number(m.slice(5, 7));
    const righe = cvRighe.filter((x) => x.anno === anno && x.mese === mese && x.tipo === "mensile").map((x) => ({ x, irpef: Number(x.ritenute_irpef || 0) + Number(x.ritenute_tass_aut || 0) })).sort((a, b) => (a.x.persona < b.x.persona ? -1 : 1));
    if (!righe.length) { box.append(el("p", { class: "muted" }, "Nessun cedolino letto in questo mese.")); return; }
    box.append(tabellaGC([
      { t: "Persona", forte: true, v: (r) => r.x.persona }, { t: "1001", n: true, v: (r) => cvImp(r.irpef) }, { t: "1075", n: true, v: (r) => cvImp(r.x.imposta_sost) },
      { t: "3802", n: true, v: (r) => cvImp(r.x.add_regionale) }, { t: "3848", n: true, v: (r) => cvImp(r.x.add_comunale) }, { t: "3847", n: true, v: (r) => cvImp(r.x.acconto_add_comunale) },
      { t: "INPS lavoratore", n: true, v: (r) => cvImp(Number(r.x.contributo_ivs || 0) + Number(r.x.fis || 0)) }, { t: "Cedolino", az: true, v: (r) => cvApri(r.x) },
    ], righe));
  }
  $("xf-mese").addEventListener("change", caricaHrF24);
  const xfSposta = (d) => { const [a, mm] = xfMese().split("-").map(Number), n = new Date(a, mm - 1 + d, 1); $("xf-mese").value = n.getFullYear() + "-" + String(n.getMonth() + 1).padStart(2, "0"); caricaHrF24(); };
  $("xf-prec").addEventListener("click", () => xfSposta(-1)); $("xf-succ").addEventListener("click", () => xfSposta(1));
