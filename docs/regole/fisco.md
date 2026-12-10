# Fisco, F24, tributi e IVA

[Regole comuni](../AGENT_RULES.md)

## Principi generali

- Modello F24, righe tributo, quietanza e movimento bancario sono entità distinte. Ognuna ha la sua prova.
- Una previsione non diventa mai un debito certo da sola.
- Un'assenza di documento non è un omesso pagamento. Vuol dire "prova non presente in archivio".
- Nessun collegamento per solo importo, data o nome file. Servono identificativi espliciti e identità coerenti (contribuente, codice, sezione, periodo).
- Importi al centesimo. Nessuna tolleranza. Importi diversi non si collegano da soli.
- Aprire l’originale dalla fonte registrata e verificare i byte rispetto all’impronta SHA-256 quando disponibile.
- Copie, doppioni e versioni sostituite si contano una volta sola (identità documentale). Si conserva lo storico.
- Le viste fiscali di tributi e cartelle sono in sola lettura. Non scrivono pagamenti, relazioni, saldi o stati. Non inviano istanze agli enti.

## Quietanza e pagamento

- La quietanza è la prova del pagamento. Il tributo è PAGATO con la sola quietanza.
- Non serve il modello F24. Non serve l'addebito in banca. Nessun promemoria "banca da trovare".
- Con la quietanza non serve l'estratto conto, come per i versamenti INPS del portale (decisione del titolare 28/10/2026). Se l'estratto del periodo non è in archivio (per esempio BNL aprile-novembre 2018, BPM prima di ottobre 2020), l'assenza della riga di banca non è un dubbio sul pagamento: il tributo resta PAGATO dalla quietanza, senza avviso, e non si scrive "pagamento da verificare" né "movimento non trovato". La riga di banca, se arriva dopo, si aggiunge allo stesso pagamento come prova separata.
- Una stampa del Cassetto fiscale con «Data: gg/mm/aaaa - Ore: hh:mm:ss - Utente: <codice fiscale> / Soggetto: <denominazione>» è scaricata dalla sezione Quietanze del portale: è una quietanza, non un modello F24.
- Vale per Erario, INPS, regioni, comuni e IMU. Non generare blocchi o avvisi "F24 mancante" per una quietanza valida. Per i pagamenti in contanti e per la quietanza F24 si registra sempre chi ha confermato e quando.
- Il modello F24 non chiude il debito. Un modello, un addebito o una registrazione di portale senza quietanza non contano come quota pagata.
- La quietanza va collegata in modo esplicito: impronta valida, protocollo, sezione, tributo e periodo coerenti.
- Una quietanza senza F24 o email di origine vale lo stesso. Si mostra "Pagato da quietanza · origine da ricostruire" e si cerca a ritroso l'origine.
- Una quietanza prova la propria quota. Non certifica l'estinzione di un debito totale sconosciuto e non chiude altri atti o rate.
- Quietanza parziale: il residuo resta aperto e visibile.
- Se il modello arriva dopo la quietanza, si aggancia alla stessa catena. Non crea un secondo pagamento.
- Esiti negativi, annullamenti, addebiti rifiutati o stornati restano visibili. Il PDF di trasmissione non soddisfa il debito.
- Ricezione, controllo formale, invio, scarto e quietanza positiva sono fatti diversi. La ricevuta PEC prova solo il trasporto del messaggio.
- Un prospetto storico dei versamenti non è una nuova delega da pagare. Un F23 non è una quietanza F24. La conferma di ricezione di un file non prova l'addebito.
- Il riscontro bancario è una prova separata. Un movimento in banca senza quietanza resta "da verificare" e non vale PAGATO. Se arriva poi la quietanza, il riscontro si aggiunge allo stesso pagamento.

## Riconciliazione F24 con la banca

- Gerarchia: movimento bancario, poi modello F24, poi righe tributo, poi codici tributo. Mai movimento bancario collegato a un singolo codice.
- La banca mostra un addebito unico. Dopo averlo riconciliato col modello, l'importo si distribuisce sulle righe.
- Livelli del motore: CERTO, PROBABILE, PARZIALE, NESSUN_MATCH, MOVIMENTO_ORFANO.
- Solo CERTO scrive il riscontro bancario sul pagamento. Il tributo risulta pagato per la quietanza, non per il riscontro. PROBABILE e PARZIALE richiedono conferma del titolare.
- Un candidato non è un'associazione confermata.
- Le compensazioni a saldo zero sono visibili come informazione. Nessun addebito atteso.
- I protocolli F24/Agenzia Entrate non sono riferimenti di fatture commerciali. Gli F24 sono esclusi dalle proposte fattura-banca.
- Il riconoscimento del tipo non autorizza l'etichetta "Registrata automaticamente". Si mostra il collegamento realmente salvato, oppure "Tipo riconosciuto · da collegare".
- Un errore di lettura delle quietanze storiche non vale come raccolta vuota. Ferma il giro prima delle scritture.
- Il ciclo giornaliero delle 07:00 include la riconciliazione automatica. Ogni passo può fallire senza bloccare gli altri. Non dispone pagamenti.

## F24 e versioni

- Righe dello stesso tributo e periodo con lo stesso identificativo F24 sono parti dello stesso modello. Si sommano e si conserva il dettaglio.
- Modelli con identificativi distinti e discordanti non si sommano. Il dovuto resta da verificare, senza scegliere una versione.
- Un F24 che dichiara di sostituirne un altro prevale sul precedente.
- Modello e quietanza integrale collegata sono una sola delega, mai due importi da sommare.
- "Pulisci F24": la scelta "Questo modello è superato" spetta al titolare, con motivazione, autore e data. Si indica sempre il modello esatto da escludere e quello corretto, mai solo il mese.
- Si usa un solo writer (`f24_versioni`). Il modello escluso va in quarantena. Si annulla solo la sua partita duplicata. Nessun pagamento fittizio.
- Il piano tributi aziendale considera solo F24 con contribuente assente o uguale a `FISCAL_COMPANY_ID`.
- Il saldo F24 non è un costo. Ritenute, addizionali, contributi, IVA e simili chiudono posizioni verso enti. Non registrare l'intero F24 a costo.
- Prima di chiedere un documento al commercialista si controllano le fonti interne. Si chiede solo ciò che risulta mancante o incompleto.

## Dovuto provvisorio dai modelli F24 della posta (ImpresaSemplice, decisione del titolare 12/11/2026)

- Quando entra una quietanza e per quel codice tributo e periodo manca il dovuto (la dichiarazione non è ancora in archivio), il sistema cerca il modello F24 nella posta, prima di chiedere documenti al titolare.
- Mittenti attendibili per gli F24: dott.ssa Rosaria Marotta (commercialista), Fulvio Ferrantini e Grazia dello Studio Ferrantini (paghe). Nessun altro mittente senza conferma del titolare.
- La lettura della posta resta in sola lettura. I PDF F24 allegati passano per il lettore unico e conservano la provenienza.
- Il modello letto dalla posta si carica come «modello F24 dalla posta», distinto dalle quietanze, con la mail di origine (mittente, data, oggetto). Lo stesso allegato arrivato due volte è un modello solo.
- Aggancio provvisorio: stesso codice tributo e stesso periodo di riferimento. Il modello dà il dovuto provvisorio; la riga porta l'etichetta «provvisorio, in attesa della dichiarazione».
- Il confronto è al centesimo. Nel ravvedimento l'eccedenza è accettata solo se uguale agli interessi legali; ogni altra differenza resta uno scarto da guardare.
- Una quietanza che paga più del modello trovato resta agganciata solo per la parte del modello: il resto è «modello da trovare», non un errore.
- Il modello dichiara ma non prova: senza quietanza la riga non diventa mai «pagato».
- Quando arriva la dichiarazione (770 per le ritenute), il dovuto diventa quello della dichiarazione. Il modello resta visibile come fonte precedente e una differenza tra i due viene segnalata, mai corretta da sola.
- Le pagine fiscali restano di sola lettura: l'aggancio è un calcolo della vista, non una scrittura di pagamenti, saldi o stati.

## Titolo con il motivo sui file non letti e file personali (ImpresaSemplice, decisione del titolare 12/11/2026)

