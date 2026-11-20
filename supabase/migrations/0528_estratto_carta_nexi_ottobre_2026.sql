-- 0528: estratto carta Nexi (finale 9998) con chiusura 31/10/2026, caricato dal titolare il 20/11/2026.
-- Contenuto letto dal PDF: spese 76,77 €, nessun bollo, addebito 76,77 € il 16/11/2026 (nel conto BPM c'è il movimento 13441 del 16/11/2026 da -76,77 €).
-- Gli altri 3 PDF caricati insieme (31/07, 31/08, 30/09/2026) risultano già letti con gli stessi totali: non ricaricati.
-- Il testo del PDF è stato estratto con pdftotext; il file PDF non è stato copiato su Drive da questa sessione.
with d as (
  insert into public.documenti (sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, motivo, categoria)
  select '6031f104945392e923e95b45e42c5f3d57711afad668b3e1054c4b8c03ac909e', 'da_classificare',
    'ESTRATTO CARTA NEXI 9998 - chiusura 31-10-2026 - addebito 76,77 del 16-11-2026.pdf', 'application/pdf', 102351, now(), 'letto',
    'caricato dal titolare 20/11/2026', 'Carte di credito'
  where not exists (select 1 from public.documenti where sha256 = '6031f104945392e923e95b45e42c5f3d57711afad668b3e1054c4b8c03ac909e')
  returning id
), t as (
  insert into public.documenti_testo (documento_id, testo, pagine)
  select id, $q$Milano, 31 Ottobre 2026 CERALDI GROUP S.R.L.
PIAZZA NAZIONALE 46
80143 NAPOLI NA
Gentile Cliente,
di seguito il suo estratto conto Nexi: nella prima pagina troverà subito i dati di sintesi della sua posizione e, a seguire, tutti i dettagli delle sue spese
ed eventuali comunicazioni pensate per lei.
Nexi rimane a sua completa disposizione per ogni ulteriore chiarimento.
Con i nostri migliori saluti.
QUESTO MESE HA SPESO Euro 76,77
QUESTO MESE LE SARANNO ADDEBITATI Euro 76,77
In data 16 Novembre 2026
I SUOI DATI
Codice ABI: 05034 CAB: 03406 Richiesta e gestione Carte di Credito Aziendali
C/C addebito: *********462
Codice di registrazione: 05034 0753904 Per richiedere nuove carte per i dipendenti o carte aggiuntive,
Mandato SEPA (SDD): 8000640000050340753904
contatta il Servizio Clienti Nexi al numero 02 345.444.
Limite di utilizzo mensile base: 7.500 Euro
Un operatore dedicato ti fornirà il supporto necessario.
SERVIZIO CLIENTI NEXI
Blocco Carta Informazioni e assistenza Assicurazione www.nexi.it
Con operatore 24 ore su 24 Con operatore h 8-20, lun-ven Con operatore h 8-20, lun-ven
Dall'Italia: 800 15 16 16 Servizi automatici 24 ore su 24 Dall'Italia: 800 02 01 69
(Numero Verde) (Numero Verde)
Dall'Italia: 02 345 444
Dall’estero: +39 02 34980 020 (numero soggetto atariffazione urbanasecondo l’operatore
(si accettano chiamate a carico di Nexi) telefonico utilizzato)
1 800 473 6896 Dall’estero: +39 02 34980 020
(Numero Verde Internazionale valido solo dagli USA) (si accettano chiamate a carico di Nexi)
L'Azienda ha 60 giorni di tempo dalla ricezione dell'estratto conto per sporgere eventuali reclami sulle operazioni registrate a suo debito.
Può comunque contestare eventuali operazioni non autorizzate o non correttamente eseguite nei termini e alle condizioni previste dalle disposizioni vigenti.
Mandato SEPA (SDD): identifica in modo univoco l’autorizzazione rilasciata in fase contrattuale a Nexi e alla Banca per l’addebito diretto sul suo conto corrente delle spese effettuate con la sua carta di credito
Nexi Payments SpA • Corso Sempione 55, 20149 Milano • T. +39 02 3488.1 • F. +39 02 3488.4180 • www.nexi.it • www.nexigroup.com • Reg. Imprese Milano, Monza Brianza e Lodi, Autorizzazione intendenza di Finanza di Milano
C.F. 04107060966 • Membro del Gruppo IVA Nexi P.IVA 10542790968 • REA Milano 1725898 • Capitale Sociale ¤ 140.086.201,80 i.v. • Albo IMEL art. 114-quater del D. Lgs. 385/1993 Prot. n. 3/10680/85 Rep. 3 del 26/11/85
n. 32875.7 • Società soggetta all'attività di direzione e coordinamento di Nexi SpA Imposta di bollo assolta in modo virtuale
RIEPILOGO DEI SUOI MOVIMENTI
Data Descrizione Importo in Euro
30/09/26 Debito residuo al mese precedente 0,00
Totale spese con carte a saldo 76,77
TOTALE ADDEBITO SUL SUO C/C 76,77
Debito residuo al 31/10/2026 0,00
Richiesta nuove Carte di Credito Aziendali
Per richiedere nuove carte per dipendenti o carte aggiuntive, contatta il Servizio Clienti al numero 02 345.444*.
Per inoltrare la richiesta:
1. segui la voce guida dell’IVR
2. tieni a disposizione i dati di una Carta aziendale:
- PAN (le 16 cifre della carta)
- CVV/CV2 (le 3 cifre sul retro)
3. indica “Richiesta Carta” come motivo della chiamata.
La chiamata verrà trasferita a un operatore, al quale dovrai comunicare il “Codice di registrazione” riportato nella prima pagina
dell’estratto conto, nel box “I suoi dati”, per completare la richiesta.
*Numero soggetto a tariffazione urbana secondo l'operatore telefonico utilizzato.
Milano, 31 Ottobre 2026 CERALDI GROUP S.R.L.
PIAZZA NAZIONALE 46
80143 NAPOLI NA
TITOLARE
CERALDI VINCENZO CARTA NUMERO **** **** **** 9998 A SALDO SCADENZA 09/28
DETTAGLIO DEI SUOI MOVIMENTI
Data Descrizione Importo in Euro Importo in altre valute Cambio
Anthropic San Francisco U
02/10/26 11,39 12,46 USD 0,891583
Commissione di conversione applicata da Nexi: 0,28 Euro *
Anthropic San Francisco U
02/10/26 11,19 12,25 USD 0,891742
Commissione di conversione applicata da Nexi: 0,27 Euro *
Anthropic San Francisco U
04/10/26 11,29 12,35 USD 0,891742
Commissione di conversione applicata da Nexi: 0,28 Euro *
Anthropic San Francisco U
05/10/26 11,30 12,30 USD 0,896057
Commissione di conversione applicata da Nexi: 0,28 Euro *
07/10/26 Subito Milano I 31,60
TOTALE SPESE 76,77
* Per rendere più semplici e trasparenti le informazioni, è presente anche il costo delle commissioni per le spese in valuta estera. Tutte le informazioni sulle percentuali applicate
sono disponibili sui documenti di sintesi.$q$, 3 from d returning documento_id
)
select set_config('request.jwt.claims', '{"role":"service_role"}', true), public.carica_carta_nexi(documento_id) from t;
