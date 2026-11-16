# Ricette, costi e prezzi: cosa fa il vecchio Lotti e cosa va costruito qui

Fonte: pacchetto «GestionaleCloud – Lotti, ricette e prezzi» del 13/11/2026 (commit 2e3329db, 11/11/2026): guida `GUIDA_FUNZIONAMENTO.md` (del pacchetto originale, non è in questo repository), sorgenti `app/lotti`, `app/menu`, `frontend_lotti`, regole `AGENT_RULES.md`. È codice e guida, non un backup dei dati. Legenda: [x] fatto in ImpresaSemplice · [ ] da costruire.

## Ricette
- [x] Ricette, ingredienti, varianti e sub-ricette importati dal Ricettario (244 ricette, 1.846 ingredienti)
- [ ] Esplosione della distinta base: una ricetta con componenti che sono ricette (basi, bagne, creme) scarica anche gli ingredienti dei componenti, con protezione dai cicli (`get_bom_ricetta`, `_esplodi_componente`)
- [ ] Varianti: ingredienti della base + extra per pezzo o per dose; bagna per pezzo (es. babà 50 g)
- [ ] Pezzi = peso dell'impasto ÷ peso del pezzo, calcolato dal sistema; resa coerente con le porzioni
- [ ] Una riga che indica il peso totale non è una materia prima da scaricare; «q.b.» e unità incompatibili da segnalare
- [ ] Schermata Ricette: creazione, modifica, ricerca, clonazione, procedimento, foto (solo amministratore)
- [ ] Collegamento ricetta → prodotto del Menu (prezzo banco e tavolo)

## Produzione e FIFO
- [x] Produzione con scarico FIFO per nome nostro, tutti i fornitori; lotto interno; idempotenza; annullamento con storno
- [x] Conversione dei confezionamenti (CT, KAR, CF) e scarico a pezzi per le bevande
- [ ] Scarico dei componenti (sub-ricette) e correzione dello scarico di una produzione già registrata (storno + riscarico, ripetibile)
- [ ] Produzione del giorno: lista di prodotti e pezzi per reparto, registrata in un colpo (un lotto per riga)
- [ ] Passaggi al banco, spostamenti, congelamento, recupero, smaltimento delle giacenze

## Costi e prezzi
- [ ] Costo teorico della ricetta: dosi × costo unitario degli ingredienti, distinguendo «totale» da «parziale» (ingredienti senza prezzo)
- [ ] Costo effettivo della produzione dai lotti consumati (`costo_da_consumo`): prezzo del lotto FIFO, non il più conveniente
- [ ] Costo per pezzo e margine (prezzo banco − costo per pezzo) ÷ prezzo banco; con l'avviso che non è l'utile netto
- [ ] Prezzi storici: ultimo, media, miglior prezzo (la media semplice non è ponderata)
- [x] Prezzi banco e tavolo dei prodotti del Menu, modificabili da ogni pagina
- [x] Confronto prezzi tra fornitori per kg / litro / pezzo (Lotti › Comparatore prezzi)
- [ ] Listino del fornitore distinto dagli acquisti (importazione, provenienza, articolo non più a listino senza cancellarne la storia)

## Tracciabilità, etichette, HACCP
- [x] Tracciabilità in entrambe le direzioni (Lotti e archivio), etichetta con ingredienti, lotti dei fornitori, allergeni e produttore
- [x] Stampa dell'etichetta: finestra del dispositivo oppure Epson TM-T20III diretta (rete locale)
- [ ] Sull'etichetta: prodotto come scritto in fattura, numero e data fattura e quantità consumata per ogni ingrediente (oggi: descrizione e lotto del fornitore)
- [x] HACCP: 14 registri, punti di controllo, misure firmate, rettifiche, anomalie
- [ ] Calendario e report HACCP; manuale generato dai dati (bozza, distinta dal manuale ufficiale)
- [ ] Scadenze: durate di conservazione deciso dal titolare nella tabella delle durate (sfoglia 3 gg, latte fresco 10 gg, latte a lunga conservazione 30 gg, uova crude 15 gg, uova in abbattitore 90 gg; congelatore: tetto di 3 mesi)
