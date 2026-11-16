# Anteprima: 02 Corrispettivi (applicata il 13/11/2026)

Stato: **applicata il 13/11/2026** (verificata sul database lo stesso giorno, vedi `REGISTRO_RIORDINO.md`). Il testo sotto resta come storico dell'anteprima.

## 1. Come entrano i corrispettivi nel database

Per i file già letti, il database non ha bisogno del passaggio da «00 DA LEGGERE»: il sistema li riconosce dall'ID Drive, che non cambia quando si sposta una cartella.

- **File nuovi:** il titolare li mette in `00 DA LEGGERE`. Il sistema li registra in `drive_file` (stato `da_leggere`), li legge e crea le righe in `corrispettivi` e `corrispettivi_iva`.
- **File già letti:** sono in `drive_file` con l'ID Drive e il percorso in `spostato_in`. Spostare la cartella cambia solo il percorso registrato (`spostato_in`), non rilegge il file.
- **Doppioni:** la tabella `corrispettivi` ha la chiave unica (dispositivo, numero di chiusura). Una chiusura già presente non viene inserita due volte, anche se ricaricata.

Quindi lo spostamento in `02 Corrispettivi` non fa rileggere nulla e non crea duplicati.

## 2. Cosa si sposta

| Oggi (Drive) | Domani (Drive) | File (da `drive_file`) |
|---|---|---|
| `ImpresaSemplice/Corrispettivi/2023` | `ImpresaSemplice/02 Corrispettivi/2023` | 363 |
| `ImpresaSemplice/Corrispettivi/2024` | `ImpresaSemplice/02 Corrispettivi/2024` | 361 |
| `ImpresaSemplice/Corrispettivi/2025` | `ImpresaSemplice/02 Corrispettivi/2025` | 357 |
| `ImpresaSemplice/Corrispettivi/2026` | `ImpresaSemplice/02 Corrispettivi/2026` | 228 |

Totale: 1.309 XML. La cartella `Corrispettivi` contiene solo queste quattro cartelle annuali.

Le cartelle annuali si spostano intere. La cartella radice `Corrispettivi` resta, vuota, fino a conferma.

## 3. Migrazione dei percorsi (applicata il 13/11/2026)

```sql
-- Bozza: NON eseguire senza approvazione del titolare.
do $$
declare residui int;
begin
  update public.drive_file set spostato_in = regexp_replace(spostato_in, '^Corrispettivi/', '02 Corrispettivi/') where spostato_in like 'Corrispettivi/%';
  update public.cartelle_drive set percorso = regexp_replace(percorso, '^Corrispettivi', '02 Corrispettivi') where percorso like 'Corrispettivi%';
  select count(*) into residui from public.drive_file where spostato_in like 'Corrispettivi/%';
  if residui > 0 then raise exception 'residui: %', residui; end if;
end $$;
```

Il blocco fa rollback da solo se resta anche un solo percorso vecchio.

## 4. Controlli

Prima: contare su Drive i file per anno e confrontarli con la tabella (363, 361, 357, 228).
Dopo: il totale in `drive_file` deve restare 1.309, e il totale in `corrispettivi` deve restare invariato (ricalcolato per anno).

## 5. Cosa non cambia

- `corrispettivi` e `corrispettivi_iva` non vengono toccati.
- La regola sui dati pregressi resta: contabilità dal 2026, il resto è storico.
- Febbraio 2026 è chiuso per ristrutturazione: nessun corrispettivo atteso.
