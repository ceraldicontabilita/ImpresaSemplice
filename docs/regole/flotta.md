# Noleggi, flotta e multe

[Regole comuni](../AGENT_RULES.md)

## Auto a noleggio
- Le auto gestite dal sistema sono a noleggio a lungo termine. L'azienda e' intestataria dei contratti e destinataria dei verbali.
- Proprietario e fatturante e' il noleggiatore. Non dedurre mai la proprieta' dal fatto che l'auto compare in una fattura. Il noleggio operativo non crea un cespite.
- Ogni auto ha un fascicolo per veicolo, contratto e noleggiatore. Il fascicolo contiene:
  - veicolo e targa;
  - noleggiatore, contratto e periodo del contratto;
  - assegnazioni nel tempo (dal/al) e utilizzatore alla data;
  - documenti, pagamenti, comunicazioni e controlli collegati.
- Le date non provate dai documenti restano "da confermare". Non si inventano.
- Una targa simile a una nota non si corregge da sola: serve la prova documentale. Una targa che compare in un verbale ma non e' in flotta resta "da verificare".
- I verbali personali (non di auto aziendali) sono esclusi dalla flotta.

## Verbale, pagamento, spese e fattura
- Sono quattro fatti distinti: il verbale, il pagamento del verbale, le spese bancarie, la fattura del noleggiatore.
- Il noleggiatore puo' fatturare spese proprie (gestione pratica, rinotifica, trasmissione dati del conducente). Non sono la sanzione: restano collegate al verbale ma distinte in contabilita'.
- Esiste un solo collegamento canonico verbale-fattura. Lo porta il verbale, non una seconda lista sul lato fattura.
- Il collegamento con una fattura non prova il pagamento del verbale.

## Importo ridotto e ordinario
- Per calcolare l'importo ridotto si parte dalla data di notifica documentata.
- Se la data di notifica manca, non inventarla.
- Una notifica PEC senza verbale nel gestionale lo crea (giro automatico delle 07:10, decisione del titolare 28/10/2026): origine «notifica PEC», originale del verbale non ancora acquisito, stato «da acquisire il verbale», con numero e data letti dalla copia conforme o dall'oggetto («Atto … del …») e gli importi solo se scritti nei documenti della PEC. Targa, conducente ed ente non si inventano; l'originale, quando arriva, completa lo stesso verbale (id stabile `verbale_pec_<hash del numero>`). Il giro e' idempotente.
- Scaduto il termine, si propone l'importo ordinario solo se e' letto dal documento. Mai calcolarlo a mano.

## Prova del pagamento
- Un verbale e' "pagato e provato" solo con prova documentale valida: ricevuta PagoPA, quietanza, ricevuta PayPal o bonifico documentato.
- L'importo deve coincidere con quello dovuto al centesimo. Nessuna tolleranza.
- Un pagamento solo dichiarato, o la sola riga di banca senza prova richiesta, non basta per il recupero.

## PagoPA e PartenoPay
- La ricevuta PagoPA prova il pagamento, non la sua natura. La natura viene dal documento, se esplicita, o dalla scelta del titolare.
- Una ricevuta PagoPA non crea mai un verbale. Senza verbale compatibile resta in attesa.
- PartenoPay segue il motore PagoPA descritto nel capitolo banca.

## Chi e' il conducente
- Il conducente e' l'utilizzatore dell'auto alla data e all'ora del fatto, ricavato da targa, data, ora (se presente) e storico delle assegnazioni. Non quello di oggi.
- Auto in pool, assegnazione non univoca o dubbio: stato «da assegnare». Il sistema non sceglie nessuno.
- Se nel giorno del fatto c'e' un cambio di assegnazione e l'ora non basta: si mostrano i candidati, senza scegliere.
- Se lo storico indica un solo utilizzatore, quello è il conducente. Nei casi dubbi o in pool lo sceglie solo il titolare, anche quando le presenze contraddicono lo storico.
- Il foglio presenze non serve a stabilire chi guidava. Un controllo con le presenze e' ammesso solo come segnalazione: non cambia mai il conducente. Oggi nel codice non esiste una segnalazione dedicata.

## Chi sostiene i costi
- Finche' il titolare non assegna una persona, la multa e' a carico dell'azienda.
- Le spese del noleggiatore (gestione, notifica al conducente) vanno al conducente se e' certo. Restano distinte dalla sanzione. Seguono lo stesso iter della sanzione: solo proposta, trattenuta in una sola busta, mai automatica. Il conducente deve essere in anagrafica HR: se manca, prima lo si inserisce.

## Recupero al conducente
- Il recupero e' sempre una proposta, mai automatico. Parte solo se sono veri tutti questi punti:
  - verbale e targa certi;
  - conducente certo alla data e ora;
  - pagamento provato e importo certo.
- Non basta: assegnazione del veicolo, movimento di banca isolato, pagamento dichiarato, fattura del noleggiatore, sola presenza di una multa.
- Stato iniziale `PROPOSTA`. Solo il titolare puo' confermarla.
- La trattenuta va in una sola busta paga, sempre come proposta da confermare.
- Dopo la conferma si prepara la nota al consulente del lavoro. Poi si recepisce in busta secondo il processo paghe.

## Nota al consulente

- La nota viaggia con le presenze del mese successivo al pagamento: nel foglio presenze, nel giorno del verbale, compare una nota che dice che la società ha pagato un verbale di un certo importo e che verrà addebitato anche il costo di notifica.
- Il costo di notifica è quello che il noleggiatore addebita all'azienda per aver comunicato alla polizia locale chi usava l'auto (il vigile risale al noleggiatore, che è il proprietario, e il noleggiatore indica il conducente). È un importo fisso più IVA (per esempio 10 euro più IVA), fatturato in una riga di una fattura XML o in una fattura a parte. La nota richiama quella fattura.
- La nota la invia il gestionale solo dopo la conferma esplicita del titolare. Dopo l'invio riuscito lo stato diventa «inviato al consulente».
- Contenuto minimo: numero del verbale, targa, data e ora (se c'è) dell'infrazione; importo pagato, data del pagamento, IUV o riferimento della prova; conducente alla data; costo di notifica con riferimento alla fattura.
- Il consulente deve capire con esattezza quale verbale si recupera.

## Associazioni bloccate
- Se veicolo o conducente non si associano in modo univoco, l'associazione resta bloccata e visibile al titolare, con i candidati. Non si risolve in silenzio.
