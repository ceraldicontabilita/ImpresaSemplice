# Piano: Fisco › Tributi, scadenzario, fascicoli, cartelle

Aggiornato il 12/11/2026. Regole di riferimento: `docs/AGENT_RULES.md` (copia del vecchio gestionale).
Vecchio codice di riferimento (GestionaleCloud): `app/services/tributi_per_codice.py`,
`app/services/scadenzario_tributi.py`, `app/services/f24_ravvedimento.py`, `app/constants/codici_ravvedimento.py`.
Storia git: le pagine Tributi precedenti sono state tolte (commit 94c87606) perché non le usava nessuno:
la logica attuale sta in `tributi_per_codice.py`.

## Regole che il piano rispetta (dal vecchio gestionale)
- Il tributo è PAGATO con la quietanza, da sola. Il modello F24 non prova il pagamento.
- Assenza di documento = «non trovato in archivio», mai «omesso» senza una fonte che quantifichi il dovuto.
- Dovuto = il modello F24 se c'è, altrimenti la dichiarazione (770 per le ritenute), altrimenti niente.
- Scarto (solo 1040, ritenute): pagato meno atteso. Il ravvedimento può cumulare interessi al tributo.
- Eccedenza da interessi: regola del centesimo, nessuna tolleranza (decisione del titolare). Mai in difetto.
- Codici di ravvedimento (da `codici_ravvedimento.py`): sanzioni 8901–8953; interessi erario 1989–1994;
  interessi locali 1507–1512. I codici di interesse si sommano al tributo, non sono uno scarto.
- Sola lettura: nessuna pagina scrive pagamenti, saldi o stati.

## Scaletta (una pagina alla volta, ognuna con i dati veri)
1. **Tributi per codice e periodo** — dovuto (770), versato (quietanze), residuo, stato per riga.
   Dati: vista `tributi_dovuto_versato` (migrazione 0033), che legge `controllo_770` e le quietanze.
   Stato: FATTO il 12/11/2026 (Fase 1). 1.133 righe: 267 con dovuto e pagato, 273 con solo dovuto (quasi tutte
   2014–2019: quietanze non in archivio), 476 con solo pagato (277 tributi fuori dal 770, 102 del 2025–2026 senza
   770, 88 sanzioni e interessi, 9 senza rigo nel 770), 117 righe di solo credito.
   Manca ancora: il dovuto da modello F24 (le copie di sportello non hanno protocollo e possono essere doppie).
2. **Scarto e ravvedimento** — FATTO per il codice 1040 dentro la stessa vista: scarto = pagato − dovuto;
   l'eccedenza è accettata solo se uguale al centesimo agli interessi legali (funzione `interessi_legali`).
   La sanzione vale se è del codice ammesso, nella stessa delega e per lo stesso periodo.
   Da fare: gli altri codici (1001, addizionali) e i codici 1989–1994 abbinati al tributo.
3. **Scadenzario** — scadenze in arrivo per tributo, fattura e cartella, con giorni rimanenti. Stato: da fare.
4. **Fascicoli** — un fascicolo per posizione (avviso, piano, cartella) con documenti e stato del pezzo peggiore.
   Stato: da fare.
5. **Cartelle esattoriali** — richiede un lettore dei PDF di Agenzia Riscossione. Stato: da fare, per ultimo.

## Dovuto provvisorio dai modelli F24 della posta (deciso il 12/11/2026)
Regola: `docs/AGENT_RULES.md`, sezione «Dovuto provvisorio dai modelli F24 della posta».
Prova a mano del 12/11/2026 su sei modelli 1040 della dott.ssa Marotta (posta ceraldigroupsrl@gmail.com), niente scritto nel database:
- 11/2025 660,00 · 02/2026 600,00 · 05/2026 210,00 · 06/2026 284,00: modello uguale alla quietanza.
- 03/2025: modello 200,00, quietanza 200,09 con sanzione 8948; interessi legali calcolati 0,08: un centesimo di scarto.
- 03/2026: modello 210,00, quietanza 700,00: gli altri 490,00 sono di un altro modello da trovare.
Verifica del 12/11/2026: i sei PDF, caricati dalla posta in «00 DA LEGGERE», sono stati riconosciuti come copie
identiche di file già in archivio (ora in «Copie da eliminare/Copie identiche»). Gli originali sono documenti
«da_classificare», conservati con il testo ma non letti come F24. In archivio ci sono 340 documenti di categoria F24
conservati e non letti: i modelli del commercialista sono già lì. Il primo lavoro è quindi il lettore del modello,
non la copia dalla posta; la posta serve per l'origine (mittente, data) e per i modelli che su Drive non ci sono.
Da costruire: 1) lettura della posta dei tre mittenti e copia dei PDF in «00 DA LEGGERE» (oggi il nuovo sistema legge
solo Drive: serve un accesso in sola lettura alla posta, salvato in Supabase dal titolare, mai in chat);
2) lettore del modello F24 dalla posta; 3) vista Tributi con il dovuto provvisorio e la sua etichetta.

