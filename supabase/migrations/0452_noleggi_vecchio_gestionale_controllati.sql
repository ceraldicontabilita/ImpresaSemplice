-- 0452: dati dei noleggi dal vecchio gestionale, DOPO IL CONTROLLO (19/11/2026).
-- Controlli fatti sulle tabelle di appoggio (0451):
--  * Verbali: 71 numeri nel file; 54 sono già nei nostri 66. Targa e data dell'infrazione coincidono al 100%; 6 date di notifica differiscono di 1-3 giorni (teniamo le nostre, lette dalle PEC).
--    17 non sono nei nostri 66: 12 pagati con PagoPA (ricevute lette da noi, stessa data e stesso importo) e 5 aperti senza documenti.
--    Dei 25 pagamenti dichiarati, 24 sono provati da ricevute PagoPA o dalla banca; 1 non si può provare (17/12/2020, estratti BPM 2020 non disponibili).
--  * Driver: 13 periodi, nessuna sovrapposizione; 69 verbali su 70 con data cadono in un periodo e hanno lo stesso driver scritto dal file.
--  * Veicoli: confrontati con i contratti letti dai documenti e con le fatture. Si riempiono solo i campi vuoti; dove il file e i documenti non concordano NON si sovrascrive senza prova.
--    Canone GW980EP: il file dice 594,11 ma le fatture Arval 2026 sono 832,25 = 682,17 + IVA: vale 682,17.
-- Nessun drop, nessuna cancellazione.

-- 1) CONDUCENTI per periodo (13 righe; QW980EP è un errore di battitura di GW980EP e non si importa due volte)
insert into public.veicoli_conducenti (targa, conducente, dal, al, fonte, nota, creato_da)
select v.targa, v.conducente, v.dal::date, v.al::date,
       'Vecchio gestionale (Dati_noleggi_gestionale.xlsx, foglio «Driver per periodo»), caricato dal titolare il 19/11/2026. Controllo: nessuna sovrapposizione; i verbali del periodo hanno lo stesso driver nel file.',
       v.nota, 'import 19/11/2026'
from (values
 ('FR788JG','Valerio Ceraldi','2018-07-07','2022-01-06',null),
 ('FS135MG','Vincenzo Ceraldi','2018-10-11','2020-01-31','Fine: riconsegna a gennaio 2020, giorno non indicato.'),
 ('GA304TA','Vincenzo Ceraldi','2020-05-13','2021-05-20','Inizio ricavato dalla scadenza del 12/05/2021.'),
 ('GA308TA','Giuseppina Pane','2020-07-01','2021-05-20',null),
 ('GE911SC','Valerio Ceraldi','2021-03-08','2021-10-26',null),
 ('GE911SC','Marina Liuzza','2021-10-27','2023-12-26',null),
 ('GE911SC','Giuseppina Pane','2023-12-27','2024-04-30',null),
 ('GE911SC','Pool conducenti (nessun conducente fisso)','2024-05-01',null,'Nel file: «DRIVER POOL».'),
 ('GG262JA','Valerio Ceraldi','2021-07-13','2024-11-11',null),
 ('GG782PN','Vincenzo Ceraldi','2022-09-24','2025-12-04',null),
 ('GW980EP','Antonietta Ceraldi','2024-08-09',null,'Ritiro e consegna fatti da Vincenzo Ceraldi come delegato. Nel file la targa compare anche come QW980EP (errore di battitura).'),
 ('GX037HJ','Valerio Ceraldi','2025-01-11',null,null),
 ('HB411GV','Vincenzo Ceraldi','2025-12-04',null,null)
) v(targa, conducente, dal, al, nota)
where not exists (select 1 from public.veicoli_conducenti c where c.targa = v.targa and c.dal = v.dal::date and c.annullato_il is null);

-- 2) CONTRATTI: GW980EP mancava; per gli altri si riempiono solo i campi vuoti
insert into public.noleggi_contratti (targa, noleggiatore, marca_modello, numero_contratto, codice_cliente, data_inizio, canone_mensile_imponibile, stato, note)
select 'GW980EP', 'ARVAL SERVICE LEASE ITALIA SPA', 'Mazda CX-60 3.3 e-Skyactiv Homura', '2637658', 'K22018', date '2024-08-09', 682.17,
       'attivo (fatture Arval mensili di 832,25 €, pagate in banca)',
       '[Dal vecchio gestionale, controllo del 19/11/2026] Contratto 2637658, centro fatturazione K26858. Canone = 373,60 locazione + 308,57 servizi = 682,17 + IVA = 832,25 (fatture Arval 2026). Il file indica 594,11: NON usato, contraddetto dalle fatture. Ritiro e consegna fatti da Vincenzo Ceraldi come delegato. Sinistro 08/08/2026 (tamponata da Fiat Panda EZ717HR), denuncia Arval 12/08/2026. Nel file la targa compare anche come QW980EP: errore di battitura.'
