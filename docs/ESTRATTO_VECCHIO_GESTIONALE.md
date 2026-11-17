# Pacchetto «Estratto utile dal vecchio GestionaleCloud»: come si usa e a che punto siamo

Aggiornato il 17/11/2026. Il pacchetto è uno zip di 4 MB (735 file, 17 MB aperto) che il titolare ha caricato in chat il 17/11/2026 (`ESTRATTO_UTILE_GestionaleCloud.zip`). **Non è nel repository** (peso e perché contiene codice altrui, non nostro): a ogni chat nuova che ne ha bisogno il titolare lo ricarica, e va aperto in una cartella nuova e vuota (regola dei file caricati: script altrove, Python con `-I`, il codice non si esegue).

## Che cosa è e che cosa non è
- È il **codice** del vecchio gestionale (Python/FastAPI), preparato il 17/11/2026. Per decisione del titolare di quel giorno si possono leggere e riusare **codice, logiche e regole**; i **dati** restano esclusi (nel pacchetto non ce ne sono: né cedolini, né contabilità, né ricette, né anagrafiche).
- Il nuovo gestionale non è scritto in Python: lavora con **funzioni SQL nel database Supabase**, funzioni edge e una pagina statica. Il codice vecchio quindi **non si incolla**: serve come specifica già collaudata (come si legge un documento, quali controlli si fanno). Dentro lo zip: `LEGGIMI.md` (guida e tabella dei buchi) e `CATALOGO.md` (elenco dei 735 file con righe e funzioni; le descrizioni sono quelle degli autori, non verificate).
- Prova importante fatta il 17/11/2026: i **lettori dei documenti** del vecchio sistema leggono i PDF **per posizione sulla pagina** (PyMuPDF, coordinate delle parole). Il nostro database ha solo il **testo piatto** (`documenti_testo`). Quindi le regole di lettura per coordinate non si possono portare in SQL: per quei buchi serve un lettore nuovo che lavori sui PDF (script Python lanciato qui o sul PC, oppure funzione edge), non una modifica delle funzioni SQL.

## Fatto il 17/11/2026
| Cosa | Dove | Esito |
|---|---|---|
| Dizionario dei codici tributo | migrazione `0249`: tabella `codici_tributo` (136 righe) e funzione `descrizione_codice_tributo(codice)` | Etichette scelte dal titolare (elenco del 25/10/2026: 117 codici tributo, 9 causali INPS, 2 voci INAIL) più la descrizione ufficiale dell'Agenzia per 8 codici in uso senza etichetta. L'elenco completo dell'Agenzia (2.576 voci, nello zip, `01_DIZIONARI_E_COSTANTI/data/`) non è caricato; nel file le descrizioni hanno gli accenti rovinati, quindi dove c'è l'etichetta del titolare si usa quella. Restano senza descrizione 2 codici in uso: `112T` (1 riga, 2019) e `8906` (102 righe di piccoli importi). La pagina Tributi mostra le descrizioni (fatto il 17/11/2026, vedi sotto). |
| Errore di lettura trovato grazie al dizionario | migrazione `0262` | Nei tributi locali il lettore degli F24 allo sportello prendeva per codice tributo una casella spuntata (`1`, `2`, `X`). 34 righe su 615, circa 47.100 €: 21 TARI (3944), 11 IMU (3918), 1 interessi TARI (3945), 1 sanzioni TARI (3946). Corretti i dati e la funzione `carica_f24_sportello` (una riga cambiata). Prima TARI e IMU risultavano più bassi nelle pagine dei tributi. |
| Prova delle regole di data del versamento (`_data_versamento_da_testo` di `parser_f24.py`) sui 36 F24 con «data del versamento non letta» | nessuna modifica | Le 4 regole a testo del vecchio lettore non trovano la data in **nessuno** dei 36 testi. Il vecchio sistema ci arrivava leggendo le posizioni sulla pagina. Dei 18 documenti in categoria F24, alcuni non sono F24 della società (F24 personali di Michele e di Vincenzo, avvisi di liquidazione intestati ad Antonietta). |
| Descrizioni dei codici nella pagina Tributi | `public/index.html` (pagina Tributi) | Nell'elenco, sotto «Codice 3944 · 2025», compare la descrizione (accorciata a circa 110 caratteri); nel dettaglio la riga «Che cosa è: …» per intero; la ricerca trova anche per parola (per esempio «rifiuti» o «ritenute»). Le etichette in MAIUSCOLO si riscrivono in minuscolo con le sigle (IRPEF, IVA, IMU, TARI…) maiuscole. Se il dizionario non si legge la pagina resta come prima. Provata in un browser a 390 pixel con dati finti, senza errori. |

