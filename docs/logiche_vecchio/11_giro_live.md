# Giro live del vecchio gestionale (21/11/2026)

Aperte con Chromium le 72 pagine senza parametri del vecchio gestionale (`gestionalecloud.onrender.com`), con accesso del titolare. **Sola lettura**: ogni richiesta che scrive è stata bloccata (nessuna è partita). Qui sotto, per pagina: se si apre, quante chiamate al server fa e quali (metodo GET, percorso). I dati dei clienti non sono riportati. Le schermate e i testi completi non sono nel repository.

| Pagina | Esito | Chiamate al server (GET) |
|---|---|---|
| `/admin` | aperta, rimanda a `/admin#tab=email` | `/api/admin/bank-supplier-rules`, `/api/admin/dashboard-summary`, `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/config/email-accounts`, `/api/config/parole-chiave`, `/api/documenti/upload-auto/ricevuti`, `/api/sumup/stato` |
| `/admin/batch-processor` | aperta, rimanda a `/admin/elaborazioni` | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/email-download/status` |
| `/admin/elaborazioni` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/email-download/status` |
| `/agenti` | aperta (caricamento lento), rimanda a `/agenti#tab=settori` | `/api/agenti/automazioni/stato`, `/api/agenti/cash-flow-13-settimane`, `/api/agenti/decisioni`, `/api/agenti/pipeline/stato`, `/api/agenti/proposte`, `/api/agenti/segnalazioni`, `/api/agenti/stato`, `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti` |
| `/contabilita` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/piano-conti/` |
| `/contabilita/avanzata` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/contabilita/aliquote-irap`, `/api/contabilita/bilancio-dettagliato`, `/api/contabilita/calcolo-imposte`, `/api/contabilita/disponibilita-liquide`, `/api/contabilita/statistiche-categorizzazione`, `/api/documenti/upload-auto/ricevuti` |
| `/contabilita/bilancio` | aperta | `/api/alerts/summary`, `/api/bilancio/conto-economico`, `/api/bilancio/stato-patrimoniale`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/voci-bilancio/2026`, `/api/voci-bilancio/codici-disponibili` |
| `/contabilita/budget` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/contabilita-gestionale/budget-vs-consuntivo/2026`, `/api/contabilita-gestionale/budget/2026`, `/api/documenti/upload-auto/ricevuti`, `/api/pianificazione/previsionale/scenari`, `/api/pianificazione/previsionale/simula` |
| `/contabilita/calendario` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/fiscalita/calendario/2026`, `/api/fiscalita/notifiche-scadenze` |
| `/contabilita/cespiti` | aperta | `/api/alerts/summary`, `/api/cespiti/`, `/api/cespiti/categorie`, `/api/cespiti/riepilogo`, `/api/cespiti/verifica/2026`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti` |
| `/contabilita/chiusura` | aperta | `/api/alerts/summary`, `/api/chiusura-esercizio/bilancino-verifica/2026`, `/api/chiusura-esercizio/stato/2026`, `/api/chiusura-esercizio/storico`, `/api/chiusura-esercizio/verifica-preliminare/2026`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti` |
| `/contabilita/controllo` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/contabilita-gestionale/bilancio-verifica`, `/api/documenti/upload-auto/ricevuti`, `/api/pos-corrispettivi/controllo-due-fasi`, `/api/prima-nota/controllo-mensile` |
| `/contabilita/dati-isa` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/dashboard/fascia-energia`, `/api/dati-isa/riepilogo`, `/api/documenti/upload-auto/ricevuti` |
| `/contabilita/finanziaria` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/finanziaria/summary` |
| `/contabilita/giornale` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/contabilita-gestionale/libro-giornale`, `/api/contabilita-gestionale/libro-giornale/controllo-60-giorni`, `/api/contabilita-gestionale/libro-giornale/prove-fiscali`, `/api/contabilita-gestionale/libro-mastro`, `/api/documenti/upload-auto/ricevuti` |
| `/contabilita/mutui` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/mutui/`, `/api/mutui/statistiche/dashboard` |
| `/contabilita/previsioni-acquisti` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/previsioni-acquisti/statistiche` |
| `/contabilita/revisione-utile` | aperta | — |
| `/contabilita/utile` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/pianificazione/previsionale/scenari`, `/api/pianificazione/previsionale/simula` |
| `/contabilita/verifica` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/contabilita-gestionale/bilancio-verifica`, `/api/documenti/upload-auto/ricevuti` |
| `/distinta-bonifici` | aperta | — |
| `/documenti/archivio` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/lista`, `/api/documenti/upload-auto/ricevuti` |
| `/documenti/atti` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/amministrativi`, `/api/documenti/upload-auto/ricevuti` |
| `/documenti/import` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/config-import/anno`, `/api/documenti/rapporti-lavoro/riallinea/stato`, `/api/documenti/upload-auto/jobs`, `/api/documenti/upload-auto/ricevuti` |
| `/documenti/posta` | aperta | — |
| `/fatture` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/fatture-ricevute/archivio`, `/api/fatture-ricevute/fornitori`, `/api/fatture-ricevute/omaggi/acquaviva`, `/api/fatture-ricevute/statistiche` |
| `/fatture/corrispettivi` | aperta, rimanda a `/fatture/corrispettivi#controllo=tutte` | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/corrispettivi`, `/api/documenti/upload-auto/ricevuti` |
| `/fatture/emesse` | aperta | — |
| `/fatture-estere-verifica` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/fatture-estere/affidabilita`, `/api/fatture-estere/da-verificare`, `/api/fatture-estere/verificate` |
| `/fatture/righe` | aperta | — |
| `/fornitori` | aperta, rimanda a `/fornitori#metodo=tutti` | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/suppliers/duplicati/da-decidere`, `/api/suppliers/filtered` |
| `/gestione-riservata` | aperta | — |
| `/` | aperta (caricamento lento) | `/api/alerts/cinque-del-giorno`, `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/controllo-gestione/costi-ricavi`, `/api/dashboard/aggiornamento-dati`, `/api/dashboard/fascia-energia`, `/api/dashboard/trend-mensile`, `/api/documenti/upload-auto/ricevuti`, `/api/prima-nota/stats`, `/api/scadenze` |
| `/impostazioni-ai` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/settings/anthropic`, `/api/settings/openai` |
| `/impostazioni-f24-email` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/f24-email-settings/impostazioni`, `/api/f24-email-settings/log-scansioni`, `/api/f24-email-settings/stato-sistema`, `/api/settings/gmail` |
| `/impostazioni-notifiche` | aperta | — |
| `/integrazioni` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/openapi/xbrl/status`, `/api/openapi/xbrl/storico-richieste` |
| `/integrazioni/mittenti-email` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/email-download/mittenti` |
| `/iva` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/corrispettivi/periodo`, `/api/documenti/upload-auto/ricevuti`, `/api/iva/anomalie`, `/api/iva/dashboard/2026/11`, `/api/iva/fatture`, `/api/iva/liquidazioni/2026-11`, `/api/iva/riepilogo-annuale/2026`, `/api/scadenze/iva-mensile/2026`, `/api/verifica-coerenza/confronto-iva-completo/2026` |
| `/learning-machine` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/fornitori-learning/centri-costo-disponibili`, `/api/fornitori-learning/lista`, `/api/fornitori-learning/non-classificati`, `/api/fornitori-learning/stats` |
| `/mappa-gestionale` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti` |
| `/noleggio` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/noleggio/drivers`, `/api/noleggio/fornitori`, `/api/noleggio/riepilogo-controlli`, `/api/noleggio/veicoli` |
| `/noleggio/costi` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/noleggio/veicoli` |
| `/noleggio/fascicoli` | aperta | — |
| `/noleggio/posizione` | aperta | — |
| `/noleggio/verbali` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/dipendenti`, `/api/documenti/upload-auto/ricevuti`, `/api/verbali-riconciliazione/dashboard`, `/api/verbali-riconciliazione/lista` |
| `/pagamenti-confermati` | aperta | — |
| `/prima-nota` | aperta, rimanda a `/prima-nota#sezione=cassa&periodo=mese` | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/prima-nota/cassa`, `/api/prima-nota/provvisori/conteggi`, `/api/prima-nota/stato-fonti` |
| `/prima-nota/pulizia` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti` |
| `/rapido` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/rapido/dipendenti-attivi`, `/api/rapido/ultimi-inserimenti` |
| `/riconciliazione` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti-non-associati/lista`, `/api/documenti-non-associati/statistiche`, `/api/documenti/upload-auto/ricevuti`, `/api/operazioni-da-confermare/smart/analizza`, `/api/operazioni-da-confermare/smart/banca-veloce`, `/api/operazioni-da-confermare/smart/cerca-stipendi` |
| `/riconciliazione/archivio-bonifici` | aperta, rimanda a `/riconciliazione/archivio-bonifici#tab=da_associare` | `/api/alerts/summary`, `/api/archivio-bonifici/stato-riconciliazione`, `/api/archivio-bonifici/transfers`, `/api/archivio-bonifici/transfers/count`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti` |
| `/riconciliazione/assegni` | aperta | `/api/alerts/summary`, `/api/assegni`, `/api/assegni/learning/stats-avanzate`, `/api/assegni/stats`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti` |
| `/riconciliazione/banca` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti-non-associati/lista`, `/api/documenti-non-associati/statistiche`, `/api/documenti/upload-auto/ricevuti`, `/api/operazioni-da-confermare/smart/analizza`, `/api/operazioni-da-confermare/smart/banca-veloce`, `/api/operazioni-da-confermare/smart/cerca-stipendi` |
| `/riconciliazione/coerenza-pos` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/pos-corrispettivi/controllo-due-fasi`, `/api/pos-corrispettivi/riepilogo-mensile`, `/api/pos-corrispettivi/verifica-coerenza`, `/api/sumup/riepilogo` |
| `/riconciliazione/documenti` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti-non-associati/collezioni-disponibili`, `/api/documenti-non-associati/lista`, `/api/documenti-non-associati/statistiche`, `/api/documenti/upload-auto/ricevuti`, `/api/operazioni-da-confermare/smart/analizza`, `/api/operazioni-da-confermare/smart/banca-veloce`, `/api/operazioni-da-confermare/smart/cerca-stipendi` |
| `/riconciliazione/f24` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti-non-associati/lista`, `/api/documenti-non-associati/statistiche`, `/api/documenti/upload-auto/ricevuti`, `/api/f24-analisi/tabella`, `/api/f24-riconciliazione/quietanze-banca`, `/api/operazioni-da-confermare/smart/analizza`, `/api/operazioni-da-confermare/smart/banca-veloce`, `/api/operazioni-da-confermare/smart/cerca-stipendi` |
| `/riconciliazione/movimenti-banca` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/prima-nota/indice-operazioni` |
| `/riconciliazione/pagopa` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/pagopa/cartelle`, `/api/pagopa/nature`, `/api/pagopa/ricevute`, `/api/pagopa/stats` |
| `/riconciliazione/paypal` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/paypal-api/status`, `/api/paypal-statements/bank-movements`, `/api/paypal-statements/dashboard`, `/api/paypal-statements/report`, `/api/paypal-statements/statements`, `/api/paypal-statements/transactions` |
| `/riconciliazione/regole-banca` | aperta | — |
| `/riconciliazione/stipendi` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti-non-associati/lista`, `/api/documenti-non-associati/statistiche`, `/api/documenti/upload-auto/ricevuti`, `/api/operazioni-da-confermare/smart/analizza`, `/api/operazioni-da-confermare/smart/banca-veloce`, `/api/operazioni-da-confermare/smart/cerca-stipendi` |
| `/scadenze` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/scadenze/tutte` |
| `/situazione-fiscale` | aperta, rimanda a `/situazione-fiscale/dichiarazioni` | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/fiscal/declarations` |
| `/situazione-fiscale/piano` | aperta | — |
| `/situazione-fiscale/ritenute` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/ritenute` |
| `/situazione-fiscale/tributi-per-codice` | aperta | — |
| `/strumenti` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/verifica-coerenza/completa/2026` |
| `/strumenti/commercialista` | aperta (caricamento lento) | `/api/alerts/summary`, `/api/assegni`, `/api/commercialista/alert-status`, `/api/commercialista/completezza/2026/11`, `/api/commercialista/config`, `/api/commercialista/fatture-cassa/2026/11`, `/api/commercialista/invii`, `/api/commercialista/log`, `/api/commercialista/pacchetto`, `/api/commercialista/prima-nota-cassa/2026/11`, `/api/commercialista/riepilogo/2026/11`, `/api/documenti/upload-auto/ricevuti` |
| `/strumenti/pianificazione` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/pianificazione/events` |
| `/tributi-cartelle` | aperta | — |
| `/utenti` | aperta | `/api/alerts/summary`, `/api/commercialista/alert-status`, `/api/documenti/upload-auto/ricevuti`, `/api/utenti` |
