# Audit area 1: Inserimento e Dashboard (vecchio contro nuovo)

Data: 21/11/2026 · versione 1

**Come leggere le prove:** «dal codice» = letto nel codice vecchio (`app/routers/rapido.py`, `frontend/src/pages/InserimentoRapido.jsx`, `Dashboard.jsx`, `app/routers/reports/dashboard.py`) e nel nuovo (`public/index.html`, `supabase/migrations/0154_prima_nota_inserisci.sql`, `0156_alert_dashboard.sql`). **Non ancora visto** = screenshot a 1280 px e 390 px non fatti. **Non letto** = da leggere nella prossima passata.

## 1. Che cosa c'è nel vecchio (dal codice)

«Inserimento rapido» ha sette moduli, ognuno con un suo endpoint:

| Modulo | Endpoint | Che cosa scrive (dal codice) |
|---|---|---|
| Corrispettivo | `POST /api/rapido/corrispettivo` | Una entrata in **cassa**, categoria «Corrispettivi», sorgente `rapido_corrispettivo` |
| Chiusura POS | `PUT /api/pos-corrispettivi/chiusura-giornaliera` | Non letto |
| Versamento in banca | `POST /api/rapido/versamento-banca` | Una **uscita in cassa** e una **entrata in banca**, collegate con `movimento_cassa_id`, categoria «Versamento Banca» |
| Apporto soci | `POST /api/rapido/apporto-soci` | Non letto (destinazione cassa o banca) |
| Acconto dipendente | `POST /api/rapido/acconto-dipendente` | Un'uscita in **cassa**, categoria «Acconti dipendenti», descrizione con il nome preso dall'anagrafica |
| Presenza | `POST /api/rapido/presenza` | Una riga in `presenze_giornaliere`, ore di default 8 |

In più: «ultimi inserimenti» (`GET /api/rapido/ultimi-inserimenti`, ultime 5 registrazioni) e l'import di fatture XML/ZIP (`fatture-carica`).

