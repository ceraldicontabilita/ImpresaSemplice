# Avvisi e controlli giornalieri

[Regole comuni](../AGENT_RULES.md)

## Da caricare (titolare, 9/12/2026)
La pagina «Cose da guardare» mostra il riquadro «Da caricare» (funzione `da_caricare()`, solo lettura): dice cosa manca per avere la contabilità aggiornata e porta alla pagina dove caricarlo.
- Estratto conto bancario: ultimo movimento del conto principale prima della fine del mese scorso (con 2 giorni di margine) → «Carica l'estratto conto bancario».
- Corrispettivi XML: giorni senza chiusura negli ultimi 60 giorni (dal 1/1/2026), raggruppati in periodi → «Scarica i corrispettivi XML dal … al …». Un giorno di chiusura del locale si ignora, mai stimato.
- Buste paga: chi ha avuto buste negli ultimi 3 mesi e non ha quella del mese scorso (13ª e 14ª escluse).
- Fatture estere 2026 senza pagamento collegato → serve l'estratto della carta, di PayPal o di SumUp.
- Lettura della posta ferma da più di un giorno.
La posta (fatture estere, cedolini, F24, PayPal) è già letta ogni pochi minuti dai cron `posta-leggi`, `leggi-fatture-estere`, `leggi-cedolini`; registrazione e collegamento ai movimenti partono da soli quando l'estratto è caricato. Il titolare carica solo ciò che il riquadro chiede.

## Regole degli agenti (decise dal titolare)
Raccolta delle regole che il titolare conferma per gli agenti. Ogni regola ha un livello: guidato (segnala), assistito (propone l'azione con un clic), autonomo (esegue da sola, solo se il titolare l'ha accesa). A scrivere è sempre la regola fissa approvata, con i writer ufficiali, mai l'intelligenza artificiale che decide. Ogni azione resta nello storico e si può annullare.

