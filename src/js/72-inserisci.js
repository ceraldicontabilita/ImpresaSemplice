  // ── Inserisci: registrazione manuale in prima nota (RPC prima_nota_inserisci) ──
  let insVerso = "entrata", insLegato = false;
  const oggiIt = () => { const d = new Date(); return String(d.getDate()).padStart(2, "0") + "/" + String(d.getMonth() + 1).padStart(2, "0") + "/" + d.getFullYear(); };
  const dataIso = (s) => { const m = /^(\d{1,2})\/(\d{1,2})\/(\d{4})$/.exec(s || ""); if (!m) return null; const iso = m[3] + "-" + m[2].padStart(2, "0") + "-" + m[1].padStart(2, "0"); return isNaN(new Date(iso)) ? null : iso; };
  function insSetVerso(v) { insVerso = v; $("ins-entrata").classList.toggle("primary", v === "entrata"); $("ins-uscita").classList.toggle("primary", v === "uscita"); }
  function caricaInserisci() {
    if (!insLegato) {
      insLegato = true;
      $("ins-entrata").onclick = () => insSetVerso("entrata");
      $("ins-uscita").onclick = () => insSetVerso("uscita");
      $("ins-indietro").onclick = () => { location.hash = "#/s3/registrazioni"; };
      $("ins-salva").onclick = salvaInserimento;
    }
    if (!$("ins-data").value) $("ins-data").value = oggiIt();
    insUltimi();
    insSetVerso(insVerso);
  }
  async function salvaInserimento() {
    const iso = dataIso($("ins-data").value.trim());
    if (!iso) return avviso("Data non valida: scrivila come gg/mm/aaaa.");
    const importo = Number(String($("ins-importo").value).trim().replace(/\./g, "").replace(",", "."));
    if (!(importo > 0)) return avviso("Importo non valido: deve essere maggiore di zero.");
    const categoria = $("ins-categoria").value.trim(), descrizione = $("ins-descrizione").value.trim();
    if (!categoria) return avviso("Scrivi la categoria.");
    if (!descrizione) return avviso("Scrivi la descrizione.");
    const btn = $("ins-salva"); btn.disabled = true;
    const { data: id, error } = await db.rpc("prima_nota_inserisci", { p_registro: $("ins-registro").value, p_data: iso, p_verso: insVerso, p_importo: importo, p_metodo: $("ins-metodo").value || null, p_categoria: categoria, p_descrizione: descrizione });
    btn.disabled = false;
    if (error) return avviso("Non registrato: " + error.message);
    $("ins-importo").value = ""; $("ins-descrizione").value = "";
    avviso("Registrato in prima nota (numero " + id + ").", true);
    insUltimi();
  }
  // Ultime 5 registrazioni fatte a mano, con «Annulla» (audit area 1, 0575): la riga non si cancella, resta annullata.
  async function insUltimi() {
    const box = $("ins-ultimi"); if (!box) return;
    const r = await db.from("prima_nota").select("id,registro,data,importo,categoria,nota,creato_il").eq("fonte", "inserimento manuale del titolare").is("annullato_il", null).order("creato_il", { ascending: false }).limit(5);
    box.replaceChildren();
    if (r.error) { box.append(el("p", { class: "muted" }, "Non letto: " + r.error.message)); return; }
    if (!(r.data || []).length) { box.append(el("p", { class: "muted" }, "Nessuna registrazione a mano ancora.")); return; }
    box.append(tabellaGC([
      { t: "Data", v: (x) => data(x.data) }, { t: "Registro", v: (x) => x.registro }, { t: "Importo", n: true, v: (x) => euro(x.importo) },
      { t: "Che cosa", forte: true, v: (x) => (x.categoria ? x.categoria + " · " : "") + (x.nota || "") },
      { t: "", az: true, v: (x) => pulsanteGC("Annulla", async (b) => {
        if (!confirm("Annullare questa registrazione? Resta nell'elenco come annullata.")) return;
        b.disabled = true; const a = await db.rpc("prima_nota_annulla_manuale", { p_id: x.id, p_motivo: null });
        if (a.error) { avviso("Non annullata: " + a.error.message); b.disabled = false; return; }
        avviso(a.data === "annullata" ? "Registrazione annullata." : "Questa registrazione non si può annullare da qui.", a.data === "annullata"); insUltimi();
      }) },
    ], r.data));
  }
