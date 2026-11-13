# Ordini: cosa fa l'applicazione di Valerio e cosa va costruito qui

Fonte: `ceraldi_ordini.html` v8.17.2 e `ceraldi_richieste.html` (valerioceraldi-hub.github.io/Ceraldi), lette il 13/11/2026. Scelta del titolare: l'Ordini nasce DENTRO ImpresaSemplice, sullo stesso database (non si fa puntare l'applicazione vecchia al nostro database). Dati propri dell'applicazione (catalogo, prezzi concordati, storico ordini, richieste) arrivano dal suo «Backup completo» (Esporta › Backup completo).

Legenda: [x] fatto in ImpresaSemplice · [ ] da costruire · (B) serve il Backup completo.

## Ordina (catalogo, scheda prodotto, carrello, invio)
- [x] Catalogo per fornitore dalle fatture, con ultimo prezzo e data (avviso se il prezzo ha più di 6 mesi) → Lotti › Ordini
- [x] Carrello per fornitore, quantità modificabili, «Togli» (si segna rimossa, non si cancella)
- [x] Invio ordine: WhatsApp, email, telefono, con i contatti della scheda fornitore (email ordini, agente, telefono); registrazione dell'ordine
- [x] Nota per l'ordine al fornitore
- [ ] Catalogo proprio (prodotti con confezione, categoria, settore Bar/Pasticceria/Rosticceria, IVA, codice a barre, scorta minima) (B)
- [ ] Prezzi concordati per fornitore (listino) e prezzo migliore, con storico dei prezzi (B)
- [ ] Preferiti, «Sotto scorta», «Nel carrello» come filtri; settori; categorie
- [ ] Nota per singola riga; «Salvati per dopo»; sostituire un prodotto del carrello con un altro; collegare una riga libera a un prodotto
- [ ] Modelli d'ordine (liste ricorrenti) e promemoria
- [ ] PDF dell'ordine
- [ ] Carrello condiviso tra più dispositivi in tempo reale (oggi è nel database: si vede ricaricando)

## Ordini (storico, arrivo merce, fattura)
- [x] Storico degli ordini inviati, annullamento con motivo
- [ ] «Un ordine si chiude quando c'è la sua fattura»: abbinare la fattura all'ordine (riferimento, prodotti, data) 
- [ ] Confronto ordine ↔ fattura: quantità e prezzi diversi, contestazioni ai fornitori
- [ ] Storia di un prodotto: richiesta → ordine → fattura
- [ ] «Forse da riordinare» dallo storico degli ordini (mai «sta finendo»)

## Da decidere (tutto ciò che aspetta una decisione)
- [x] Lavagna delle richieste (testo, quantità, reparto, chi), stati nuova / in carrello / evasa / scartata
- [ ] Pagina per i dipendenti (tablet): «Richiedi», «Le mie richieste», scanner codice a barre; accesso con PIN, non con l'accesso del titolare
- [ ] Riconoscimento dei nomi scritti dai dipendenti (parole, errori, formati, storia) e collegamento al prodotto
- [ ] Prezzi diversi in fattura rispetto al catalogo (vince la fattura più recente)
- [ ] Righe di fattura non presenti nel catalogo; collegamenti vecchi da ricontrollare; stesso codice articolo su prodotti diversi
- [ ] Fornitori delle fatture da abbinare; schede fornitori a metà (già coperto dalla scheda unica: Acquisti e vendite › Fornitori)
- [ ] Codici a barre sconosciuti / proposti dai dipendenti
- [ ] Doppioni nel catalogo: un prodotto, una sola scheda; unione dei doppioni sicuri

## Confronto prezzi (Comparatore) e Analisi
- [x] Confronto per kg / litro / pezzo tra fornitori sulle fatture dal 2025; il più conveniente segnato; «non confrontabile» se la misura non si legge → Lotti › Comparatore prezzi
- [ ] Confronto sui prodotti del catalogo con i prezzi concordati (B)
- [ ] Aumenti di prezzo dalle fatture (prezzi realmente pagati)
- [ ] Risparmi: verificato, potenziale, e ciò che NON è risparmio
- [ ] Spese accessorie (trasporto, cauzioni, imballi) fuori dal confronto prodotti
- [ ] Dove vanno i soldi: analisi per periodo e per fornitore; ordini in CSV

## Magazzino dell'applicazione
- [x] Giacenze con FIFO e lotti: già in Lotti › Magazzino (da fatture)
- [ ] Scorte minime per prodotto e avviso «sotto scorta» (collegato al carrello)
- [ ] Inventario guidato

## Impostazioni, import, esportazioni
- [ ] Importa listino del fornitore (Excel/CSV/PDF/foto) con anteprima delle differenze e applicazione solo dei prezzi
- [ ] Esporta catalogo in Excel, modello prezzi da mandare a un fornitore, ordini in CSV
- [ ] Importa il «Backup completo» di Ordini (catalogo, fornitori, ordini, impostazioni) (B)
- [ ] Notifiche push, diagnostica, assistente (sola lettura)

## Cosa serve da te
1. Il file «Backup completo» dell'applicazione Ordini (Esporta › Backup completo).
2. Dire quali di queste voci servono davvero nel nuovo sito: molte sono nate per il vecchio catalogo.