## Lettore dei modelli F24 del commercialista (fatto il 12/11/2026, migrazioni 0034–0036)
- Tabelle `f24_modelli` e `f24_modelli_righe`, separate dalla tabella `f24` (quietanze e copie di sportello).
- Coda smaltita: 292 documenti conservati con un modello F24 → 228 letti (279 modelli, tutti quadrano al centesimo),
  27 doppioni dello stesso modello (in «Copie da eliminare/Stesso documento, file diverso»), 37 non letti e rimasti
  conservati con il motivo: 19 senza righe lette (tra cui gli F24 «Elementi identificativi»), 13 con la sezione
  Erario che non quadra, 5 con i tributi locali che non quadrano.
- I modelli letti vanno in «F24/Modelli/<anno>». Giro ogni 5 minuti (`leggi_f24_modelli`).
- Vista Tributi: 372 righe hanno ora un dovuto provvisorio dal modello; 282 hanno anche la quietanza e 231 coincidono
  al centesimo. 14 righe hanno modelli discordanti. In 59 righe su 277 il modello è diverso dal 770 (vale il 770).
- Restano fuori: modelli di altri contribuenti (22, conservati ma esclusi dai tributi dell'azienda); le 150 copie di
  sportello che il lettore di sportello non riesce a far quadrare (lavoro a parte).

## Documenti che mi servono (per popolare le pagine)
- Per il punto 2 (dovuto da modello): **i modelli F24 2024 e 2025** (copie di sportello o export del Cassetto
  fiscale «Modelli F24 presentati»). Senza, il dovuto viene dalla dichiarazione 770, con meno dettaglio.
- Per il punto 2 (ravvedimento): le **quietanze di ravvedimento 2024 e 2025** (già in archivio: 316 quietanze),
  e la conferma di quali sono i codici da usare per interessi e sanzioni dal registro ufficiale.
- Per il punto 3 (scadenzario): i **piani di pagamento e gli avvisi** dell'Agenzia, se ci sono.
- Per il punto 5 (cartelle): i **PDF delle cartelle** esattoriali ricevute.

## Stato del Drive (12/11/2026)
- 1.626 PDF con F24, quietanze, modelli o C.U. ancora da leggere (coda in corso). Quelli letti sono 1.757.
- Le copie F24 del 2025 non risultano ancora lette: sono tra i 1.626 in coda.
- La dichiarazione 2025 probabilmente non è ancora scaricata: va verificata nel Drive prima di calcolare il dovuto.

## Da decidere con il titolare
1. DECISO (12/11/2026, titolare): la regola del centesimo vale anche per l'F24. Nessuna tolleranza.
   L'eccedenza da interessi si accetta solo se è esattamente gli interessi calcolati; altrimenti è uno scarto da guardare.
2. Per il 2025 non ci sono modelli F24 nel database: il dovuto viene dalla dichiarazione 770 o dal commercialista?

## Pulizia del Drive e regola unica dei lettori (12/11/2026, migrazioni 0037–0041)
Non è un lavoro sui tributi, ma è partito da qui. Censimento: 14.839 documenti letti senza categoria.
- Lettore dei cedolini di nuovo in programma (era fermo dall'11/11): a blocchi di 500 al minuto.
- File metadato, copie di cortesia con XML già letto e scansioni senza testo: in «Copie da eliminare/…».
- Riconoscimento nuovo per bonifici e contabili, pagoPA, mutui, liquidazioni IVA, CU, prospetti paghe, sanzioni, INPS.
- Titolo con il motivo sui file non letti, per tutti i lettori (`titolo_anomalia`).
Fatto dopo (migrazioni 0042–0046): Libri Unici divisi per dipendente; quietanze con la stampa 2020-2022 (28, ora 345
quietanze); quietanze dei familiari in «File personali»; 43 immagini in «Copie da eliminare/Immagini»; 16 copie di
sportello lette togliendo l'etichetta «codice ufficio codice atto» davanti alla riga.
Da fare: 89 copie di sportello che non quadrano (colonne debito/credito confuse nel testo: serve il calcolo con i
saldi di sezione, come per i modelli); 7 Libri Unici vecchi da dividere; 38 cedolini con il mese non letto; i
documenti che nessuna regola riconosce, da mostrare al titolare a gruppi.
