#!/usr/bin/env bash
# Controlli automatici del sito (24/11/2026): gli stessi di ogni modifica su GitHub. Esce con errore se qualcosa non va.
# Uso dalla cartella del progetto: bash strumenti/controlla.sh   (serve node con il pacchetto playwright e python3)
set -u
cd "$(dirname "$0")/.."
KO=0
passo() { echo; echo "== $1"; }
passo "1. public/ allineato con src/"
node strumenti/costruisci_sito.js --controlla || KO=1
node strumenti/genera_schede_pagine.js --controlla || KO=1
node strumenti/genera_mappa_gestionale.js --controlla || KO=1
node docs/strumenti/prova_fatture_emesse.js || KO=1
node docs/strumenti/prova_scadenza_copia.js || KO=1
node docs/strumenti/prova_ritenute.js || KO=1
node docs/strumenti/prova_ritenute_quote.cjs || KO=1
node docs/strumenti/prova_fatture_estere.js || KO=1
node docs/strumenti/prova_da_pagare.js || KO=1
node docs/strumenti/prova_paypal.js || KO=1
node docs/strumenti/prova_registri_pos.js || KO=1
node docs/strumenti/prova_missioni_presenze.js || KO=1
node docs/strumenti/prova_hr_collegamenti_js.cjs || KO=1
node docs/strumenti/prova_formati_visivi.js || KO=1
node docs/strumenti/prova_assegni_riconciliazione.cjs || KO=1
node docs/strumenti/prova_riscossione_esito_manuale.mjs || KO=1
node docs/strumenti/prova_recupero_originali.cjs || KO=1
node docs/strumenti/prova_lettura_xml_storage.cjs || KO=1
node docs/strumenti/prova_ordini_unita.cjs || KO=1
(cd public && python3 -m http.server 8790 >/dev/null 2>&1 &) ; sleep 1
node docs/strumenti/prova_produzione_ricetta.js || KO=1
node docs/strumenti/prova_ristampa_archivio.js || KO=1
node docs/strumenti/prova_stampa_lotto.js || KO=1
node docs/strumenti/prova_cassa_pasticceria.cjs || KO=1
node docs/strumenti/prova_cassa_config_db.cjs || KO=1
node docs/strumenti/prova_magazzino_canonico.js || KO=1
node docs/strumenti/prova_magazzino_tablet.js || KO=1
node docs/strumenti/prova_allergeni_canonici.js || KO=1
node docs/strumenti/prova_missioni_browser.js || KO=1
node docs/strumenti/prova_collegamenti_browser.js || KO=1
node docs/strumenti/prova_protocollo.js || KO=1
node docs/strumenti/prova_originali_collegati.cjs || KO=1
passo "2. errori JavaScript in tutte le pagine (dati pieni, vuoti, in errore)"
for m in pieno vuoto errore; do echo "- dati: $m"; MODO=$m node docs/strumenti/scansione_errori_pagine.js || KO=1; done
passo "3. impaginazione a sei larghezze e comandi responsive"
node docs/strumenti/prova_fluida.js index.html 390,768,840,1024,1280,1600 || KO=1
node docs/strumenti/prova_rifinitura_grafica.js || KO=1
node docs/strumenti/audit-card-390.cjs || KO=1
passo "4. pagine fuori dal gestionale (portale, banco, albergatore)"
for p in portale banco albergatore ingressi; do echo "- $p"; node docs/strumenti/pagine_esterne/$p.js || KO=1; done
pkill -f "http.server 8790" 2>/dev/null
echo; if [ "$KO" = 0 ]; then echo "TUTTI I CONTROLLI SUPERATI"; else echo "ATTENZIONE: ci sono controlli falliti"; fi
exit $KO
