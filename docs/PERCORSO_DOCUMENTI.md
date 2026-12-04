# Percorso dei documenti

## Dove sono i file

| Elemento | Dove si verifica |
| --- | --- |
| File caricati attraverso Archivio originali e lettori che scrivono nello stesso deposito | Supabase Storage, bucket privato `archivio-originali`. La pagina [Archivio originali](../public/archivio-originali.html) consulta la vista autorizzata `archivio_originali`. |
| Documenti pregressi mancanti in Storage | Google Drive è una fonte di solo recupero. Il riferimento storico resta in `documenti_posizioni.drive_id`. La copia recuperata viene salvata e verificata in Supabase Storage. |
| Dati estratti, relazioni, stati e riconciliazioni | Database Supabase del progetto ImpresaSemplice. Le tabelle del dominio conservano i risultati della lettura e i collegamenti. |
| Provenienza e lettore previsti per un dato | Pagina «Da dove arrivano i dati» e tabella `fonti_dati`. |

## Come si lavora

1. Recepisci il documento attraverso il caricamento previsto, la posta o il lettore della fonte già in uso.
2. Identifica il tipo e i dati dal testo o dall’immagine dell’originale. Registra l’impronta, la provenienza e l’esito di lettura.
3. Usa il lettore e la registrazione previsti per la categoria. Fattura, prova di pagamento, movimento e scrittura contabile conservano le proprie identità.
4. Verifica che il record punti all’originale corretto e che «Apri» o «Scarica» recuperino il file. Un riferimento presente richiede questa prova.
5. Se manca un file, controlla il deposito, le provenienze collegate, la posta acquisita e le code di lettura prima di richiederlo.

Le fatture XML e ZIP si possono caricare nella pagina Fatture. Il lettore `fatture-carica` salva gli originali nel bucket. Anche il caricamento dedicato degli estratti BPM usa lo stesso deposito. Le fatture provenienti da altri canali conservano i propri riferimenti.

## Passaggio dai lettori Drive a Storage

Il 2 dicembre 2026 sono stati disattivati `drive-fatture-nuovi`, `giro-fatture` e `giro-estratti`. Le definizioni restano in `cron.job` per un eventuale ripristino. Le code Drive erano senza file da leggere ed entrambi i lettori della posta avevano acquisito allegati reali in Storage. Le pagine operative aprono solo le copie verificate in Storage. Gli identificativi Drive restano come provenienza e consentono di risalire al documento nel registro; non sono indirizzi di apertura o scaricamento.

Per completare il passaggio di un flusso a Storage, confronta gli originali per impronta, mantieni i collegamenti e verifica l’apertura dal gestionale con un account ammesso. Controlla poi che il lettore sostitutivo acquisisca e colleghi una nuova prova. La copertura si misura per singolo documento e per flusso.

## Copia degli originali pregressi

Il lavoro temporaneo `originali-drive-verso-storage` prende i documenti dalla coda `documenti_originali_storage`. Mantiene gli ID e le posizioni esistenti. La copia si considera verificata quando il file in Storage è leggibile e coincide per SHA-256 e dimensione con il documento censito. Il lavoro si spegne a fine coda. I casi `da_verificare` richiedono un originale accessibile o un riscontro sull’impronta.

Gli originali disponibili sul PC possono essere recuperati tramite la modalità guidata in Archivio originali. Il browser confronta impronta e dimensione con il documento censito. Il lavoro temporaneo rilegge l'oggetto in Storage e aggiorna il collegamento dopo la verifica.

Il recupero privato riusa `archivia-originali-drive`: consulta impronta e dimensione nel registro, accetta i byte originali o una copia temporanea firmata del connettore, carica senza sovrascrivere e rilegge il file da Storage. Un testo XML è utilizzabile solo se riproduce esattamente impronta e dimensione registrate. Nessun recupero genera fatture, pagamenti o scritture nuove.

## Nuovi documenti ricevuti per posta

I due lettori della posta salvano gli allegati nel deposito privato di Storage. La coda `posta_storage_inbox` fa leggere PDF, fatture XML e P7M ai lettori già in uso e conserva la provenienza. Le schermate di Posta ed Estratti aprono le copie associate con un accesso autorizzato. La prova su PDF e XML già censiti ha riscontrato il collegamento al documento esistente, senza nuove righe contabili.

## PDF mensili generati dal gestionale

I cron mensili di PayPal, Nexi e SumUp conservano i PDF nel deposito privato. Il gestionale collega il documento in Estratti dopo avere riletto e verificato l’originale. Le versioni precedenti si conservano nell’archivio.

La copia dei file di Supabase Storage si verifica a parte rispetto al backup del database.
