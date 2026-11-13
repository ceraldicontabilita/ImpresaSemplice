# Registro del riordino del Drive

Registro di quanto è stato eseguito. Ogni passo ha una migrazione del database collegata. Nessun file è stato cancellato: le cartelle vuote sono state spostate nel cestino di Drive (recuperabili per 30 giorni).

## Area 01 Fatture (13/11/2026)
- Spostate in `01 Fatture`: ricevute 2019–2026 (6.760 XML), emesse 2019–2026 (23 XML), estere 2019 e 2022–2026.
- Cestinate vuote: `Fatture ricevute`, `Fatture emesse` (radice di ImpresaSemplice).
- Migrazione applicata; nessun percorso vecchio residuo.
- Restano nella vecchia `Fatture estere`: 5 PDF MongoDB e cartelle annuali duplicate create il 12/11. Da decidere.

## Area 02 Corrispettivi (13/11/2026)
- Spostate in `02 Corrispettivi`: 2023 (363), 2024 (361), 2025 (357), 2026 (228) = 1.309 XML.
- Cestinata vuota: `Corrispettivi`.
- Migrazione applicata; `corrispettivi` invariato (1.309 righe).

## Area 03 Banca e pagamenti (13/11/2026)
- Spostate: bonifici e contabili (2.171), conto anticipi (20), liste movimenti (10), carte di credito (78), POS e pagamenti elettronici (515), PagoPA (163), finanziamenti e mutui (136).
- Estratti conto per conto: Banco BPM 5462 (22), Banco BPM 5627 (10), BNL 2380 (2), BNL 3192 (14).
- Cestinata vuota: `Estratti conto` (radice).
- Migrazione applicata; nessun percorso vecchio residuo.

## Area 04 F24 e dichiarazioni (parziale)
- Spostate le cartelle dell'area 04 indicate nel menu; restano circa 305 PDF in `Documenti/F24`, molti senza data leggibile nel nome. Da completare.
- Cartella vecchia `Dichiarazioni` (`1BbIqUP0…`): il connettore Drive non la cestina più («The caller does not have permission»). La ricerca dei figli non restituisce nulla, quindi risulta vuota ma non è verificata a fondo. Da verificare dal titolare o con i permessi corretti.

## Verifica database (13/11/2026, sola lettura, progetto ImpresaSemplice)
- `drive_file`: 0 percorsi con i vecchi prefissi per Fatture, Corrispettivi e Banca; 6.783 con `01 Fatture/`, 1.309 con `02 Corrispettivi/`. I percorsi di 01 e 02 risultano quindi aggiornati.
- Le bozze `ANTEPRIMA_01_FATTURE.md`, `ANTEPRIMA_MIGRAZIONE_01.md` e `ANTEPRIMA_02_CORRISPETTIVI.md` sono ancora marcate «non applicata»: sono superate per la parte eseguita.
- Le migrazioni in `supabase/migrations/` arrivano fino a `0163`, ma l'elenco migrazioni del progetto arriva fino a `0154_prima_nota_inserisci`: le migrazioni `0155`–`0163` del repo non risultano applicate. Da verificare prima di toccare il database.

## Da fare, con decisione del titolare
- «Copie da eliminare» (19.821 PDF + 5.734 XML): non toccata. Dentro ci sono 3.571 cedolini pre-2023 che non vanno cancellati senza verifica.
- Rinomina di `File personali` in `95 File personali` e di `Copie da eliminare` in `99 Copie da eliminare`.
- Duplicati F24 e residuo di `Documenti/F24` (circa 305 PDF).
- Aree 05–08, 90, Vecchio Drive e Lavoro sul gestionale.
- Un PIN è stato condiviso in chat: il titolare dovrebbe cambiarlo. Non è riportato qui.
