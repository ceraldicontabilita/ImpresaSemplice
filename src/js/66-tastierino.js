  // ── Tastierino: ogni importo e ogni data scritti a mano ───────────────────
  // input.importo: valore in data-valore con il punto (12.50), mostrato «12,50 €». Vuoto = non deciso.
  // input.datait: valore in data-valore come aaaa-mm-gg, mostrato gg/mm/aaaa.
  const mostraImporto = (v) => v === "" || v === undefined || v === null ? "" : Number(v).toLocaleString("it-IT", { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + " €";
  function impostaCampo(inp, v) {
    inp.dataset.valore = v ?? "";
    inp.value = inp.classList.contains("datait") ? (v ? data(v) : "") : mostraImporto(v);
  }
  const valoreCampo = (inp) => inp.dataset.valore === "" || inp.dataset.valore === undefined ? null : inp.dataset.valore;
  let tastCampo = null, tastTesto = "";
  function tastDisegna() {
    const d = tastCampo.classList.contains("datait");
    if (d) { const c = tastTesto.padEnd(8, "_"); $("tast-vis").textContent = c.slice(0, 2) + "/" + c.slice(2, 4) + "/" + c.slice(4, 8); }
    else $("tast-vis").textContent = (tastTesto || "0") + " €";
  }
  function apriTastierino(inp) {
    tastCampo = inp;
    const v = valoreCampo(inp);
    if (inp.classList.contains("datait")) tastTesto = v ? v.slice(8, 10) + v.slice(5, 7) + v.slice(0, 4) : "";
    else tastTesto = v ? String(Number(v).toFixed(2)).replace(".", ",").replace(/,00$/, "") : "";
    const lab = document.querySelector('label[for="' + inp.id + '"]');
    $("tast-tit").textContent = (lab ? lab.textContent : "") + (inp.classList.contains("datait") ? " (gg/mm/aaaa)" : "");
    const g = $("tast-g"); g.replaceChildren();
    const tasti = ["1", "2", "3", "4", "5", "6", "7", "8", "9", inp.classList.contains("datait") ? "" : ",", "0", "⌫", "Vuoto", "Annulla", "OK"];
    tasti.forEach((t) => {
      const b = el("button", { type: "button" }, t); if (t === "OK") b.className = "ok";
      if (t === "") { b.disabled = true; b.style.visibility = "hidden"; }
      b.addEventListener("click", () => tastPremi(t)); g.append(b);
    });
    tastDisegna(); $("tast").hidden = false;
  }
  function tastPremi(t) {
    const d = tastCampo.classList.contains("datait");
    if (t === "Annulla") { $("tast").hidden = true; return; }
    if (t === "Vuoto") { impostaCampo(tastCampo, ""); $("tast").hidden = true; tastCampo.dispatchEvent(new Event("change")); return; }
    if (t === "⌫") tastTesto = tastTesto.slice(0, -1);
    else if (t === ",") { if (!tastTesto.includes(",")) tastTesto = (tastTesto || "0") + ","; }
    else if (t === "OK") {
      let v = "";
      if (d) {
        if (tastTesto.length !== 8) { $("tast-vis").textContent = "Data incompleta"; return; }
        const iso = tastTesto.slice(4) + "-" + tastTesto.slice(2, 4) + "-" + tastTesto.slice(0, 2);
        const x = new Date(iso + "T12:00:00Z");
        if (isNaN(x) || x.toISOString().slice(0, 10) !== iso) { $("tast-vis").textContent = "Data non valida"; return; }
        v = iso;
      } else if (tastTesto) {
        const n = Number(tastTesto.replace(",", "."));
        if (!isFinite(n)) return;
        v = n.toFixed(2);
      }
      impostaCampo(tastCampo, v); $("tast").hidden = true; tastCampo.dispatchEvent(new Event("change")); return;
    } else if (/\d/.test(t)) {
      if (d) { if (tastTesto.length < 8) tastTesto += t; }
      else { const dec = tastTesto.split(",")[1]; if ((dec === undefined || dec.length < 2) && tastTesto.replace(",", "").length < 9) tastTesto = (tastTesto === "0" ? "" : tastTesto) + t; }
    }
    tastDisegna();
  }
  document.addEventListener("click", (e) => { const i = e.target.closest("input.importo, input.datait"); if (i) { e.preventDefault(); apriTastierino(i); } });
  document.addEventListener("keydown", (e) => {
    if ($("tast").hidden) return;
    if (/^\d$/.test(e.key)) tastPremi(e.key); else if (e.key === "," || e.key === ".") tastPremi(",");
    else if (e.key === "Backspace") tastPremi("⌫"); else if (e.key === "Enter") tastPremi("OK"); else if (e.key === "Escape") tastPremi("Annulla");
    else return;
    e.preventDefault();
  });
  $("tast").addEventListener("click", (e) => { if (e.target.id === "tast") $("tast").hidden = true; });