Principi (titolare, 30/10/2026):
- La data è sempre quella del fatto, mai quella in cui l'agente lo trova: fattura pagata per cassa alla data della fattura; pagamento in banca alla data del movimento dell'estratto; bonifico a un dipendente alla data contabile del bonifico (non la valuta), la busta pagata la decidono le regole delle paghe; rata di cartella o avviso alla data del pagamento.
- In banca l'agente non aggiunge movimenti: collega un movimento che è già nell'estratto. Se il movimento manca, manca un estratto.
- Una registrazione in un anno passato aggiorna i saldi a cascata fino al primo 1° gennaio con riporto inserito dal titolare; da lì i saldi restano i suoi. La differenza fra il saldo calcolato a fine anno e il riporto inserito compare come «differenza di cassa (o banca) da spiegare», non sparisce.
- Gli anni già dichiarati si toccano solo con la conferma del titolare: anche una regola autonoma lì diventa proposta.
- Cassa negativa: si guarda il saldo di fine giornata, dopo il corrispettivo e gli altri movimenti del giorno. Negativa durante il giorno ma di nuovo positiva la sera: nessuna proposta (anticipo del titolare chiuso dall'incasso). Ancora negativa a fine giornata: proposta di finanziamento soci a quella data per la differenza; il socio lo sceglie il titolare. Corrispettivo del giorno non ancora arrivato: l'agente non decide (dato mancante non è zero).

PayPal (titolare, 30/10/2026): PayPal è un intermediario, non paga e non è la banca.
- Catena: documento → pagamento PayPal → finanziamento (carta T0700, banca T03xx, saldo) → riga dell'estratto della carta o della banca. L'addebito della carta o della banca si collega al pagamento PayPal, mai direttamente al documento, per non contare due volte la spesa.
- Con PayPal si pagano fatture estere (arrivano per email), fatture italiane (la fattura vera è l'XML SDI, la copia PDF non entra), verbali e cartelle o avvisi pagoPA (IUV o codice avviso nella transazione o nella ricevuta).
- Su Gmail l'agente cerca anche le ricevute PayPal e il loro ID transazione, per collegare l'operazione al documento.
- Commissioni, conversioni di valuta (T0200) e rimborsi (T1107) restano righe separate collegate al loro pagamento.
- Autonomo solo con un identificativo certo (ID transazione, numero d'ordine o di fattura, IUV, riferimento T0700 ↔ pagamento); con solo importo e giorno: assistito.

Contabilità (titolare, 30/10/2026; livello tra parentesi):
1. Corrispettivo del giorno in cassa alla data della chiusura del registratore; contanti = totale − incassato con POS; chiusura mancante in un giorno lavorativo: segnalata, mai stimata (assistito).
2. Accredito POS collegato agli incassi elettronici del giorno o dei giorni che paga; commissione solo se l'estratto SumUp/Numia la riporta (assistito).
3. Versamento di contanti in banca: uscita di cassa ed entrata in banca alla data contabile del versamento, collegate (autonomo).
4. Prelievo di contanti: entrata in cassa alla data del prelievo, collegata al movimento della banca (autonomo).
5. Cassa negativa a fine giornata dopo il corrispettivo: proposta di finanziamento soci (assistito; vedi principi).
6. Fattura pagata in banca alla data del movimento: importo al centesimo e numero della fattura in causale (autonomo); importo al centesimo e unica fattura aperta del fornitore con quell'importo (assistito); più candidate: mostrate al titolare.
7. Bonifico cumulativo uguale alla somma esatta di più fatture dello stesso fornitore: solo proposta; spese di mora delle società di recupero escluse (assistito).
8. Assegno collegato alla fattura o al DDT (Kimbo: DDT dalla fattura XML); chiuso alla data contabile dell'addebito in banca (assistito).
9. Nota di credito che annulla tutta la fattura: chiusura (autonomo); parziale: riduce il residuo (assistito); rimborso mai presunto.
10. Fattura doppia importata due volte (impronta diversa): stessi data, numero, fornitore e importo = doppione; la copia si cancella da sola (decisione del titolare: cancellata, non archiviata), resta la riga di audit di cosa è stato cancellato e l’originale e la sua provenienza si conservano. Se entrambe le copie hanno un pagamento collegato: proposta al titolare (autonomo, altrimenti assistito).
11. Fornitore nuovo: si apre la scheda e la fattura resta in attesa; il gestionale chiede al titolare solo «cassa o banca», registra la fattura nella Prima Nota corrispondente e salva il metodo nella scheda; se il fornitore vende alimenti chiede anche «entra in magazzino sì/no» e «entra nei lotti sì/no»; così il fornitore nuovo si chiude in una volta (assistito).
12. PayPal: vedi sopra.
13. Commissioni, competenze e bollo dell'estratto conto in Prima Nota banca come spese bancarie alla data contabile (autonomo).
14. Giroconto fra conti propri (BPM, SumUp, PayPal): uscita ed entrata dello stesso importo entro 3 giorni, né costo né ricavo (assistito).
15. Quadratura di fine mese: saldo banca della Prima Nota uguale al saldo dell'estratto; differenza segnalata con i movimenti che la spiegano (guidato).

Estratto conto evidenziato (titolare, 30/10/2026): ovunque il gestionale rimanda a un movimento dell'estratto conto, il collegamento apre l'estratto con quella riga evidenziata. Il titolare non deve rileggere l'estratto per trovare l'operazione.

Cartelle esattoriali (titolare, 30/10/2026):
1. All'arrivo di una cartella si controllano prima i tributi che contiene: già pagati (quietanza) o regolarizzati con ravvedimento → «da verificare, forse non dovuta», con avviso al titolare; non pagati → «da pagare» (assistito).
2. Le rate nascono solo dal piano di rateizzazione o dalla lettera di accoglimento (rottamazione compresa), ognuna con la sua scadenza; senza piano niente rate inventate e si chiede il documento indicando la cartella (autonomo dal piano).
3. Pagamento di una rata (bonifico, pagoPA, PayPal) collegato alla rata alla data del pagamento con numero cartella, codice avviso o IUV (autonomo); senza identificativo: proposta (assistito).
4. Documento dalle fonti acquisite (rottamazione, piano, ricevuta, sollecito) con il numero completo di una cartella: collegato alla cartella (autonomo).

Fiscale (titolare, 30/10/2026):
1. La quietanza F24 certifica il pagamento e chiude il tributo. Vale la quietanza con protocollo e anche quella senza protocollo che porta nell'intestazione di ogni pagina la data di produzione dell'F24 e l'indicazione Agenzia delle Entrate. Quando poi si trova l'addebito, si collega alla riga dell'estratto conto, evidenziata. Un addebito in banca senza quietanza resta da verificare (autonomo per la chiusura con quietanza).
2. Quietanza collegata da sola al suo modello e all'addebito in banca quando coincidono protocollo, oppure importo e data (autonomo).
3. Avviso 5 giorni prima di ogni scadenza di un F24 ancora senza quietanza (guidato).
4. IVA: confronto per periodo tra IVA delle vendite (corrispettivi) e degli acquisti (fatture XML) e la LIPE del commercialista; differenza segnalata con le fatture che la spiegano (guidato).

Lotti (titolare, 30/10/2026):
1. Ogni riga di fattura alimentare crea il suo lotto (numero fattura + data + fornitore, o il lotto scritto in fattura), esclusi i fornitori tolti dal magazzino (autonomo).
2. Lo scarico consuma prima il lotto più vecchio per data della fattura (FIFO).
3. Lotto in scadenza entro 7 giorni: avviso; lotto scaduto con giacenza: proposta di smaltimento, mai chiuso da solo (assistito).
4. Merce comprata da oltre 60 giorni mai scaricata: si chiede al titolare se è ancora in magazzino; alla sua risposta si chiude o resta (assistito).

Ricette (titolare, 30/10/2026):
1. Ricette create, copiate e modificate solo dal titolare (anche le foto); i dipendenti consultano; l'agente al massimo propone una modifica.
2. Costo della ricetta dai prezzi dell'ultima fattura di ogni ingrediente; aumento di un ingrediente oltre il 5%: avviso con le ricette e i prezzi di vendita coinvolti (guidato).
3. Allergeni dagli ingredienti. Prima di dire «mancante» l'agente li ricava: da ingredienti di base noti (farina → glutine, uova → uova, latte → latte, ecc.) e, per i prodotti composti o a nome commerciale (es. un aroma «croissant»), dalla scheda tecnica del fornitore già scaricata da Gmail (allergeni e coloranti). Se nemmeno la scheda tecnica lo dice, l'ingrediente resta senza allergeni dichiarati e blocca la pubblicazione nel Menu finché il titolare non conferma.
4. Giacenza insufficiente prima di una produzione: avviso e proposta d'ordine al fornitore abituale (l'ordine lo manda il titolare). Si attiva solo dopo che il titolare avrà impostato le giacenze attuali; fino ad allora si produce anche senza scorta in giacenza.

Contributi (titolare, 30/10/2026):
1. Il debito INPS nasce dal DM10 del mese e si chiude con la quietanza F24 che contiene il codice INPS di quel periodo. Per gli anni passati, se manca l'F24, valgono le schede che il commercialista ha inviato al portale INPS (conservate nel gestionale o nella documentazione del consulente): i periodi indicati come «versato» sono pagati e si associano ai loro codici tributo. Per il futuro si aspetta l'F24 dalla posta e se ne estraggono i tributi.
2. Dilazione INPS: rate solo dal piano di dilazione; senza piano si chiede il documento.
3. L'F24 delle paghe inviato dallo Studio Ferrantini crea il debito (ritenute 1001, contributi INPS) alla scadenza del modello; si chiude con la quietanza (autonomo).
4. Ravvedimento (correzione del titolare, 30/10/2026): sanzioni e interessi nascono solo quando si paga l'F24 (il consulente li aggiunge al momento del versamento). Non sono un debito atteso prima: sono un'uscita di banca o di cassa alla data del pagamento, registrata nei conti propri (sanzioni, interessi passivi) perché hanno un trattamento fiscale diverso dal tributo. Restano collegati al tributo originale per riferimento.
5. Elenchi definitivi dei tributi pagati: il titolare consegna stampe con tutti i codici tributo pagati per periodo; sono definitive e non si ricercano più. Un periodo che manca nell'elenco (es. 1001 marzo 2010 fra gennaio e dicembre) si segnala come non pagato solo dopo aver cercato se quel tributo è stato compensato con un credito nello stesso o in un altro F24.
6. Quietanza: è valida se il PDF riporta gli estremi dell'Agenzia delle Entrate (protocollo, oppure intestazione con la data di produzione dell'F24). Un riepilogo stampato senza questi estremi non chiude il tributo.

Paghe (titolare, 30/10/2026):
1. Ogni bonifico a un dipendente è un acconto sulla sua scheda e copre le buste dalla più vecchia aperta. Prova del pagamento: l'estratto conto; per periodi senza estratto vale la ricevuta o la reversale del bonifico con gli estremi bancari. Si agganciano entrambe quando ci sono; il collegamento all'estratto apre la riga evidenziata. Il «MB…» della reversale e quello della riga di estratto sono la stessa prova di pagamento con due riferimenti: si conta una volta sola e l'esito porta entrambi, in qualunque ordine arrivino (decisione del titolare, 06/11/2026).
2. La stampa di controllo non crea lo stipendio da pagare; lo crea la busta definitiva. Se per un dipendente e un mese c'è solo la stampa di controllo, il mese si segnala in una pagina «buste mancanti» da chiedere al consulente; se il consulente non la fornisce, il titolare con il pulsante «associa stampa di controllo» la fa valere come busta.
3. Stipendio non pagato entro il 10 del mese successivo: un avviso per persona finché i pagamenti provati non coprono il dovuto.
4. Contanti a un dipendente: una registrazione crea il pagamento sulla scheda e l'uscita di cassa nello stesso giorno.

Precisazioni dalle prove del titolare (30/10/2026):
- Due fatture dello stesso fornitore con lo stesso numero e la stessa data ma importi diversi non sono un doppione: vale la fattura XML arrivata dopo (riemissione o correzione), la precedente si mette da parte e il caso si segnala sempre al titolare.
- Metodo del fornitore: il fornitore in cassa è in cassa da quando esiste, per tutte le sue fatture. Se un controllo trova una sua fattura pagata in banca con riferimenti chiari nell'estratto, il pagamento si sposta dalla cassa alla banca avvisando il titolare.
- Le regole del metodo del fornitore valgono dal 1° gennaio 2026. Le fatture precedenti si agganciano al loro pagamento quando la prova si trova; quelle che non si agganciano risultano pagate al 30 novembre 2025, tranne i fornitori dell'elenco degli impagati a dicembre 2025 che il titolare consegnerà (possono essere pagati nel 2026). Il report «Fatture ricevute» dell'Agenzia delle Entrate (`fatture_report_ae`, dal 2024) oggi non ha la colonna «pagata» del titolare, quindi non decide nulla.

Visione del commercialista (titolare, 30/10/2026):
1. Lettore unico degli identificativi: ogni documento letto (PDF, XML, email) si scansiona per numero di fattura, DDT, protocollo F24, cartella, avviso, IUV, CRO/TRN, assegno, contratto, targa, codice fiscale, partita IVA, numero d'atto. Stesso identificativo univoco in un altro documento: collegamento automatico (autonomo); identificativo debole (solo nome o importo): proposta (assistito). Un solo estrattore, al posto di quelli duplicati nei singoli lettori.
2. Documento che cita un atto assente dal gestionale (avviso, contratto, cartella mai arrivata): va nella pagina «Documenti mancanti da chiedere», con chi lo deve mandare (commercialista, consulente paghe, ente).
3. DDT: il DDT letto dalla fattura XML o arrivato a parte si collega alla fattura e all'assegno o al pagamento fatto sul DDT, per tutti i fornitori che pagano su DDT.
4. Rimanenze: ogni 31 dicembre si prepara l'inventario valorizzato dai lotti in giacenza (prezzo d'acquisto della fattura); diventa definitivo solo con la conferma o la correzione del titolare.
5. Ratei e risconti automatici, ai fini del bilancio e non del pagamento: una fattura che copre un periodo a cavallo d'anno (es. assicurazione dal 10 luglio al 10 luglio successivo) si divide per competenza dal periodo scritto in fattura (autonomo).
6. Registro contratti (affitto dei locali, assicurazioni, utenze, noleggi, finanziamenti) con importo, scadenza e termine di disdetta: avviso 60 giorni prima del termine di disdetta e controllo che le fatture arrivino come da contratto.
7. B&B e convenzioni: ricariche e incassi delle colazioni in convenzione (SumUp) sono ricavi in Prima Nota alla data dell'incasso, collegati all'accredito in banca.
8. Pacchetto per il commercialista: ogni mese, a mese chiuso, si prepara il pacchetto completo (Prima Nota cassa e banca, fatture, corrispettivi, F24 e quietanze, IVA, cespiti, ritenute, cartelle, paghe) e si segnala cosa manca; lo invia il titolare.

