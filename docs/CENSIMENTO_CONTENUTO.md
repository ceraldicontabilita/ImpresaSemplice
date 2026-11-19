# Censimento dei file dal contenuto (19/11/2026)

Stato: **in uso**. Regola del titolare: un file si classifica, si rinomina e si sposta **solo per quello che c'è scritto dentro**. Il titolo non conta e non si usa.

## Come funziona
1. **Censimento** (`censisci_contenuto`, cron `censimento-contenuto` ogni minuto, 1.500 documenti per giro). Per ogni documento scrive in `censimento_contenuto`:
   - `tipo_contenuto`: che cosa è, letto dal contenuto;
   - `cartella`: dove deve stare (stessa mappa della vista `drive_da_spostare`, funzione `cartella_di_categoria`);
   - `nome_nuovo`: il nome costruito dal contenuto;
   - `coerente`: vero se il contenuto conferma la categoria, falso se il testo fa pensare a un'altra, vuoto se non si può dire;
   - `nota`: il motivo.
2. **Da dove viene il dato** (mai da `nome_file`):
   - fatture e corrispettivi: dall'XML letto (tabelle `fatture`, `soggetti`, `corrispettivi`);
   - F24, cedolini, estratti conto, 770: dalle tabelle dei lettori dei PDF (`f24`, `f24_modelli`, `cedolini`, `cedolini_storici_drive`, `estratti`);
   - tutto il resto: dal testo (`documenti_testo`) con `classifica_testo(testo, null)`, dal tipo riconosciuto dai lettori (`documenti.sottotipo`) e dalle letture di riscossione, tributi locali e INPS.
3. **Confronto** (vista `censimento_confronto`): mette vicino il censimento e la posizione attuale del file originale. Stati: «a posto», «a posto, nome invariato», «da rinominare», «cartella diversa», «il testo non conferma la categoria», «copia: non si tocca», «senza cartella».
4. **Approvazione**:
   - `censimento_approva_sicuri()` (cron `censimento-approva` ogni 5 minuti): approva la rinomina quando la cartella è già giusta e il contenuto conferma il tipo;
   - `censimento_approva_spostamenti()` (a mano): approva lo spostamento quando il contenuto conferma il tipo e la cartella giusta è un'altra. Non tocca le cartelle di attesa (90, 95, 99), «Varie» e «senza anno».
5. **Esecuzione**: i censiti approvati entrano nella vista `drive_da_spostare`; il cron `ordina-sposta` (150 file al minuto) rinomina e sposta su Drive con l'account di servizio.

## Come sono fatti i nomi
`Tipo data - soggetto - numero - importo [codice].estensione`. Esempi:
- `Fattura ricevuta 2025-03-14 n. 123 - FORNITORE SRL - 1.234,56 EUR [a1b2c3].xml`
- `F24 quietanza 2022-08-22 - saldo 1.234,56 EUR - prot. … [d4e5f6].pdf`
- `Cedolino 2024-04 - COGNOME NOME [b1fef7].pdf`
- `Corrispettivi 2023-08-30 - cassa … n. 1584 - venduto 2.684,29 EUR [d2e433].xml`
- `Estratto conto Banco BPM 5462 dal 2024-01-01 al 2024-03-31 [….].pdf`

- `Bonifico inviato 2025-01-15 - a FORNITORE SRL - 5.000,00 EUR [e5f2a2].pdf` (da `bonifici_elenco`, funzione `censimento_nomi_ricchi`, `0382`)
- `Bolletta gas o luce (Eni) 2023-09-15 - n. 2334482965 - 50,56 EUR [449f21].pdf`

Il nome può arrivare a 200 caratteri; se è più lungo si taglia a fine parola con «…» (`nome_pulito`).

Il codice tra parentesi quadre sono le prime 6 lettere dell'impronta del file: rende il nome unico e dice che il nome viene dal contenuto. L'estensione è quella del file (formato). **Il nome originale non si perde**: resta in `drive_pdf.nome` e `drive_file.nome`; il nome messo è in `titolo`.

## Che cosa NON viene toccato da solo
- copie identiche e file in «99 Copie da eliminare» e «90 Da classificare»: restano con il loro nome;
- documenti dove il testo fa pensare a un'altra categoria (`coerente = false`): vanno guardati uno a uno;
- documenti senza testo (scansioni) o senza nessuna conferma dal contenuto: restano dove sono finché non vengono letti come immagine;
- spostamenti verso «95 File personali» e atti legali: aspettano la risposta del titolare (promemoria 48).

## Query utili
```sql
-- riepilogo
select stato, count(*) from censimento_confronto group by 1 order by 2 desc;
-- file in una cartella diversa da quella che dice il contenuto
select tipo_contenuto, cartella_attuale, cartella, nota, drive_id from censimento_confronto where stato = 'cartella diversa';
-- documenti dove il testo non conferma la categoria
select tipo_contenuto, cartella, nota, drive_id from censimento_confronto where stato = 'il testo non conferma la categoria';
-- coda ed errori
select count(*) from drive_da_spostare;
select drive_id, errore_spostamento from drive_pdf where errore_spostamento is not null;
-- fermare tutto (senza cancellare)
select cron.alter_job((select jobid from cron.job where jobname = 'censimento-approva'), active := false);
```
Per tornare al nome originale di un file: mettere `approvato_il = null` nella riga di `censimento_contenuto` e rinominare con il valore di `drive_pdf.nome`.

## Script per Drive con Gemini
File `strumenti/drive_censimento_gemini.gs` (Apps Script). Serve per quello che il gestionale non riesce a leggere: scansioni senza testo, immagini, file mai entrati nel database.
- Legge il **contenuto** di ogni file con Gemini (il titolo non viene inviato), sceglie la cartella dall'elenco delle cartelle esistenti e propone il nome.
- Scrive tutto nel foglio «Censimento Gemini» (nome originale, cartella prima, tipo letto, cartella giusta, nome nuovo, sicurezza, motivo).
- Rinomina e sposta solo se la sicurezza è almeno 0,85; altrimenti scrive «DA GUARDARE» e lascia il file dov'è. Non cancella mai.
- Salta i file già rinominati dal gestionale (nome che finisce con `[abc123].pdf`) e le cartelle «00 DA LEGGERE», «Copie identiche», «File metadato».

Installazione (titolare, una volta): script.google.com › Nuovo progetto › incollare il file › Impostazioni progetto › Proprietà script › `GEMINI_API_KEY` (da aistudio.google.com/apikey) › eseguire `prova` (3 file, non tocca niente) › poi `avvia` (lavora da solo ogni 10 minuti; `ferma` lo spegne).

**Da fare dopo che lo script ha lavorato**: leggere il foglio «Censimento Gemini» e allineare il database (`drive_pdf.spostato_in`, `titolo`), perché il gestionale non vede gli spostamenti fatti dallo script.
