  // ── Verifica prima nota (sola lettura) ──
  async function caricaVerificaPN() {
    const box = $("vp-box"); box.textContent = "Carico…";
    const r = await tutteLePagine(() => db.from("prima_nota").select("id,registro,data,importo,riferimento,nota,fattura_id,movimento_id").is("annullato_il", null).gte("data", "2026-01-01").order("data", { ascending: false }).order("id"));
    if (r.error) { box.textContent = "Non riuscito: " + r.error.message; return; }
    const righe = r.data || []; box.textContent = "";
    const gruppi = {};
    righe.forEach((x) => { const k = x.registro + "|" + x.data + "|" + x.importo; (gruppi[k] = gruppi[k] || []).push(x); });
    const doppioni = Object.values(gruppi).filter((g) => g.length > 1);
    const sole = righe.filter((x) => !x.fattura_id && !x.movimento_id);
    box.append(cifreGC([["Registrazioni controllate", String(righe.length)], ["Possibili doppioni", String(doppioni.length)], ["Senza fattura né movimento", String(sole.length)]]));
    if (doppioni.length) {
      box.append(el("h2", {}, "Possibili doppioni (stessa data, registro e importo)"));
      box.append(tabellaGC([
        { t: "Data", forte: true, v: (g) => data(g[0].data) },
        { t: "Registro", v: (g) => g[0].registro },
        { t: "Importo", n: true, v: (g) => el("b", {}, soldi(g[0].importo)) },
        { t: "Registrazioni", v: (g) => g.map((x) => "n. " + x.id + " · " + (x.riferimento || x.nota || "senza descrizione")).join("  |  ") },
      ], doppioni.slice(0, 50), { classe: () => "giallo" }));
    }
    if (sole.length) {
      box.append(el("h2", {}, "Da collegare o confermare"));
      box.append(tabellaGC([
        { t: "N.", n: true, v: (x) => x.id },
        { t: "Data", forte: true, v: (x) => data(x.data) },
        { t: "Registro", v: (x) => x.registro },
        { t: "Nota", v: (x) => x.nota || "" },
        { t: "Importo", n: true, v: (x) => el("b", {}, soldi(x.importo)) },
      ], sole.slice(0, 50)));
    }
  }

