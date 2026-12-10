# Lavori aperti

Aggiornato il 10/12/2026. Ogni voce è stata riscontrata sul database quel giorno. Le lavorazioni concluse non stanno qui: il loro dettaglio è nella [versione precedente di questo file](https://github.com/ceraldicontabilita/ImpresaSemplice/blob/a36791835a7bf613d069d2dbc1db94621157cf33/docs/HANDOFF.md) e nelle pull request.

Prima di chiedere qualcosa al titolare si verifica la voce sul database: una riga di questo file può essere superata da un lavoro fatto dopo. Quando una voce si chiude, si toglie da qui.

## Decisioni del titolare che restano valide

- **Preventivi esclusi**: non riprendere l'analisi delle 96 pratiche e degli 80 fornitori collegati.
- **Sei assegni 2026** (0208770633, 0208770634, 0208770635, 0208770636, 0208770504, 0208770647, 7.342,33 € in tutto): restano in evidenza come «registrato, da collegare». Li registra il titolare.
- **Rate di riscossione**: 180 da associare. 59 (24.585,06 €, scadenza prima del 02/10/2017) sono dichiarate pagate dal titolare il 06/12/2026 senza documento; 121 (45.362,47 €) non hanno né dichiarazione né addebito. Non inventare pagamenti: dichiarazione, scadenza e prova restano distinte.
- **Perimetri chiusi, da non rieseguire**: i 18 recuperi dei provvisori, le 3 registrazioni ridondanti eliminate, lo ZIP locale dei cedolini 2018-2026 (1.827 file tutti già in archivio), i 121 file esterni a quello ZIP, i nove XML recuperati il 05/12. Di `Nuova cartella.zip` il titolare non conosce l'origine: non chiederla di nuovo.
- **Archivio**: Supabase Storage è il deposito; Drive serve solo a recuperare originali pregressi. I duplicati si scartano dopo il riscontro (autorizzazione già data).
- **Nessuna comunicazione e nessun pagamento** vengono inviati dal gestionale senza ordine del titolare.

## Da decidere con il commercialista

- **IMU acconto 2026 versata due volte**: due F24 del 16/06/2026 (protocolli 26060212304532735 e 26061631545528157), entrambi nel Cassetto e addebitati in BPM (−1.969,10 € il 16/06, −2.179,10 € il 17/06), contengono la stessa IMU 3918 F839 2026 da 3.574,00 € e lo stesso credito 6099/2025 da 1.604,90 €. Decidere: compensazione con il saldo IMU del 16/12/2026 o rimborso dal Comune di Napoli; regolarizzazione del credito 6099 usato due volte.
- **26 abbinamenti dei tributi ancora da confermare**: 25 F24 (codice diverso, abbinamento debole, non trovato, dovuto provvisorio, solo dichiarato, non dovuto da dichiarazione) e 1 cartella (IRAP 2022 iscritta a ruolo, pagata in archivio con importo diverso). I 73 con prova ufficiale sono stati confermati il 10/12/2026.
- **Tributi senza prova di pagamento**: IMU 3918/2020 (3.574,00 €), ritenute 1040 08/2026 (310,00 €), diritto camerale 2026 (191,50 €), cartella del Comune di San Giorgio a Cremano (119,51 €), residuo della cartella 770/2022 07120260047221830 (6.480,09 € dopo lo sgravio 2026S0346384); quietanza IVA 06/2024 (1.463,15 €) dichiarata versata ma assente dal Cassetto.
- **LIPE**: 19 periodi con versioni discordanti. Prima di confrontare gli importi verificare le rettificative sostitutive e la ricevuta accettata.
- **SumUp 1000466343** del 31/07/2026 (13,30 €): il fornitore ha applicato l'IVA, quindi l'autofattura non si emette finché il commercialista non decide.

## Documenti da caricare

- **Estratto Nexi di ottobre 2026**: i movimenti della carta Nexi arrivano fino al 07/10.
- **Estratto ufficiale BPM del quarto trimestre 2026**: sostituirà le due liste movimenti del 12/11 e del 20/11, che oggi sono l'unica fonte dei movimenti dal 01/10 al 18/11. Le liste si tolgono solo dopo.
- **Buste paga di novembre 2026** di Ceraldi Vincenzo, Ceraldi Valerio e Russo Carmine.
- **Due originali non verificati in Storage**: quadro ST del 770/2018 e `RISCONTRO_GIALLO_31-03-2026` (Drive risponde 404). La ricerca in posta, Drive e PC non li ha trovati.

## Dati da sistemare

- **Acconti paghe senza movimento collegato**: 32 righe dal 13/04/2023 al 05/06/2025, 26.022,70 €. Non sono domande per il titolare: 20 (foglio Excel «Prima Nota Salari» e vecchio partitario 2024) le ha già dichiarate bonifici fatti; 12 fanno parte di distinte cumulative della banca (07/02/2024, 28/04/2025 da 3.439,00 e 4.961,94 €, 05/06/2025 da 2.469,00 €). Oggi un movimento si collega a una sola riga del partitario (indice unico su `movimento_id`): le altre righe della stessa distinta restano senza collegamento anche se il bonifico c'è. Da sistemare: collegamento di più righe a una distinta cumulativa. I 31 pagamenti dal conto SumUp di settembre-novembre 2026 hanno il movimento SumUp.
- **Bonifici 2023 che pagano stipendi di dicembre 2022**: per decisione del titolare restano nel perimetro come bonifici (5.199,00 €), mentre i 24 cedolini di dicembre 2022 degli altri dipendenti sono fuori. Nel partitario del 2023 quei dipendenti risultano pagati in più di quella somma.
- **Noleggi e Cassetto**: 11 canoni Leasys HB411GV 2026 e 1 fattura Naturissime sono nel Cassetto ma l'XML non è nel gestionale: avviso in «Da caricare». Il file `Leasys_2026-02-09_canone-mar_239916.xml` è in archivio ma fu scartato come doppione l'11/11: va riletto.
- **Lotti, fornitori Anatrella, Euromercato e Coni Galasso**: il lotto di associazioni degli articoli del 09/12 si è interrotto per timeout. Va ricontrollato su quali righe si è fermato.
- **Dizionario**: 207 proposte aperte.
- **Menu e ricette** (conteggi dell'08/12/2026): 248 schede del catalogo da confermare, 165 voci con verifica allergeni aperta, 167 valori nutrizionali da completare (per Aspritz servono composizione e dosi dell'infuso, referenza dello spumante e millilitri per calice). Una modifica a ricetta, ingredienti o composizione pubblica deve chiedere una nuova conferma.
- **Contabilità**: per passare da Bilanci al libro giornale servono le scritture Dare/Avere con i riferimenti ai conti.

## Collaudi da fare sul posto

- **Cassa pasticceria**: sul tablet Android, versione 4.4, verificare che i tasti stiano in una schermata senza scorrere, in orizzontale e in verticale. La stampa sulla Epson TM-T20III (192.168.1.66) è già riuscita con la 4.1.
- **Archivio lotti**: prova di stampa quando la Epson risponde (l'ultima connessione HTTPS è stata rifiutata).
- **Menu › Ordini**: una consegna reale e la rettifica a giornata chiusa.
- **B&B**: scarichi per quantità effettive su QR e asporto, con offerte attive e prodotti collegati alla scorta.
- **Magazzino**: giacenza reale per lotto inserita in sequenza (storico e saldo dopo l'aggiornamento); «Preleva dal magazzino» con lettura del barcode da telefono; verifica fisica dei saldi prima di riammettere i prodotti esclusi.
- **HR**: presenze, missioni e assenze al primo prospetto reale del consulente; in Tirocini apertura degli originali, firme e creazione di un secondo fascicolo.
- **Originali**: pulsanti Apri e Scarica dalle pagine operative diverse dall'Archivio originali.

## Promemoria e richieste al titolare

Lo stato dei quesiti si legge nel gestionale, nella tabella `promemoria_titolare`. Le scadenze si riscontrano nello scadenzario e nei fascicoli, con originali e prove di pagamento collegate.

1. Cerca prima la risposta negli originali, nei messaggi acquisiti e nelle pratiche collegate.
2. Mantieni una sola richiesta per lo stesso soggetto, periodo e decisione. Registra il riferimento al documento necessario e l'esito dopo il riscontro.
3. Per paghe e rapporti, verifica posizione della persona, eventi del rapporto e cedolini prima di segnalare un'assenza. Per pagamenti e fisco, apri la quietanza o il movimento collegato.
