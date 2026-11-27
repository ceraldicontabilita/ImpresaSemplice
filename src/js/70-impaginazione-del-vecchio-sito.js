  // ── Impaginazione del vecchio sito: scheda del titolo (area, titolo, regola della pagina) ──
  function disegnaTestata(z, s) {
    const t = $("testata"); t.replaceChildren();
    document.querySelectorAll(".gc-assorbito").forEach((e) => e.classList.remove("gc-assorbito"));
    if (s.vuota) { t.hidden = true; return; }
    t.append(el("div", { class: "area" }, z.nome), el("h1", {}, s.nome));
    if (s.gruppo && window.innerWidth > 900) {
      const g = el("div", { class: "tabs gruppo", role: "group", "aria-label": "Viste di questa pagina" });
      z.schede.filter((x) => x.gruppo === s.gruppo && x.pannello).forEach((x) => { const b = el("button", { type: "button", class: x.id === s.id ? "on" : "" }, x.breve || x.nome); b.addEventListener("click", () => vaiNav(z.id + "/" + x.id)); g.append(b); });
      t.append(g);
    }
    // la prima riga di spiegazione del pannello (senza id: quelle con id si aggiornano da sole) passa nella scheda del titolo
    const p = document.getElementById("p-" + s.pannello);
    const intro = p && p.firstElementChild && p.firstElementChild.matches("p.muted") && !p.firstElementChild.id ? p.firstElementChild : null;
    if (intro && intro.textContent.trim()) { t.append(el("p", {}, intro.textContent.trim())); intro.classList.add("gc-assorbito"); }
    t.hidden = false;
  }
