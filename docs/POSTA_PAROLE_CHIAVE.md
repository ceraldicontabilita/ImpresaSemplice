# Posta: parole chiave da cercare, leggere e salvare (proposta del 21/11/2026)

**Stato (21/11/2026): COSTRUITO.** Il titolare ha approvato l'elenco («deve coprire tutte le sezioni del gestionale») e ha deciso che **gli allegati sono sempre da scaricare, leggere e giudicare: da elaborare o da cestinare**. Migrazioni `0560`–`0565`, funzione `supabase/functions/posta-parole/`, lavoro pianificato `posta-parole` (ogni 5 minuti, minuto 2), pagina «Posta da leggere» (`#/s2/posta-parole`).

## Come funziona (costruito)
- **Parole**: tabella `posta_regole` (parola, area, `solo_oggetto` per parole corte come CU o rata, attiva). Circa 140 parole in 11 aree (Personale, Fisco, Contratti, Verbali, Banca, Fornitori, HACCP, B&B, Veicoli, Legale, Studio). Si accendono, spengono e aggiungono dalla pagina; una parola non si cancella.
- **Ricerca**: IMAP in sola lettura, comando Gmail `X-GM-RAW` su «Tutti i messaggi» (senza Cestino e Spam; esclusi promozioni, social, forum: `impostazioni.posta_parole_esclusioni`). Da qualunque mittente. Fase `posta_parole_fase`: storico (tutta la posta) o giornaliera (ultimi 3 giorni).
- **Messaggi**: `posta_messaggi` (oggetto, testo, parole scattate, aree, stato da leggere/letto/collegato/ignorato). Anche i messaggi inoltrati dentro un altro messaggio sono letti (il tirocinio di Murolo era così).
- **Allegati**: `posta_allegati`. Tutti scaricati su Drive in «00 DA LEGGERE» (dove li legge il lettore dei documenti). Esclusi: le immagini incorporate nel corpo (logo, firma), i PDF/XML dei mittenti attendibili (li scarica già `posta-leggi`), gli allegati dei messaggi **spediti da noi** (file nostri, già in archivio; regola aggiunta dopo che due Excel miei sono stati scaricati per errore e cestinati). Stesso file già scaricato (sha256) = non si ripete.
- **Giudizio** (`posta_valuta_allegati`, dal contenuto letto, mai dal nome): duplicato scartato o copia di cortesia → **da cestinare**; tipo riconosciuto → **da elaborare**; scansione senza testo, XML non letto, tipo non riconosciuto, non ancora letto → restano **da valutare** (una scansione di un verbale può essere importante: si guarda l'immagine). **Niente si cestina da solo**: i «da cestinare» si cestinano su Drive (script `cestina`) solo dopo l'ok del titolare.
- **Mittenti scartati** (`posta_mittenti_scartati`, `0567`-`0568`, richiesta del titolare 21/11/2026): la ricerca esclude gli avvisi automatici (`-from:` oppure un criterio Gmail). Statistica dei 7.503 messaggi che scattavano: 463 mittenti diversi; primi: avvisi «Info Bonifico» della banca (1.455), la nostra stessa posta inviata (1.390), copie fatture Aruba (1.204), ricevute PEC di accettazione e consegna (circa 860). Scartati di partenza: bonifico info, Aruba fatture, PEC accettazione, PEC consegna. Non scartati di proposito: la posta inviata da noi (le risposte hanno decisioni), lo studio Ferrantini, SumUp, PartenoPay, dipendentincloud (scadenze contratti). **Risposta del titolare (21/11/2026, `0569`)**: le ricevute PEC sono utili (scarti spenti, di nuovo lette); la posta inviata per adesso si legge; studio Ferrantini, SumUp, PartenoPay e gli avvisi di scadenza dei dipendenti sono mittenti attendibili e vanno letti (aggiunti o attivati in `mittenti_attendibili`: `f.ferrantini@email.it` riattivato, `no-reply@notification.sumup.com`, `partenopay@comune.napoli.it`, `no-reply@dipendentincloud.it` aggiunti: da ora li scarica anche `posta-leggi`); da scartare newsletter, spam, spazzatura (scarti nuovi: newsletter, marketing, Generali commerciale, promozioni Aruba, avvisi password Teamsystem e Nexi, schede Mepa, assistenza Fatture in Cloud). Spam e Cestino non sono mai nella ricerca (cartella «Tutti i messaggi»); promozioni, social e forum di Gmail sono esclusi. Si riattivano o si aggiungono dalla pagina. Per rifare la statistica: `select public.avvia_funzione('posta-parole','{\"azione\":\"mittenti\"}'::jsonb)` (con `\"senza_scarti\":true` per contare senza lista).
- **Ritmo**: 12 messaggi per giro (ogni 5 minuti), dai più recenti.
- **Sicurezza di lettura**: un messaggio si segna completo solo a fine lavoro; se la funzione si ferma si riprova, al massimo 3 volte (`tentativi`). Messaggi oltre 12 MB: solo intestazione.

## Perché (storia)

## Perché
Il tirocinio di Murolo era nella posta ma il gestionale non lo sapeva. Oggi la lettura della posta (`supabase/functions/posta-leggi`):
- prende **solo i mittenti** dell'elenco `mittenti_attendibili` (circa 20 indirizzi);
- scarica **solo gli allegati PDF e XML** in «00 DA LEGGERE»;
- **non salva né l'oggetto né il testo** del messaggio (`posta_letti` ha solo identificativo, mittente, numero di allegati, data);
- il mittente delle mail del tirocinio (studio Ferrantini, indirizzo principale) è nell'elenco ma **spento**; il promotore del tirocinio (DA.DIF. Consulting) non c'è.

I dati importanti stavano nel **testo** della mail (date UNILAV, retribuzione), non solo negli allegati.

## Proposta iniziale (poi costruita come sopra)
Non serve un nuovo programma Google: la lettura della posta usa già IMAP, e Gmail via IMAP accetta la stessa ricerca di Gmail (`X-GM-RAW`). Si fa così:
1. Tabella `posta_regole` (parola o frase, area, che cosa fare): `leggi_testo` (salva oggetto e testo), `scarica_allegati`, `avvisa` (mette in un elenco «Posta da leggere» del gestionale con il motivo).
2. Tabella `posta_messaggi`: mittente, data, oggetto, testo, regole che sono scattate, allegati scaricati, stato (da leggere / letto / collegato a persona o pratica).
3. `posta-leggi` cerca **per parola chiave in oggetto, testo e nome dell'allegato, da qualunque mittente**, oltre ai mittenti attendibili. Mai cancella, mai sposta, mai etichetta (resta in sola lettura).
4. Pagina «Posta da leggere»: i messaggi scattati, con il motivo («perché è qui: tirocinio»), il testo, gli allegati su Drive, e il pulsante «collega a una persona / pratica». Il titolare decide: niente scritture automatiche.
5. Le parole si aggiungono da una pagina semplice (una riga per parola), senza toccare il codice.

## Elenco di partenza (da correggere)
**Personale**: tirocinio, tirocinante, UNILAV, comunicazione obbligatoria, proroga, assunzione, cessazione, dimissioni, licenziamento, convenzione, progetto formativo, registro presenze, infortunio, malattia, certificato medico, busta paga, cedolino, TFR, CU, 770.
**Fisco e riscossione**: cartella esattoriale, intimazione, avviso bonario, accertamento, rateizzazione, rottamazione, ravvedimento, cassetto fiscale, F24, delega, sollecito, diffida, decreto ingiuntivo, pignoramento, Agenzia delle Entrate-Riscossione, DURC, DM10, INAIL, INPS.
**Contratti e utenze**: disdetta, rinnovo, scadenza, polizza, assicurazione, canone, locazione, noleggio, contratto, bolletta.
**Verbali e tributi locali**: verbale, contravvenzione, preavviso, PagoPA, TARI, IMU, COSAP.
**Banca e finanziamenti**: mutuo, finanziamento, rata, fido, estratto conto, addebito, SDD.
**Legale**: PEC, atto giudiziario, notifica, citazione, ricorso.

## Domande al titolare
1. ~~L'elenco va bene?~~ Sì, esteso a tutte le sezioni (fatto).
2. ~~Allegati per quali parole?~~ Sempre, per tutte (fatto).
3. ~~Il testo delle mail resta nel database?~~ **Sì, tienilo** (titolare, 21/11/2026, `0572`): resta nel database, visibile solo agli utenti ammessi.

## UNILAV dalla posta alla scheda del dipendente (21/11/2026, `0573`-`0574`)
- Perché: il titolare ha chiesto che i suoi UNILAV stiano nell'anagrafica del dipendente e nel suo portale, e che un UNILAV nuovo aggiorni da solo la posizione (da tirocinante a dipendente o altro contratto). Niente pagina della persona.
- Come: la mail con l'UNILAV (da Ferrantini o da qualunque mittente) scarica l'allegato → il lettore dei documenti ne salva il testo (`documenti_testo`) → `unilav_leggi_nuovi()` (ogni 10 minuti, `cron unilav-leggi`) legge **dal contenuto** codice comunicazione, lavoratore (codice fiscale + cognome e nome), tipo (sezioni Inizio / Proroga / Trasformazione / Cessazione), date, tipologia, orario, mansione, ente promotore e li registra in `unilav_letti` (`unilav_documenti` ricorda i documenti già letti; due copie della stessa comunicazione fanno una riga sola).
- Posizione: la vista `anagrafica_collaboratori` prende l'ultima comunicazione (assunzione, proroga o trasformazione) e aggiorna contratto e orario. La cessazione non mette il dipendente tra i cessati (decide il titolare): resta nello storico.
- Dove si vede: Anagrafica › «Apri fascicolo» › «Rapporto di lavoro» (con etichetta «UNILAV nuova» finché non si preme «Segna come vista»); portale del dipendente, scheda «Il mio lavoro» (senza importi). Funzioni: `rapporto_eventi(uuid)` (interna), `dipendente_rapporto(uuid)`, `dipendente_unilav_visto(uuid)`, `portale_dati` (chiave `rapporto`).
- Prima lettura: 95 ricevute → 69 comunicazioni nuove, 18 collegate a righe già inserite a mano, 8 copie; 104 righe in tutto. Tutti i 95 lavoratori trovati per codice fiscale. Murolo ora ha tirocinio e proroga da UNILAV; la sua assunzione del 26/11/2025 resta «periodo documentato» finché non arriva l'UNILAV (da cercare nella posta).