## Pianificazione e fonti attese

- Le cadenze operative risultano da `cron.job` e gli esiti da `cron.job_run_details`, dai log delle funzioni e dai risultati applicativi. Un giro avviato non certifica l’acquisizione.
- Prima di chiedere un documento, controllare Archivio originali, posta acquisita, fonti collegate e code del dominio. Distinguere «in coda», «letto con errore», «non reperibile» e «non ancora atteso». Vale anche per estratti, corrispettivi, chiusure POS, fatture, paghe e quietanze.
- La regola B&B asporto delle 20:00 è eseguita dal job tecnico `bb_asporto_scadenze` (tick di cinque minuti, Europe/Rome), con la stessa lease durevole del ciclo e guardia delle attività documentali. Resta inattivo senza gate e cutoff UTC espliciti e coerenti in applicazione e configurazione B&B. Ammette soltanto ordini/comandi/fonti qualificati successivi al cutoff; nessuna bonifica dello storico o riattivazione dei job ritirati `notifiche_operative_colazioni` e `ricariche_sumup_hotel`. Le letture delle pagine non regolano scadenze; conservano il solo rinnovo autorizzato della sessione. Un rinvio per lease occupata rimane visibile e si recupera senza duplicare addebiti.
- Le fasi vanno una dopo l'altra, mai in parallelo (esclusione locale e blocco condiviso).
- Una fase deve poter finire entro il suo tempo massimo. Un giro che lo supera si divide in fasi più piccole, una per passo: così un riavvio riprende dal passo interrotto e non da capo (es. la riconciliazione con i documenti, 27/10/2026).
- Ogni giorno e ogni finestra si prenota una sola volta.
- Dopo un riavvio riprendere solo le fasi rimaste incomplete. Registrare lo stato, i tentativi e il motivo dell’eventuale rinvio, con avviso se i tentativi terminano.
- I controlli non emettono pagamenti, autofatture o ordini.
- I controlli non uniscono fornitori e non toccano credenziali, PIN o rapporti HR.
- Importazioni e riconciliazioni usano solo i writer ufficiali e le prove del loro dominio.
- Fonti spente, errori e coperture parziali restano dichiarati. Non diventano mai "zero" o "tutto a posto".
- La pagina Agenti mostra l'andamento e l'esito di ogni fase.
- Collegamento a un servizio (es. PayPal, SumUp) e cadenza delle acquisizioni sono due cose distinte.

