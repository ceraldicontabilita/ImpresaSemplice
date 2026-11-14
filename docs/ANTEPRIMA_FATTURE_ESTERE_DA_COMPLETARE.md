# Anteprima: fatture estere con dati non letti (14/11/2026)

Stato: **in attesa del sì del titolare**. Nessuna scrittura fatta su `fatture_estere`. I valori sotto sono **proposte lette dal testo del PDF**, da confermare: il dato mancante non è zero e l'IA propone, non scrive.

## 1. Le tre con dati non letti
| # | Fornitore | Cosa manca o è sbagliato nel database | Cosa dice il PDF (proposta) |
|---|---|---|---|
| 1 | Venditore cinese (Shenzhen), partita IVA britannica GB319456485, fattura 405-5383841-8625155 del 30/08/2019 | nome del fornitore non letto; **totale 3,00 €** | Totale **17,99 €**: imponibile 14,99 € + IVA 3,00 € applicata dal fornitore. Il 3,00 oggi nel database è l'IVA, non il totale. Nome: «ShenZhenShi QuanAnBang XinXi KeJi Co Ltd». Acquisto di un supporto per tablet. |
| 2 | Sklum Home and Deco SLU (Spagna), fattura F17-3946 del 29/04/2025 | totale e valuta non letti | Righe: 365,86 + 194,35 + 4.115,82 − 300,00 = **4.376,03 € (imponibile, euro)**. La pagina 2 con il totale e l'IVA non è nel testo letto: da verificare sul PDF. Indica la partita IVA spagnola (inversione contabile da valutare). |
| 3 | Facebook Ireland Limited, fattura FBADS-103-100598362 | numero, data e totale non letti | Numero **FBADS-103-100598362**, pagamento del **01/05/2019**, totale **6,36 €** (5,40 + 0,96), pubblicità. Nel testo: «il cliente deve liquidare l'IVA» (art. 196 direttiva 2006/112/CE): inversione contabile, servizi. Data di fattura da confermare (il PDF riporta la data del pagamento). |

## 2. Le altre tre con avviso (nessun dato mancante)
- **SumUp Limited (Paesi Bassi), fattura 1000466343 del 31/07/2026, 13,30 €**: il fornitore ha applicato l'IVA; da chiedere al commercialista (TD18 proposto).
- **Amazon EU, due note di credito dell'08/02/2024 da −327,42 € ciascuna** (numeri «PL4CJOXAEUI» e «PL4D3JOAEUI»): stesso importo e stessa data, numeri diversi. Da confermare che siano due note distinte e non la stessa duplicata; se distinte, vanno agganciate alle fatture d'origine.

## 3. Proposta (serve il sì del titolare)
1. Correggere le tre righe di `fatture_estere` con i valori della tabella (per la numero 2 dopo aver verificato il totale sul PDF).
2. Lasciare le tre con avviso così come sono, con la domanda al commercialista già registrata.
3. Nessuno spostamento di file: sono già in `01 Fatture/Estere/<anno>`.
Nota: con i cron spenti, il ricalcolo e l'aggancio dei pagamenti non partono da soli.
