# B&B · Credito colazioni con PayPal — PROPOSTA (da modificare dal titolare)

Fondata sulle regole del vecchio gestionale (§ «B&B, wallet e buoni»), con PayPal al posto di SumUp per la ricarica.
Finché non è approvata si lavora solo in **sandbox** (`PAYPAL_SANDBOX_*`); i segreti Live non si toccano.

## 1. Ricarica del borsellino
- L'albergatore, con il suo PIN, sceglie l'importo: tagli rapidi **50 / 100 / 200 / 500 €** oppure importo libero da **20 € a 1.000 €**, al centesimo. [da confermare: tagli e limiti]
- Il server crea un ordine PayPal (`intent=CAPTURE`, EUR, importo deciso dal server, mai dal browser) con `custom_id` = id ricarica. L'albergatore paga sulla pagina PayPal e torna alla sua schermata.
- Se manca credito per i QR di una camera la pagina mostra «Mancano X € · Ricarica» e, dopo la ricarica, riprende la stessa richiesta (regola 07/11/2026).

## 2. Cattura
- Il ritorno dal browser **non è una prova**: la ricarica si applica solo dopo che il server fa la cattura (`capture`) e legge la risposta autenticata di PayPal con stato `COMPLETED`, importo e valuta uguali a quanto richiesto.
- Il webhook `PAYMENT.CAPTURE.COMPLETED` serve solo da promemoria: ogni evento provoca una verifica con GET sull'ordine, come per SumUp. Un giro periodico verifica le ricariche rimaste «in attesa».
- Idempotenza: chiave = id ordine PayPal + id cattura. Una seconda cattura o un secondo webhook non accredita due volte.
- Importo catturato diverso da quello richiesto, valuta diversa, stato `PENDING`: nulla viene accreditato, la ricarica va in «da verificare» e decide il titolare.

