# Anteprima: tabella delle destinazioni e spostamento area 01 Fatture

Stato: **bozza, non applicata**. Né il database né Drive sono stati modificati da questo documento. Le cartelle nuove sono già state create su Drive (scheletro); i file non sono stati spostati.

## 1. Cosa resta da fare, in ordine

1. Il titolare approva la mappa della sezione 2.
2. Si applica la migrazione della sezione 4 (una volta approvata).
3. Si sposta l'area `01 Fatture`, un sottoinsieme alla volta, verificando il database dopo ogni passo.
4. Solo dopo il controllo: le altre aree, una per volta.

## 2. Mappa delle destinazioni (area 01)

| Oggi (Drive) | Domani (Drive) | File |
|---|---|---|
| `ImpresaSemplice/Fatture ricevute/<anno>` | `ImpresaSemplice/01 Fatture/Ricevute/<anno>` | 6.760 XML, anni 2019–2026 |
| `ImpresaSemplice/Fatture emesse/<anno>` | `ImpresaSemplice/01 Fatture/Emesse/<anno>` | 23 XML (2022: 1, 2023: 3, 2025: 19) |
| `ImpresaSemplice/Documenti/Fatture estere/<anno>` | `ImpresaSemplice/01 Fatture/Estere/<anno>` | 42 PDF, anni da verificare |

Conteggi dal database (`drive_file`, cioè i file letti dal sistema):
- Fatture ricevute: 2019: 837 · 2020: 148 · 2021: 669 · 2022: 739 · 2023: 891 · 2024: 1.110 · 2025: 1.315 · 2026: 1.051. Totale: 6.760.
- Fatture emesse: 2022: 1 · 2023: 3 · 2025: 19. Totale: 23.

Note:
- Le 4 fatture emesse dentro `Anno 2023` vanno confrontate con quelle in `Fatture emesse/2023` prima dello spostamento. Se identiche, non si spostano: restano da decidere.
- Le fatture emesse del database (68 in tutto) non sono tutte su Drive: le 45 mancanti non si spostano, perché non sono su Drive.
- Le copie doppie di `Fatture ricevute` (2025 e 2026) restano dove sono finché non si confrontano.

## 3. Controlli prima e dopo lo spostamento

Prima:
- contare su Drive i file di ogni anno e confrontarli con i conteggi della sezione 2;
- verificare che `01 Fatture/Ricevute/<anno>` esista per ogni anno (creata nello scheletro).

Dopo:
- nel database, nessun `spostato_in` di `drive_file` deve puntare alla vecchia cartella;
- il totale dei file per anno deve restare uguale;
- nessun file deve restare fuori dalle cartelle nuove.

## 4. Bozza di migrazione (NON applicata)

Da applicare solo dopo l'approvazione. Aggiorna i percorsi già registrati nel database, senza cancellare nulla:

```sql
-- Bozza: NON eseguire senza approvazione del titolare.
begin;

-- Ricevute: i file già letti dal sistema
update public.drive_file
   set spostato_in = regexp_replace(spostato_in, '^Fatture ricevute/', '01 Fatture/Ricevute/')
 where spostato_in like 'Fatture ricevute/%';

-- Emesse
update public.drive_file
   set spostato_in = regexp_replace(spostato_in, '^Fatture emesse/', '01 Fatture/Emesse/')
 where spostato_in like 'Fatture emesse/%';

-- Mappa delle cartelle: percorso -> ID della cartella su Drive
update public.cartelle_drive
   set percorso = regexp_replace(percorso, '^Fatture ricevute', '01 Fatture/Ricevute')
 where percorso like 'Fatture ricevute%';

update public.cartelle_drive
   set percorso = regexp_replace(percorso, '^Fatture emesse', '01 Fatture/Emesse')
 where percorso like 'Fatture emesse%';

-- Controllo: deve tornare 0 righe con il vecchio percorso
select count(*) as residui_vecchi
  from public.drive_file
 where spostato_in like 'Fatture%' and spostato_in not like '01 Fatture/%';

commit;
```

Il `commit` finale va eseguito solo se il `select` di controllo dà 0. In caso contrario si annulla con `rollback`.

## 5. Cosa succede se non si fa

- Il sistema, rileggendo i file, ricrea le cartelle vecchie con gli stessi nomi (il meccanismo della sezione 1 di `VERIFICHE_DRIVE.md`).
- Il database continua a puntare ai percorsi vecchi: la vista dei documenti non trova più i file.
