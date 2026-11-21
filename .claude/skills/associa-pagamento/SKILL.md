---
name: associa-pagamento
description: Associa un pagamento (banca, PayPal, carta, SumUp, cassa) al documento che lo spiega. Usare SEMPRE quando si guarda un pagamento, un movimento di banca, un estratto o quando arriva un documento nuovo (fattura, verbale, ricevuta PagoPA, F24, cedolino): prima di scrivere «senza fattura» o «senza documento» si cerca in TUTTE le fonti, non solo nelle fatture. Dice anche la natura del pagamento (stipendio, finanziamento, prestito, rimborso, fornitore, abbonamento, tributo, verbale).
---

# Associare un pagamento al suo documento (Ceraldi Group, ImpresaSemplice)

Nasce da un errore del 20/11/2026: dei pagamenti PayPal a Intesa Sanpaolo, Mooney e Nexi (58,55 € ×6 e altri) avevo scritto «senza fattura nel database». Erano **verbali del Comune di Napoli** pagati con PagoPA, con la ricevuta già registrata in `pagopa_documenti`. Avevo cercato solo tra le fatture. Il titolare: «perché non ricordi se hai registrato i documenti?».

## Regola
**Prima di dire che un pagamento non ha un documento, si esegue sempre la cascata qui sotto.** Un pagamento senza spiegazione si scrive solo dopo aver guardato ogni fonte, e si dice quali fonti sono state guardate.

## Come
1. **Una sola chiamata che cerca ovunque**: `select * from public.documenti_candidati(<importo>, <data>, 45)` (importo anche negativo). Cerca per importo al centesimo in: fatture, fatture estere, verbali e ricevute PagoPA, tributi locali, F24, assegni, stipendi (partitario), finanziamenti e movimenti soci, carte personali, noleggi, rate di mutuo.
2. **Il pagamento è già collegato?** Guardare le tabelle che hanno `movimento_id` / `movimento_banca_id`: `banca_collegamenti` (attivi), `prima_nota`, `partitario_stipendi`, `finanziamenti_soci`, `movimenti_soci`, `verbali_pagamenti`, `assegni`, `assicurazioni_pagamenti`, `f24_deleghe_pagamenti`, `mutui_pagamenti`, `noleggi_pagamenti`, `fatture_estere`, `paypal_movimenti`.
3. **PayPal**: il pagamento passa dal caricamento dal conto (addebito SDD sulla banca, `paypal_movimenti.movimento_banca_id`) o dalla carta collegata (`finanziamento = 'carta'`, nessun movimento banca: si chiude con l'estratto della carta). Intesa Sanpaolo, Mooney e Nexi sono i **PSP di PagoPA**: sono quasi sempre verbali, tributi locali o bollettini; la ricevuta è in `pagopa_documenti` (importo + 1,50 € di commissione = totale). Il conducente del verbale è in `verbali_conducente`.
4. **Fornitori esteri** (P.IVA non IT: MongoDB, OpenAI, SumUp…): `fatture_estere` (`paypal_id`, `movimento_id`). Il PDF vale per il pagamento riga «PAID», non per «Amount Due».
5. **Persone**: bonifici a Ceraldi Vincenzo, Valerio, Antonietta ecc. → `partitario_stipendi` (acconto/stipendio), `finanziamenti_soci` (finanziamento da socio / rimborso a socio), `movimenti_soci` (distribuzione utili, prestito personale, rimborso prestito). Spesa pagata dalla società per un socio = «prestito personale» (anticipo da restituire), non costo della società: chiedere al titolare se non è chiaro.
6. **Più candidati o nessuno**: non collegare a occhio. Regola prudente: importo uguale al centesimo, fornitore/beneficiario uguale, una sola possibilità, nessuna nota di credito, data compatibile. Il resto va in un elenco «da verificare» con i candidati.
7. **Non fidarsi del titolo del file**: ogni dato si legge dentro il documento (regola del progetto).

## Natura (obbligatoria in ogni elenco)
Ogni riga di un elenco di pagamenti dice la natura: stipendio (anche acconto), finanziamento soci, prestito, rimborso, pagamento fornitore, abbonamento, tributo, verbale/PagoPA, spese carta, ecc. Se non è certa: «da confermare» e si chiede.

## Quando arriva un documento nuovo
Fattura, verbale, ricevuta PagoPA, F24, cedolino: si chiede da subito «quale pagamento lo ha già pagato?» (stessa funzione, al contrario: importo e data del documento) e «a quale registrazione va collegato?». Si controllano anche i doppioni (le email e le ricevute PagoPA sono registrate due volte).

## Cose già note
- Vista di prova `movimenti_banca_senza_spiegazione`: uscite BPM dal 01/01/2026 senza nessuna fonte. È ancora rumorosa (F24 telematici, rate del mutuo n. 1788, carta Nexi non sono collegati con `movimento_id`): non usarla come allarme finché non si completano quelle fonti.
- PayPal: la funzione `paypal_estratto_documento(anno, mese)` e il pulsante «Genera estratto conto PayPal» (pagina Estratti) già associano fatture e pagamenti PagoPA.
- Se si trova un collegamento nuovo: salvarlo in `banca_collegamenti` (o nella tabella della fonte) con una migrazione in `supabase/migrations/` e scrivere in `docs/HANDOFF.md`.
- **Conto SumUp (errore del 21/11/2026)**: dal conto SumUp si pagano dipendenti, fornitori e soci, e si fanno giroconti verso BPM. Il registro del conto è `movimenti_sumup` (importo e saldo, resoconto MFNRDMC4 del 16/11/2026 caricato dal titolare), i bonifici con causale sono in `sumup_bonifici_inviati`, i riferimenti in `pagamenti_riferimenti`, i versamenti SumUp dalle API in `sumup_versamenti`. Prima di dire «mancano X euro» o «senza documento» per un versamento SumUp si guardano TUTTE queste fonti. Il saldo si calcola sommando gli importi, non leggendo la colonna `saldo` (l'ordine dentro lo stesso giorno non è sicuro). Saldo al 16/11/2026: 5.191,99 €.
- `banca_collegamenti` collega solo movimenti della banca: i pagamenti dal conto SumUp e dal conto PayPal hanno i loro collegamenti (Prima nota, `pagamenti_riferimenti`, `fatture_estere`). Non concludere «non collegato» guardando solo `banca_collegamenti`.