## 3. Stati della ricarica
`preparata` → `in_attesa` (ordine creato) → `catturata` (accreditata) · `annullata` (l'albergatore non ha pagato) · `da_verificare` (importo/valuta/stato anomali) · `rimborsata` (in tutto o in parte).

## 4. Saldo
- Saldo = somma dei movimenti **confermati**. Credito libero = saldo − impegnato (asporto, QR ospite validi), come `bb_disponibile`.
- Un movimento di ricarica nasce solo alla cattura, con importo, id PayPal, data e ora.

## 5. Rimborsi
- Solo il titolare, a mano, caso per caso. Si rimborsa su PayPal (`refund` della cattura) e il saldo scende dello stesso importo; non si rimborsa più del credito libero.
- Nessun rimborso automatico, nessuna scadenza del credito (regole già in vigore).

## 6. Fattura e contabilità
- Se la ricarica richiede fattura, si apre un'attesa: nessuna emissione fiscale automatica.
- La ricarica non è ricavo di per sé: il ricavo nasce al consumo (lettura del QR al banco). L'accredito PayPal si aggancia al movimento di banca con la catena PayPal → banca già in uso.

## 7. Sicurezza e prove
- Segreti solo come segreti Supabase; il browser non vede mai chiavi né token.
- In produzione nessuna ricarica o consumo di prova; le prove si fanno in sandbox con conti di prova.
- Ogni passaggio resta registrato (audit); nulla si cancella, si annulla con motivo.

## Da decidere (titolare)
1. Tagli e limiti minimo/massimo della ricarica.
2. Chi paga la commissione PayPal (assorbita dal bar oppure aggiunta alla ricarica).
3. Se una ricarica in `da_verificare` resta ferma finché la decidi tu, o si annulla dopo N giorni.

## Stato della costruzione (12/11/2026) — solo SANDBOX
- Tabelle e funzioni: migrazione 0093 (`bb_strutture`, `bb_ricariche`, `bb_movimenti_wallet`, vista `bb_borsellino`; limiti 20–1.000 € e tagli 50/100/200/500 in `impostazioni`).
- Funzione `bb-ricarica-paypal` (azioni `crea`, `cattura`, `sincronizza`); prova `paypal-sandbox-prova`. Le credenziali Live non sono usate.
- Provato: token 200; ordine sandbox creato con link per pagare; cattura senza approvazione rifiutata (422); doppia cattura = un solo accredito;
  importo o ordine diversi = «da verificare»; importo fuori limite respinto.
- Da provare con un conto acquirente sandbox: pagamento reale dal link, poi `sincronizza`.
- Non ancora costruiti: schermata dell'albergatore (PIN), webhook, rimborso, consumo al banco, collegamento alla banca.

## Bonifico e contanti (12/11/2026) — migrazione 0095, funzione `bb-ricarica-manuale`
- **Bonifico**: la ricarica nasce «in attesa» con un codice (es. RICB…) da scrivere nella causale; l'IBAN è quello di Banco BPM 5462.
  Il credito entra quando in banca c'è un solo movimento in entrata con quel codice e l'importo uguale al centesimo (controllo ogni 15 minuti).
  Importo diverso o più movimenti con lo stesso codice = «da verificare». Un movimento serve una sola ricarica.
- **Contanti**: li registra il titolare al banco; il credito entra subito. Non è ricavo.
- Provato con prove annullate: bonifico giusto accreditato, importo diverso in «da verificare», nessun doppio accredito, limiti 20–1.000 €.
- Ancora da fare: scrittura in Prima Nota Cassa delle ricariche in contanti (non ricavo), schermata dell'albergatore.

## Carta con SumUp (12/11/2026) — migrazione 0096, funzione `bb-ricarica-sumup`
- **Pagamento creato dal sistema**: per ogni ricarica si crea un pagamento SumUp (Hosted Checkout) con riferimento = id ricarica; il credito entra solo
  dopo la lettura del pagamento su SumUp (PAID, EUR, importo uguale al centesimo); verifica ogni 15 minuti.
- **Link fissi riutilizzabili** (es. 100 € e 200 €): non portano un riferimento, quindi non si sa chi ha pagato. I pagamenti arrivano come
  transazioni «ECOM» e restano nell'elenco `sumup_ricariche_da_assegnare`: il titolare li assegna a una struttura (`assegna`), la funzione controlla
  la transazione su SumUp e non la accredita due volte.
- Provato: chiave SumUp valida (pagamento di prova da 20 € creato e subito disattivato, nulla scritto); logica del credito con prove annullate.

## Link SumUp con descrizione per struttura (12/11/2026) — migrazione 0097
- Link fisso o libero con descrizione «Ricarica colazioni – <nome struttura>»: il pagamento riuscito si accredita da solo alla struttura con quel nome
  (una sola corrispondenza, importo tra 20 e 1.000 €). La descrizione non la può cambiare chi paga; il nome e la nota di chi paga non contano.
- Se il nome non corrisponde o l'importo è fuori limite, il pagamento resta in `sumup_ricariche_da_assegnare` e decide il titolare.
- Struttura creata: Hotel Enzo. Una nuova struttura = una riga in `bb_strutture` con lo stesso nome usato nella descrizione del link.

## Nomi delle strutture e rimborsi (12/11/2026) — migrazioni 0098 e 0099, funzione `bb-rimborso`, scheda B&B › Strutture
- **Nome modificabile** dalla scheda: la storia dei nomi resta, quindi i link con un nome vecchio arrivano alla stessa struttura; un nome non può
  appartenere a due strutture. Strutture di prova: Hotel A, Hotel B (oltre a Hotel Enzo).
- **Rimborsi**: solo il titolare, caso per caso, con motivo obbligatorio, col metodo della ricarica; mai più del pagato né del credito libero; si può
  rimborsare in parte. Il credito scende solo a rimborso eseguito; se PayPal o SumUp rifiutano, il rimborso resta «fallito» con il motivo.
  Contanti e bonifico: il titolare dichiara di aver restituito il denaro. Rimborsi fatti direttamente su SumUp: registrati da soli ogni 15 minuti.
- Provato con dati annullati: rimborso parziale e totale, oltre il pagato, senza motivo, fallito (credito invariato), rimborso fatto su SumUp.
  NON provati con denaro: rimborso PayPal sandbox (manca un pagamento sandbox completato) e rimborso SumUp (denaro vero).

## Area dell'albergatore (12/11/2026) — migrazioni 0100-0101, funzione `bb-albergatore`, pagina `public/albergatore.html`
- Pagina pubblica per struttura: `/albergatore.html?s=<id struttura>`. Il titolare imposta il PIN (6 cifre) e copia il link dalla scheda B&B › Strutture.
- **Accesso**: PIN non conservato in chiaro; 5 errori = blocco di 15 minuti; sessione di 30 minuti dall'ultimo uso; «Ricorda questo telefono» conserva solo il link.
- **Credito**: saldo, impegnato nei QR validi e credito libero (saldo − QR validi), calcolati sul server.
- **Ricarica**: tagli 50/100/200/500 € o importo libero (20–1.000 €), con carta (SumUp) o bonifico (IBAN e codice da scrivere nella causale).
- **QR ospite per camera**: camera, ospiti × giorni (massimo 60), menu da 4, 5, 6, 7 o 12 €; se il credito non basta non si crea nessun QR e la pagina dice
  «Mancano X € · Ricarica»; la stessa richiesta non crea doppioni; un QR non usato si annulla senza toccare il credito; il credito si scala alla lettura del banco.
- **Ancora da costruire**: lettura del QR al banco (funzione `bb_voucher_consuma` pronta, manca la schermata), QR asporto, scelta dei prodotti del menu,
  pagina pubblica del buono per l'ospite, notifiche.

## Anagrafica, invito e app sulla Home (12/11/2026) — migrazione 0102
- Il titolare crea l'anagrafica dell'albergatore (struttura, referente, telefono, email, partita IVA, indirizzo) in B&B › Strutture e riceve il link di invito
  con i tasti WhatsApp e email. Il link è segreto, monouso, valido 7 giorni.
- L'albergatore apre il link, **sceglie lui il PIN** (6 cifre, non cifre uguali né in sequenza); il titolare non lo vede e non può impostarlo.
  PIN dimenticato = nuovo invito: il vecchio PIN smette di funzionare quando ne sceglie uno nuovo.
- La pagina è un'app: manifest e service worker, icona, «Installa l'app» (Android/PC) o «Aggiungi a Home» (iPhone).
- Banco (B&B › Banco): lettura del QR con scrittura del codice o con la fotocamera (se il telefono supporta il lettore di QR); un QR si consuma una sola volta;
  già usato o annullato = avviso, nessun credito scalato.

## Offerte collegate al Menu (12/11/2026) — migrazione 0103, scheda B&B › Offerte
- Per ogni menu (4, 5, 6, 7, 12 €) il titolare sceglie quali prodotti e quali bevande si possono combinare (solo prodotti segnati per i B&B e con prezzo banco deciso).
- L'albergatore vede solo le combinazioni prodotto + bevanda che non superano l'importo, ai prezzi banco; una scelta per richiesta, uguale per tutti gli ospiti.
- Ogni QR conserva la scelta e i prezzi del momento; al banco compare «Consegna: Cornetto + Cappuccino». Un menu senza prodotti collegati resta «a importo».
- Il catalogo prodotti oggi è vuoto: finché il titolare non inserisce i prodotti (Menu › Prodotti) i menu restano «a importo».
- Scheda B&B › Ricariche: bonifici in attesa, pagamenti da verificare, rimborsi falliti.

## Carta pubblica e QR (12/11/2026) — migrazione 0104, pagina `public/carta.html`, scheda Menu › Carta e QR
- Pagina pubblica `/carta.html`: ricerca senza badare agli accenti, categorie, vista griglia o elenco (ricordata), filtro allergeni prudente
  (toglie anche tracce possibili e prodotti con allergeni non confermati). Prezzo banco e prezzo tavolo mostrati solo se decisi.
- Visibilità: sempre, o dalle-alle (ora italiana, fasce notturne ammesse); esaurito e nascosto no; categoria nascosta o fuori orario nasconde i prodotti.
- «Di stagione» NON si pubblica finché il titolare non decide la regola. Senza alcun prezzo il prodotto non si pubblica.
- Scheda del gestionale: indirizzo, QR da stampare, elenco dei prodotti non pubblicati con il motivo.

## Cassa e sale (13/11/2026) — migrazione 0105, scheda Menu › Cassa e sale
- Cassa: si toccano i prodotti, il prezzo lo legge il sistema dal Menu (banco senza sala, tavolo con la sala; mai uno al posto dell'altro; senza prezzo la vendita è bloccata).
  Ordine con sala, tavolo, cliente, coperti (coperto a parte per sala), nota e pagamento (da pagare o contanti/POS/Satispay/PayPal/altro). Stesso comando = nessun doppione.
- Ordini: monitor di oggi (nuovo → in corso → pronto → consegnato) che si aggiorna ogni 10 secondi; annullo solo con motivo; ogni cambio di stato resta nello storico.
- Sale: nome, ordini abilitati, coperto attivo e importo. La pagina NON emette lo scontrino: lo batte il registratore telematico.
- Risposte del titolare (13/11/2026): QR asporto da ritirare entro le 12:00 (da costruire); il titolare rinomina da sé le strutture; il banco da tablet con un PIN del banco (da costruire).
- Corretto un difetto dell'aiuto `el()` del sito: non accettava elementi figli, per cui diverse schede B&B/Prima nota (menu a tendina, liste con elementi) non si disegnavano bene.

## Banco da tablet (13/11/2026) — migrazione 0106, funzione `bb-banco-tablet`, pagina `public/banco.html`
- Pagina pubblica `/banco.html` per il tablet del banco: PIN del banco (6 cifre, lo imposta il titolare da B&B › Banco), sessione di 10 ore dall'ultimo uso,
  5 errori = blocco di 15 minuti. Legge i QR con la fotocamera o scrivendo il codice e vede solo le ultime letture; non accede ad altro del gestionale.
- Regola del titolare: i QR asporto si ritirano entro le 12:00 (`bb_asporto_ritiro_entro`); il QR asporto non è ancora costruito.

## QR asporto (13/11/2026) — migrazioni 0107-0108
- L'albergatore sceglie giorno e ora (fino alle 12:00) e i prodotti ai prezzi banco; l'importo è **impegnato** sul credito (non spendibile, non addebitato). QR «BBA:…».
- Si addebita alla consegna sulla quantità ritirata; consegna parziale al banco (tablet o gestionale): la differenza torna nel credito e l'albergatore trova un avviso con saldo prima e dopo.
- Annullo fino a un'ora prima del ritiro; dopo le 12:00 un ordine non ritirato si addebita (giro ogni 15 minuti) con avviso all'albergatore.
- Il credito libero è saldo − QR ospite validi − impegni asporto. Prove con dati annullati: impegno, stessa chiave, ritiro oltre le 12:00, ritiro nel passato, credito insufficiente,
  annullo, consegna parziale (9 su 10 = 15,30 € addebitati, 1,70 € tornano), seconda consegna senza doppio addebito, scadenza, annullo troppo tardi.

## Prezzi da qualunque pagina e Vetrina Menu (13/11/2026) — migrazione 0109
- Tasto «Prezzi» sempre visibile dopo l'accesso: elenco di tutti i prodotti con prezzo banco e prezzo tavolo da inserire o cambiare (ricerca, filtri «senza prezzo», «manca il tavolo»,
  «manca il banco»). Un solo scrittore (`prodotto_prezzi_salva`): vuoto o zero = «non deciso», mai copiato dall'altro prezzo; ogni modifica resta nello storico;
  dopo il salvataggio il prodotto si rilegge dal database e si mostra ciò che c'è davvero.
- Dalla Cassa, da Carta e QR (prodotti non pubblicati) e da Offerte B&B si apre la stessa finestra sul prodotto interessato.
- Lotti › Vetrina Menu: tutti i prodotti con ciò che manca (prezzo, tavolo, descrizione, foto, allergeni da confermare) e i prezzi modificabili.
- Dai siti vecchi (impresasemplice.online/lotti e /menu/carta) si è potuto leggere solo la carta: filtri allergeni e dieta («Abbattuto, Vegano, Congelato, Halal, Kosher, Vegetariano, Bio, Piccante»),
  nota «tutti i prodotti possono contenere tracce». Il filtro dieta non è ancora costruito (mancano i dati sul prodotto).

## Lotti › Magazzino (13/11/2026) — migrazioni 0110-0111
- Giacenze dalle righe di fattura (dal 1/9/2026) dei fornitori segnati «merce»; ogni riga è un lotto (fattura + data + fornitore, più il lotto del fornitore se scritto: «LOTTO 256», «L.190-…»).
- Un solo scarico (`magazzino_scarica`): FIFO per nome nostro e unità, solo acquisti recenti (un mese uova/latte/latticini, tre mesi il resto), mai sotto zero, nessun scarico parziale nascosto,
  stesso comando = nessun doppio scarico. Provato su dati reali annullati: 3 lotti per 40 CT, scarico, ripetizione, quantità oltre la giacenza (mostra 39 disponibili), unità diversa, zero e negativi.
- Oggi nessun fornitore è «merce» e nessun nome nostro è associato: la scheda lo dice e rimanda a Fornitori e dizionario. Non ancora fatto: conversione dei confezionamenti (X6, X12…), storno, FIFO con lotti incerti.
- Elenco delle pagine del vecchio gestionale da ricostruire: `docs/PAGINE_DA_COSTRUIRE.md`.
