# ImpresaSemplice: istruzioni per ogni nuova chat

**Rispondi sempre in italiano**, con frasi brevi e semplici: il titolare legge dal telefono.

Il lavoro non riparte da capo: tutto quello che è stato fatto è salvato nel database, su Drive e nei file `docs/`. Prima di qualsiasi azione:
1. apri `docs/INDICE.md`: dice quali file sono in uso e quali sono storici;
2. leggi `docs/HANDOFF.md` (il passaggio di consegne unico) e segui la sua sezione 0 «Come iniziare» per gli altri file da leggere;
3. verifica lo stato con le query indicate nel passaggio di consegne;
4. riprendi dalle cose da fare indicate lì, senza rifare le analisi già fatte.

Regole che non si cambiano:
- mai `drop`, `delete`, `truncate`, `revoke` sul database (la conferma non arriva sul telefono e il connettore si blocca);
- ogni modifica al database va salvata anche in `supabase/migrations/`;
- le domande per il titolare vanno in `promemoria_titolare` e in `docs/PROMEMORIA_APERTI.md`;
- da un ramo non si cancella: il titolare cancella i rami a mano su GitHub;
- i titoli dei file non si leggono mai: ogni dato si legge dentro il PDF;
- **vietato classificare, spostare o rinominare un file guardando solo il titolo (titolare, 19/11/2026)**: il tipo di documento si decide solo dal contenuto letto (testo, o immagine se il testo manca). Se il contenuto non è stato letto, il file resta dov'è e si segna «da leggere». Il nome del file si scrive dal contenuto (tipo, data, soggetto, numero, importo), così chi guarda solo il nome non sbaglia. Censimento in `censimento_contenuto` (vista `censimento_confronto`); dettagli in `docs/CENSIMENTO_CONTENUTO.md`;
- **estratti: sempre il PDF (titolare, 20/11/2026)**: quando il titolare chiede un estratto (banca, carta Nexi, PayPal, SumUp, POS) si danno sempre il PDF originale o il link al Drive, non solo un riassunto. Nel gestionale c'è la sezione «Estratti» (`#/s3/estratti-tutti`, vista `estratti_documenti`): per società e mese crescente, con «Scarica». Un PDF nuovo ricevuto in chat va messo su Drive (cartella giusta) e collegato in `documenti_posizioni`;
- **la «natura» di un pagamento si legge dal documento (titolare, 20/11/2026)**: stipendio, acconto, finanziamento, prestito, rimborso si scrivono solo se la causale è letta in un documento (ricevuta della banca, estratto, lista movimenti). Le regole del sistema e i nomi nelle email «Info Bonifico» non sono una fonte. Nelle ricevute «BENEFICIARI DIVERSI» la causale è vuota: si cerca la ricevuta del singolo beneficiario. Se manca, si scrive «da confermare» e si chiede (`promemoria_titolare`). Se un dato manca nel gestionale, il parser va migliorato, non coperto con una regola;
- **prima di scrivere «senza fattura» si cercano tutte le fonti (titolare, 20/11/2026)**: non solo `fatture`, ma anche verbali e ricevute PagoPA, F24, assegni, stipendi, soci, carte, mutui. Usa la skill `associa-pagamento` e la funzione `documenti_candidati(importo, data)`;
- **Drive: l'account di servizio non può creare file** (403 «Service Accounts do not have storage quota»). I file si caricano con il connettore Drive, con lo script Apps Script del titolare (`impostazioni.drive_script_url`) o con l'OAuth; se lo script risponde 403 si ferma anche la posta (promemoria `0549`);
- le funzioni del server (Supabase Edge Functions) pubblicate vanno salvate anche in `supabase/functions/`; un lavoro pianificato si ferma con `cron.alter_job(..., active := false)`, non si cancella;
- **mai lasciare tracce inutili (titolare, 21/11/2026)**: quello che ho fatto io e che viene sostituito o non serve più (PDF vecchi, versioni superate, file di prova) lo **cestino subito su Drive** (cestino, recuperabile 30 giorni) e controllo che nel database non resti nulla che il gestionale possa rileggere e duplicare. Vale solo per file creati da me: i documenti originali del titolare non si cancellano mai. Un file generato dal gestionale (PDF mensili PayPal, Nexi, SumUp) ha una categoria sua, mappata in `cartella_di_categoria`, una cartella in `cartelle_drive` ed è nel censimento come «file generato: non leggere, non spostare» (`0556`). Quando rifai un PDF generato (`rifai`), cestina subito la versione vecchia e controlla di non lasciare due file per lo stesso mese;
- **unire senza chiedere (titolare, 19/11/2026)**: quando un lavoro è completato e provato, apri la pull request e **uniscila subito in `main`** (merge), senza aspettare «unisci». Il titolare non vuole autorizzare ogni volta. Dopo l'unione riparti il ramo da `origin/main`, avvisa che Render pubblica in pochi minuti (poi Ctrl+F5) e non cancellare i rami. Fermati solo se ci sono conflitti, controlli falliti o modifiche al database non ancora applicate e salvate;
- a fine lavoro aggiorna `docs/REGISTRO_RIORDINO.md`, fai commit e push su `main` (se la sessione ha un ramo assegnato, lavora su quello e apri una pull request) e aggiorna `docs/HANDOFF.md` (stato, da fare, data in cima) senza crearne un altro con la data nel nome.