where not exists (select 1 from public.noleggi_contratti where targa = 'GW980EP');

update public.noleggi_contratti set numero_contratto = coalesce(numero_contratto, '5665218'),
  note = coalesce(note, '') || ' [Vecchio gestionale, 19/11/2026] Contratto 5665218 (coincide con l''ordine 005665218). Sollecito LeasePlan 01/09/2020: 564,25 €; fine effettiva da confermare.'
 where targa = 'FR788JG' and coalesce(note, '') not like '%Vecchio gestionale, 19/11/2026%';
update public.noleggi_contratti set numero_contratto = coalesce(numero_contratto, '40254099'), data_inizio = coalesce(data_inizio, date '2018-10-11'),
  note = coalesce(note, '') || ' [Vecchio gestionale, 19/11/2026] Contratto 40254099, inizio 11/10/2018. DA CHIARIRE: la ricevuta di locazione dà fine 10/10/2019, il file dice riconsegna a gennaio 2020 (31/01/2020): non cambiato.'
 where targa = 'FS135MG' and coalesce(note, '') not like '%Vecchio gestionale, 19/11/2026%';
update public.noleggi_contratti set noleggiatore = coalesce(noleggiatore, 'PSA Renting Italia (Free2Move Lease)'), numero_contratto = coalesce(numero_contratto, '7507840825'),
  data_inizio = coalesce(data_inizio, date '2020-05-13'), data_fine = coalesce(data_fine, date '2021-05-20'),
  note = coalesce(note, '') || ' [Vecchio gestionale, 19/11/2026] Contratto 7507840825, 12 mesi, 20.000 km; inizio 13/05/2020 ricavato dalla scadenza 12/05/2021 (non letto in un documento); danni a restituzione 1.386,34 € IVA esclusa.'
 where targa = 'GA304TA' and coalesce(note, '') not like '%Vecchio gestionale, 19/11/2026%';
update public.noleggi_contratti set numero_contratto = coalesce(numero_contratto, '7507840835'), data_inizio = coalesce(data_inizio, date '2020-07-01'),
  canone_mensile_imponibile = coalesce(canone_mensile_imponibile, 399.95),
  note = coalesce(note, '') || ' [Vecchio gestionale, 19/11/2026] Contratto 7507840835, inizio 01/07/2020, canone 399,95 (dal file, non verificato su un documento). Danni extra-usura 1.852,88 € (fattura FA00085558 del 20/07/2021), insoluti SDD AM04: verificare pagamento.'
 where targa = 'GA308TA' and coalesce(note, '') not like '%Vecchio gestionale, 19/11/2026%';
update public.noleggi_contratti set noleggiatore = coalesce(noleggiatore, 'ALD Automotive Italia S.r.l.'), marca_modello = coalesce(marca_modello, 'Mazda CX-5 Diesel 2.2L 150cv 2WD 6MT Exclusive'),
  numero_contratto = coalesce(numero_contratto, '40634991'), data_inizio = coalesce(data_inizio, date '2021-03-08'),
  note = coalesce(note, '') || ' [Vecchio gestionale, 19/11/2026] Contratto 40634991 con ALD, inizio 08/03/2021 (codice cliente 41599054 già letto).'
 where targa = 'GE911SC' and coalesce(note, '') not like '%Vecchio gestionale, 19/11/2026%';
update public.noleggi_contratti set codice_cliente = coalesce(codice_cliente, 'F78224'), data_inizio = coalesce(data_inizio, date '2021-07-13'),
  km_restituzione = coalesce(km_restituzione, 39150),
  note = coalesce(note, '') || ' [Vecchio gestionale, 19/11/2026] Centro fatturazione F88724, inizio 13/07/2021, restituita l''11/11/2024 con 39.150 km. Annotazioni Arval: danni, grandine, batteria.'
 where targa = 'GG262JA' and coalesce(note, '') not like '%Vecchio gestionale, 19/11/2026%';