- Un documento che il lettore non riesce a leggere resta conservato con nome originale e motivo dell’errore. La correzione della classificazione si basa sul contenuto letto e viene tracciata.
- Ogni lettore nuovo deve scrivere il motivo in modo che `titolo_anomalia` lo riconosca; per ora i titoli valgono per gli F24 (modelli e copie di sportello).
- I documenti di altri contribuenti (familiari, soci: codice fiscale diverso da quello dell'azienda) si leggono ma non entrano nei conti dell'azienda, e vanno in «File personali/…». Decide il titolare se farne qualcosa.
- Se il titolare, guardato il file, ritiene che sia buono e che abbia sbagliato il lettore, lo dice: si corregge il lettore e il documento si rilegge. Un file non si forza mai dentro a mano.

## Regola unica dei lettori e file da eliminare (ImpresaSemplice, decisione del titolare 12/11/2026)

- Ogni file si legge una volta sola: il testo resta nel database, il tipo si decide lì. Un documento letto va subito nella sua cartella; uno non letto resta dov'è con il motivo davanti al nome. Vale per tutti i lettori: F24, cedolini, estratti conto, fatture, dichiarazioni, bonifici.
- Titoli in uso: RIGHE MANCANTI, NON QUADRA, SALDO NON LETTO, DEBITO O CREDITO NON CHIARO, DATA NON LETTA, IBAN NON LETTO, DA DIVIDERE PER DIPENDENTE, CODICE FISCALE NON LETTO, MESE NON LETTO, FATTURA NON DELLA SOCIETÀ, CORTESIA SENZA XML, ESTERA TOTALE NON LETTO, ESTERA DATI MANCANTI, ESTERA CON IVA, NON LETTO. Un titolo nuovo si aggiunge in `titolo_anomalia`, mai in un lettore solo.
- I file metadato delle fatture elettroniche (`…_metaDato.xml`) non servono: vanno in «Copie da eliminare/File metadato».
- Le fatture di cortesia (PDF «copia analogica della fattura elettronica») vanno in «Copie da eliminare/Fatture di cortesia» solo se la fattura XML con lo stesso nome è già letta. Se l'XML non c'è, il PDF resta con il titolo «CORTESIA SENZA XML»: potrebbe essere l'unica copia. Quando l'XML arriva, passa tra le copie da solo.
- Le scansioni senza testo (immagini trasformate in PDF) vanno in «Copie da eliminare/Scansioni senza testo» (decisione del titolare 12/11/2026).
- Regola generale: una categoria «Da eliminare - X» porta il file in «Copie da eliminare/X».
- Immagini e scansioni si valutano dal contenuto. Le illustrazioni del ricettario hanno un uso proprio e vanno preservate.
- Le quietanze e i modelli F24 di altri contribuenti (familiari) vanno in «File personali/…».
- Il gestionale non cancella mai: porta i file in «Copie da eliminare» e li cancella il titolare.
- I documenti che nessuna regola riconosce si mostrano al titolare a gruppi (nome e prime righe): lui dice cosa sono e la regola si scrive.
- I documenti di familiari riconosciuti da una regola (categoria «File personali - X») vanno in «File personali/X»: per ora Michele Ceraldi (visure, Comune di Mondragone, lavori con committente Michele Ceraldi). I 730 dei dipendenti restano in «Documenti/Personale - dichiarazioni dei dipendenti».
- Le fatture stampate dall'XML (foglio di stile dello SDI) sono copie di cortesia come le altre.

## Fatture estere (ImpresaSemplice, decisione del titolare 12/11/2026)

- Ogni fattura di un fornitore estero entra in contabilità, va agganciata al pagamento (banca, carta di credito o PayPal) e va sempre segnalata al commercialista: va integrata (fornitore UE) o autofatturata (extra UE) e trasmessa allo SDI entro il 15 del mese successivo alla ricezione. Proposta per il commercialista: TD17 servizi, TD18 beni da fornitore UE, beni extra UE = importazione con bolla doganale. È una proposta: decide il commercialista.
- Estera = nel testo del PDF c'è una partita IVA di un altro paese (non IT) e la fattura è intestata alla società. Un fornitore con partita IVA italiana o con rappresentante fiscale in Italia manda l'XML: non è estera. Rendiconti, estratti, ricevute di bonifico e conferme d'ordine non sono fatture.
- Lettore unico `leggi_fatture_estere` (migrazione 0050, ogni 5 minuti), sul testo già estratto: fornitore, partita IVA, numero, data, valuta, totale, IVA esposta, servizi o beni, data di ricezione (dal nome del file: data della mail o «RICEVUTO IL»), come risulta pagata. Un dato non letto resta vuoto, mai zero, e il motivo va nel nome del file. Le note di credito hanno il segno meno. Stessa partita IVA e stesso numero = copia, in «Copie da eliminare/Fatture estere doppie».
- Valute: un totale in dollari resta in dollari; non si converte e non si somma agli euro.
- Pagamento in banca: si aggancia solo con importo uguale o con al massimo 2 € di commissioni in più, data da 5 giorni prima a 45 dopo la fattura, nome del fornitore nella causale e un solo candidato. Pagata con PayPal o carta: si aggancia con il loro estratto. Commissioni trattenute dal fornitore sui versamenti (SumUp): nessun pagamento da cercare.
- Avvisi (tabella `avvisi`): uno per il commercialista per ogni fattura estera dal 2026, con la scadenza; uno per il titolare finché manca il pagamento, che si chiude da solo quando il pagamento si aggancia. Le fatture prima del 2026 sono storiche: si leggono e si archiviano in «Documenti/Fatture estere/<anno>», senza avvisi.
- Dalla posta entrano solo le fatture estere: il PDF si copia in «ImpresaSemplice/00 DA LEGGERE» con il nome «aaaa-mm-gg_mittente_nomefile.pdf» (data della mail), così il lettore sa quando è arrivata. La posta resta in sola lettura.
- Pagina: Acquisti e vendite › Fatture estere: lettura dei dati della fattura; si scrivono solo l'autofattura e la decisione «non dovuta».
- Autofattura (titolare, 08/12/2026). Ogni fattura estera dal 2026 aspetta la sua autofattura TD17/TD18/TD19, emessa su Aruba. Fonti ammesse: l'XML dello SdI (tabella `fatture`, vista `fatture_estere_autofatture_sdi_libere`) o la dichiarazione del titolare con numero, data del documento e giorno di invio allo SdI (`fatture_estere_autofatture`, funzione `fattura_estera_registra_autofattura`). Togliere un'autofattura non la cancella: la riga resta con motivo e autore. Le notifiche email di Aruba restano escluse dalla posta (regola del 21/11/2026) e non sono una fonte.
- Il giorno di invio allo SdI decide se l'autofattura è nei termini, non la data scritta nel documento. Scadenza: 15 del mese dopo la ricezione (`scadenza_integrazione`). Stati in `fatture_estere_autofattura_controllo`: da emettere, scaduta: da emettere, emessa nei termini, emessa in ritardo, non dovuta (decisione del titolare con motivo, per esempio spesa pagata con carta personale), da verificare: IVA esposta.
- Avvisi per il titolare: «autofattura da emettere» dal settimo giorno prima della scadenza; «ravvedimento proposto» per fornitore e liquidazione. Si chiudono da soli quando l'autofattura è registrata o dichiarata non dovuta. Il lavoro `fatture-estere-scadenze` li ricalcola ogni mattina.
- Ravvedimento proposto (`fatture_estere_ravvedimento_proposto`). Art. 6, comma 9-bis, primo periodo, D.Lgs. 471/1997 come modificato dal D.Lgs. 87/2024 (violazioni dal 01/09/2024): sanzione fissa da 500 a 10.000 euro, una per fornitore e per liquidazione (mese di ricezione). Il minimo di 250 euro vale solo per il regime sbagliato (commi 9-bis.1 e 9-bis.2) e non si usa qui. Riduzione dell'art. 13 D.Lgs. 472/1997 calcolata al giorno corrente: 1/9 entro 90 giorni dalla scadenza, 1/8 entro il 30 aprile dell'anno dopo, poi 1/7. Codice tributo 8911, anno della scadenza mancata, nessun interesse perché l'IVA si compensa nella stessa liquidazione. È una proposta: il debito nasce solo con l'F24 pagato e lo studio conferma prima del pagamento (regola dei controlli sul ravvedimento).
- Il lettore registra solo fatture con data dal 2026 (i registri anteriori sono stati tolti il 27/11/2026). Le fatture anteriori o senza data letta restano in archivio, in `fatture_estere_scartate` con il motivo.
- Anche le fatture storiche (prima del 2026) vanno sempre agganciate al pagamento (PayPal, carta o banca): sono storiche solo per gli avvisi.

## PayPal e SumUp (ImpresaSemplice, decisione del titolare 12/11/2026)

- PayPal entra da due fonti nella stessa tabella `paypal_movimenti`, con la stessa chiave (ID transazione): gli estratti ufficiali PDF (MSR, CSR, «PayPal_mm-aaaa», lettore `leggi_paypal`) e l'API PayPal (funzione `paypal-sync`, ogni ora). Un movimento visto da tutte e due le fonti è uno solo.
- Un estratto PDF entra tutto o niente: la somma dei movimenti in euro deve fare saldo finale meno saldo iniziale, al centesimo, e ogni «ID:» deve diventare una riga. Altrimenti il file prende il titolo «NON QUADRA». Due file dello stesso periodo: il secondo va in «Copie da eliminare/Estratti PayPal doppi».
- Ogni pagamento PayPal ha il suo finanziamento, la riga che segue con lo stesso giorno, valuta e importo opposto: carta («Versamento generico con carta»), conto («Bonifico bancario sul conto PayPal»), conversione di valuta. Il finanziamento dal conto si aggancia all'addebito «PAYPAL EUROPE» dell'estratto della banca: stesso importo, da 1 giorno prima a 7 dopo, un solo candidato.
- Catena di una fattura pagata con PayPal: fattura → pagamento PayPal (stesso importo e valuta, da 5 giorni prima a 30 dopo, nome del fornitore nella controparte o nell'email, un solo candidato) → banca o estratto della carta.
- API PayPal: storico di 3 anni al massimo, finestre di 30 giorni, si rilegge sempre l'ultima settimana. API SumUp (`sumup-sync`, ogni ora, dal 1° gennaio 2026): transazioni in `sumup_transazioni` (i totali del giorno nella vista `sumup_giorni`) e versamenti in `sumup_versamenti`.
- Credenziali: solo come segreti delle funzioni su Supabase (PAYPAL_CLIENT_ID, PAYPAL_CLIENT_SECRET, SUMUP_API_KEY, se serve SUMUP_MERCHANT_CODE), messe dal titolare. Mai nel codice, nei file o in chat. Senza segreti le funzioni rispondono «non configurata» e non fanno nulla.

## Compensazioni e F24 a saldo zero

- Totale debiti meno totale crediti uguale saldo finale. Solo il saldo si confronta con l'addebito.
- Restano visibili debiti, crediti usati e saldo. Il credito non si sottrae due volte alla riga a debito.
- Saldo zero significa compensazione totale. Non è un errore. Nessun addebito atteso.
- Il modello presente con compensazione non prova il pagamento.
- Una quietanza di compensazione non richiede un addebito pari al totale dei debiti.

## Codici tributo

- Esiste un solo registro canonico dei codici tributo. Non duplicare tabelle nei parser.
- Campi del registro: codice, descrizione, ente, sezione, natura, categoria contabile, sanzione/interesse/capitale, periodicità, anno richiesto, validità dal e al.
- La fonte è la tabella ufficiale versionata. L'IA può solo suggerire.
- Un codice sconosciuto blocca la contabilizzazione definitiva. Non si deduce per somiglianza.
- Il codice dice che cosa è stato pagato. La banca dice che il modello è stato addebitato.

## Cartelle esattoriali, rateizzazioni e rottamazioni

- La cartella è una posizione debitoria strutturata: ente, numero completo, data, contribuente, importo originario, sanzioni, interessi, spese, totale, tributi e codici contenuti, scadenze, stato, piano.
- Arrivo di una cartella: prima di trattarla come debito si controlla il tributo a cui si riferisce. Si cerca se era stato pagato (quietanza), pagato in ritardo, oppure pagato in ritardo con il ravvedimento (codice tributo con interessi e sanzioni). La cartella può infatti chiedere importi per il ritardo di un tributo già regolarizzato: in quel caso può essere nulla e va mostrata come da verificare. Se il tributo non risulta pagato, la cartella è da pagare.
- Cartella, avviso bonario e ogni rata del piano hanno una propria scadenza. Ogni rata ha il suo avviso e la sua scadenza, perché con la dilazione i pagamenti sono più di uno.
- Se manca il piano di rateizzazione o la lettera di accoglimento, le rate non si creano: si chiede al titolare il documento mancante, indicando per quale cartella.
- Struttura: cartella, poi piano, poi rate. Non trasformare il totale in un'unica uscita se c'è un piano.
- Ogni piano ha la sua anagrafica: posizione originaria, importo iniziale, numero rate, capitale, interessi, spese, data concessione, rate pagate e residue, debito residuo.
- Catena della rata: piano, rata, pagamento, banca. Non basta trovare un'uscita dello stesso importo. Si usano numero documento, identificativo rata, codice pagamento, RAV/pagoPA, causale.
- La cartella si collega solo per numero completo normalizzato. La scadenza dipende dalla notifica reale. Non inventare la data di notifica dal PDF.
- La cartella originale e l'analitica corrente di Agenzia Entrate-Riscossione sono due prove distinte. Residuo portale zero non prova il pagamento: stato `PORTAL_CLOSED_PENDING_EVIDENCE`, mai PAGATO.
- Rata condivisa tra più cartelle: il riparto si ricava sempre dal piano di rateizzazione originale. Le quote devono essere positive e sommare al centesimo la ricevuta. Se il piano non si trova, la rata resta da verificare. Nessuno sgravio o rimborso proposto su quella base.
- Più versamenti per una partita: si conservano tutti. Un versamento per più cartelle: si mostra l'importo dell'operazione separato dalla quota.
- La dilazione la decide sempre l'ente (INPS, Agenzia Entrate, Riscossione). Vale il suo documento. La dichiarazione del titolare resta come nota e non corregge l'importo. Un importo o un ente discordante conserva il valore originale e il confronto.
- I totali di un piano non si deducono dalle sole rate trovate o da una dichiarazione annuale. Le date di scadenza non sono date di pagamento.
- Piani AdeR: si verifica il codice fiscale stampato del contribuente. Identità mancante o diversa resta da verificare. Stesso protocollo con rate discordanti: si conservano tutte le varianti e la riconciliazione automatica si sospende.
- Istanza di dilazione INPS: prova solo la domanda ("istanza presentata, accoglimento da verificare"). Solo la lettera di accoglimento con piano crea le rate. Ogni rata è pagata solo con la propria quietanza.
- I limiti di rate e le regole normative stanno in tabelle versionate per data di validità, non nel codice.
- Rottamazione: è un piano di definizione agevolata. Si conserva il debito originario e si crea la relazione: posizioni originarie, definizione agevolata, piano, rate. Domanda, accoglimento e perfezionamento sono fatti diversi.
- Ogni rata della rottamazione ha numero, importo, scadenza, identificativo pagamento, stato, ricevuta, movimento bancario. Nessuna decadenza da una semplice differenza di importo.
- Pagamento originario dopo il ruolo: solo segnalazione del disallineamento. Nessuna richiesta di rimborso, nessun credito automatico.
- Sgravio, sospensione, ricorso, autotutela sono fatti distinti dal pagamento. Domanda e provvedimento non si confondono.
- La data di formazione del ruolo (non consegna né notifica) serve per i confronti col pagamento.
- Ogni posizione è una partita identificata: contribuente, ente, identità fiscale, tributo o causale, periodo. Se il percorso non è ricostruibile non si presume nessuna sequenza.

## Avvisi bonari e compliance

- L'avviso bonario è una posizione debitoria autonoma, collegata alla dichiarazione o al periodo di origine. Si memorizzano comunicazione, anno, imposte, importo, sanzioni, interessi, scadenza, modalità, F24 collegati.
- Se rateizzato: un solo debito principale con un solo piano di N rate. Il totale delle rate si confronta con capitale, sanzioni, interessi e accessori.
- Catena: avviso, rata, F24, codici tributo, banca.
- Si collegano per contribuente, codice atto e importi verificati. La compliance non prova il pagamento.
- Solo la quota imposta dell'avviso saldato concorre al mese IVA originario. Sanzioni e interessi restano separati. Il pagamento si chiama "avviso bonario", non ravvedimento.
- Rate incomplete, codici atto assenti, codici fiscali diversi o prospetti non quadrati restano da verificare.

### Avviso bonario sul 770 (titolare 06/11/2026)

- Le regole e le date degli avvisi bonari si leggono da una sola fonte versionata.
- Termine per pagare con la sanzione ridotta: 30 giorni per le comunicazioni elaborate fino al 31/12/2024, 60 giorni per quelle elaborate dal 01/01/2025, 90 giorni se la lettera va all'intermediario. Decorre dal ricevimento; i giorni dal 1 agosto al 4 settembre non si contano; un termine di sabato, domenica o festivo passa al primo giorno lavorativo. Senza data di ricevimento o di elaborazione la scadenza resta vuota, con il motivo. «Intermediario» ignoto non vale «no».
- Sanzione ridotta a un terzo secondo la data della violazione: 10% (un terzo del 30%) fino al 31/08/2024, 8,33% (un terzo del 25%) dal 01/09/2024. Si confronta con la sanzione stampata, al centesimo; una differenza si mostra, non si corregge.
- Rate trimestrali: fino a 20 per le comunicazioni elaborate dal 01/01/2025, qualsiasi importo; prima 8 fino a 5.000 euro e 20 oltre. Interessi di rateazione 9002, non estinguono il dovuto della lettera.
- F24: 9001 in unica soluzione con codice atto e anno; per il pagamento parziale i codici analitici indicati nella lettera, sempre con il codice atto. Vale l'F24 precompilato allegato.
- Lettura: il prospetto per rigo (ritenute non versate o versate in parte; versate in ritardo) si legge dal contenuto con un solo lettore, `dichiarazioni_quadri.esiti_controllo_770`, usato anche dalla cartella. Una riga entra solo se i suoi importi tornano al centesimo. Periodo e codice tributo delle righe non versate vengono dal rigo del 770 canonico (quadro, modulo, rigo); senza il rigo la riga resta «da verificare».
- Le righe lette entrano da sole nel controllo dell'avviso (`controlla_avviso`); l'inserimento a mano resta come correzione. Ogni riga ha un'azione:
  - **Paga**: nessuna quietanza con codice e periodo del rigo, oppure versamento tardivo senza ravvedimento sufficiente. Importo (ritenute + sanzione + interessi, oppure sanzione + interessi per il tardivo), scadenza, F24 e rate.
  - **Chiedi correzione**: versamento trovato con lo stesso importo al centesimo ma codice della stessa famiglia, periodo o anno sbagliati (correzione della delega con CIVIS), oppure pagato nei termini o ravveduto secondo la quietanza (annullamento con CIVIS). Si allegano le quietanze. Una stessa quietanza che si adatta a più righe resta da verificare. Una quietanza del periodo che il 770 dichiara versato non è la delega sbagliata di un altro periodo.
  - **770 integrativo**: la quietanza prova il versamento ma il rigo del 770 dichiara altro importo o altra data, oppure i cedolini del mese trattengono meno delle ritenute operate dichiarate (da confermare col commercialista).
  - **Da verificare**: dati mancanti, rigo del 770 non in archivio, addebito in banca senza quietanza.
- Prima delle azioni si calcola una volta il contesto dell'avviso (`contesto_avviso`), e tutte le righe lo usano:
  - **identità**: il gestionale è di una sola società (titolare, 07/11/2026): lettera, 770 e quietanze sono sempre suoi. I codici fiscali letti si mostrano solo come informazione; l'identità non ferma mai il controllo e non cambia azioni né totale. Lo scopo del controllo è uno: agganciare le quietanze ai codici tributo del 770 e dire se sono state versate, in tempo o in ritardo, ravvedute o no, o imputate a un anno o periodo sbagliato;
  - **pagamenti con il codice atto**: si usa lo stesso riscontro del fascicolo (`fascicolo_tributo.avvisi_bonari`). Avviso saldato: «già pagato con il codice atto», niente da pagare. Pagato in parte o a rate: vale il residuo dell'avviso, perché il 9001 si imputa in proporzione;
  - **allocazione delle quietanze**: si fa per codice e periodo sul dovuto di tutte le righe, e ogni quota si usa una volta sola. Se l'allocazione non è univoca, le righe restano «da verificare»;
  - **versamenti parziali**: il dovuto è quello originario (ritenute operate); la quota già riconosciuta nella lettera non si toglie due volte (`quote_ritenute`);
  - **scadenza del confronto per le tardive**: è quella stampata nella lettera, mai la stima della regola. Ogni versamento, anche se la stima lo dava ravveduto, si rivaluta da quella data con lo stesso motore dello scadenzario (sanzioni e interessi sufficienti o no). Finché non è rivalutato, la riga è «da verificare»;
  - **un solo percorso per ogni versamento** (revisione 9, 06/11/2026): non versate, tardive e deleghe da correggere passano tutte da `_valuta_pagamenti` (`scadenzario_tributi.calcola`) con la scadenza documentata (stampata per le tardive, 16 del mese dopo il rigo del 770 per le non versate) e il capitale noto della riga (ritenute operate del 770, poi la lettera). Il verdetto di `controlla_avviso` resta solo come confronto. Senza scadenza o capitale niente annullamento a zero: «da verificare». La delega si valuta come pagamento del debito corretto: puntuale o ravveduta → zero; in ritardo senza ravvedimento sufficiente → ricalcolo, importo ignoto;
  - **accessori comuni e quote parziali** (revisione 14, 06/11/2026): se nella delega sanzioni o interessi del periodo sono comuni a più tributi (1001 e 3802 con la stessa 8906), il motore riceve la scadenza documentata e il capitale noto di **ognuno** (`contesto_documentato`, da `scadenze_avviso`); se anche uno solo non li ha, «da verificare», mai una stima mescolata a una scadenza stampata. Le quote parziali dello stesso rigo si giudicano insieme: il capitale del rigo si applica una volta sola (`_capitali_delle_quote`, in proporzione agli importi solo se la somma supera il capitale) e sanzioni e interessi si confrontano sul totale (`_ricomponi_quote`). Dividere un versamento in più deleghe non cambia l'esito. Quote parziali con accessori comuni ad altri tributi: «da verificare»;
  - **l'allocazione non dipende dall'ordine delle quietanze** (revisione 10, 06/11/2026): `_scegli_quota` guarda solo il documento (importo al centesimo, data dichiarata), mai uno stato stimato. Due quietanze sono intercambiabili solo se, valutate sulla riga di destinazione con lo stesso percorso del verdetto (capitale noto e scadenza documentata), danno lo stesso esito: verdetto, accessori attesi, azione e importo da pagare. `_alloca_quietanze` rifà l'assegnazione per ogni ordine delle quietanze (fino a 6 per codice e periodo; oltre, «da verificare»). Se un ordine cambia l'esito di una riga, l'allocazione non è univoca: le righe del gruppo sono «da verificare», mostrano tutte le candidate e nessun verdetto, il totale resta ignoto, e le quietanze del gruppo contano come usate dal gruppo intero;
  - **si valuta la quota, non il documento** (revisione 11, 06/11/2026): `quota_della_quietanza` è l'unico punto che isola nella quietanza la riga tributo assegnata (codice, periodo, importo al centesimo) con le sanzioni e gli interessi del periodo. Le altre righe dello stesso codice e periodo non entrano. Se nella stessa quietanza ci sono più righe dello stesso codice e periodo e anche sanzioni o interessi, gli accessori non si attribuiscono a una sola quota: la riga è «da verificare» (niente ripartizione in proporzione, nessuna scelta). Lo stesso punto vale per le deleghe da correggere;
  - **un solo registro delle quote usate**: vale per le quietanze assegnate esattamente e per le «deleghe da correggere». Una quietanza assegnata a una riga non è la delega sbagliata di un'altra;
  - **riscossione** (revisione 11): lo stato si prende dal fascicolo con lo stesso punto della panoramica (`fascicolo_tributo.cartelle_seguito`). Avviso non pagato con il codice atto e cartella della stessa categoria e anno: **iscritto a ruolo**. Nessun «paga», nessun totale dell'avviso: ogni riga è «Iscritto a ruolo: vedi cartella», con la cartella apribile e il suo stato (saldata, non saldata, stato non letto). Avviso pagato in parte o a rate con una cartella: le righe da pagare restano «da verificare» e il totale è ignoto. Avviso saldato: vale il saldo;
  - **confronto con i cedolini**: solo per le ritenute che stanno nei cedolini, cioè lavoro dipendente e addizionali, con la natura presa dal catalogo AdE (`tax_code_registry.natura_ritenuta`). Per il 1040 nessun «770 integrativo» si deduce dai cedolini.
- Una riga del prospetto che non quadra, che ha importi illeggibili, un periodo con un mese impossibile (13-2019) o il cui formato non è riconosciuto dall'intestazione non sparisce e non si reinterpreta: è «da verificare». Una riga che il controllo non potrebbe leggere (stesse condizioni di `controlla_riga`: codice, periodo valido, importo) resta «da verificare» e non ferma il controllo delle altre righe.
- Codice atto non letto: nessuna azione «paga», tutte le righe da verificare e totale ignoto finché il codice atto non si recupera.
- Se resta una riga con importo ignoto, il totale da pagare è ignoto, non zero. Si mostra il subtotale certo con la copertura: «subtotale certo X, N righe da verificare».
- Un addebito in banca senza quietanza non è «pagato»: al massimo «probabile, manca la quietanza».
- Sanzioni e interessi non letti restano ignoti, mai zero. Un versato maggiore del richiesto è un'eccedenza visibile.
- Codici sanzione sulle ritenute (Ris. AdE 18/E 2023): dal 03/07/2023 8947 lavoro dipendente (anche 1712/1713), 8948 autonomo, 8949 capitale, 8950-8951 addizionale regionale, 8952-8953 addizionale comunale. 8906 vale solo per i versamenti fatti prima del 03/07/2023. Decide la data del versamento, non l'anno del tributo.
- La vista è in sola lettura: la pagina rilegge la lettera in memoria; nessuna scrittura in produzione. Una rilettura dei documenti già archiviati passa dalla rotta esistente con anteprima (`dry_run`) e conferma del titolare.

## Ravvedimento

- Il ravvedimento non è un semplice pagamento. Il sistema sa quale obbligazione originaria regolarizza.
- Catena: obbligazione originaria, ravvedimento, F24, righe tributo, pagamento.
- Imposta, sanzione e interessi restano classificati separatamente.
- INPS: una riga DM10 e una successiva RC01, con stessa matricola e stesso periodo, formano la catena DM10→RC01. Si conservano separati importo originario e aumento.
- L'aumento non si etichetta come sanzione o interessi. Non si attribuisce alla sanzione 8055.
- Si mostra il banner "importo tributo ravveduto".
- Se manca il codice RC01 ma i codici di modello e quietanza coincidono, il ravvedimento è riconoscibile solo se tutte le posizioni coincidono e le differenze sono solo importi uguali o aumentati.
- La matricola INPS deve coincidere. Si confrontano entrambi gli estremi del periodo. Il confronto comprende INAIL, codici comunali/regionali e crediti compensati. I periodi annuali non diventano mesi INPS.
- CXX = contributi Gestione Separata INPS, anche per il suo ravvedimento (stesso codice CXX). Per la rateazione Gestione Separata esiste la causale RUGS.
- Ravvedimento ST/SV sulle ritenute del sostituto: interessi cumulati al codice tributo, sanzioni separate. Un quietanzato superiore al versato dichiarato è VERSATO_CON_MAGGIORAZIONE, da verificare negli accessori.
- Diffide INPS per omesso versamento: classificate prima di cartelle, avvisi e F24. Ogni periodo DM10 è un'obbligazione separata. La diffida prova solo la pretesa storica, non il mancato pagamento. Senza ricerca completa: `PAGAMENTO_NON_RINVENUTO_DA_VERIFICARE`. Le diffide non si chiudono mai per decorso del tempo: se non rispettate, la differenza compare in una cartella esattoriale.
- Si usa la parola "ravvedimento" solo se compare nel documento.
- Archivio INPS (trascrizioni dei versamenti scaricate dal portale INPS): decisione del titolare 28/10/2026, sono fonte ufficiale del versamento. Una riga con data e importo versato vale come prova del versamento (`payment_evidence=true`, stato `VERSAMENTO_INPS_UFFICIALE`) quando mancano F24, quietanza ed estratto bancario. Se l'F24, la quietanza o la riga di banca esistono, prevalgono e la trascrizione si collega a loro come candidato; non si somma due volte. La trascrizione non prova l'addebito sul conto e non dice quale nota di rettifica o rateizzazione copre: l'importo e il periodo devono coincidere.

## Calendario fiscale e stati

- Il calendario è generato da quattro fonti: scadenze normative, storico aziendale, documenti reali, dati operativi (cedolini, fatture, IVA, corrispettivi).
- Stati: PREVISTA, CALCOLATA, DOCUMENTATA, PAGAMENTO PREDISPOSTO, PAGATA, RICONCILIATA.
- Il calendario usa la competenza stampata sulle righe, mai il mese dell'addebito.
- IMU: acconto 16 giugno, saldo 16 dicembre, con slittamenti. Per un pagamento tardivo vale la quietanza; il modello F24 può non esserci, e se c'è non prevale sulla quietanza.
- Le voci del piano configurato restano attese anche senza documenti, senza stimare importi.
- Tributi attesi mensili: esiste un elenco di tutti i tributi che arrivano ogni mese. Si precompila con i documenti acquisiti e fonti registrate, poi si attende la quietanza.
- Se la quietanza non arriva alla scadenza, il gestionale segnala che quel codice tributo non risulta pagato. Prima di segnalarlo verifica se il tributo è entrato in un avviso bonario, in una cartella esattoriale, in uno sgravio o in una compensazione. In quel caso mostra dove si trova, invece dell'omesso pagamento.
- La vista unica `/situazione-fiscale/tributi` ordina per codice e periodo. Il clic sul tributo pagato apre la quietanza. Con più quietanze si sceglie.
- Il filtro della fonte non cambia la copertura fiscale del periodo.
- Il calendario alimenta la tesoreria.

## Scadenze, "da verificare" e rosso

- Tributo scaduto senza quietanza e senza importo noto: "da verificare" (`FONTE_DEL_DOVUTO_NON_PRESENTE` / `TO_VERIFY`). Non è omesso pagamento.
- Rosso solo quando l'importo è noto (modello o fonte che quantifica il dovuto).
- Solo una fonte che quantifica il dovuto apre un debito. La quietanza lo chiude.
- Il 1001 è atteso nei dodici mesi. Dopo la scadenza, il mese senza quietanza si indica "quietanza non presente in archivio; pagamento da verificare".
- Un controllo non eseguito o fallito non risolve un'anomalia precedente.

## LIPE e IVA

- La LIPE del commercialista vince su tutto. Non viene mai modificata.
- La LIPE dice solo il periodo e l'importo da versare o a credito, non il codice. Il tributo atteso (`TRIBUTO_ATTESO_DA_LIPE`) nasce dalla LIPE con periodo, importo, protocollo e documento di origine. Il codice tributo si ricava dal periodo con il registro fiscale versionato (per esempio IVA di marzo = 6003) e si associa alla LIPE. Si riconcilia con la quietanza che porta quel codice e l'anno (6003, anno 2026). IVA mensile: codici 6001-6012. Mai un F24 inventato.
- Il nostro calcolo IVA (fatture più corrispettivi) serve a mostrare al titolare l'elenco delle fatture che sembrano mancanti nella LIPE, da chiedere alla commercialista. Non dichiarare che l'errore è suo.
- Il confronto non si limita al totale: operazioni attive e passive, IVA a debito, IVA detraibile, saldo, credito precedente, importo finale, campi VP leggibili.
- Durante l'anno gli scarti si mostrano con valori, differenza e componenti (`COINCIDE`, `COINCIDE_CON_SCOSTAMENTO`, `DA_VERIFICARE`). Non si correggono fatture o liquidazioni per farle tornare.
- Scostamento LIPE in corso d'anno: i calcoli sono automatici. Oltre 50 euro non è un blocco: resta una domanda da porre al commercialista, che il titolare guarda.
- A fine anno i nostri dati devono quadrare con zero di differenza sul totale. Ogni eccezione è spiegata per iscritto: fattura mancante, nota di credito, arrotondamento.
- Il confronto di fine anno si fa prima sulle LIPE dei trimestri, poi sulla dichiarazione IVA annuale.
- Una LIPE che non supera i controlli aritmetici del quadro VP si conserva con il motivo (`LIPE_DA_VERIFICARE`). Non genera attese.
- VP6 e VP14 richiedono segno esplicito e quadratura. Una lettura vuota non certifica zero.
- Per lo stesso contribuente e periodo prevale la LIPE con data di presentazione più recente documentata. L'originale precedente si conserva. Senza cronologia provata si segnalano le fonti discordanti, senza sommarle.
- Tutti i canali LIPE usano il registro `lipe_periodi`. Nei totali automatici si usano solo documenti selezionati da lì.
- L'IVA si versa ogni mese, la LIPE è trimestrale: non aspettarsene una al mese. Termini di invio del commercialista (date fisse, memorizzate in una tabella versionata per anno): 31 maggio, 30 settembre, 30 novembre, ultimo giorno di febbraio dell'anno dopo, con slittamento al primo giorno lavorativo. Fino al termine compreso: attesa. Dal giorno dopo il gestionale segnala «Ora puoi scaricare la LIPE», che serve ad adeguare il trimestre successivo. Per il quarto trimestre si controlla anche il quadro VP della dichiarazione annuale.
- Catena senza F24: LIPE, tributo atteso, quietanza con protocollo. Il collegamento richiede periodo, codice e importo coerenti, protocollo disponibile, nessuna ambiguità. Il modello F24 è facoltativo e la sua assenza non genera avvisi.
- Le comunicazioni del commercialista si agganciano al periodo IVA dichiarato nel testo, mai al mese di arrivo. Mese ambiguo: nessun collegamento automatico. Una compensazione comunicata non certifica una quietanza.
- Il totale VL30 (col. 3+4+5) si riscontra alla data di presentazione. Arrotondamenti e divergenze restano visibili.
- IVA non detraibile (a carico): il programma ha una regola propria di detraibilità, applicata alla nostra contabilità e confrontata con la scelta del commercialista. Segnala le differenze, non lo sostituisce. IVA a carico non significa automaticamente detraibile.
- Sconti merce `SC` (IVA a carico del cliente): dovuto = imponibile fiscale + IVA - valore righe SC. Si leggono le righe FatturaPA. Validare solo se la ricostruzione torna al centesimo. Un arrotondamento esplicito del riepilogo XML va sul conto di arrotondamenti. Controllo condiviso: `services/fattura_totali.py`.

## Regola del 15

- Una fattura del mese scorso, ricevuta e annotata entro il 15, va nel mese scorso in automatico, senza conferma.
- Vale solo nello stesso anno.
- Operazione dell'anno precedente: mai retroattribuzione automatica a dicembre.

## Corrispettivi e ricavi

- Fonte primaria: XML RT. Il CSV dell'Agenzia è provvisorio e non genera prima nota fino al documento definitivo.
- **Giornate di chiusura dichiarate dal titolare:** possono esserci ulteriori giornate di chiusura a Pasqua e Natale. Per agosto il ricordo generale è indicativamente 13–25, mentre la regola storica più puntuale registra per il 2026 la chiusura 15–22 agosto; le evidenze XML di vendita il 13, 14, 24 e 25 agosto sono compatibili con questo intervallo più preciso. Conservare le date specifiche per anno, senza estenderle automaticamente ad altri anni. Non presumere che ogni festività sia chiusa: confermare le date con dichiarazione puntuale, calendario o documenti. Per il 2026 il titolare conferma la chiusura dal 26/01 al 09/03; tuttavia l’XML serale del 09/03 (20:25 Italia, 411 documenti, €2.580,98) è un’eccezione da attribuire sull’originale prima di considerare chiusa l’intera giornata.
- **Corrispettivo assente e chiusura RT rinviata:** prima di segnalare un giorno mancante si controllano gli XML RT originali del giorno precedente e successivo, le date fiscali, i progressivi e gli importi. Una chiusura non eseguita la sera può far comparire il giorno dopo un totale che comprende anche le vendite del giorno precedente. Si attribuisce il venduto solo alle date dimostrate dai dati RT, senza duplicarlo o inventare ripartizioni; se la copertura dei giorni non è provabile, resta «da verificare» e non viene classificata come errore definitivo.

- La chiusura serale manuale confermata è distinta dal provvisorio fiscale. L'XML supera il provvisorio e non crea seconda entrata di cassa, uscita POS o ricavo.
- Più RT nello stesso giorno sono componenti distinte. Una copertura XML parziale non sostituisce la giornata.
- Cassa fisica = contanti. Il POS va in transito verso il gestore, non al saldo bancario.
- Il non riscosso si legge solo dalle voci esplicite. Mai totale meno contanti meno POS.
- Annulli dentro i pagamenti (RT 99MEY026532): se contanti + POS + non riscosso − annulli e resi con IVA (voci `TotaleAmmontareAnnulli`/`TotaleAmmontareResi`) fanno il venduto al centesimo, la giornata quadra; contanti = venduto − POS, i valori stampati restano come prova.
- Annulli maggiori dell'eccedenza dei pagamenti (titolare, 10/11/2026): se contanti + POS superano il venduto, ma di meno degli annulli e resi con IVA, la giornata entra col venduto e l'IVA del file, POS come stampato e contanti = venduto − POS; la parte di annulli che i pagamenti non spiegano resta «da verificare» (`differenza_da_verificare`). Il file fermo in ERRORI si rilegge una volta da solo (`REGOLE_CORRISPETTIVI`).
- Venduto maggiore dei pagamenti senza nessuna voce che lo spieghi (titolare, 05/11/2026): la giornata entra col venduto e l'IVA del file, contanti e POS come stampati; la differenza resta «da verificare» (`differenza_da_verificare`), non è credito né cassa, e la pagina Corrispettivi la colora perché il titolare la confronti con lo scontrino di chiusura cartaceo. Pagamenti maggiori del venduto senza annulli che lo spieghino: la giornata si scarta.
- Una vendita reale = un solo ricavo. La fattura emessa dopo scontrino si collega al corrispettivo: nessun nuovo ricavo, IVA o credito cliente.
- Fatture XML con riferimento a uno scontrino: il gestionale non emette fatture, legge quelle che arrivano. Se nell'XML (note, causale o descrizione) c'è la dicitura «fattura emessa con scontrino fiscale numero N», la fattura è già nei corrispettivi e l'IVA non si conta su di essa. Se la dicitura o il numero mancano, la fattura non è nei corrispettivi: si segnala al titolare perché lo comunichi al commercialista, che la tratta con una contabilità diversa; la proposta «non nei corrispettivi» vale nei calcoli (IVA a debito e ricavo) ma resta da confermare dal titolare, in modo tracciato (regola del 06/11/2026 qui sotto). Nei casi ambigui il sistema mostra il caso e chiede al titolare, senza decidere. A fine mese si prepara un elenco delle fatture senza scontrino da inviare al commercialista.
- Il titolare conferma se una fattura emessa è già nei corrispettivi. Una fattura compresa nel corrispettivo non si somma. Le proposte da XML restano da confermare e la liquidazione segnala l'incertezza. L'IVA in scissione dei pagamenti non è IVA a debito della società.

## Ritenute 1040

- Il periodo del 1040 segue il mese di pagamento al professionista, non il mese della fattura.
- Finché la fattura non è pagata: periodo vuoto, scadenza vuota, nessun F24 agganciato.
- L'attesa nasce solo dalla parcella pagata, non dalla frequenza osservata. Le vecchie attese automatiche senza documento si storicizzano, non si cancellano.
- La ritenuta si versa quando la parcella è pagata (addebito in banca), non quando arriva: entro il 16 del mese dopo il pagamento, periodo = mese del pagamento (titolare 06/11/2026). Controllo: fattura → ritenuta → pagamento del netto (totale − ritenuta, `invoice_payable_cents`) → quietanza col 1040 di quel periodo → versata. Il ricalcolo (`ricalcola_ritenuta_fattura`) lo chiamano i writer del pagamento (banca, cassa, dichiarazione del titolare, evento `fattura.pagata`) e il giro del mattino dopo `fatture_banca`.
- Un 1040 cumulativo che copre almeno le ritenute del periodo vale come versato con la nota `fatture_non_tornano`; una riga minore non versa; più quietanze dello stesso periodo senza riga uguale restano da verificare.
- Senza pagamento trovato, le quietanze 1040 compatibili (importo uguale o cumulativo con posto, periodo nella finestra della fattura, cedente se c'è) sono candidati «da confermare dal titolare»: periodo e data escono dalla sua conferma, che è una dichiarazione e non paga la fattura. Mai dedotto da solo.
- Il ricalcolo delle ritenute scrive solo dopo l'OK del titolare: pagina Ritenute, «Vedi anteprima del ricalcolo» (sola lettura) e «Applica il ricalcolo» con l'impronta dell'anteprima vista (dati cambiati = rivedere). La prima applicazione resta in `sistema_stato` (`ritenute_ricalcolo_confermato`, autore e data); prima, giro del mattino, quietanze e pagamenti nuovi calcolano senza scrivere. La copertura del 1040 si calcola su tutte le ritenute del periodo di pagamento, anche di anni diversi (`calcola_tutte_le_ritenute`). La quietanza confermata dal titolare vincola il calcolo.
- L'avviso `RITENUTA_DA_VERSARE` nasce dopo il primo calcolo, con il testo vero (periodo e scadenza, «versata il … quietanza …», «pagamento non trovato: indica quando l'hai pagata»), si aggiorna e si chiude quando è versata. Telegram solo per parcelle pagate (o arrivate) negli ultimi 45 giorni.

## Fascicolo cartella e 770

- Il 770 citato nell'atto è la fonte dichiarativa del dovuto, non una quietanza.
- Per contribuente, sezione, codice e periodo si sommano tutte le quietanze di identità certa, anche su date diverse. Non si sceglie un sottoinsieme per far tornare il totale.
- Codici diversi non si sommano al capitale. Una differenza non diventa interesse per supposizione. Anno di trattenuta e anno dei redditi non sono intercambiabili.
- CIVIS chiusa, richiesta accolta, sgravio e pagamento sono fatti distinti. Lo sgravio parziale conserva importo originario e residuo documentato.
- Lo ZIP del fascicolo è in sola lettura, con indice e impronte. Scaricarlo non certifica un fascicolo completo.
- Un PDF con più atti o quietanze mantiene versione, pagine e riferimenti di ciascuno.
- Cronologia: ogni voce ha data effettiva e suo significato. La data di acquisizione non sostituisce una data fiscale. Voci senza data in gruppo separato.

## Soci: dividendi e ritenuta 1035

Richiesta del titolare (06/11/2026): scheda dividendi per socio con il link all'F24 pagato, dedotto dal codice tributo; prima di dividere l'utile si registra il verbale all'Agenzia delle Entrate; un documento che non si trova tra gli originali e le fonti collegate si chiede al titolare.

- Dividendi e finanziamenti leggono l'anagrafica dei soci e le delibere documentate.
- Il fatto è la delibera di distribuzione (`dividendi_soci_delibere`): data, esercizio dell'utile, importo, lordo per socio, data di pagamento. La scrive il titolare dal verbale; la ripartizione torna al centesimo con il totale. Una delibera sbagliata si revoca con il motivo, non si cancella. Pagamenti, F24 e documenti non si copiano: si leggono dalla banca, dalle ricevute dei bonifici, dal registro F24 per codice (`tributi_per_codice`) e dall’archivio degli originali.
- Procedura (fonti di prassi, da confermare col consulente): 1) delibera dell'assemblea nel libro delle decisioni dei soci; 2) registrazione del verbale all'Agenzia delle Entrate con imposta di registro in misura fissa (art. 11 Tariffa parte I DPR 131/1986), modello 69 e F24, entro `DIVIDENDI_GIORNI_REGISTRAZIONE` giorni (20; alcune fonti dicono 30); 3) bonifico del netto al socio con causale dividendi o utili; 4) ritenuta a titolo d'imposta del 26% per i soci persone fisiche (art. 27 DPR 600/1973; dal 2018 anche per le qualificate, L. 205/2017), versata con F24 codice 1035 entro il 16 del mese dopo il trimestre del pagamento (`DIVIDENDI_SCADENZA_RITENUTA`, `trimestre` o `mese`); 5) certificazione CUPE al socio entro il 16 marzo dell'anno dopo il pagamento; 770 (quadri SI/SK) informativo.
- Titolare (06/11/2026): «fino al 2021 mai diviso utile né dividendi». La prima distribuzione è la delibera di dicembre 2022 (registrata il 20/12/2022, utili 2017 e precedenti); per gli anni prima del 2022 non si chiedono verbali (`PRIMO_ANNO_DISTRIBUZIONI`).
- Utili prodotti fino al 2017 e deliberati entro il 31/12/2022: regime transitorio, la ritenuta resta «da verificare» e non si calcola. La scheda mostra solo ipotesi «da confermare con il commercialista»: per ogni bonifico il lordo e la ritenuta se fosse il netto al 26% (4.579,71 € netti = 6.188,80 € lordi, 1.609,09 € di ritenuta) e quali pagamenti hanno una ritenuta ipotetica uguale all'F24 1035 versato (quello del 12/01/2023, 1.609,09 €, copre un solo pagamento; i 20.113,60 € a Pane non risultano ritenuti). Quale socio ha subito la ritenuta e quale partecipazione era qualificata lo decide il commercialista. Senza esercizio dell'utile la ritenuta resta vuota.
- L'F24 1035 si abbina per anno e periodo del pagamento solo se le quietanze del periodo sono uguali al centesimo alla somma delle ritenute di tutti i soci; altrimenti è una proposta da verificare. Un pagamento in più periodi non si ripartisce da solo: la ritenuta per periodo la indica il consulente. Il registro F24 non letto è un errore, non un F24 mancante.
- Un bonifico non va mai «all'ultima delibera»: vale il collegamento confermato dal titolare, poi l'esercizio scritto nella causale («dividendi anno 2017»), poi la sola delibera possibile, poi il netto atteso uguale al centesimo per una sola delibera; altrimenti resta un candidato da verificare in ogni delibera possibile. Una delibera nuova non sposta un bonifico già attribuito. Ricevuta e addebito dello stesso bonifico sono un pagamento solo: prima per riferimento della banca (RIF. interno, CRO/TRN), poi entro `GIORNI_SCARTO_RICEVUTA_BANCA` (5) giorni, solo se l'appaiamento è unico. Due ricevute uguali (socio, giorno, importo, IBAN) senza un secondo addebito in banca sono un «possibile doppione da verificare»: si contano una volta sola. Se altri soci della stessa delibera risultano pagati, per i soci senza bonifico si chiede la ricevuta anche senza data di pagamento prevista. Un bonifico confermato quando c'era solo la ricevuta resta collegato quando arriva l'addebito (identità della ricevuta). La CUPE si attende per anno di pagamento: una delibera pagata su due anni ne chiede due. Le rotte `/api/finanziamenti-soci/dividendi*` sono solo dell'amministratore (dipendenza sull'endpoint e `PREFISSI_SOLO_ADMIN`).
- La chiusura per regola storica (`chiudi_storico`) non è una quietanza e non abbina il 1035. Una riga 1035 senza mese è una proposta da verificare: non si conta e non si propone per un secondo periodo.
- Un documento collegato che non è più in archivio (eliminato o nel cestino) non prova niente: l'attesa torna aperta e la richiesta riparte. La delibera ha un id deterministico dall'`operation_id` (upsert): due invii contemporanei sono una delibera sola.
- Gli avvisi `DIV_*` li vedono anche i non amministratori: testo generico, nessun nome di socio né importo, solo identificativi tecnici; i dettagli stanno nella scheda. Un avviso si chiude solo quando l'attesa è soddisfatta (o la delibera revocata), mai perché è comparso un candidato da verificare.
- La registrazione del verbale sta fra le quietanze dell'Agenzia delle Entrate (titolare, 06/11/2026). Codici `DIVIDENDI_CODICI_REGISTRO` = 1550 (imposta di registro, 200 €) e 1552 (bollo, 32 €), verificati sulle quietanze reali del 14/12/2022 e del 24/07/2023. La quietanza 1550 vale per la delibera se è pagata fra la data della delibera e il termine di registrazione, e non dopo la data di registrazione letta in causale. Una sola quietanza 1550 nel periodo, insieme agli estremi della registrazione nella causale (n. 31 6391 del 20/12/2022; atto 300979-3), soddisfa l'attesa «registrazione», con il link alla quietanza; senza estremi, o con più quietanze, resta da verificare. Le copie della stessa quietanza (stesso codice, giorno e importo, es. la stampa dal Cassetto fiscale) contano una volta. Senza delibera inserita, la quietanza 1550 si abbina alla registrazione letta in causale (pagata prima della data di registrazione, nel termine) solo come «da confermare». Registro F24 non letto: l'attesa della registrazione è ERRORE, nessuna richiesta.
- Regola di fondo: lo stato aggregato di un periodo o di un fascicolo non è mai migliore dello stato peggiore dei pezzi che lo compongono (un periodo con un pagamento parziale resta da verificare anche se il totale torna; un'attesa in ERRORE rende il fascicolo «errore»). Una fonte che non si può leggere (anche il controllo dei documenti collegati) dà ERRORE, mai SODDISFATTO. Un avviso resta aperto finché esiste il suo obbligo sorgente: ogni periodo conserva le delibere da cui viene e il suo avviso F24 si chiude se sono tutte revocate. Le quietanze F24 candidate (`quietanze_f24`) si confermano dalla scheda come le altre prove. L'incertezza delle prove di pagamento passa al periodo del 1035: con bonifici provati solo da ricevuta, da un movimento provvisorio o con possibili doppioni il periodo resta da verificare anche se il totale torna, e i suoi avvisi non si chiudono. Fa fede l'estratto conto ufficiale con il criterio di `bank_evidence` (`e_evidenza_ufficiale`, lo stesso di `filtro_solo_evidenza_ufficiale`): un movimento da export CSV/XLSX è provvisorio. La provenienza di un periodo è un calcolo unico (`provenienza_periodi`), usato da ogni ramo di avviso: contiene tutte le delibere del periodo, anche quelle pagate in parte e quelle possibili dei bonifici da attribuire, e prende l'incertezza da tutti i bonifici del socio nella finestra, anche quelli ambigui o senza delibera. Anche la ritenuta non determinabile di un pagamento rende incerto il periodo, e la sua delibera entra nella provenienza. Un avviso già aperto aggiorna testo e provenienza con `aggiorna_dettaglio_alert`. Gli addebiti verso il socio senza causale restano candidati fino all'abbinamento con una ricevuta di dividendi (stesso socio, stesso importo, entro 5 giorni); solo dopo si scartano quelli che non sono dividendi. Il collegamento confermato bonifico → delibera è UN documento per bonifico (`dividendi_soci_collegamenti_pagamenti`, chiave stabile ricevuta o movimento, campo `delibera_id`) scritto con un solo upsert atomico: l'ultima scelta vince e il bonifico non può stare su due delibere; `pagamenti_collegati` sulla delibera è la forma precedente, letta come storico (vista ricavata, nessuna migrazione). Lo stato di ogni attesa passa da una funzione sola (`stato_attesa`): prima la fonte (registro F24 non letto = ERRORE, anche per pagamenti parziali, su più periodi o con ritenuta sconosciuta), poi l'incertezza. La quietanza 1550 chiude la registrazione solo se copre l'imposta fissa (`IMPOSTA_REGISTRO_FISSA_CENTS`, 200 €); con un importo minore resta candidata da verificare, con la differenza. L'identità di un bonifico comprende le copie confermate: un collegamento fatto su una copia passa all'originale con lo stesso upsert (`salva_collegamento`), e il vecchio resta come storico, superato. Pagamenti già attribuiti e bonifici candidati da attribuire stanno insieme nell'attesa, che resta da verificare. Un solo motore di abbinamento per tutto il fascicolo (`abbina_prove`), usato da bonifici (addebito ↔ ricevuta), registrazione 1550, ritenute 1035 e documenti collegati: ogni prova soddisfa una sola attesa in tutto il fascicolo; una prova compatibile con più attese, o un'attesa con più prove (salvo le somme come il 1035 del periodo), restano tutte da confermare; un conflitto esplicito di riferimento (`conflitto_riferimenti`: RIF interno/MB, CRO/TRN, numero di registrazione diversi) esclude la coppia in ogni ramo, fallback compresi. La stessa quietanza 1550 non registra due atti. Nessun dato passa da una prova all'altra (causale, delibera, stato) se non dopo un abbinamento riuscito del motore, senza conflitti e non ambiguo: la causale della ricevuta non si prende in anticipo (i dividendi non usano più `causale_ricevuta_per_socio`); in un abbinamento ambiguo si annota solo il riferimento (`ricevute_possibili`, `addebiti_possibili`) e la prova resta da confermare. L'esito «da confermare» del motore vale per tutte le attese coinvolte, anche quelle collegate a mano: copie della stessa quietanza (stesso giorno e importo, o `copia_di`/`duplicato_di`) sono una prova sola, e due registrazioni collegate a copie della stessa quietanza restano da confermare. Un'attribuzione automatica già stabilita è stabile: prima di inserire una delibera e a ogni giro delle richieste si salvano le attribuzioni automatiche dei bonifici senza collegamento (`fissa_attribuzioni_automatiche`, documento del bonifico con `origine="automatica"`, motivo e impronta dei dati della delibera); una delibera nuova non le sposta da sola. Se il motore oggi preferirebbe un'altra delibera, o la delibera è cambiata (impronta diversa), il bonifico resta dov'era con `proposta_diversa` ed è «da confermare», senza cambiare pagamento né ritenuta; se la delibera è revocata la nuova attribuzione è solo una proposta da confermare; il collegamento manuale del titolare prevale sempre. Una sola regola di precedenza dei collegamenti, `collegamento_valido`, letta da tutti i rami (attribuzione, `fissa_attribuzioni_automatiche`, unione delle copie, trasferimenti, revoche, periodi): manuale su delibera attiva > automatica stabile > nessuno; prima l'origine (manuale > automatica), la data solo a parità; due conferme pari su delibere diverse sono da confermare; una conferma (o un'automatica) su una delibera revocata non è assenza di conferma: la nuova attribuzione resta da confermare finché il titolare sceglie. Una sola propagazione dell'incertezza (`motivi_incertezza_pagamenti`): qualunque pagamento incerto del periodo (anche su quota nulla o con ritenuta zero o sconosciuta) raggiunge il periodo, e lo stato del periodo viene da una funzione sola (`stato_periodo`). La proposta diversa è un candidato selezionabile su entrambe le delibere (conferma della proposta o riconferma dell'attuale), tenendo intanto il collegamento attuale. `salva_collegamento` richiede l'origine esplicita: l'automatica si scrive solo all'inserimento (mai sopra una conferma arrivata nel frattempo), la manuale sovrascrive; il trasferimento sulle copie porta origine, impronta, modo e motivo e non promuove mai un'automatica a conferma. Le prove confermate dal titolare sono vincoli fissati del motore (`fissati`): riservate alla loro attesa prima dell'abbinamento automatico, mai disponibili per le altre. Addebiti e ricevute conservano tutti i riferimenti bancari (MB, CRO/TRN, dai campi e dal testo) con l'estrattore unico `riferimenti_bancari`, che usa `bonifici_da_estratto.RE_RIF_BANCA` per il codice MB. Le quote nulle non ricevono bonifici in automatico; un bonifico portato dal titolare su una quota nulla è da verificare e il fascicolo non è completo. L'attesa restituisce tutti i candidati; la scheda li pagina. La conferma di una CUPE scrive solo la chiave socio/anno (`documenti.cupe.<socio>.<anno>`), senza riscrivere la mappa.
- Pagamento parziale: l'attesa del 1035 resta «da verificare» nel periodo del bonifico, senza ripartire la ritenuta. Spostando il collegamento di un bonifico si tolgono tutti i suoi alias (ricevuta, movimento) dalle altre delibere.
- Un file trovato per nome (verbale di assemblea, modello 69, ricevuta di registrazione, CUPE, 770) è un candidato: diventa prova solo quando il titolare lo collega. Un verbale di contravvenzione non è un verbale di assemblea. Il fascicolo è completo solo con tutte le attese obbligatorie chiuse.
- Gli estremi della registrazione scritti nella causale del bonifico («registraz agenz entrate num 31 6391 del 20-12-2022», «atto registrato num 300979-3 ADE») sono un candidato della registrazione, non la ricevuta: la richiesta al titolare riporta quegli estremi. Con la ritenuta da verificare (utili ante 2017) gli F24 1035 del periodo del pagamento si mostrano come candidati della delibera, non come F24 senza delibera.
- Richieste al titolare con il motore unico degli avvisi (codici `DIV_*`, comando «Chiedi i documenti mancanti»): verbale e registrazione subito, bonifico dopo la data di pagamento prevista, F24 1035 dopo la scadenza, CUPE dopo il 16 marzo; F24 1035 o bonifici di utili senza delibera chiedono il verbale dell'anno. Un secondo giro non duplica gli avvisi; quelli soddisfatti si chiudono, mai con una fonte non letta.
- Non esiste un motore di scritture per i dividendi (debito verso soci, riserve): la scheda non scrive in contabilità.

- F24 e verbali dal 2015; dal Cassetto fiscale servono le quietanze dal 2015, un documento per mese/anno/codice tributo; 770 dal 2015; F24 con chiave unica = protocollo telematico. **Da verificare**: i 770 già letti partono dal 2014.
