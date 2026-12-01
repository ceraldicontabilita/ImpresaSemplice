  // Lotti: richieste di prelievo sullo stesso nome canonico del magazzino.
  let lmNomi = [], lmSaldi = null, lmDaMagazzino = null;
  const lmTrovaNome = () => lmNomi.find((x) => norm2(x.nome) === norm2($("lm-nome").value.trim()));
  function lmTestoSaldo(id) {
    if (!lmSaldi) return "Giacenza non disponibile";
    return (lmSaldi.get(String(id)) || []).join(" · ") || "Nessuna giacenza registrata";
  }
  function lmMostraSaldo() {
    const n = lmTrovaNome(), saldo = $("lm-saldo");
    saldo.hidden = !n;
    saldo.textContent = n ? lmTestoSaldo(n.id) : "";
  }
  function apriLavagnaDaMagazzino(saldo) {
    lmDaMagazzino = saldo;
    vaiAPannello("lavmag");
  }
  async function caricaLavMag() {
    avviso("");
    const [lv, nn, saldi] = await Promise.all([
      db.from("lavagna_magazzino").select("*").order("id", { ascending: false }).limit(200),
      tutteLePagine(() => db.from("nomi_nostri").select("id,nome").order("nome").order("id")),
      tutteLePagine(() => db.from("magazzino_saldi_canonici").select("nome_nostro_id,unita_saldo,giacenza,formato").order("nome_nostro_id").order("unita_saldo").order("formato")),
    ]);
    if (lv.error || nn.error) { avviso("Lettura non riuscita: " + (lv.error || nn.error).message); return; }
    lmNomi = nn.data || []; $("lm-nomi").replaceChildren(...lmNomi.map((n) => el("option", { value: n.nome })));
    lmSaldi = saldi.error ? null : new Map();
    if (lmSaldi) for (const s of saldi.data || []) {
      const id = String(s.nome_nostro_id);
      if (!lmSaldi.has(id)) lmSaldi.set(id, []);
      lmSaldi.get(id).push(prNum(s.giacenza) + " " + s.unita_saldo + (s.formato ? " (formato da verificare)" : ""));
    }
    if (lmDaMagazzino) {
      $("modulo-lavmag").open = true;
      $("lm-nome").value = lmDaMagazzino.nome_nostro;
      if ([...$("lm-u").options].some((o) => o.value === lmDaMagazzino.unita_saldo)) $("lm-u").value = lmDaMagazzino.unita_saldo;
      $("lm-q").value = "";
      $("lm-testo").value = "";
      lmDaMagazzino = null;
      if (!$("p-lavmag").hidden) $("lm-q").focus();
    }
    lmMostraSaldo();
    const l = $("lm-lista"); l.replaceChildren();
    if ((lv.data || []).length) l.append(tabellaGC([
      { t: "Promemoria", forte: true, v: (v) => v.testo },
      { t: "Quantità", n: true, v: (v) => prNum(v.quantita) + " " + v.unita },
      { t: "Stato", v: (v) => v.stato === "da_prendere" ? etichettaGC("Da prendere", "giallo") : v.stato === "preso" ? etichettaGC("Preso", "fatto") : etichettaGC("Annullata", "neutro") },
      { t: "Giacenza", v: (v) => v.stato === "da_prendere" && v.nome_nostro_id ? lmTestoSaldo(v.nome_nostro_id) : "" },
      { t: "Chi e quando", v: (v) => (v.stato === "preso" ? "Preso da " + v.preso_da + " il " + new Date(v.preso_il).toLocaleString("it-IT") : "") + (v.nota ? (v.stato === "preso" ? " · " : "") + v.nota : "") },
      { t: "Azione", az: true, v: (v) => v.stato === "da_prendere" ? pulsanteGC("Annulla", async () => { await db.rpc("lavagna_annulla", { p_id: v.id }); await caricaLavMag(); }, "small sec") : "" },
    ], lv.data, { classe: (v) => v.stato === "da_prendere" ? "giallo" : "" }));
    if (!(lv.data || []).length) l.append(el("p", { class: "muted" }, "La lavagna è vuota."));
  }
  $("lm-nome").addEventListener("input", lmMostraSaldo);
  $("lm-aggiungi").addEventListener("click", async () => {
    const nome = $("lm-nome").value.trim(), n = lmTrovaNome();
    const q = Number($("lm-q").value.replace(",", ".")); if (!(q > 0)) { avviso("Scrivi la quantità."); return; }
    if (nome && !n) { avviso("Il prodotto deve essere un nome nostro del dizionario, oppure scrivi un promemoria libero."); return; }
    const testo = $("lm-testo").value.trim(); if (!n && !testo) { avviso("Scegli un prodotto o scrivi un promemoria."); return; }
    const salva = $("lm-aggiungi"); salva.disabled = true;
    try {
      const { error } = await db.rpc("lavagna_aggiungi", { p_nome: n ? n.id : null, p_testo: n ? null : testo, p_quantita: q, p_unita: $("lm-u").value });
      if (error) { avviso(error.message); return; }
      ["lm-nome", "lm-q", "lm-testo"].forEach((i) => { $(i).value = ""; }); await caricaLavMag();
    } finally { salva.disabled = false; }
  });
