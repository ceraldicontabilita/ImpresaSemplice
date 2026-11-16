# Passaggio di consegne del 16/11/2026 (parte stipendi): partitario stipendi dal 2023

> Questo file è la parte sugli stipendi. Il passaggio di consegne generale del 16/11/2026 è `docs/HANDOFF_2026-11-16.md`.

Questo file serve a continuare il lavoro sugli stipendi in una chat nuova **senza ricominciare da capo**. Per tutto il resto (documenti, F24, 770, commercialista) vale ancora `docs/HANDOFF_2026-11-15.md`.

Non contiene password. Contiene pochi nomi di dipendenti, solo dove servono per capire le domande aperte.

## 1. Cosa leggere, in quest'ordine

1. Questo file, per intero.
2. `docs/REGISTRO_RIORDINO.md`, la sezione «16/11/2026 — Partitario stipendi: bonifici associati uno per uno…» (in fondo).
3. `docs/PROMEMORIA_APERTI.md`, le tre sezioni «Domande per il titolare (16/11/2026 …)».
4. `docs/HANDOFF_2026-11-15.md` solo per le regole generali (sezione 4) e per gli altri lavori.

## 2. Cosa vuole il titolare

Il partitario degli stipendi dal 1° gennaio 2023 a oggi, **certo**: ogni cedolino letto sul PDF (mai dal titolo del file), ogni bonifico associato a un solo dipendente con un riferimento salvato.

Regole date dal titolare, da non cambiare:
- **Dovuto del mese = netto stampato sul cedolino + acconto trattenuto in busta** (voce 000306 «Recupero acconto»).
- Se c'è il cedolino definitivo si usa quello, non la stampa di controllo.
- Le liquidazioni di fine rapporto contano nel netto del mese di cessazione.
- Per Valerio e Vincenzo contano anche le paghe di dicembre 2022 (mensile e tredicesima); i bonifici partono da gennaio 2023.
- I bonifici con causale «conciliazione/transazione» si collegano al verbale di conciliazione e non sono stipendio; la differenza resta tra gli acconti.
- Ogni bonifico va associato singolarmente e deve avere un riferimento salvato.
- L'elenco «Bonifici Dipendenti» incollato il 16/11/2026 (464 righe, 2021-2025) è certo e corretto.

## 3. Dove sta ogni cosa

| Oggetto | A cosa serve |
|---|---|
| `partitario_stipendi` | una riga per cedolino (`tipo = 'cedolino'`) e per bonifico (`tipo = 'acconto'`); `escluso = true` per ciò che non è stipendio (prestiti, utili, conciliazioni); `importo_firmato` per i netti negativi |
| `partitario_stipendi_saldo` (vista) | dare = netto dei cedolini, avere = bonifici non esclusi. **Non somma l'acconto trattenuto**: il «dovuto» del titolare si calcola aggiungendo la voce 000306 letta dal testo del cedolino |
| `pagamenti_riferimenti` | un riferimento per ogni bonifico: codice della banca (MB…), ricevuta, causale, avviso della banca, riga dell'elenco del titolare, `certezza` |
| `conciliazioni_sindacali`, `conciliazioni_pagamenti` | i 7 verbali CISAL del 06/12/2023 e i bonifici collegati |
| `cedolini`, `documenti_testo` | cedolini letti e testo dei PDF |
| `voci_mese_certificate`, `cedolini_certificati` | netti letti dai LUL e dai cedolini, con il segno «stampa provvisoria» |
| `periodi_lavoro`, `unilav_letti` | assunzioni, cessazioni, proroghe |
| `movimenti_banca`, `movimenti_banca_mb`, `ricevute_bonifico_mb` | estratti conto, codici MB dei movimenti e delle ricevute |