## Riconvalida giornaliera degli avvisi
- Ogni giorno il ciclo riesamina gli avvisi aperti.
- Un avviso si chiude solo con la prova che il problema è sparito. Esempi: movimento riconciliato, documento classificato, fornitore con metodo di pagamento, fattura pagata o esclusa.
- Un controllo non eseguito o fallito non risolve nulla. L'avviso resta aperto, con la causa scritta.
- Un'entità non trovata o una fattura ancora sospesa lasciano l'avviso aperto.
- Un avviso ignorato dall'utente non rinasce.
- Un solo avviso per entità e per problema. Se un avviso più preciso sostituisce uno generico sulla stessa entità (es. `FAT_SOSPESA_OLTRE_SOGLIA` su `FAT_MP_NON_DEFINITO`, voce `superato_da` del catalogo), il generico si chiude come sostituito, col riferimento all'avviso che lo sostituisce, e non si riapre. Il problema resta segnalato dall'avviso più preciso.
- La riconvalida non scrive fatti contabili. Chiude gli avvisi per id, con il motivo.
- Una scansione Gmail si chiude come riuscita solo se è completa. Gli stati "parziale" e "in attesa" non sono successo.
- Un'email si considera acquisita solo dopo il salvataggio di tutti gli allegati rilevanti. Un errore di rete o di archivio deve poter essere riprovato, senza duplicati.

