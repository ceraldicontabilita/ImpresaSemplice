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
2. ~~19 PDF con due cedolini~~ **Corretto dopo la lettura per posizione:** i 19 PDF 2023–2026 con due blocchi «Netto del mese» sono **un solo cedolino su più pagine** (la pagina 2 porta le voci, la pagina 3 i totali e il netto; stesso periodo e stesso codice fiscale su tutte le pagine). Il netto letto dal PDF coincide con quello in tabella in 19 casi su 19. Nessun cedolino mancante.
3. **Dicembre 2022**: le 2 righe già in tabella (una per codice fiscale) hanno come netto quello della **tredicesima**, ma sono registrate come «mensile». Le due buste paga di dicembre non sono in tabella. Per ciascun dipendente ci sono 6 file di contenuto distinto in «Copie da eliminare», che si riducono a 2 documenti: busta paga di dicembre (3 esportazioni con lo stesso netto) e tredicesima (3 esportazioni con lo stesso netto).
4. Nei testi 2023–2026 non compare mai la parola «tredicesima»: o le tredicesime non ci sono, o sono stampate con un'altra dicitura. Da verificare sul mese di dicembre di un anno.

## 3 bis. Aggiornamento (14/11/2026, dopo il sì del titolare)
- **Fatto:** migrazione `cedolini_tipo`. Colonna `tipo` (mensile, tredicesima, quattordicesima, altro), default `mensile` per le 646 righe esistenti; chiave unica ora codice fiscale + anno + mese + tipo; vista `cedolini_elenco` con la colonna `tipo`. Nessuna riga inserita o modificata.
- **Lettura per posizione fatta** sui 19 PDF doppi e sui 12 PDF di dicembre 2022 (6 per dipendente). Nel formato Zucchetti SpA il netto sta sotto l'etichetta «Netto del mese» dell'ultima pagina del cedolino. Nel formato Libro unico sta sulla riga sotto «Totale netto», all'estrema destra.
- La mia segnalazione precedente dei «19 cedolini mancanti» era un errore di lettura del testo (pagine contate come cedolini).
- Quadratura competenze − trattenute non ancora verificata sui 12 PDF di dicembre 2022; il netto è però identico in 3 esportazioni indipendenti per ciascun documento.
- Formato, derivato dal testo: intestazione «LIBRO UNICO DEL LAVORO» = formato Zucchetti (dicembre 2022); intestazione «Zucchetti SpA» con «Netto del mese» = formato Zucchetti SpA (2023–2026); il terzo formato (357 file precedenti al 2023) non è ancora letto.

## 4. Proposta, in ordine
1. Aggiungere a `cedolini` la colonna `tipo` (mensile, tredicesima, quattordicesima, altro) e cambiare la chiave in CF + anno + mese + tipo. **Modifica dello schema di produzione: serve il sì del titolare.**
2. (Annullato: i 19 PDF non hanno righe in più.)
3. **Dicembre 2022, da applicare dopo il sì:** (a) le 2 righe esistenti passano da tipo «mensile» a «tredicesima»; (b) si inseriscono 2 righe «mensile», una per codice fiscale, collegate ai documenti della busta paga di dicembre; formato «Zucchetti» come le righe esistenti.
4. **Dicembre 2023, 2024, 2025 controllati (14/11/2026):** nessun cedolino separato di tredicesima. La parola «tredicesima» non compare mai nei testi; le voci presenti solo a dicembre (rispetto a novembre) sono tutte di conguaglio fiscale («Cong.»: reddito di riferimento, detrazioni, IRPEF netta, indennità L. 207/24), nessuna è un pagamento di 13ª. Nel cedolino mensile compaiono le voci «13ma Mensilità» e «14ma Mensilità» con importo e base in ore: sono quote mensili (ratei) pagate ogni mese, non un pagamento a dicembre. Verificato a campione su un cedolino di febbraio 2023; il rapporto netto dicembre/novembre non è un indicatore utile (orari variabili). Dicembre: 2023 12 cedolini (2 dipendenti di novembre non presenti), 2024 16 (1 nuovo), 2025 16 (1 nuovo). Conclusione: le 4 righe di dicembre 2022 sono le sole tredicesime separate; dal 2023 il tipo è sempre «mensile».
5. Solo dopo il sì: scrittura.
