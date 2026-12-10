  // ── Sezioni e schede ─────────────────────────────────────────────────────
  // Le schede senza «pannello» sono pagine create e ancora vuote: dicono cosa conterranno.
  const VUOTA = (titolo, cosa, fonte, stato) => ({ titolo, cosa, fonte, stato });
  const SEZIONI = [
    { id: "s1", nome: "Pagine iniziali", schede: [
      { id: "cose-da-guardare", nome: "Cose da guardare", pannello: "guardare" },
      { id: "dashboard", nome: "Dashboard", pannello: "dashboard" },
      { id: "alert", nome: "Alert", pannello: "alert" },
      { id: "inserisci", nome: "Inserisci", pannello: "inserisci" },
      { id: "importa", nome: "Importa", pannello: "importa" } ] },
    { id: "s2", nome: "Fatture e documenti", schede: [
      { id: "fatture", nome: "Fatture", pannello: "fatture" },
      { id: "estere", nome: "Fatture estere", pannello: "estere" },
      { id: "emesse", nome: "Fatture emesse", pannello: "emesse" },
      { id: "righeacquisti", nome: "Righe acquisti", pannello: "righeacquisti" },
      { id: "corrispettivi", nome: "Corrispettivi", pannello: "corrispettivi" },
      { id: "fornitori", nome: "Fornitori", pannello: "fornitori" },
      { id: "listini", nome: "Listini fornitori", pannello: "listini" },
      { id: "archivio", nome: "Archivio", pannello: "archiviodoc" },
      { id: "atti", nome: "Atti amministrativi", pannello: "atti" },
      { id: "protocollo", nome: "Scheda protocollo", pannello: "protocollo" },
      { id: "posta", nome: "Posta in arrivo", pannello: "posta" },
      { id: "posta-parole", nome: "Posta da leggere", pannello: "postaleggere" } ] },
    { id: "s3", nome: "Cassa, banca e pagamenti", schede: [
      { id: "registrazioni", nome: "Prima nota", pannello: "primanota" },
      { id: "verificapn", nome: "Verifica prima nota", pannello: "verificapn" },
      { id: "conti", nome: "Conti", pannello: "banca" },
      { id: "collegare", nome: "Da collegare", pannello: "collegare" },
      { id: "riconc", nome: "Riconciliazione banca", pannello: "riconc" },
      { id: "cassa", nome: "Cassa", pannello: "cassa" },
      { id: "coerenza", nome: "Coerenza POS", pannello: "coerenza" },
      { id: "assegni", nome: "Assegni", pannello: "assegni", gruppo: "assegni", breve: "Assegni in banca" },
      { id: "carnet", nome: "Carnet", pannello: "assegnicarnet", gruppo: "assegni", breve: "Carnet" },
      { id: "registro-assegni", nome: "Registro assegni", pannello: "assegniregistro", gruppo: "assegni", breve: "Registro" },
      { id: "pagare", nome: "Da pagare", pannello: "dapagare" },
      { id: "previsione", nome: "Previsione di cassa", pannello: "previsione" }, { id: "partita-doppia", nome: "Partita doppia", pannello: "partitadoppia" },
      { id: "cartepers", nome: "Carte personali", pannello: "cartepers" },
      { id: "estratti-tutti", nome: "Estratti", pannello: "estrattitutti" },
      { id: "pacchetto", nome: "Pacchetto commercialista", pannello: "pacchetto" },
      { id: "riconc-stipendi", nome: "Riconciliazione: stipendi", pannello: "riconcstip" }, { id: "riconc-documenti", nome: "Riconciliazione: documenti", pannello: "riconcdoc" }, { id: "bonifici", nome: "Bonifici", pannello: "bonifici" }, { id: "distinta-bonifici", nome: "Distinta bonifici", pannello: "bonifici" }, { id: "pagopa", nome: "PagoPA", pannello: "pagopa", nascosta: true }, { id: "paypal", nome: "PayPal", pannello: "paypal" }, { id: "regole-banca", nome: "Regole banca", pannello: "regolebanca" } ] },
    { id: "s4", nome: "Contabilità e prospetti", schede: [
      { id: "bilancio", nome: "Bilancio", pannello: "bilancio" },
      { id: "piano-dei-conti", nome: "Piano dei conti", pannello: "pianoconti" },
      { id: "finanziaria", nome: "Finanziaria", pannello: "finanziaria" },
      { id: "controllomese", nome: "Controllo mensile", pannello: "controllomese" },
      { id: "dividendi", nome: "Dividendi ai soci", pannello: "soci" }, { id: "analitiche", nome: "Analitiche", pannello: "analitiche" },
      { id: "previsioni", nome: "Previsioni", vuota: VUOTA("Previsioni", "Budget, utile obiettivo, acquisti previsti e dati ISA.", "Nessuno: nei documenti letti non ci sono budget, utile obiettivo né dati ISA.", "Senza dati. Non invento previsioni: servono i documenti del consulente.") },
      { id: "beni", nome: "Mutui e finanziamenti", pannello: "mutui" } ] },
    { id: "s5", nome: "Tributi e cartelle", schede: [
      { id: "tributi", nome: "Tributi", pannello: "tributi" },
      { id: "avvisi", nome: "Avvisi e cartelle", pannello: "cartelle" },
      { id: "pagopa", nome: "PagoPA", pannello: "pagopa" } ] },
    { id: "s6", nome: "Altre pagine fiscali", schede: [
      { id: "f24", nome: "F24", pannello: "f24" },
      { id: "770", nome: "770 e dichiarazioni", pannello: "770" },
      { id: "iva", nome: "IVA", pannello: "iva" },
      { id: "inps", nome: "INPS", pannello: "inps" },
      { id: "ritenute", nome: "Ritenute", pannello: "ritenute" },
      { id: "calendario", nome: "Calendario e scadenze", pannello: "calendario" } ] },
    { id: "s7", nome: "Vecchie voci fiscali", schede: [
      { id: "vecchie-voci-fiscali", nome: "Vecchie voci fiscali", vuota: VUOTA("Vecchie voci fiscali", "Le voci fiscali del vecchio gestionale, da portare nella struttura nuova.", "Il vecchio gestionale non è collegato a questo database.", "Senza dati. Serve l'esportazione del vecchio gestionale: finché non c'è, non si mostra nulla.") } ] },
    { id: "s8", nome: "Noleggi e veicoli", schede: [
      { id: "fascicoli-noleggio", nome: "Fascicoli noleggio", pannello: "veicoli" },
      { id: "auto-e-conducenti", nome: "Auto e conducenti", pannello: "conducenti" },
      { id: "verbali-dei-noleggi", nome: "Verbali dei noleggi", pannello: "verbali" },
      { id: "costi-dei-noleggi", nome: "Costi dei noleggi", pannello: "veicoli", nascosta: true } ] },
    { id: "s9", nome: "Controlli, consulente e assistenza", schede: [
      { id: "controlli-e-consulente", nome: "Controlli e consulente", pannello: "controlli" } ] },
    { id: "s10", nome: "Impostazioni e integrazioni", schede: [
      { id: "utenti", nome: "Utenti e accessi", pannello: "utentiacc" },
      { id: "collegamenti", nome: "Collegamenti", pannello: "collegamenti" },
      { id: "sistema", nome: "Sistema", pannello: "sistema" },
      { id: "fonti-dati", nome: "Da dove arrivano i dati", pannello: "fonti" },
      { id: "mittenti", nome: "Mittenti email attendibili", pannello: "mittenti" } ] },
    { id: "s11", nome: "Collaboratori e paghe: persone", tutte: true, schede: [
      { id: "anagrafica", nome: "Anagrafica", pannello: "dipendenti" },
      { id: "documenti-personali", nome: "Documenti personali", pannello: "docpers" },
      { id: "contratti", nome: "Assunzione e contratti", pannello: "hrcontr" },
      { id: "presenze", nome: "Foglio presenze", pannello: "hrpresenze" },
      { id: "turni", nome: "Turni", pannello: "hrturni" },
      { id: "ferie", nome: "Ferie e permessi", pannello: "hrferie" },
      { id: "timbrature", nome: "Timbrature", pannello: "hrtimb" },
      { id: "missioni", nome: "Missioni", pannello: "hrmiss" } ] },
    { id: "s12", nome: "Collaboratori e paghe: retribuzioni", tutte: true, schede: [
      { id: "fascicolo-paghe", nome: "Fascicolo paghe", pannello: "fascpaghe" },
      { id: "cedolini", nome: "Paghe (netti)", pannello: "cedolini" },
      { id: "tredicesima", nome: "13ª e 14ª", pannello: "hrmens" },
      { id: "tfr", nome: "TFR", pannello: "hrtfr" },
      { id: "calcola-f24", nome: "Calcola F24", pannello: "hrf24" } ] },
    { id: "s13", nome: "Portale collaboratori", tutte: true, schede: [
      { id: "portale-collaboratori", nome: "Portale collaboratori", pannello: "hrportale" } ] },
    { id: "s22", nome: "Collaboratori e paghe: archivio salari e controlli", tutte: true, schede: [
      { id: "pannello-hr", nome: "Pannello di controllo", pannello: "hrcontrolli" },
      { id: "diagnostica-hr", nome: "Diagnostica", pannello: "hrcontrolli", nascosta: true },
      { id: "impostazioni-hr", nome: "Impostazioni", pannello: "hrcontrolli", nascosta: true },
      { id: "riepilogo-salari", nome: "Riepilogo salari", pannello: "hrcontrolli", nascosta: true },
      { id: "da-controllare", nome: "Da controllare", pannello: "hrcontrolli", nascosta: true },
      { id: "documenti-azienda", nome: "Documenti azienda", pannello: "hrcontrolli", nascosta: true },
      { id: "verifica-estratti", nome: "Verifica estratti", pannello: "hrcontrolli", nascosta: true },
      { id: "rapporti-finanziari", nome: "Rapporti finanziari", pannello: "hrcontrolli", nascosta: true },
      { id: "consulente", nome: "Consulente", pannello: "hrcontrolli", nascosta: true },
      { id: "riconciliazione-pagamenti", nome: "Riconciliazione pagamenti", pannello: "hrcontrolli", nascosta: true },
      { id: "prove-bancarie", nome: "Prove bancarie", pannello: "hrcontrolli", nascosta: true },
      { id: "acquisizioni-bancarie", nome: "Acquisizioni bancarie", pannello: "hrcontrolli", nascosta: true },
      { id: "riconciliazione-estratti", nome: "Riconciliazione estratti", pannello: "hrcontrolli", nascosta: true } ] },
    { id: "s14", nome: "HACCP e Lotti: produzione, scorte, acquisti", schede: [
      { id: "associa", nome: "Fornitori e dizionario", pannello: "associa" },
      { id: "magazzino", nome: "Magazzino", pannello: "magazzino" },
      { id: "ricezione", nome: "Carico merci", pannello: "ricezionemerce" },
      { id: "ricette", nome: "Ricettario", pannello: "ricette" },
      { id: "costiacq", nome: "Costi acquistati", pannello: "costiacq" },
      { id: "produzione", nome: "Produzione", pannello: "produzione" },
      { id: "banco", nome: "Banco e vendite", pannello: "bancov" },
      { id: "cassa-pasticceria", nome: "Cassa pasticceria", pannello: "cassapasticceria" },
      { id: "ordini", nome: "Ordini", pannello: "ordini", tab: "ordina" },
      { id: "lavagna", nome: "Lavagna magazzino", pannello: "lavmag" },
      { id: "richieste", nome: "Richieste da ordinare", pannello: "ordini", tab: "lavagna", nascosta: true },
      { id: "cataloghi", nome: "Cataloghi fornitori", pannello: "cataloghi" },
      { id: "comparatore", nome: "Confronto prezzi", pannello: "ordini", tab: "confronta", nascosta: true },
      { id: "scorte", nome: "Scorte minime", pannello: "scorte" } ] },
    { id: "s15", nome: "HACCP e Lotti: registri e controlli", schede: [
      { id: "allergeni", nome: "Libro allergeni", pannello: "allergeni" },
      { id: "haccp", nome: "HACCP", pannello: "haccp" },
      { id: "archivio", nome: "Lotti e archivio", pannello: "archivio" },
      { id: "smaltimenti", nome: "Smaltimenti", pannello: "smaltimenti" },
      { id: "etichette", nome: "Etichette", pannello: "etichette" } ] },
    { id: "s16", nome: "HACCP e Lotti: impostazioni", schede: [
      { id: "impostazioni-haccp", nome: "Impostazioni HACCP", pannello: "imphaccp" } ] },
    { id: "s17", nome: "Home operativa dei reparti: tablet", schede: [
      { id: "home-reparti", nome: "Home reparti", pannello: "homerep" } ] },
    { id: "s18", nome: "Menu", schede: [
      { id: "prodotti", nome: "Catalogo", pannello: "prodotti", gruppo: "menu-digitale" },
      { id: "carta", nome: "Carta e QR", pannello: "cartaqr", gruppo: "menu-digitale" },
      { id: "ordini-locale", nome: "Ordini del locale", pannello: "ordinilocale", gruppo: "menu-digitale" } ] },
    { id: "s19", nome: "Colazioni B&B: area del titolare", schede: [
      { id: "strutture", nome: "Strutture", pannello: "bbstrutture" },
      { id: "camere", nome: "Camere", pannello: "bbcamere" },
      { id: "offerte", nome: "Offerte", pannello: "bboff" },
      { id: "ordini-del-giorno", nome: "Ordini del giorno", pannello: "bbordini" },
      { id: "ricariche", nome: "Ricariche", pannello: "bbricariche" },
      { id: "incassi", nome: "Incassi", pannello: "bbincassi" },
      { id: "banco", nome: "Banco", pannello: "bbbanco" },
      { id: "impostazioni-bb", nome: "Impostazioni", pannello: "bbimpost" } ] },
    { id: "s20", nome: "Colazioni B&B: area dell'albergatore", schede: [
      { id: "area-albergatore", nome: "Area dell'albergatore", pannello: "bbalb" } ] },
    { id: "s21", nome: "Colazioni B&B: pagine pubbliche e dell'ospite", schede: [
      { id: "pagine-ospite", nome: "Pagine dell'ospite", pannello: "bbospite" } ] },
  ];
  const ricorda = (k, v) => { try { if (v === undefined) return localStorage.getItem(k); localStorage.setItem(k, v); } catch { return null; } };
  let sezioneAperta = null;
  // Sezioni con tabelle a colonne: la pagina si allarga (su telefono e tablet resta a una colonna)
  const SEZIONI_LARGHE = ["s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10", "s11", "s12", "s14", "s15", "s18", "s19", "s22"];
  // Cronologia delle schede aperte, per il pulsante «Indietro» della barra in alto
  const pila = [];
