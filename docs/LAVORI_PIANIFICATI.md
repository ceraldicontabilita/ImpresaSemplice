# Lavori pianificati (tappa 5 della riprogettazione, 23/11/2026)

Fotografia presa dal database il 23/11/2026 (aggiornata il 23/11/2026: `leggi-cedolini` riacceso; `cedolini-dividi` spento di nuovo, la divisione dei PDF con più dipendenti è dentro `leggi_cedolini()`, `0670`: ora **30 accesi, 26 spenti**): 56 lavori, **29 accesi** (tutti con l'ultima corsa riuscita, nessuna corsa fallita negli ultimi 3 giorni) e **27 spenti**. Nessun lavoro è stato cancellato: si ferma con `cron.alter_job(id, active := false)`.
Regola: il 14/11/2026 tutti i lavori erano spenti di proposito; da allora sono stati riaccesi solo quelli che servono ogni giorno (vedi `docs/REGISTRO_RIORDINO.md`, «Cron disattivati»). Un lavoro spento non è un errore: sotto c'è il motivo di ognuno.

## Accesi (29)

| Lavoro | Quando | Cosa fa |
|---|---|---|
| `giro-fatture` | ogni 30 s | legge i file di fattura in coda (`avvia_giro('leggi')`) |
| `drive-fatture-nuovi` | ogni 10 min | cerca su Drive le fatture nuove (`avvia_giro('nuovi')`) |
| `giro-estratti` | ogni 10 s | legge gli estratti e i PDF in coda (`avvia_estratti('leggi')`) |
| `riconosci-documenti` | ogni 5 min | riconosce il tipo di documento dal CONTENUTO |
| `posta-leggi` | ogni 5 min | scarica la posta |
| `posta-parole` | ogni 5 min | lettura a parole chiave della posta (oggetto, testo, allegati) |
| `unilav-leggi` | ogni 10 min | legge le ricevute UNILAV e aggiorna il rapporto di lavoro |
| `leggi-f24` | ogni 5 min | legge le quietanze F24 |
| `leggi-f24-modelli` | ogni 5 min | legge i modelli F24 della commercialista |
| `f24-segna-copie` | ogni giorno 05:23 | segna le copie doppie degli F24 |
| `f24-collega-banca` | ogni giorno 05:31 | collega gli F24 ai movimenti di banca |
| `cartelle-righe` | ogni ora (:17) | legge le righe delle cartelle esattoriali |
| `cedolini-ratei` | ogni 30 min | legge le quote di 13ª e 14ª nei cedolini |
| `elenco-buste-leggi` | :17 e :47 | legge l'elenco «Lista buste paga» dello studio |
| `causali-da-ricevute` | :12 e :42 | scrive la causale dei bonifici dalle ricevute della banca |
| `assegni-esatti` | ogni 15 min | aggancia gli assegni arrivati in banca |
| `carte-personali-rimborsi` | ogni 15 min | abbina i rimborsi delle carte personali |
| `collega-paypal` | ogni 15 min | collega PayPal ai movimenti di banca |
| `cassa-da-metodo` | ogni 10 min | scrive in Prima nota cassa le fatture dei fornitori «cassa» |
| `controllo-mattina` | ogni giorno 05:30 | controllo di ogni mattina (fatture ancora da pagare, addebiti diretti) |
| `incassi-pos` | ogni ora (:50) | ricalcola gli incassi POS |
| `leggi-paypal` / `paypal-sync` | ogni 15 min / ogni ora | legge e sincronizza PayPal |
| `leggi-sumup` / `leggi-sumup-versamenti` / `sumup-sync` | ogni 15 min / ogni ora | legge e sincronizza SumUp |
| `paypal-estratto-mensile` | il 5 di ogni mese, 04:20 | crea il PDF mensile PayPal con le fatture |
| `estratto-sumup-mensile` | il 5 di ogni mese, 04:30 | crea il PDF mensile SumUp |
| `estratto-nexi-mensile` | il 20 di ogni mese, 04:40 | crea il PDF mensile Nexi |

I cinque lavori mensili o giornalieri di recente creazione (`f24-*`, `paypal-estratto-mensile`, `estratto-*-mensile`) non hanno ancora una corsa nello storico perché la prima scadenza non è ancora arrivata: non è un errore.

## Spenti (27) e perché

- **Caricamenti storici finiti o fermati il 14/11/2026** (nessun bisogno di riaccenderli finché non arrivano documenti di quel tipo): `leggi-carte`, `leggi-carte-bnl`, `leggi-pos`, `leggi-pos-nexi`, `leggi-satispay`, `leggi-fatture-estere`, `movimenti-online-drive`, `riconosci-cortesia`, `inventario-pdf`, `contabilita-giro`.
- **Riordino dei file su Drive** (spenti di proposito; il titolare decide se rifarlo): `ordina-immagini`, `ordina-pulizia`, `ordina-nuovi`, `ordina-sposta`, `drive-copie-cestina`, `drive-inventario-giro`, `drive-inventario-dopo-copie`, `censimento-contenuto`, `censimento-approva`.
- **B&B** (ricariche e asporto: spenti dal 14/11/2026): `bb-asporto-scadenze`, `bb-ricariche-bonifici`, `bb-ricariche-carta`, `bb-ricariche-link`, `bb-rimborsi-sumup`.
- **Mensile da fare a mano**: `paypal-estratto-aggiorna` (rifà il PDF PayPal del 10 del mese).
- **Cedolini (RIACCESI il 23/11/2026, `0668`, su richiesta del titolare)**: `leggi-cedolini` (ultima corsa 14/11) e `cedolini-dividi` (ultima corsa 23/11 04:24 con 47 PDF ancora «da dividere» in `cedolini_da_dividere` e 37 «Libro unico del lavoro» 2014-2020 non ancora letti). Spenti nella riportata allo «stato di ieri mattina» del 23/11/2026: si riaccendono quando il titolare lo decide, con `select cron.alter_job(10, active := true)` e `select cron.alter_job(64, active := true)` (id dei lavori). Attenzione: `cedolini-dividi` carica file su Drive con lo script Apps Script; se risponde 403 si ferma anche la posta (promemoria `0549`).

## Come controllare

```sql
select jobname, active, schedule from cron.job order by active desc, jobname;
select jobname, status, start_time from cron.job_run_details d join cron.job j using (jobid) where d.start_time > now() - interval '1 day' and d.status <> 'succeeded';
```
