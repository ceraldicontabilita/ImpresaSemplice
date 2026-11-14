# Anteprima: cedolini da dicembre 2022 (14/11/2026)

Stato: **anteprima, nessuna scrittura**. Solo conteggi, nessun nome, codice fiscale o importo. Regola del titolare: la lettura e il conteggio si fanno **solo per codice fiscale**; la stessa persona può avere fino a tre cedolini nello stesso periodo.

## 1. Periodo che entra in contabilità
- Dicembre 2022: solo due dipendenti indicati dal titolare, ciascuno con busta paga e tredicesima = **4 cedolini attesi**.
- Dal 1 gennaio 2023: tutti i cedolini.

## 2. Cosa c'è oggi in `cedolini`
| Anno | Righe | Dipendenti (CF) | Mesi |
|---|---|---|---|
| 2022 | 2 | 2 | dicembre |
| 2023 | 153 | 18 | 12 |
| 2024 | 157 | 20 | 12 |
| 2025 | 197 | 22 | 12 |
| 2026 | 137 | 16 | gen–ott |

Formati registrati: «Zucchetti» (dicembre 2022, 2 righe) e «Zucchetti 2023» (644 righe, 2023-01 … 2026-10). Il terzo formato non è ancora in tabella.

## 3. Il problema trovato
1. **La tabella ha una sola riga per codice fiscale e mese** (646 righe, 646 coppie CF-mese, nessuna ripetuta) e non ha una colonna per il tipo. Non può contenere busta paga + tredicesima (o quattordicesima, o variante) della stessa persona nello stesso mese. La chiave corretta è CF + anno + mese + tipo.
2. **19 PDF 2023–2026 contengono due cedolini dello stesso codice fiscale** (due blocchi «Netto del mese»), ma ne risulta registrato uno solo: 2023: 9, 2024: 2, 2025: 2, 2026: 6. Quindi almeno 19 cedolini mancano o sono sommati.
3. **Dicembre 2022**: ci sono 2 righe (una per codice fiscale) su 4 attese. Mancano le due tredicesime, oppure sono nello stesso file ma non lette. Non ho ancora isolato i loro PDF: la ricerca per testo è troppo rumorosa (i testi citano «dicembre 2022» anche nei progressivi).
4. Nei testi 2023–2026 non compare mai la parola «tredicesima»: o le tredicesime non ci sono, o sono stampate con un'altra dicitura. Da verificare sul mese di dicembre di un anno.

## 3 bis. Aggiornamento (14/11/2026, dopo il sì del titolare)
- **Fatto:** migrazione `cedolini_tipo`. Colonna `tipo` (mensile, tredicesima, quattordicesima, altro), default `mensile` per le 646 righe esistenti; chiave unica ora codice fiscale + anno + mese + tipo; vista `cedolini_elenco` con la colonna `tipo`. Nessuna riga inserita o modificata.
- I 19 PDF con due cedolini cadono in mesi qualsiasi (non solo giugno e dicembre): il secondo cedolino non è sempre una tredicesima o una quattordicesima.
- **Limite trovato:** nel formato «Zucchetti SpA» (2023–2026) il testo estratto dal PDF è disordinato: le etichette («Netto del mese») e gli importi non sono vicini. Il netto non si legge in modo affidabile dal testo; serve una lettura per posizione sulla pagina (coordinate), non per righe di testo. Per questo le righe aggiuntive **non sono ancora proposte**.
- Formato, derivato dal testo: intestazione «LIBRO UNICO DEL LAVORO» = formato Zucchetti (dicembre 2022); intestazione «Zucchetti SpA» con «Netto del mese» = formato Zucchetti SpA (2023–2026); il terzo formato (357 file precedenti al 2023) non è ancora letto.

## 4. Proposta, in ordine
1. Aggiungere a `cedolini` la colonna `tipo` (mensile, tredicesima, quattordicesima, altro) e cambiare la chiave in CF + anno + mese + tipo. **Modifica dello schema di produzione: serve il sì del titolare.**
2. Rileggere i 19 PDF con due cedolini e proporre le righe in più.
3. Isolare le 4 righe di dicembre 2022 (2 persone × mensile e tredicesima) e mostrarle per controllo.
4. Controllare dicembre 2023–2025 per le tredicesime.
5. Solo dopo il sì: inserimento.
