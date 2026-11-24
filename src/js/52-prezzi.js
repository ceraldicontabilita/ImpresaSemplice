  // ── Prezzi: un solo scrittore per tutte le pagine (funzione prodotto_prezzi_salva) ──
  const COLONNE_VETRINA = "id,codice,nome,categoria,origine,prezzo_banco,prezzo_tavolo,senza_prezzo,manca_tavolo,manca_banco,senza_descrizione,senza_foto,allergeni_da_confermare,visibilita";
  const prezzoTesto = (v) => (v === null || v === undefined ? "" : Number(v).toFixed(2).replace(".", ","));
  function leggiPrezzo(t) {
    const x = String(t || "").trim().replace(/\s|€/g, "").replace(",", ".");
    if (x === "") return { ok: true, v: null };
    if (!/^\d+(\.\d{1,2})?$/.test(x)) return { ok: false };
    const n = Number(x); return { ok: true, v: n === 0 ? null : n };
  }
  // Riga con i due prezzi e «Salva»: dopo il salvataggio si rilegge il prodotto dal database e si mostra ciò che c'è davvero.
  function rigaPrezzi(x, dopoSalva) {
    const r = el("div", { class: "riga-prezzi" });
    r.append(el("div", { class: "nome" }, x.nome + (x.categoria ? " · " + x.categoria : "")));
    const b = el("input", { type: "text", inputmode: "decimal", placeholder: "non deciso", value: prezzoTesto(x.prezzo_banco), "aria-label": "Prezzo banco di " + x.nome });
    const t = el("input", { type: "text", inputmode: "decimal", placeholder: "non deciso", value: prezzoTesto(x.prezzo_tavolo), "aria-label": "Prezzo tavolo di " + x.nome });
    r.append(el("div", {}, el("label", {}, "Banco (€)"), b), el("div", {}, el("label", {}, "Tavolo (€)"), t));
    const esito = el("div", { class: "esito muted" }, (x.codice || "") + (x.origine === "ricetta" ? " · da ricetta" : ""));
    const salva = el("button", { type: "button", class: "btn small" }, "Salva i prezzi");
    const vai = async () => {
      const pb = leggiPrezzo(b.value), pt = leggiPrezzo(t.value);
      if (!pb.ok || !pt.ok) { esito.textContent = "Prezzo non valido: scrivi un importo con al massimo due decimali (per esempio 1,30)."; return; }
      salva.disabled = true; esito.textContent = "Salvo…";
      const { error } = await db.rpc("prodotto_prezzi_salva", { p_id: x.id, p_banco: pb.v, p_tavolo: pt.v });
      if (error) { esito.textContent = "Non salvato: " + error.message + " (i valori scritti restano qui)."; salva.disabled = false; return; }
      const fresco = await db.from("menu_vetrina").select(COLONNE_VETRINA).eq("id", x.id).maybeSingle();
      salva.disabled = false;
      if (fresco.error || !fresco.data) { esito.textContent = "Salvato, ma non riesco a rileggere il prodotto: ricarica la pagina."; return; }
      b.value = prezzoTesto(fresco.data.prezzo_banco); t.value = prezzoTesto(fresco.data.prezzo_tavolo);
      esito.textContent = "✔ Salvato: banco " + (fresco.data.prezzo_banco === null ? "non deciso" : euro(fresco.data.prezzo_banco)) + " · tavolo " + (fresco.data.prezzo_tavolo === null ? "non deciso" : euro(fresco.data.prezzo_tavolo));
      if (dopoSalva) dopoSalva(fresco.data);
    };
    salva.addEventListener("click", vai); [b, t].forEach((i) => i.addEventListener("keydown", (e) => { if (e.key === "Enter") vai(); }));
    r.append(salva, esito); return r;
  }
  let prezziDati = [];
  async function apriPrezzi(cerca) {
    $("prezzi-pannello").hidden = false; document.body.style.overflow = "hidden";
    if (typeof cerca === "string") $("prezzi-cerca").value = cerca;
    $("prezzi-avviso").hidden = true;
    const r = await tutteLePagine(() => db.from("menu_vetrina").select(COLONNE_VETRINA).neq("visibilita", "nascosto").order("nome").order("id"));
    if (r.error) { $("prezzi-avviso").hidden = false; $("prezzi-avviso").textContent = "Lettura non riuscita: " + r.error.message; return; }
    prezziDati = r.data || []; disegnaPrezzi();
  }
  function disegnaPrezzi() {
    const q = $("prezzi-cerca").value.trim().toLowerCase(), f = $("prezzi-filtro").value, l = $("prezzi-lista"); l.replaceChildren();
    const vis = prezziDati.filter((x) => (!q || x.nome.toLowerCase().includes(q) || (x.codice || "").toLowerCase().includes(q))
      && (f === "tutti" || (f === "senza" && x.senza_prezzo) || (f === "tavolo" && x.manca_tavolo) || (f === "banco" && x.manca_banco)));
    if (!prezziDati.length) l.append(el("p", { class: "muted" }, "Nessun prodotto nel Menu: aggiungilo da Menu › Prodotti."));
    else if (!vis.length) l.append(el("p", { class: "muted" }, "Nessun prodotto con questa ricerca."));
    const resta = (x) => f === "tutti" || (f === "senza" && x.senza_prezzo) || (f === "tavolo" && x.manca_tavolo) || (f === "banco" && x.manca_banco);
    vis.slice(0, 60).forEach((x) => { const riga = rigaPrezzi(x, (n) => { Object.assign(x, n); if (!resta(x)) setTimeout(() => riga.remove(), 700); }); l.append(riga); });
    if (vis.length > 60) l.append(el("p", { class: "muted" }, "Altri " + (vis.length - 60) + " prodotti: restringi la ricerca."));
  }
  function chiudiPrezzi() { $("prezzi-pannello").hidden = true; document.body.style.overflow = ""; const att = document.querySelector("#schede .on"); if (att) att.click(); }
  $("prezzi-fab").addEventListener("click", () => apriPrezzi());
  $("prezzi-chiudi").addEventListener("click", chiudiPrezzi);
  $("prezzi-cerca").addEventListener("input", disegnaPrezzi); $("prezzi-filtro").addEventListener("change", disegnaPrezzi);
  document.addEventListener("keydown", (e) => { if (e.key === "Escape" && !$("prezzi-pannello").hidden) chiudiPrezzi(); });

