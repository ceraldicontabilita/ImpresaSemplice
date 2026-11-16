---
name: f24-controlli
description: Controlla un F24 (delega) passato dal titolare: legge il PDF, registra i tributi, associa le quietanze, calcola ravvedimento (sanzione e interessi), cerca i non pagati tra cartelle esattoriali, avvisi bonari, rateizzazioni e compensazioni, confronta con 770 e buste paga, salva tutto su Supabase. Usare quando il titolare passa un F24 o chiede di verificare tributi, ravvedimenti o quietanze.
---

# Controllo F24 (ImpresaSemplice)

Rispondere in italiano, frasi brevi. **Mai leggere i titoli dei file**: ogni dato si legge dentro il PDF (testo o immagine). Nessuna parola di cancellazione/revoca nelle query (il connettore si blocca). Ogni modifica al database va anche in `supabase/migrations/`.

## 1. Leggere la delega (PDF)
Estrarre: periodo e scadenza (16 del mese dopo; ritenute, INPS, addizionali), data indicata, e per ogni riga sezione (ERARIO, INPS, REGIONI, TRIB.LOCALI, INAIL), codice tributo, riferimento (mese/anno, comune, ditta), **debito e credito**, totale debito, totale credito, **saldo finale**. Controllo: debiti − crediti = saldo.

## 2. Registrare
Tabelle (RLS, lettura ammessi): `f24_deleghe` (testata), `f24_deleghe_righe`, `f24_deleghe_pagamenti` (una riga per parte pagata: quietanza, data, movimento di banca, dovuto, versato, giorni di ritardo, ravveduto), `f24_deleghe_ravvedimenti` (sanzione / interessi / tributo aggiunto con codice e importo), `f24_deleghe_confronti` (770, avvisi, buste paga, cartelle). Esempio completo: agosto 2022 (migrazione `0239`).

## 3. Associare la quietanza e controllare
`select * from public.f24_controlla_delega('<id delega>');` trova per ogni riga la quietanza in `f24_unici`/`f24_righe_uniche` (stesso codice, periodo, comune; INAIL per ditta e periodo), calcola i giorni di ritardo e confronta con il ravvedimento atteso. Collegare anche il movimento di banca («I24 AGENZIA ENTRATE PAG.TO TELEMATICO – DATA INCASSO gg/mm/aaaa»; il saldo è quello della quietanza, i crediti compensati non vanno in banca).

## 4. Regole del ravvedimento (tabelle `f24_regole_ravvedimento`, `f24_tassi_interessi`, `f24_regole_codici`)
- Sanzione sul tributo versato in ritardo (regime fino al 31/08/2024): 1–14 giorni 0,1% per giorno; 15–30 giorni 1,5%; 31–90 giorni 1,67%; oltre 90 giorni 3,75% (oltre il termine della dichiarazione 4,29% e 5%: controllare a mano). Dal 01/09/2024 la riforma cambia le percentuali: aggiornare le tabelle prima di usarle.
- Interessi: tasso legale dell'anno × giorni / 365 (366 se bisestile), sommati **dentro l'importo del tributo** (non c'è una riga separata). Verifica: `select * from public.f24_ravvedimento_atteso(importo, scadenza, data_pagamento);`
- **Erario/Regioni/Tributi locali**: sanzione in riga separata (codice 8906 per ritenute; per 3802/3848 la sanzione è calcolata sulla somma dei tributi dello stesso comune; altri codici 8907, 8904: da confermare); interessi sommati al tributo.
- **INPS (DM10) e INAIL**: sanzione e interessi sono **inclusi nell'importo versato**, nessun codice separato (confermato dal titolare il 16/11/2026): la differenza versato − dovuto non è un errore e non va chiesta alla commercialista.
- Crediti: 1631 (rimborsi 730 anticipati) e 1701 (trattamento integrativo) vanno in colonna crediti e si compensano con 1001; devono tornare con le voci delle buste paga.

## 5. Se la quietanza non si trova
Il tributo può essere stato: (a) **iscritto a ruolo / cartella esattoriale**; (b) oggetto di **avviso bonario** (tabella `avvisi`, cartella Drive «04 Tributi e contributi/Avvisi bonari e AdE»); (c) **rateizzato**; (d) **compensato con crediti** di altri codici tributo (tabelle `regole_compensazione`, `compensazioni_controllo`, `crediti_fascicoli`, `crediti_f24_fonti`); (e) versato con F24 diverso o importo cumulato. Cercare in quest'ordine prima di scrivere «non pagato». Se resta senza quietanza: `stato = 'non trovato'`, domanda per il titolare in `promemoria_titolare` e `docs/PROMEMORIA_APERTI.md`, e **spostare il PDF** nella cartella Drive dedicata («04 Tributi e contributi/F24/Modelli/<anno>»; quietanze in «…/F24/Quietanze/<anno>»; id in `cartelle_drive`).

## 6. Confronti obbligatori
- **770**: `ritenute_770_quietanze` con `valido = true` (codice+mese+anno; il 770 conferma codice e periodo, non gli importi).
- **Buste paga del mese**: 1001 = somma IRPEF trattenuta; 3802 = addizionale regionale; 3848 = addizionale comunale per comune; 1701/1631 = crediti (trattamento integrativo, rimborsi 730); DM10 = contributi azienda + lavoratore (non confrontabile con i soli contributi del lavoratore).
- **Avvisi bonari e cartelle**: tabella `avvisi` e documenti dell'Agenzia.

## 7. Dopo il lavoro
Aggiornare `docs/REGISTRO_RIORDINO.md`, commit e push sul branch indicato dalla sessione.
