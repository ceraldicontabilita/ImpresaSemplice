(() => {
  "use strict";
  const $ = (id) => document.getElementById(id);
  const url = "https://qswbzkfyphpzivjogthe.supabase.co";
  const chiavePubblica = "sb_publishable_8HozqKCYGdsUh2ai1Euk8g_QvlqG2ir";
  const categorie = {fatture: "Fatture", corrispettivi: "Corrispettivi", certificazioni: "Certificazioni fornitori", altri: "Altri documenti"};
  const formati = {
    pdf: "application/pdf", xml: "application/xml", p7m: "application/octet-stream", zip: "application/zip",
    jpg: "image/jpeg", jpeg: "image/jpeg", png: "image/png", webp: "image/webp", txt: "text/plain", csv: "text/csv",
    docx: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    xlsx: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
  };
  const formatiStorici = {eml: "application/octet-stream", xls: "application/octet-stream"};
  const estensioni = {auto: Object.keys(formati), fatture: ["xml", "p7m", "pdf"], certificazioni: ["pdf", "p7m"], altri: Object.keys(formati)};
  const limiteByte = 20_000_000;
  const pagina = 50;
  const data = new Intl.DateTimeFormat("it-IT", {dateStyle: "medium", timeZone: "Europe/Rome"});
  const estensione = (nome) => nome.split(".").at(-1).toLowerCase();
  const parametri = new URLSearchParams(location.search);
  const filtroIniziale = parametri.get("tipo");
  let db, deposito, posizione = 0, richiestaElenco = 0, attesaRicerca, urlAnteprima;

  function messaggio(testo) {
    $("messaggio").textContent = testo;
    $("messaggio").hidden = !testo;
  }

  async function avvia() {
    if (!window.supabase) throw new Error("Ricarica la pagina per collegarti al gestionale.");
    db = window.supabase.createClient(url, chiavePubblica);
    const accesso = await db.auth.getSession();
    if (accesso.error) throw accesso.error;
    if (!accesso.data.session) return mostraAccesso();
    const {data: ammesso, error} = await db.rpc("ammesso");
    if (error) throw error;
    if (!ammesso) return mostraAccesso();
    deposito = db.storage.from("archivio-originali");
    if (Object.hasOwn(categorie, filtroIniziale)) {
      $("categoria").value = filtroIniziale;
    }
    if (Object.hasOwn(estensioni, filtroIniziale)) $("tipo").value = filtroIniziale;
    if (parametri.get("carica") === "1") $("caricamento").open = true;
    aggiornaModulo();
    $("stato-accesso").hidden = true;
    $("archivio").hidden = false;
    $("recupero-originali").hidden = parametri.get("recupero") !== "1";
    if (parametri.has("origine") || parametri.has("documento")) {
      try { await apriCollegato(); }
      catch (errore) { messaggio(errore.message || "Originale non disponibile."); }
    }
    await aggiornaElenco();
    try { await caricaFornitori(); }
    catch { $("fornitore").options[0].textContent = "Elenco non disponibile. Ricarica la pagina."; }
    db.auth.onAuthStateChange((evento) => { if (evento === "SIGNED_OUT") mostraAccesso(); });
  }

  async function apriCollegato() {
    let id = parametri.get("documento");
    if (!id) {
      const {data: posizioni, error} = await db.from("documenti_posizioni")
        .select("documento_id").eq("drive_id", parametri.get("origine"));
      if (error) throw new Error("Verifica del collegamento non disponibile. Riprova.");
      const ids = [...new Set((posizioni || []).map(p => p.documento_id))];
      if (ids.length !== 1) throw new Error("Originale da verificare: collegamento assente o non univoco.");
      id = ids[0];
    }
    const [copia, documento] = await Promise.all([
      db.from("documenti_originali_storage").select("percorso").eq("documento_id", id).eq("stato", "verificato").maybeSingle(),
      db.from("documenti").select("nome_file").eq("id", id).maybeSingle(),
    ]);
    if (copia.error || documento.error) throw new Error("Verifica dell'originale non disponibile. Riprova.");
    if (!copia.data?.percorso || !documento.data) throw new Error("Originale da recuperare in archivio.");
    const doc = {percorso: copia.data.percorso, nome: documento.data.nome_file};
    const collegato = document.createElement("section");
    collegato.setAttribute("aria-label", "Originale collegato");
    collegato.append(riga(doc));
    $("documenti").before(collegato);
    const anteprima = ["pdf", "xml", "txt", "csv"].includes(estensione(doc.percorso));
    await apriFile(doc, parametri.get("scarica") !== "1" && anteprima);
  }

  function mostraAccesso() {
    ++richiestaElenco;
    if ($("anteprima").open) $("anteprima").close();
    $("documenti").replaceChildren();
    $("archivio").hidden = true;
    $("stato-accesso").hidden = false;
    $("stato-accesso").textContent = "L’archivio è riservato agli utenti ammessi.";
    $("accesso").hidden = false;
  }

  async function caricaFornitori() {
    const blocco = 250;
    let inizio = 0;
    while (true) {
      const {data: fornitori, error} = await db.from("fornitori_scheda")
        .select("soggetto_id,denominazione,partita_iva").not("soggetto_id", "is", null)
        .order("denominazione").order("soggetto_id").range(inizio, inizio + blocco - 1);
      if (error) throw error;
      for (const f of fornitori) {
        const nome = [f.denominazione, f.partita_iva].filter(Boolean).join(" · ");
        $("fornitore").add(new Option(nome, f.soggetto_id));
        $("fornitore-filtro").add(new Option(nome, f.soggetto_id));
      }
      if (fornitori.length < blocco) return;
      inizio += blocco;
    }
  }

  function aggiornaModulo() {
    const tipo = $("tipo").value;
    const certificazione = tipo === "certificazioni";
    $("campo-fornitore").hidden = !certificazione;
    $("fornitore").required = certificazione;
    $("file").accept = estensioni[tipo].map((ext) => "." + ext).join(",");
    $("formati").textContent = (tipo === "auto" || tipo === "fatture" || tipo === "altri" ? "Fatture dal 1° gennaio 2026 e chiusure RT del 2026. " : "") +
      estensioni[tipo].join(", ").toUpperCase() + " · fino a 20 MB per file";
  }

  async function aggiornaElenco(continua = false) {
    const richiesta = ++richiestaElenco;
    if (!continua) posizione = 0;
    $("filtro-fornitore").hidden = $("categoria").value !== "certificazioni";
    $("stato-elenco").textContent = "Caricamento…";
    $("altri").disabled = true;
    if (!continua) $("documenti").replaceChildren();
    let q = db.from("archivio_originali").select("percorso,categoria,nome,caricato_il,denominazione_fornitore")
      .order("caricato_il", {ascending: false}).order("percorso").range(posizione, posizione + pagina);
    if ($("categoria").value) q = q.eq("categoria", $("categoria").value);
    const fornitore = $("fornitore-filtro").value;
    if (!$("filtro-fornitore").hidden && fornitore) q = q.eq("fornitore", fornitore);
    const testo = $("cerca").value.trim().replace(/[\\%_]/g, "\\$&");
    if (testo) q = q.ilike("nome", "%" + testo + "%");
    const {data: documenti, error} = await q;
    if (richiesta !== richiestaElenco) return;
    $("altri").disabled = false;
    $("altri").hidden = true;
    if (error) {
      $("stato-elenco").textContent = "Impossibile leggere l’archivio. Riprova.";
      return;
    }
    for (const d of documenti.slice(0, pagina)) $("documenti").append(riga(d));
    $("altri").hidden = documenti.length <= pagina;
    posizione += Math.min(documenti.length, pagina);
    $("stato-elenco").textContent = posizione === 0
      ? (fornitore && !$("filtro-fornitore").hidden && !testo ? "Nessuna certificazione archiviata. Puoi caricare un PDF o un P7M." : "Nessun documento trovato.")
      : "";
  }

  function riga(doc) {
    const li = document.createElement("li");
    const info = document.createElement("div");
    const nome = document.createElement("strong");
    const note = document.createElement("small");
    nome.textContent = doc.nome;
    note.textContent = [categorie[doc.categoria], doc.denominazione_fornitore, doc.caricato_il ? data.format(new Date(doc.caricato_il)) : "Originale verificato"].filter(Boolean).join(" · ");
    info.append(nome, note);
    const azioni = document.createElement("div");
    const apribile = ["pdf", "xml", "txt", "csv"].includes(estensione(doc.percorso));
    if (apribile) azioni.append(pulsante("Apri", () => apriFile(doc, true)));
    azioni.append(pulsante("Scarica", () => apriFile(doc, false)));
    li.append(info, azioni);
    return li;
  }

  function pulsante(testo, azione) {
    const elemento = document.createElement("button");
    elemento.type = "button";
    elemento.textContent = testo;
    elemento.addEventListener("click", async () => {
      elemento.disabled = true;
      messaggio("");
      try { await azione(); }
      catch (errore) { messaggio(errore.message || "Impossibile aprire il file."); }
      finally { elemento.disabled = false; }
    });
    return elemento;
  }

  async function apriFile(doc, anteprima) {
    const {data: file, error} = await deposito.download(doc.percorso);
    if (error) throw new Error("Impossibile scaricare il documento.");
    if (!anteprima) {
      const link = document.createElement("a");
      link.href = URL.createObjectURL(file);
      link.download = doc.nome;
      document.body.append(link);
      link.click();
      link.remove();
      setTimeout(() => URL.revokeObjectURL(link.href), 60_000);
      return;
    }
    let contenuto;
    if (estensione(doc.percorso) === "pdf") {
      if (!/^%PDF-/.test(await file.slice(0, 5).text())) throw new Error("Il contenuto del file non è un PDF leggibile.");
      contenuto = document.createElement("iframe");
      contenuto.title = doc.nome;
      urlAnteprima = URL.createObjectURL(new Blob([file], {type: formati.pdf}));
      contenuto.src = urlAnteprima;
    } else {
      contenuto = document.createElement("pre");
      contenuto.textContent = await file.slice(0, 500_000).text();
      if (file.size > 500_000) contenuto.append("\n\nAnteprima parziale. Scarica il file per leggerlo per intero.");
    }
    $("titolo-file").textContent = doc.nome;
    $("contenuto-file").replaceChildren(contenuto);
    $("anteprima").showModal();
  }

  const impronta = async (file) => Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256", await file.arrayBuffer())),
    (byte) => byte.toString(16).padStart(2, "0")).join("");

  async function importaXml(file) {
    const bytes = new Uint8Array(await file.arrayBuffer());
    let grezzo = "";
    for (let i = 0; i < bytes.length; i += 0x8000) grezzo += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
    const {data, error} = await db.functions.invoke("fatture-carica", {body: {file: [{nome: file.name, base64: btoa(grezzo)}]}});
    if (error) throw new Error("importazione non riuscita. Riprova.");
    const esito = data?.esiti?.[0];
    if (esito?.esito === "fuori_periodo") {
      const scarto = esito.categoria === "corrispettivi" ? "corrispettivo scartato" : "fattura scartata";
      return {categoria: null, testo: scarto + ". " + esito.motivo};
    }
    if (!esito?.archiviato) throw new Error(esito?.motivo || "originale non archiviato");
    const categoria = esito.categoria || "fatture";
    const suffisso = esito.motivo ? `. ${esito.motivo}` : "";
    if (esito.esito === "letto") return {categoria, testo: "originale archiviato. " +
      (categoria === "corrispettivi" ? "Corrispettivo registrato" : "Fattura importata") + suffisso};
    if (esito.esito === "gia_presente") return {categoria, testo: "originale in archivio. " +
      (categoria === "corrispettivi" ? "Corrispettivo già registrato" : "Fattura già registrata") + suffisso};
    return {categoria, testo: "originale archiviato" + (suffisso || ". Registrazione da verificare")};
  }

  async function caricaFile(file, categoria, fornitore) {
    const ext = estensione(file.name);
    if (!estensioni[categoria].includes(ext)) throw new Error("formato non ammesso per questa categoria");
    if (file.size < 1 || file.size > limiteByte) throw new Error("dimensione fuori dal limite di 20 MB");
    if (ext === "pdf" && !/^%PDF-/.test(await file.slice(0, 5).text())) throw new Error("PDF non leggibile");
    if (ext === "xml" || (ext === "p7m" && categoria !== "certificazioni")) return importaXml(file);
    if (categoria === "auto") categoria = "altri";
    return conservaOriginale(file, categoria, await impronta(file), file.name, fornitore);
  }

  async function conservaOriginale(file, categoria, hash, nome, fornitore = "", tipoStorico) {
    const ext = estensione(file.name);
    const percorso = `${categoria}/${hash}.${ext}`;
    const metadata = {nome: nome.slice(0, 255)};
    if (fornitore) metadata.fornitore = fornitore;
    const tipo = tipoStorico || formati[ext];
    const corpo = new Blob([file], {type: tipo});
    const {error} = await deposito.upload(percorso, corpo, {contentType: tipo, upsert: false, metadata});
    if (!error) return {categoria, testo: "archiviato"};
    const presente = await db.from("archivio_originali").select("fornitore").eq("percorso", percorso).maybeSingle();
    if (!presente.data) throw new Error("caricamento non riuscito");
    if (fornitore && presente.data.fornitore !== fornitore) throw new Error("file già archiviato per un altro fornitore");
    return {categoria, testo: "già archiviato"};
  }

  $("recupera").addEventListener("submit", async (evento) => {
    evento.preventDefault();
    const avvia = $("recupero-avvia");
    const stato = $("recupero-stato");
    const file = Array.from($("recupero-cartella").files);
    const visti = new Set();
    const totale = file.length;
    let esaminati = 0, archiviati = 0, presenti = 0, errori = 0;
    avvia.disabled = true;
    try {
      for (let i = 0; i < file.length; i += 50) {
        const candidati = [];
        for (const f of file.slice(i, i + 50)) {
          const ext = estensione(f.name);
          if ((!Object.hasOwn(formati, ext) && !Object.hasOwn(formatiStorici, ext)) || f.size < 1 || f.size > 25_000_000) continue;
          try {
            const hash = await impronta(f);
            if (visti.has(hash)) continue;
            visti.add(hash);
            candidati.push({f, hash});
          } catch { errori++; }
        }
        if (candidati.length) {
          const {data: documenti, error} = await db.from("documenti")
            .select("sha256,dimensione,nome_file,tipo").in("sha256", candidati.map(c => c.hash));
          if (error) throw new Error("Verifica dei documenti non disponibile. Riprova dalla stessa cartella.");
          const perImpronta = new Map((documenti || []).map(d => [d.sha256, d]));
          for (let j = 0; j < candidati.length; j += 5) {
            await Promise.all(candidati.slice(j, j + 5).map(async ({f, hash}) => {
              const d = perImpronta.get(hash);
              if (!d || Number(d.dimensione) !== f.size) return;
              try {
                const categoria = d.tipo === "fattura_xml" ? "fatture" : "altri";
                const esito = await conservaOriginale(f, categoria, hash, d.nome_file || f.name, "", formatiStorici[estensione(f.name)]);
                if (esito.testo === "archiviato") archiviati++;
                else presenti++;
              } catch { errori++; }
            }));
          }
        }
        esaminati += Math.min(file.length - i, 50);
        stato.textContent = `${esaminati}/${totale} esaminati · ${archiviati} archiviati · ${presenti} già presenti · ${errori} errori`;
      }
      await aggiornaElenco();
    } catch (errore) {
      stato.textContent = `${archiviati} archiviati. ${errore.message}`;
    } finally { avvia.disabled = false; }
  });

  $("carica").addEventListener("submit", async (evento) => {
    evento.preventDefault();
    const categoria = $("tipo").value;
    const fornitore = categoria === "certificazioni" ? $("fornitore").value : "";
    const file = Array.from($("file").files);
    $("salva").disabled = true;
    const esiti = [];
    const caricate = new Set();
    try {
      for (const f of file) {
        messaggio(`Caricamento ${esiti.length + 1} di ${file.length}…`);
        try {
          const esito = await caricaFile(f, categoria, fornitore);
          if (esito.categoria) caricate.add(esito.categoria);
          esiti.push(f.name + " · " + esito.testo);
        }
        catch (errore) { esiti.push(f.name + " · " + (errore.message || "caricamento non riuscito")); }
      }
      $("file").value = "";
      if (caricate.size) $("categoria").value = caricate.size === 1 ? [...caricate][0] : "";
      $("cerca").value = "";
      $("fornitore-filtro").value = fornitore;
      messaggio(esiti.join("\n"));
      await aggiornaElenco();
    } finally { $("salva").disabled = false; }
  });
  $("tipo").addEventListener("change", aggiornaModulo);
  $("categoria").addEventListener("change", () => aggiornaElenco());
  $("fornitore-filtro").addEventListener("change", () => aggiornaElenco());
  $("cerca").addEventListener("input", () => {
    clearTimeout(attesaRicerca);
    attesaRicerca = setTimeout(() => aggiornaElenco(), 250);
  });
  $("altri").addEventListener("click", () => aggiornaElenco(true));
  $("chiudi").addEventListener("click", () => $("anteprima").close());
  $("anteprima").addEventListener("close", () => {
    $("contenuto-file").replaceChildren();
    if (urlAnteprima) URL.revokeObjectURL(urlAnteprima);
    urlAnteprima = undefined;
  });
  avvia().catch(() => { $("stato-accesso").textContent = "Impossibile verificare l’accesso. Ricarica la pagina."; });
})();