«Dashboard» (dal codice, `Dashboard.jsx`) mostra:
- fatturato, costi, margine (da `controllo-gestione/costi-ricavi`);
- cassa, banca, SumUp (da `prima-nota/stats`, sull'intero anno);
- IVA (da `verifica-coerenza/iva`);
- scadenze e F24 (da `scadenze`);
- grafico 12 mesi (da `dashboard/trend-mensile`);
- fascia energia (da `dashboard/fascia-energia`).

## 2. Che cosa c'è nel nuovo (dal codice)

**Inserisci** (`public/index.html`, funzione `salvaInserimento`, migrazione 0154): un solo modulo generico con registro (cassa, banca, sumup, carta), entrata o uscita, data, importo, metodo (assegno, bonifico, carta, contanti, sdd), categoria e descrizione obbligatorie. Scrive via `prima_nota_inserisci` con esito «dichiarato» e fonte «inserimento manuale del titolare». Regole nel database: data dal 01/01/2026 a oggi, importo da 0,01 a 1.000.000 €.

**Importa**: XML o ZIP via `fatture-carica`. Stessa funzione del vecchio, con esito per file.

**Dashboard** (`dashboard_riepilogo`, migrazione 0156): quattro cifre (documenti totali, documenti senza categoria, alert aperti, registri in prima nota), prima nota 2026 per registro (righe, entrate, uscite), fatture per stato di pagamento, pulsante verso gli alert.

**Alert** (`alert_riepilogo`): elenco degli alert con gravità, dettaglio, quantità e pulsante «Apri».

## 3. Confronto funzione per funzione

| # | Funzione | Vecchio | Nuovo | Stato | Note |
|---|---|---|---|---|---|
| 1.1 | Inserimento generico entrata/uscita | Non c'è come modulo unico | Sì, con 4 registri | **Migliorato** | Il nuovo lascia scegliere il registro e il metodo; il vecchio no |
| 1.2 | Corrispettivo giornaliero | Entrata manuale in cassa | Non c'è (si fa con Inserisci, a mano) | **Da non ricostruire** | Dal codice: scrive un ricavo a mano. Il menu dice che i corrispettivi sono «l'unica fonte dei ricavi». Un'entrata manuale rischia di contarsi due volte insieme alla chiusura del registratore. **Da verificare** sui dati prima di decidere |
| 1.3 | Chiusura POS | Non letto | Non c'è | **Non letto** | Da leggere: `pos-corrispettivi` |
| 1.4 | Versamento in banca | Due movimenti collegati (cassa uscita + banca entrata) | Solo a mano, senza collegamento | **Mancante** | Il vecchio ha la logica giusta: un versamento sposta contante, quindi serve la coppia. **Da importare** la logica (non i dati) |
| 1.5 | Apporto soci | Non letto | Non c'è | **Non letto** | Il nuovo ha il registro «Soci» solo in altre pagine (non verificato) |
| 1.6 | Acconto dipendente | Uscita in cassa con nome automatico | Uscita a mano con categoria libera | **Parziale** | Manca il nome automatico dall'anagrafica. La natura «acconto» si scrive solo se la causale è letta in un documento: un acconto dichiarato a mano dal titolare è accettabile, ma va marcato come dichiarato |
| 1.7 | Presenza | Riga in presenze, 8 ore | Non c'è qui | **Da non ricostruire in area 1** | Le presenze stanno nell'HR (fuori dal menu principale). Da verificare nell'area 5 (Paghe e HR) |
| 1.8 | Ultimi inserimenti | Lista delle ultime 5 | Non visto nel codice letto | **Da verificare** | Se manca, è utile per correggere un errore subito |
| 1.9 | Import XML/ZIP | Presente | Presente, stessa funzione | **Presente (uguale)** | Il nuovo mostra anche l'esito per file |
| 1.10 | Cifre della dashboard (fatturato, costi, margine) | Presenti | Non nel riepilogo | **Mancante** | Il nuovo ha solo i conteggi. Da ricostruire, con le regole di `costi-ricavi` (da leggere) |
| 1.11 | Cassa, banca, SumUp dell'anno | Presenti | Presenti per registro (righe, entrate, uscite) | **Presente (diverso)** | Il nuovo mostra il registro, il vecchio il saldo |
| 1.12 | IVA del mese in dashboard | Presente | Non presente | **Mancante** | Da ricostruire, o lasciare in «Gestione IVA» (area 8) |
| 1.13 | Scadenze e F24 in dashboard | Presenti | Non presenti | **Mancante** | Da ricostruire, con la fonte `scadenze` |
| 1.14 | Trend 12 mesi | Presente | Non presente | **Mancante** | Da ricostruire |
| 1.15 | Fascia energia | Presente | Non presente | **Da verificare** | Da capire a cosa serve al titolare prima di decidere |
| 1.16 | Alert con pulsante «Apri» | Presenti | Presenti | **Presente (uguale)** | Nel nuovo, ordinati per gravità |
| 1.17 | Documenti senza categoria | Non visto | Presente | **Migliorato** | Il nuovo conta i documenti senza categoria |
| 1.18 | Fatture per stato pagamento | Non visto nel vecchio dashboard | Presente | **Migliorato** | Dal nuovo |

## 4. Errori e rischi (da controllare, non corretti)

- **Doppio conteggio dei corrispettivi (dedotto dal codice):** il vecchio permette di inserire un corrispettivo a mano. Se i corrispettivi arrivano anche dalle chiusure del registratore, il ricavo entra due volte. Il nuovo ha tolto il modulo, ma non ha una protezione esplicita. **Da verificare sui dati** (query su `prima_nota` con fonte `inserimento manuale` e categoria corrispettivi).
- **Il nuovo non blocca i doppioni in Inserisci:** nessun controllo che lo stesso importo, data e categoria non sia già inserito. Il vecchio non lo blocca nemmeno.
- **Versamento a una sola gamba nel nuovo:** un versamento inserito a mano in «Inserisci» (cassa uscita o banca entrata) non crea la coppia. Rischio: la cassa e la banca non tornano.

## 5. Da costruire, in ordine

1. **Versamento in banca come coppia collegata** (piccola). Stessa logica del vecchio: due movimenti, collegati, stesso importo, categoria «Versamento Banca». È il caso che più spesso rompe la quadratura cassa-banca.
2. **Controllo dei doppioni in Inserisci** (piccola): avviso se esiste già data, importo, registro e categoria uguali.
3. **Ultimi inserimenti con «annulla»** (piccola), se il titolare lo usa. Da confermare: non è stato verificato che il vecchio lo usi davvero.
4. **Acconto dipendente con nome automatico** (piccola), solo se il titolare lo usa ancora: da confermare.
5. **Cifre di dashboard mancanti** (media): fatturato, costi, margine, scadenze, trend. Da ricostruire con le regole delle rispettive pagine (aree 3, 7, 8).
6. **Corrispettivo a mano**: **non ricostruire** finché il controllo sui dati non dice se serve. Domanda al titolare in `promemoria_titolare` solo se il controllo non basta.

## 6. Da fare per chiudere l'area 1

- Screenshot di «Inserisci», «Importa», «Dashboard» e «Alert» a 1280 px e 390 px, vecchio e nuovo (cartella `docs/audit/`). **Non fatto.**
- Leggere: `pos-corrispettivi/chiusura-giornaliera`, `apporto-soci`, `ultimi-inserimenti`, `controllo-gestione/costi-ricavi`, `fascia-energia`.
- Query di controllo sul vecchio database (sola lettura): doppioni di corrispettivi a mano, versamenti non collegati.

## 7. Domande per il titolare

Nessuna domanda ancora: le scelte da fare dipendono dai dati della query del punto 6. Quando le avrò, la domanda va in `promemoria_titolare` e in `docs/PROMEMORIA_APERTI.md`, una alla volta.

## 8. Esito nella chat di costruzione (21/11/2026, migrazione `0575`)
Controllato sui dati veri prima di costruire: **nessuna registrazione manuale** esiste oggi in `prima_nota` (nessun doppio conteggio in corso).
- **Punto 1 (versamento a una gamba): riformulato.** Nel nuovo la Prima nota cassa **legge i versamenti dall'estratto della banca** (vista `prima_nota_cassa_libro`): un versamento inserito a mano si conterebbe due volte. Quindi il rimedio non è la coppia collegata ma il **blocco**: «Inserisci» rifiuta i versamenti su cassa e banca. Fatto.
- **Punto 2 (doppioni): fatto.** Una registrazione uguale (registro, data, importo, categoria, descrizione) viene rifiutata, con il numero di quella già presente.
- **Punto 3 (ultimi inserimenti con annulla): fatto.** In «Inserisci» ci sono le ultime 5 registrazioni a mano con «Annulla» (la riga non si cancella: resta annullata con data e motivo).
- **Punto 6 (corrispettivo a mano): bloccato.** «Inserisci» rifiuta categoria o descrizione con «corrispettiv…»: i corrispettivi arrivano dai file XML.
- **Punti 4 e 5 (acconto con nome automatico, cifre della dashboard): non fatti.** Servono scelte del titolare (se usa ancora l'acconto a mano; quali cifre vuole in dashboard).
