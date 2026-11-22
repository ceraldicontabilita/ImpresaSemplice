-- 0600: promemoria 112 (22/11/2026). Applicata a mano nel database (id 112); qui salvata la stessa riga.
insert into promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
values (date '2026-11-23', 'Copie di cortesia cestinate il 14/11: 4 da ripristinare?',
 'Controllo del 22/11/2026 sul testo dei 41 PDF messi nel cestino di Drive il 14/11: 37 hanno la fattura già nel gestionale (da XML: stesso fornitore, numero e data o importo), quindi quanto scritto in precedenza («le 41 fatture non sono nel gestionale») era sbagliato. 4 non trovate: 2 Kimbo del 2022 (numeri 0070004598 e 0070005551), 1 del 2020 (FT 11PR) e 1 del 2025 (fornitore con partita IVA 11359591002). Vuoi che le ripristini dal cestino (recuperabili fino al 14/12/2026) e le tenga in 01 Fatture/Copie di cortesia senza XML?',
 'aperto');
