# Mappa dei dati: come sono collegate le tabelle

Aggiornata il 22/11/2026. Fonte: il titolare (albero dei dati) **controllato sul database vero**
(chiavi esterne in `pg_constraint` e conteggi del 22/11/2026). Dove l'albero e il database non
coincidono è scritto sotto «Differenze».

Come leggerla: `A → B` vuol dire «B punta ad A» (B ha una chiave esterna verso A).

## Radice: `documenti` (31.921 file)
Ogni PDF/XML ricevuto è una riga di `documenti` (esito: conservato 15.312, letto 10.324, scartato 6.251,
errore 33; tipo: da_classificare 11.954, fattura_xml 6.933, cedolino 4.897, cedolino_pregresso 3.571,
F24 3.025, corrispettivo_xml 1.350, 770 121, estratto_conto 69). Il titolare ha indicato 31.918: il
database ne conta 31.921 (3 in più, non spiegati). Il testo letto sta in `documenti_testo` (23.517),
la posizione su Drive in `documenti_posizioni` (47.265), il censimento del contenuto in
`censimento_contenuto` (31.883).

Tabelle che puntano a `documenti`: fatture, f24, cedolini, corrispettivi, estratti, avvisi,
cartelle_righe, pagopa_documenti, bilanci_*, carte_*, paypal_*, pos_*, sumup_*, documenti_persone,
documenti_testo, documenti_posizioni, censimento_contenuto, fatture_estere, d770_quadri e altre.

## Fatture (6.933)
- `soggetti` (503) → `fatture`; `soggetti` → `fornitori_anagrafica` (502, qui sta il **metodo di pagamento**).
- `fatture` → `fatture_righe` (41.122), `fatture_scadenze` (6.219), `fatture_iva` (9.381), `fatture_compensate` (4),
  `banca_collegamenti` (301), `prima_nota` (1.248), `assegni_fatture` (0), `pagamenti_carte_personali` (1),
  `fatture_contanti_app` (28), `fatture_emesse_decisioni` (0), `lotti` (0), `provvisori_decisioni`.
- `fatture_righe` → `magazzino_movimenti` (0), `smaltimenti` (0).
- `movimenti_banca` (13.434) → `banca_collegamenti` (la fattura pagata in banca), `partitario_stipendi`,
  `pagamenti_riferimenti`, `paypal_movimenti`, `conciliazioni_pagamenti`, `movimenti_soci`, `finanziamenti_soci`.
- `pagamenti_carte_personali` → `rimborsi_carte_personali` (2) ← `prima_nota`.
- `corrispettivi` (1.347) → `fatture_emesse_decisioni`, `corrispettivi_iva`.

## Banca e assegni
- `conti` (4) → `estratti` (53) → `movimenti_banca`; `conti` → `assegni_carnet` (0) e `assegni` (567).
- `assegni_carnet` → `assegni` → `assegni_fatture`, `assegni_riconciliazioni`, `assegni_storico`.
  `assegni` → `soggetti` (beneficiario).

## F24, tributi, cartelle
- `f24` (982) → `f24_righe` (3.777), `f24_copie` (191), `f24_ricevute_link` (182), `inps_dilazioni_rate` (32), `f24_codice_atto`.
- `avvisi` (19), `cartelle_righe` (588), `pagopa_documenti` (122): ognuno punta a `documenti`.

## Stipendi
- `cedolini` (648) → `cedolini_voci` (644), `cedolini_ratei` (981), `partitario_stipendi` (2.910).
- `partitario_stipendi` → `movimenti_banca` (il bonifico che paga).

## Personale
- `dipendenti` (55) → `documenti_persone` (2.803), `presenze` (0), `timbrature` (0), `turni` (0),
  `richieste_assenza` (0), `missioni` (0), `portale_sessioni` (0), `permessi_*`.

## Magazzino, ricette, menu
- `soggetti` → `articoli_fornitore` (10.944), `lotti`, `ordini` (0), `ordini_carrello` (0), `scorte_minime` (0).
- `nomi_nostri` (286) → `articoli_fornitore`, `ricette_ingredienti` (1.821), `produzioni_ingredienti` (0),
  `listini_righe` (999), `scorte_minime`, `schede_tecniche` (0), `smaltimenti`.
- `ricette` (244) → `ricette_ingredienti`, `prodotti` (622), `produzioni`.
- `prodotti` → `menu_ordini_righe` (3), `bb_voucher` (0), `bb_asporto_righe` (0).

## B&B
- `bb_strutture` (3) → `bb_camere` (0), `bb_ricariche` (12), `bb_voucher` (0), `bb_movimenti_wallet` (0), `bb_asporto`, `bb_rimborsi`.

## Differenze tra l'albero del titolare e il database
1. **`fatture_righe` → `lotti`**: non esiste. `lotti` punta direttamente a `fatture` (e a `soggetti`).
2. **`assegni_fatture` → `assegni` → `assegni_carnet` → `conti`**: la freccia vera è inversa:
   `assegni_carnet` → `assegni` (il carnet contiene gli assegni). `assegni_fatture` è **vuota** (0 righe):
   il legame assegno-fattura oggi passa da altre vie (per esempio la banca), non da questa tabella.
3. **`estratti` → `movimenti_banca` → `conti`**: vero, ma `conti` è il padre di entrambe (`estratti.conto_id`, `movimenti_banca.conto_id`).
4. **`documenti` ha 31.921 righe**, non 31.918.
5. Tabelle **vuote** oggi (0 righe), anche se previste: lotti, magazzino_movimenti, smaltimenti, ordini,
   scorte_minime, schede_tecniche, produzioni_ingredienti, turni, timbrature, presenze, richieste_assenza,
   missioni, portale_sessioni, assegni_carnet, assegni_fatture, fatture_emesse_decisioni, bb_camere, bb_voucher,
   bb_movimenti_wallet, bb_asporto_righe.
6. Tutti i nomi di tabella dell'albero esistono nel database.

## Come si rigenera
Le chiavi esterne si leggono con `pg_constraint` (contype = 'f'). I conteggi con `count(*)`. Le fonti dei dati
(cartelle, lettori, pagine) sono in `fonti_dati` (pagina «Da dove arrivano i dati»).