-- GG782PN: il file dice cessata il 04/12/2025 (sostituita dalla HB411GV). Prove: l'ultimo verbale è del 03/12/2025, la HB411GV inizia il 04/12/2025 (verbale di consegna) e le fatture Leasys 2026 sono della HB411GV. Lo stato «in corso» veniva solo dalla scadenza dell'assicurazione.
update public.noleggi_contratti set numero_contratto = coalesce(numero_contratto, '1202101854'), data_inizio = coalesce(data_inizio, date '2022-09-24'), data_fine = coalesce(data_fine, date '2025-12-04'),
  stato = case when stato like 'in corso%' then 'cessata il 04/12/2025 (sostituita dalla HB411GV)' else stato end,
  note = coalesce(note, '') || ' [Vecchio gestionale, 19/11/2026] Contratti 1202101854, 1203666378, 1203834221; cessata il 04/12/2025 e sostituita dalla HB411GV (stato «in corso» precedente: veniva dall''assicurazione valida fino al 31/10/2026, non dal contratto). Furto parziale 08/02/2023 e 01-03/12/2025.'
 where targa = 'GG782PN' and coalesce(note, '') not like '%Vecchio gestionale, 19/11/2026%';
-- GX037HJ: il modello nelle fatture ALD è BMW X1 sDrive 18d X-Line (non «BMW 230»); i canoni di 850,34 € sono pagati in banca (1.10 e 02/11/2026), quindi il contratto è attivo. Le lettere di risoluzione 2025 restano da chiarire.
update public.noleggi_contratti set marca_modello = 'BMW X1 sDrive 18d X-Line DCT', numero_contratto = coalesce(numero_contratto, '6074667'), data_inizio = coalesce(data_inizio, date '2025-01-11'),
  data_fine = coalesce(data_fine, date '2029-01-10'), canone_mensile_imponibile = coalesce(canone_mensile_imponibile, 697),
  stato = 'attivo: canoni ALD di 850,34 € pagati in banca fino al 02/11/2026; lettere di risoluzione del 17/09 e 24/11/2025 da chiarire',
  note = coalesce(note, '') || ' [Vecchio gestionale, 19/11/2026] Modello nelle fatture ALD: BMW X1 sDrive 18d X-Line DCT (prima: «BMW 230»). Contratto 6074667, 11/01/2025-10/01/2029, canone 697 + IVA = 850,34. Stato prima: «risolto per insoluti (lettere del 17/09/2025 e del 24/11/2025)». Estratto conto Ayvens del 05/12/2025: scaduto 977,24 (INR1273583 850,34 + RLR0426210 126,90) + spese recupero 97,72 = 1.074,96: verificare pagamento. Verbale Polizia Stradale SCV 0008277707 del 18/08/2026 (avviso pagoPA 300826230000901780): pagato il 23/08/2026 con pagoPA (secondo il file).'
 where targa = 'GX037HJ' and coalesce(note, '') not like '%Vecchio gestionale, 19/11/2026%';
update public.noleggi_contratti set data_inizio = coalesce(data_inizio, date '2025-12-04'), data_fine = coalesce(data_fine, date '2028-12-04'), canone_mensile_imponibile = coalesce(canone_mensile_imponibile, 917.61),
  note = coalesce(note, '') || ' [Vecchio gestionale, 19/11/2026] 36 mesi, 45.000 km, 04/12/2025-04/12/2028; canone 917,61 + IVA = 1.119,48 (come nelle fatture). Sostituisce GG782PN.'
 where targa = 'HB411GV' and coalesce(note, '') not like '%Vecchio gestionale, 19/11/2026%';

-- 3) HB411GV: il file elenca la fattura del canone di settembre (0000202611470021, 08/09/2026, 1.119,48 €), che non è nell'archivio.
--    Il file la dà «pagata» ma senza prova in banca (dopo il 17/07/2026 in banca c'è solo l'addebito del 02/11 di 1.131,68 €): resta senza pagamento citato.
insert into public.noleggi_fatture_targa (targa, numero, data, importo_targa, importo_fattura, tipo, descrizione, fonte, nota)
select 'HB411GV', '0000202611470021', date '2026-09-08', 1119.48, 1119.48, 'canone', 'CANONE LOCAZIONE HB411GV X3 xDrive 20d Msport (canone di settembre)',
       'vecchio gestionale (foglio Costi da fatture)',
       'La fattura non è nell''archivio: numero, data e importo vengono dal file del titolare. Il file la segna «pagata» ma senza prova in banca.'