Migrazioni di oggi: `0207`–`0216` (cedolini e LUL 2023-2026), `0217` (bonifici, conciliazioni, riferimenti), `0218` (elenco del titolare, tabella `elenco_bonifici_titolare`), `0219` (risposte del titolare). `0220` (conto SumUp). `0221` (strumento di riassociazione). `0222`-`0224` (Excel e tabella incollata, saldi). `0225`-`0226` (LUL 2022 e Excel completo). `0227`-`0229` (storico 2018-2022, bonifici solo in banca, promemoria). `0230`-`0238` (pagamenti Excel 2023-2025, prestiti e date, Hewage e Thalwattage, cedolini storici dalla cartella Drive, dipendenti nuovi, netti letti sulle immagini, dicembre 2018). `0239`-`0240` (F24 di agosto 2022, libro unico 2022). Prossimo numero libero: `0244` (le migrazioni `0241`-`0243` sono nella pull request #7).

## 4. Regole pratiche imparate oggi

- Cedolino Zucchetti: il netto è il numero seguito da «€» dopo «NETTO DEL MESE». Nei mesi di cessazione la busta ha **due pagine** e il netto è sulla seconda: se si legge solo la prima si trova zero.
- «STAMPA DI CONTROLLO» o «Elaborazione … di controllo» = provvisoria.
- Netto negativo riportato: la voce ZP9970 «Trattenuta netto negativo» del mese dopo lo recupera. Non sommare i negativi riportati.
- Bonifici «FAVORE BENEFICIARI VARI DISTINTA»: il nome non è né in estratto conto né nella ricevuta per ordinante. Si trova nell'avviso «Info Bonifico YouBusiness Web» in Gmail (mittente `no.reply.info.bonifico@tecmarketservizi.it`) o nella ricevuta per beneficiario con lo stesso codice MB. Se la distinta ha più bonifici l'avviso non dà i nomi: serve il titolare.
- In Gmail gli avvisi sono raggruppati in conversazioni: la ricerca mostra solo i 5 messaggi più vecchi, bisogna aprire la conversazione.
- Alcune descrizioni dell'estratto conto sono troncate («FAVORE» senza nome): il beneficiario è sulla ricevuta con lo stesso codice.
- `partitario_stipendi.movimento_id` è unico: se un movimento contiene più bonifici, il movimento va sulla prima riga e nelle altre resta vuoto; il collegamento completo è in `pagamenti_riferimenti.movimento_id`.
- Connettore Supabase: nessuna parola di cancellazione o di revoca, **nemmeno nei commenti** o nei testi.
- File caricati dal titolare: aprirli in una cartella nuova e vuota, tenere gli script altrove, Python con `-I`.

## 5. Da fare, in ordine

1. **Risposte del titolare** alle domande della sezione «bonifici degli stipendi» di `docs/PROMEMORIA_APERTI.md` (promemoria 31-36). In particolare: le paghe di dicembre 2022 degli altri dipendenti e le differenze grandi (Antonietta, Liuzza, Iazzetta, Vincenzo). Le domande sui bonifici dell'8/8/2023 e del 5/6/2025 sono già risolte (migrazione `0219`).
2. **Cedolini mancanti nel partitario**: Valerio e Vincenzo gennaio-aprile 2026; Valerio gennaio 2024. Cercarli su Drive e in Gmail, leggerli sul PDF, aggiungerli.
3. **Ottobre 2026**: quando arrivano i cedolini definitivi, rileggerli e sostituire i netti provvisori (LUL di controllo del 04/11/2026).
4. **Stampe di controllo**: circa 97 mesi del partitario sono ancora collegati a una stampa di controllo. Dove esiste il definitivo con un netto diverso va usato quello (oggi corretti Antonietta 12/2025 e Valerio 05/2025; già uguali gli altri controllati).
5. **Conciliazioni**: cercare i verbali firmati e i saldi di Valerio (8.000 €) e Vespa (6.000 €).
6. **Estratti conto mancanti**: secondo conto BPM (03406-000000005627) dal 2024; BNL dal 2024. Se arrivano, rifare il controllo dei bonifici.
7. **Artefatti «Bonifici…»**: leggere le scelte salvate (strumento ArtifactData, collezione `scelte`) e applicarle al partitario.
8. **Contanti**: non sono nel partitario (verbali interni di De Simone, Iacovelli; transazione Liuzza). Decidere con il titolare se registrarli.

## 6. Query per verificare lo stato all'inizio della nuova chat

```sql
-- righe del partitario e bonifici senza riferimento (atteso: 0 senza riferimento)
select count(*) filter (where tipo = 'cedolino') cedolini, count(*) filter (where tipo = 'acconto') bonifici from partitario_stipendi;
select count(*) from partitario_stipendi p where p.tipo = 'acconto' and not exists (select 1 from pagamenti_riferimenti r where r.partitario_id = p.id);
-- conciliazioni (atteso: 7 verbali, 9 bonifici collegati)
select (select count(*) from conciliazioni_sindacali) verbali, (select count(*) from conciliazioni_pagamenti) bonifici;
-- distinte «beneficiari vari» ancora senza dipendente dal 2023 (atteso: 0)
select m.id, m.data_contabile, m.importo from movimenti_banca m
where m.data_contabile >= '2023-01-01' and m.importo < -1 and m.descrizione ilike '%BENEFICIARI VARI%'
  and not exists (select 1 from pagamenti_riferimenti r where r.movimento_id = m.id);
-- pagamenti da confermare con il titolare dal 2023 (atteso: 0; quelli dello storico 2018-2022 sono da confermare per costruzione)
select dipendente, data, importo, riferimento from pagamenti_riferimenti where certezza = 'da confermare' and data >= '2023-01-01';
```

## 7. Frase da scrivere all'inizio della nuova chat

«Leggi docs/HANDOFF_2026-11-16.md e i file indicati nella sezione 1, verifica lo stato con le query della sezione 6 e riprendi dalla sezione 5. Rispondi in italiano.»

## 8. Riassociare un pagamento a un altro dipendente (migrazione `0221`)

Funzione SQL: `select public.applica_riassegnazione(<id partitario>, '<DIPENDENTE IN MAIUSCOLO>' | '__nonstip__' | '__altro__' | '__chiedere__', '<nota>');`
- Nome dipendente: cambia il dipendente del pagamento (e di `pagamenti_riferimenti`); `__nonstip__`: esclude il pagamento; `__altro__` e `__chiedere__`: solo nota.
- Ogni applicazione è registrata in `riassegnazioni_pagamenti`.
- Le scelte del titolare stanno nei 4 artefatti «Bonifici…» (collezione `scelte`, chiave = id del partitario). Leggerle con ArtifactData e applicarle con la funzione. Il 16/11/2026 c'era una sola nota (id 1674, Capezzuto 123,00: è il bonus transattivo della conciliazione, non stipendio) e nessuna riassociazione.

## 9. Regola del titolare sui nomi dei file (16/11/2026)
**I titoli dei file non si leggono e non si usano mai** per nome, mese, anno o importo: tutto si legge DENTRO il PDF (testo o immagine). I titoli servono solo come indirizzo del file. Nelle note del database non citare i titoli. I PDF «senza testo» si aprono come immagine: scaricarli (download_file_content) e aprirli con lo strumento Read.
