  // ── Menu · carta dei clienti e QR ──
  let libQr = null;
  function caricaLibQr() {
    if (window.qrcode) return Promise.resolve();
    if (libQr) return libQr;
    libQr = new Promise((ok, no) => { const sc = document.createElement("script"); sc.src = "https://cdnjs.cloudflare.com/ajax/libs/qrcode-generator/1.4.4/qrcode.min.js"; sc.onload = ok; sc.onerror = () => no(new Error("lettore QR non caricato")); document.head.append(sc); });
    return libQr;
  }
  async function caricaCartaQr() {
    avviso("");
    const link = location.origin + "/carta.html"; $("cq-link").value = link; $("cq-apri").href = link;
    try { await caricaLibQr(); const q = window.qrcode(0, "M"); q.addData(link); q.make(); $("cq-qr").innerHTML = q.createSvgTag({ cellSize: 6, margin: 1, scalable: true }); }
    catch (e) { $("cq-qr").textContent = "QR non disponibile: " + e.message; }
    const [c, p, qromo] = await Promise.all([
      db.rpc("carta_pubblica"),
      tutteLePagine(() => db.from("menu_prodotti_elenco").select("id,nome,ricetta_id,prezzo_banco,prezzo_tavolo,visibilita,categoria").order("nome").order("id")),
      leggiImportatiQromo().then((data) => ({ data }), (error) => ({ error })),
    ]);
    if (c.error || p.error || qromo.error) { avviso("Lettura non riuscita: " + (c.error || p.error || qromo.error).message); return; }
    const inCarta = new Set(); ((c.data && c.data.categorie) || []).forEach((k) => (k.prodotti || []).forEach((x) => inCarta.add(x.id)));
    const catalogo = lista(p.data).filter((x) => nelCatalogoMenu(x, qromo.data));
    const fuori = catalogo.filter((x) => !inCarta.has(x.id));
    $("cq-n").textContent = inCarta.size; $("cq-no").textContent = fuori.length;
    const l = $("lista-cq"); l.replaceChildren();
    fuori.forEach((x) => {
      const motivo = x.prezzo_banco === null && x.prezzo_tavolo === null ? "nessun prezzo deciso" : !x.categoria ? "senza categoria" : x.visibilita === "esaurito" ? "esaurito" : x.visibilita === "nascosto" ? "nascosto" : x.visibilita === "stagione" ? "di stagione: la regola per pubblicarlo non è ancora definita" : x.visibilita === "orario" ? "fuori dal suo orario" : "categoria nascosta o fuori orario";
      const r = el("div", { class: "inv" }); r.append(el("span", { class: "f" }, x.nome), el("span", { class: "m", style: "grid-column:1/-1" }, motivo));
      const bp = el("button", { type: "button", class: "btn small", style: "grid-column:1/-1" }, "Imposta i prezzi"); bp.addEventListener("click", () => apriPrezzi(x.nome)); r.append(bp); l.append(r);
    });
    if (!fuori.length) l.append(el("p", { class: "muted" }, catalogo.length ? "Tutti i prodotti sono in carta." : "Nessun prodotto nel Menu."));
  }
  $("cq-copia").addEventListener("click", async () => { try { await navigator.clipboard.writeText($("cq-link").value); $("cq-copia").textContent = "Copiato"; } catch { $("cq-link").select(); } });
  $("cq-stampa").addEventListener("click", () => {
    const w = window.open("", "_blank"); if (!w) { avviso("Il browser ha bloccato la finestra di stampa."); return; }
    w.document.write("<!doctype html><title>QR carta</title><body style='font-family:sans-serif;text-align:center;margin:40px'><h1>Ceraldi Caffè</h1><p>Inquadra per vedere la carta</p><div style='width:320px;margin:auto'>" + $("cq-qr").innerHTML + "</div><p>" + $("cq-link").value + "</p></body>");
    w.document.close(); w.focus(); w.print();
  });

