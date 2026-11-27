# Controllo dell'applicazione e miglioramenti (23/11/2026)

Richiesta del titolare: «ricontrolla l'applicazione e dimmi tutti i miglioramenti; c'è confusione; i tributi pagati non si legano alla banca in modo preciso; cedolini, pagamenti, saldi e acconti confusi».
Numeri letti dal database vero il 23/11/2026. Nessuna modifica fatta: sono proposte, in ordine di importanza.

## 1. Tributi pagati e banca: il legame non esiste, si indovina

- Non c'è nessuna tabella che lega un F24 al movimento di banca, e nell'albero la coppia F24 ↔ movimento non è ammessa (`collegamenti_ammessi`). Oggi l'abbinamento è un'ipotesi per importo e data (±3 giorni).
- 595 F24 cadono nel periodo coperto dalla banca (dal 02/10/2017): 349 trovano un movimento con lo stesso importo, 246 nessuno. Dei 349, 62 sono abbinati a movimenti che non sono F24 (coincidenza di importo).
- Dal lato banca: 219 movimenti «I24 Agenzia Entrate» / «F24 telematico»: 114 trovano un solo F24, 82 ne trovano più di uno, 23 nessuno.
- F24 doppi: 982 F24 letti ma 826 impronte diverse; la vista `f24_unici` ne conta 782 mentre la pagina F24 (`f24_elenco`) ne mostra 973. Somma dei saldi: 1.936.700 € con i doppi, 1.522.219 € senza (414.000 € di differenza).
- Tributi: 112 righe segnate «Pagato» hanno pagato più del dovuto (+38.998 €; per esempio 3918/2026 pagato il doppio); 509 righe pagate non hanno nessun dovuto (non verificabili); 234 hanno più quietanze. Lo stato «Pagato» oggi non dice se la cifra torna.
- Rate delle cartelle: 72 rate del rateizzo 396164, nessuna collegata. L'INPS invece ha 32 rate su 32 collegate all'F24: è il modello da copiare.
- 42 movimenti CBILL Agenzia Entrate (circa 27.300 €): da verificare dove vanno a finire.

Proposte:
1. Tabella `f24_movimenti` (nell'albero, con chiave esterna): un F24 ↔ un movimento. Si scrive da sola solo se il movimento è «I24/F24», l'importo e la data tornano e il candidato è uno solo; gli altri vanno in una coda «da collegare» con i candidati e il bottone «Collega». La pagina Tributi mostra il movimento e viceversa.
2. Una sola vista degli F24 senza doppi, usata da tutte le pagine (anche l'elenco F24).
3. Stato dei tributi: «Pagato» solo se il pagato torna col dovuto; altrimenti «Pagato in più», «Pagato senza dovuto», «Più quietanze: da controllare».
4. CBILL e bollettini: stessa regola, con il loro collegamento salvato (come le rate INPS).

## 2. Cedolini, pagamenti, saldi e acconti: stesso dato in troppi posti

- Tutti i 1.291 pagamenti stanno nel partitario con tipo «acconto» (1.290 senza natura). Il tipo non dice niente; la natura (stipendio, acconto, saldo, TFR) è un calcolo fatto fuori tabella (`partitario_pagamenti_natura`).
- La natura di 954 bonifici su 1.291 viene dall'abbinamento al cedolino, cioè da una regola del sistema. Solo 277 vengono dalla causale letta in un documento, 1 è dichiarata dal titolare, 59 sono «da confermare». La regola del 20/11 dice che le regole del sistema non sono una fonte: serve una tua decisione (promemoria 117).
- Stato dei cedolini: 131 senza pagamento (46 nel perimetro, 46.999 €), 47 pagati in parte. Stato dei pagamenti: 47 senza cedolino (59.488 €), 43 abbinati in parte. 33 pagamenti esclusi (175.470 €).
- Due saldi diversi con segni opposti: la funzione `saldo_dipendente_al` (dal 2023 più il file Excel) dà +32.359 € (pagato meno dovuto); il Fascicolo paghe (da dicembre 2022) dà −22.157 € (dovuto meno pagato).
- Il recupero acconto (47 cedolini, 46.450 €) si somma al dovuto del cedolino: un acconto pagato prima e un acconto recuperato sul cedolino sono due cose, oggi si vedono mescolate.
- Le stesse cifre stanno in cinque pagine: Fascicolo paghe, Riconciliazione stipendi, Riepilogo salari, Da controllare, Controlli HR.

Proposte:
1. Un solo calcolo del saldo (una vista sola, segno scritto: «da pagare» / «pagato in più»), usato da tutte le pagine e dalla funzione. Il Fascicolo paghe resta l'unica pagina del saldo; le altre rimandano lì.
2. Separare il tipo di movimento (pagamento, cedolino) dalla natura (stipendio, acconto, saldo, TFR, rimborso). La natura si scrive solo con la fonte (documento, titolare); quella ricavata si chiama «ricavata» e si vede.
3. Tabella di collegamento cedolino ↔ pagamento con l'importo imputato (oggi si calcola a ogni lettura): un pagamento può coprire più cedolini e un cedolino più pagamenti, con il resto scritto.
4. Acconti: separare «acconto pagato» (bonifico) da «acconto recuperato» (voce 000306 del cedolino) in due colonne.
5. Finire le persone per id: restano per nome le tabelle certificate (codice fiscale), il filtro di `saldo_dipendente_al`, `pagamenti_riferimenti`.

## 3. L'applicazione in generale

- 22 sezioni e circa 125 pagine in un solo file di 11.000 righe (1,1 MB). Ogni correzione tocca tutto: più rischio e più lentezza su telefono.
- 86 promemoria aperti: molte domande ferme bloccano i collegamenti (per esempio 113, 115, 116).
- Più pagine per lo stesso tema con cifre diverse (paghe, tributi/cartelle, banca). Proposta: una pagina per tema, le altre diventano schede o spariscono dal menu.
- Controllo a fine lavoro: oggi si prova con dati finti. Proposta: un controllo del database che dice «questi dati non tornano» (F24 senza movimento, tributi pagati oltre il dovuto, cedolini senza pagamento) e lo mostra in una pagina «Cose da guardare» con i numeri di oggi.
- Dividere `public/index.html` in file per sezione (stessa applicazione, stessi indirizzi): è un lavoro lungo ma toglie il rischio maggiore.

## Ordine consigliato
1. ~~F24 senza doppi~~ (fatto il 23/11/2026, `0647`: elenco 973→742, saldi 1.936.700→1.392.027 €).
2. ~~Collegamento F24 ↔ banca~~ (fatto il 23/11/2026, `0648`-`0651`: 234 F24 collegati; restano da fare il movimento nella pagina Tributi e CBILL).
3. ~~Stati dei tributi che dicono se la cifra torna~~ (fatto il 23/11/2026, `0652`: i «112 pagati oltre il dovuto» erano per lo più dovuto provvisorio; i veri «in più» sono 21 righe da 925 €).
4. Un solo saldo paghe e acconti separati.
5. Collegamento cedolino ↔ pagamento con importo imputato.
6. ~~Pagina «Cose da guardare»~~ (fatta il 23/11/2026, `0657`-`0658`); resta la pulizia del menu.
