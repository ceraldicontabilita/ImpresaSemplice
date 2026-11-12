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
- Eccedenza da interessi: accettata solo se non supera gli interessi legali dalla scadenza al versamento
  più la tolleranza di 50 centesimi o del 3%. Mai in difetto. **Da decidere con il titolare (vedi sotto).**
- Codici di ravvedimento (da `codici_ravvedimento.py`): sanzioni 8901–8953; interessi erario 1989–1994;
  interessi locali 1507–1512. I codici di interesse si sommano al tributo, non sono uno scarto.
- Sola lettura: nessuna pagina scrive pagamenti, saldi o stati.

## Scaletta (una pagina alla volta, ognuna con i dati veri)
1. **Tributi per codice e periodo** — dovuto (770), versato (quietanze), residuo, stato per riga.
   Dati: `tributi_quietanze_per_codice` (fatta, migrazione 0032), `controllo_770`.
   Stato: parziale — manca il dovuto da modello F24 e il calcolo dello scarto.
2. **Scarto e ravvedimento** — per ogni riga: dovuto, pagato, scarto, interessi cumulati, eccedenza
   con il codice tributo (1989–1994, 8901–8953). Stato: da fare.
3. **Scadenzario** — scadenze in arrivo per tributo, fattura e cartella, con giorni rimanenti. Stato: da fare.
4. **Fascicoli** — un fascicolo per posizione (avviso, piano, cartella) con documenti e stato del pezzo peggiore.
   Stato: da fare.
5. **Cartelle esattoriali** — richiede un lettore dei PDF di Agenzia Riscossione. Stato: da fare, per ultimo.

## Documenti che mi servono (per popolare le pagine)
- Per il punto 2 (dovuto da modello): **i modelli F24 2024 e 2025** (copie di sportello o export del Cassetto
  fiscale «Modelli F24 presentati»). Senza, il dovuto viene dalla dichiarazione 770, con meno dettaglio.
- Per il punto 2 (ravvedimento): le **quietanze di ravvedimento 2024 e 2025** (già in archivio: 316 quietanze),
  e la conferma di quali sono i codici da usare per interessi e sanzioni dal registro ufficiale.
- Per il punto 3 (scadenzario): i **piani di pagamento e gli avvisi** dell'Agenzia, se ci sono.
- Per il punto 5 (cartelle): i **PDF delle cartelle** esattoriali ricevute.

## Da decidere con il titolare
1. La tolleranza di 50 centesimi o del 3% sull'eccedenza da interessi: la teniamo come nel vecchio gestionale,
   o la togliamo come chiede la regola sul centesimo?
2. Per il 2025 non ci sono modelli F24 nel database: il dovuto viene dalla dichiarazione 770 o dal commercialista?