## Contenuto e destinatari degli avvisi
- Un solo avviso per persona e per problema. Il ciclo giornaliero lo aggiorna e lo chiude.
- Gli avvisi sono letti anche da ruoli non amministratori. Il testo leggibile da tutti non contiene nomi né importi.
- Dettagli, nomi e importi stanno solo nelle viste riservate all'amministratore.
- Gli avvisi F24 scaduto o non pagato si chiudono solo con la quietanza. Un addebito in banca senza quietanza lascia l'avviso aperto come "da verificare". Il solo flag "pagato" non basta.
- La pagina Avvisi conta gli aperti per causa, con i critici per primi e il modo di chiuderli.

## Avvisi stipendi

- Le regole sulla scadenza dello stipendio (entro il 10 del mese dopo, ritardo dall'11) e sull'avviso per persona stanno nel capitolo dipendenti e paghe.

## Canali
- I collegamenti delle notifiche partono dalla pagina operativa del gestionale.
- Telegram è il canale principale degli avvisi.
- L'email si usa solo se Telegram non risponde, anche dopo la riprova delle 10. L'avviso va sempre al titolare, su Telegram.
- Ogni mattina arriva su Telegram un riepilogo, oltre agli avvisi già decisi. Può contenere nomi e importi: il canale è riservato al titolare.
- Non si creano sistemi di notifica paralleli senza autorizzazione.

## Avvisi su cassa e banca
- Le scadenze dei mutui generano avvisi due giorni prima e il giorno prima. Una rata riscontrata da una fonte bancaria ufficiale si conta una volta.
- Avviso se il saldo della cassa contanti (Prima Nota Cassa) scende sotto 5.000 euro. Il corrispettivo giornaliero entra in cassa al netto degli incassi elettronici (POS in transito verso il gestore). Un versamento in banca è un prelievo dalla cassa.
- Per la banca usare i flussi di importazione correnti. Per Banco BPM si verificano i PDF ufficiali e le liste movimenti nelle forme supportate. Le prove degli import storici si conservano.

## Modalità "solo archivio PDF" e automatismi HR

- Gli automatismi HR e la modalità `hr_solo_archivio_pdf` sono descritti nel capitolo dipendenti e paghe.

## Elenco "In evidenza"
- È in cima alla pagina Avvisi ed è riservato all'amministratore.
- Mostra: stipendi in ritardo, tributi scaduti senza prova, voci da verificare, scadenze nei prossimi 30 giorni.
- È in sola lettura e legge i dati dei Saldi e delle Scadenze.
- Una fonte assente resta dichiarata come assente. Non diventa zero.