where not exists (select 1 from public.noleggi_fatture_targa where targa = 'HB411GV' and numero = '0000202611470021');

-- 4) VERBALI presenti solo nel vecchio gestionale (non nel nostro elenco), con la verifica del pagamento
create or replace view public.verbali_vecchio_gestionale with (security_invoker = true) as
select coalesce(x.numero, 'avviso ' || x.codice_avviso) as numero,
       case when x.targa = 'QW980EP' then 'GW980EP' else x.targa end as targa,
       x.data_infrazione, x.notifica_pec, x.importo, x.stato as stato_nel_file, x.driver as driver_nel_file,
       x.data_pagamento as pagamento_dichiarato_il, coalesce(x.importo_pagato, x.importo) as importo_dichiarato, x.metodo,
       case
         when x.data_pagamento is null then 'nessun pagamento dichiarato'
         when exists (select 1 from public.pagopa_pagamenti_elenco p where p.verbale = x.numero and p.data_pagamento = x.data_pagamento
                        and p.importo = coalesce(x.importo_pagato, x.importo)) then 'verificato: ricevuta PagoPA letta (stessa data e importo)'
         when exists (select 1 from public.movimenti_banca m where m.importo < 0 and -m.importo = coalesce(x.importo_pagato, x.importo)
                        and m.data_contabile between x.data_pagamento - 4 and x.data_pagamento + 4) then 'verificato: movimento in banca con lo stesso importo'
         else 'non verificato: nessuna ricevuta né movimento'
       end as verifica_pagamento
from public.import_noleggi_verbali x
where not exists (select 1 from public.verbali_elenco e where e.numero = x.numero);

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-26', 'Dati noleggi dal vecchio gestionale: cosa ho importato e cosa no (19/11/2026)',
$t$Ho controllato il file «Dati_noleggi_gestionale.xlsx» prima di importarlo.
IMPORTATO (verificato): 13 periodi di conducente (nessuna sovrapposizione; 69 verbali su 70 con data cadono nel periodo giusto, con lo stesso driver); contratto GW980EP (mancava); numeri di contratto, date e codici che mancavano per gli altri veicoli (solo campi vuoti); fattura canone di settembre HB411GV (0000202611470021, 1.119,48 €).
VERBALI: 54 su 71 sono già nei nostri 66 e targa e data dell'infrazione coincidono al 100%. 17 erano nuovi: 12 pagati con PagoPA (ricevute lette da noi, stessa data e importo) e 5 aperti senza documenti (ZL20170174004, ZL20172144464, ZL20172303090, BB19140301282, ZC24180273336: formati di numero che il lettore non riconosce). Dei 25 pagamenti dichiarati, 24 sono provati da ricevute o banca; 1 no (B20124526950, 34,90 € del 17/12/2020: non ho gli estratti del 2020).
NON importato, da chiarire:
- GW980EP canone: il file dice 594,11, le fatture Arval dicono 682,17 + IVA = 832,25. Vale la fattura.
- FS135MG fine contratto: ricevuta di locazione = 10/10/2019, file = 31/01/2020. Lasciato com'era.
- GG782PN: il file dice cessata il 04/12/2025; l'ho cambiata da «in corso» a «cessata» perché l'ultimo verbale è del 03/12/2025 e la HB411GV inizia il 04/12/2025.
- GX037HJ: il file dice attivo; i canoni ALD sono pagati in banca fino al 02/11/2026, quindi l'ho messa attiva. Restano da chiarire le lettere di risoluzione del 17/09 e 24/11/2025 e l'estratto Ayvens del 05/12/2025 (1.074,96 €).
- HB411GV: il file segna «pagate» le fatture di luglio, agosto e settembre, ma in banca dopo il 17/07 c'è solo l'addebito del 02/11 (1.131,68 €). Nessuna prova di pagamento per due o tre canoni: non ho cambiato niente.
- 6 date di notifica PEC differiscono di 1-3 giorni dal file: tengo le nostre, lette dalle PEC.
Domanda: i canoni di luglio, agosto e settembre della HB411GV sono stati pagati in un altro modo (carta, altro conto)?$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Dati noleggi dal vecchio gestionale%');
