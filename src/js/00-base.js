  if (!window.supabase) { avviso("La pagina non è riuscita a caricarsi del tutto. Ricaricate."); return; }
  let inRecupero = /type=recovery/.test(location.hash + location.search); // link «password dimenticata» arrivato per email
  const db = window.supabase.createClient(URL_DB, CHIAVE_PUBBLICA);

  const num = (v, max = 3) => v === null || v === undefined ? "" : !Number.isFinite(Number(v)) || String(v).trim()==="" ? "Da verificare" : Number(v).toLocaleString("it-IT", { maximumFractionDigits: max });
  const data = (iso) => !iso ? "" : typeof iso === "string" && /^\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])(?:$|T| )/.test(iso) ? iso.slice(8, 10) + "/" + iso.slice(5, 7) + "/" + iso.slice(0, 4) : "Data da verificare";
  const MESI = ["gennaio","febbraio","marzo","aprile","maggio","giugno","luglio","agosto","settembre","ottobre","novembre","dicembre"];
  const nomeMese = (m) => typeof m === "string" && /^\d{4}-(0[1-9]|1[0-2])(?:-|$)/.test(m) ? MESI[Number(m.slice(5, 7)) - 1] + " " + m.slice(0, 4) : "Periodo da verificare";
  let verso = "ricevuta", mesi = [], righeMese = [], datiPersonaliVerificati = false;

  function mostra(vista) {
    ["v-accesso", "v-elenco", "v-dettaglio", "v-conto", "v-estratto", "v-prodotto", "v-ricetta"].forEach((v) => $(v).hidden = v !== vista);
    $("esci").hidden = vista === "v-accesso";
    if (vista === "v-accesso") { $("b-dati-personali").hidden = true; datiPersonaliVerificati = false; } else if (!datiPersonaliVerificati) { datiPersonaliVerificati = true; mostraDatiPersonaliBarra(); }
    document.body.classList.toggle("dentro", vista !== "v-accesso");
    $("prezzi-fab").hidden = vista === "v-accesso";
    window.scrollTo(0, 0);
  }