## I buchi elencati da `LEGGIMI.md` e dove siamo
| Buco misurato il 17/11/2026 | Dove guardare nel vecchio | Stato |
|---|---|---|
| F24 con «data del versamento non letta» (nel database oggi: 18 in categoria F24, 16 «pregressi», 3 TARI) | `parser_f24.py`: `_data_versamento_da_testo` | Provato: le regole a testo non bastano; serve lettura per coordinate (vedi sopra). Da fare. |
| Modelli F24 con «nessuna riga tributo letta» (oggi 28 modelli senza lettura e 12 sportello senza righe) e F24 semplificato 2018 | `parser_f24.py`: `parse_f24_commercialista`, `_parse_semplificato` | Da fare, stessa premessa (coordinate). |
| F24 arrivati come scansione senza testo | `parser_f24.py`: `pdf_con_testo_ocr`, `leggi_scansione_f24` | Da fare (serve OCR; i PDF «senza testo» già letti a mano come immagine sono un'altra storia). |
| Documenti classificati F24 ma «tipo da riconoscere» | `parser_f24.py`: `ha_struttura_f24`; `03_FISCO_F24_TRIBUTI/services/quietanze_import.py`: `_quietanza_da_stampa_cassetto` | Da fare. |
| Quietanza da agganciare al modello del commercialista | `quietanze_import.py`: `quietanza_compatibile_con_modello`, `abbina_quietanza_a_f24`; `parser_f24.py`: `confronta_codici_tributo` | Da fare: nel nuovo c'è già `f24_controlla_delega` (0241-0243), confrontare le regole. |
| 78 periodi di ritenute dipendenti 2014-2019 senza quietanza | `03_FISCO_F24_TRIBUTI/services/piano_tributi.py`, `tributi_per_codice.py` | Da fare. |
| Dizionario dei codici tributo | `01_DIZIONARI_E_COSTANTI/data/*.json`, `services/codici_tributo_f24.py` | **Fatto in parte** (migrazione `0249`). |
| UNICO classificati male (2005 come F24, 2006 e 2007 come contratti) | `02_LETTORI_DOCUMENTI/services/dichiarazioni_quadri.py` | Da fare; molte dichiarazioni si riconoscono già dal testo (categoria «Dichiarazioni fiscali», controllata il 17/11/2026, `0248`). |

Il pacchetto contiene molto altro (paghe, banca e riconciliazione, POS e PayPal, fatture, verbali e noleggio, Lotti e magazzino, B&B in SQL, contabilità generale, agenti, regole): il `LEGGIMI.md` dello zip dice dove guardare per ogni area. Quelle di Lotti e Ricette sono della chat Ricette/Listini.

## Regole da tenere con il pacchetto
- Il codice vecchio **non si esegue** e non si copia in blocco: si legge la regola e la si riscrive nel nostro modo (SQL, funzioni edge, pagina).
- Le regole nuove del titolare prevalgono sul vecchio (per esempio per Lotti: si stampa solo il consumo registrato allo scarico, dato mancante = vuoto). Il vecchio codice non è stato verificato contro di esse.
- Ogni cosa presa va provata sui nostri documenti prima di salvarla (come fatto per la data del versamento e per i codici), e va registrata in `REGISTRO_RIORDINO.md`.

## Secondo pacchetto: grafica (17/11/2026)
Il titolare ha caricato `ESTRATTO_UTILE_GestionaleCloud_2.zip` con la cartella `15_GRAFICA_E_IMPAGINAZIONE` (`GRAFICA.md`, fogli di stile, componenti React, pagine della sezione fatture, confronto vecchio/nuovo). Anche questo **non è nel repository**. Valori e regole di impaginazione sono già nel nostro `public/index.html`; lo stato dei lavori è nel `docs/HANDOFF.md` (punto 8a) e in `docs/REGISTRO_RIORDINO.md` (17/11/2026, «Grafica del vecchio sito»).

