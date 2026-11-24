# Il percorso di un documento (tappa 4 della riprogettazione, 23/11/2026)

Un solo percorso, scritto qui e nel database (`fonti_dati`, pagina «Da dove arrivano i dati», `#/s10/fonti-dati`; 30 fonti in 9 gruppi). La regola non cambia: **il tipo di un documento si decide solo dal CONTENUTO letto, mai dal nome del file**; se il testo manca si legge l'immagine; se non è stato letto il file resta dov'è e si segna «da leggere».

## 1. Entrata
- **Posta** (Gmail): `posta-leggi` scarica tutto, `posta-parole` legge oggetto, testo e allegati a parole chiave.
- **Drive**: cartella «00 DA LEGGERE» (e le altre cartelle registrate in `cartelle_drive`); `drive-fatture-nuovi` cerca le fatture nuove.
- **API**: PayPal e SumUp (`paypal-sync`, `sumup-sync`).
- **Un file nuovo ricevuto in chat** va messo su Drive nella cartella giusta e collegato in `documenti_posizioni`.

## 2. Testo
`giro-fatture` e `giro-estratti` mettono in coda e leggono i PDF: il testo va in `documenti_testo`. Un PDF senza testo (scansione) **non si butta**: resta in `99 Copie da eliminare/Scansioni senza testo` con la nota «DA LEGGERE» in `censimento_contenuto` (`0659`) finché non è letto come immagine.

## 3. Riconoscimento dal contenuto
`riconosci-documenti` (ogni 5 minuti) decide il tipo dal testo (`documenti.tipo`, `categoria`, `sottotipo`). Il censimento `censimento_contenuto` confronta tipo letto e cartella (`docs/CENSIMENTO_CONTENUTO.md`).

## 4. Lettori per tipo (lavori pianificati: `docs/LAVORI_PIANIFICATI.md`)
Fatture e corrispettivi, estratti e movimenti di banca, F24 e quietanze, cedolini e ratei, UNILAV, cartelle e rateizzi, PayPal, SumUp, assegni, carte personali. Ogni lettore scrive nelle sue tabelle e in `fonti_dati`.

## 5. Pagine
Ogni dato si vede in una pagina e si associa agli altri dati come scritto nell'albero delle relazioni (`albero_tabelle`, `albero_relazioni`).

## Scansioni senza testo (1.254 PDF)
Lette come immagine il 23/11/2026 con l'OCR del connettore Drive, a lotti da 26: ogni file ha una nota «letto come immagine 23/11/2026: tipo; data; soggetto; numero e importo» in `censimento_contenuto.nota` (migrazioni `0660` e seguenti, file in `supabase/migrations/`). Nessun file è stato spostato, rinominato o cancellato: la cartella `99 Copie da eliminare` la svuota solo il titolare. I file «NON LETTO» (nessun testo estratto) restano da guardare a mano.
