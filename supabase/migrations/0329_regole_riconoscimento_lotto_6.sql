-- 0329: regole del motore di riconoscimento (lotto 6): gli ultimi documenti singoli ("Da verificare", File personali, Auto e noleggio). 18/11/2026.
-- Solo inserimenti. Nessuna parola di cancellazione. Dai documenti personali si registra solo il tipo, mai i dati della persona.

-- 1) File personali (due categorie, stesse regole)
insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, data_re, importo_re, numero_re, periodo_re, extra_re)
select c.categoria, v.ordine, v.pattern, v.sottotipo, v.data_re, v.importo_re, v.numero_re, v.periodo_re, v.extra_re
from (values ('File personali - altri intestatari'), ('File personali - Michele Ceraldi')) as c(categoria)
cross join (values
 (300, $r$VIA PIETRO CASILLI .{0,40}NOTA INFORMATIVA Milano, \d{2}/\d{2}/\d{4}$r$, 'banca: nota informativa di un''operazione (disposizione di pagamento)', $r$NOTA INFORMATIVA Milano, (\d{2}/\d{2}/\d{4})$r$, null, null, null, null),
 (301, $r$Utente: \w+ dati relativi all.anno \d{4} del contribuente$r$, 'Agenzia delle Entrate: dati del contribuente per anno (atti registrati)', null, null, null, $r$all.anno (\d{4}) del contribuente$r$, null),
 (302, $r$MyDHL API .*DOM From :$r$, 'etichetta di spedizione (corriere)', null, null, null, null, null),
 (303, $r$SSN-MIN SALUTE$r$, 'tessera sanitaria (copia)', null, null, null, null, null),
 (304, $r$^In caso di mancato recapito restituire a: SORGENIA.*PREAVVISO DI INTERRUZIONE DELLA FORNITURA$r$, 'Sorgenia: preavviso di interruzione della fornitura', $r$ Milano, (\d{2}/\d{2}/\d{4}) \d+ OGGETTO$r$, null, null, null, null),
 (305, $r$^ATTO DI TRANSAZIONE TRA$r$, 'atto di transazione (bozza o copia)', null, null, null, null, null),
 (306, $r$^BOZZA CONTRATTO DI APPALTO$r$, 'bozza di contratto di appalto', null, null, null, null, null),
 (307, $r$^Cassetto fiscale personale di .*Ricerche tributi F24$r$, 'Cassetto fiscale: ricerca dei tributi F24 (personale)', null, null, null, null, null),
 (308, $r$^Comune di Mondragone Provincia di (Caserta|CE) .*(COMPUTO METRICO|RELAZIONE TECNICA)$r$, 'Comune di Mondragone: computo metrico o relazione tecnica', null, null, null, null, null),
 (309, $r$^Data: \d{2}/\d{2}/\d{4} - n\. T\d+ - Richiedente:$r$, 'visura catastale (planimetria del fabbricato)', $r$^Data: (\d{2}/\d{2}/\d{4})$r$, null, $r$ - n\. (T\d+) -$r$, null, null),
 (310, $r$Segue Visura storica per immobile$r$, 'visura storica catastale per immobile', $r$^Data: (\d{2}/\d{2}/\d{4})$r$, null, $r$Visura n\.: (T\d+)$r$, null, null),
 (311, $r$^DELEGA PER LA PRESENTAZIONE TELEMATICA DI PRATICHE$r$, 'delega per la presentazione telematica di pratiche', null, null, null, null, null),
 (312, $r$^ESTREM I D I PRESEN$r$, 'IMU: estremi di presentazione della dichiarazione (Comune)', null, null, null, null, null),
 (313, $r$Ti trovi in: Riepilogo Data:$r$, 'Agenzia delle Entrate: pagina del Territorio (riepilogo)', $r$Riepilogo Data: (\d{2}/\d{2}/\d{4})$r$, null, null, null, null),
 (314, $r$Via Santa Brigida.*Fattura n\.$r$, 'fattura di un professionista (studio di via Santa Brigida)', $r$Fattura n\. \S+ del (\d{1,2} \w+ \d{4})$r$, null, $r$Fattura n\. (\S+) del$r$, null, null),
 (315, $r$Via Santa Brigida n\.\d+ - Telef\.$r$, 'documento di un professionista (studio di via Santa Brigida)', null, null, null, null, null)
) as v(ordine, pattern, sottotipo, data_re, importo_re, numero_re, periodo_re, extra_re)
where not exists (select 1 from public.regole_riconoscimento x where x.categoria = c.categoria and x.pattern = v.pattern);

-- 2) Da verificare e Auto e noleggio
insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, data_re, importo_re, numero_re, periodo_re, extra_re)
select v.* from (values
 ('Da verificare', 10, $r$Primo trimestre \d+\.\d+ manca ass\.$r$, 'appunti del titolare: controlli mancanti sul trimestre', null, null, null, null, null),
 ('Da verificare', 20, $r$COMUNT DI TIAFOU$r$, 'testo illeggibile (da leggere come immagine)', null, null, null, null, null),
 ('Da verificare', 30, $r$Lato Via Bakù$r$, 'avviso di ingresso e parcheggio (Carabinieri)', null, null, null, null, null),
 ('Da verificare', 40, $r$^AFservitech SRL .* OFFERTA Alla c\.a\.$r$, 'offerta del fornitore: arredi (AFservitech)', $r$Ns\. rif\.: \S+ del (\d{2}/\d{2}/\d{4})$r$, null, $r$Ns\. rif\.: (\S+) del$r$, null, null),
 ('Da verificare', 50, $r$^Ceraldi Group S\.r\.l\. in persona del Sig\. Vincenzo Ceraldi Napoli Egr\.gi Avv\.ti$r$, 'lettera della società agli avvocati', null, null, null, null, null),
 ('Da verificare', 51, $r$Spett\.le TeamSystem S\.p\.a$r$, 'lettera della società a TeamSystem', null, null, null, null, null),
 ('Da verificare', 52, $r$^Ceraldi Group (S\.r\.l|Srl) Piazza Carità$r$, 'lettera della società (carta intestata)', null, null, null, null, null),
 ('Da verificare', 60, $r$VERBALE DI ASSEMBLEA Addi$r$, 'verbale di assemblea della società', null, null, null, null, null),
 ('Da verificare', 70, $r$^Ceraldi Michele Piazza Nazionale \d+ Napoli Spettabile Publiservizi$r$, 'lettera al consorzio idrico (Publiservizi)', null, null, null, null, null),
 ('Da verificare', 80, $r$^Ceraldi Michele Polstrada Mondragone$r$, 'e-mail: Polstrada di Mondragone', null, null, null, null, null),
 ('Da verificare', 90, $r$^CODICE CLIENTE: \d+ RAGIONE SOCIALE: CERALDIGROUP SRL$r$, 'ordine del fornitore (carnet virtuale)', $r$DATA CONSEGNA RICHIESTA: (\d{2}/\d{2}/\d{4})$r$, null, null, null, null),
 ('Da verificare', 100, $r$Via Santa Brigida.*Fattura n\.$r$, 'fattura di un professionista (studio di via Santa Brigida)', $r$Fattura n\. \S+ del (\d{1,2} \w+ \d{4})$r$, null, $r$Fattura n\. (\S+) del$r$, null, null),
 ('Da verificare', 101, $r$Via Santa Brigida n\.\d+ - Telef\.$r$, 'documento di un professionista (studio di via Santa Brigida)', null, null, null, null, null),
 ('Da verificare', 110, $r$^Comunità Educativa a dimensione familiare$r$, 'lettera di una comunità educativa alla scuola', null, null, null, null, null),
 ('Da verificare', 120, $r$^Credo che cosi proporzionata hai tutti gli ingombri$r$, 'messaggio sulle misure minime e gli ingombri', null, null, null, null, null),
 ('Da verificare', 130, $r$Data: \d{2}/\d{2}/\d{4} - n\. T\d+ - Richiedente:$r$, 'visura catastale (planimetria del fabbricato)', $r$^Data: (\d{2}/\d{2}/\d{4})$r$, null, $r$ - n\. (T\d+) -$r$, null, null),
 ('Da verificare', 140, $r$^DATI AZIENDALI GASTRODOMUS$r$, 'dati aziendali del fornitore (Gastrodomus)', null, null, null, null, null),
 ('Da verificare', 150, $r$^DocuSign Envelope ID:$r$, 'documento firmato con DocuSign', null, null, null, null, null),
 ('Da verificare', 160, $r$^ger s€$r$, 'testo illeggibile (da leggere come immagine)', null, null, null, null, null),
 ('Da verificare', 170, $r$^Giunta Regionale della Campania Direzione Generale per le Risorse Strumentali$r$, 'Regione Campania: comunicazione della direzione risorse strumentali', null, null, null, null, null),
 ('Da verificare', 180, $r$^GODITI LA PARTENZA CON GLI SCONTI EASY PARKING$r$, 'promozione di un parcheggio (Easy Parking)', null, null, null, null, null),
 ('Da verificare', 190, $r$^Lei Italy Template per annullamento richieste di porting$r$, 'modulo di annullamento della portabilità del numero', null, null, null, null, null),
 ('Da verificare', 200, $r$^MONALS SRLS VIA EDUARDO ASTUTI$r$, 'dati d''impresa di un fornitore (Monals)', null, null, null, null, null),
 ('Da verificare', 210, $r$^QR CODE - PARTITA IVA$r$, 'QR code con i dati d''impresa di un fornitore', $r$Data generazione QR-Code: (\d{1,2} \w+ \d{4})$r$, null, null, null, null),
 ('Da verificare', 220, $r$^Rendiconto annuale per il \d{4} Foglio n\.$r$, 'rendiconto annuale (testo in parte illeggibile)', null, null, null, $r$Rendiconto annuale per il (\d{4})$r$, null),
 ('Da verificare', 230, $r$^RIFERIMENTI UTILI SERVIZIO ASSISTENZA$r$, 'assicurazione Genertel: riferimenti utili della polizza', null, null, null, null, null),
 ('Da verificare', 240, $r$Relazione tecnica n\. NT\w+$r$, 'relazione tecnica di un intervento di assistenza', $r$Data richiesta (\d{2}/\d{2}/\d{4})$r$, null, $r$Relazione tecnica n\. (NT\w+)$r$, null, null),
 ('Da verificare', 250, $r$^Serena Notebook Top$r$, 'servizio di assistenza o garanzia (Serena Notebook)', $r$validità (\d{2}/\d{2}/\d{4})$r$, null, null, null, null),
 ('Da verificare', 260, $r$^somministrazione Certificazione valida$r$, 'certificato sanitario europeo (copia)', null, null, null, null, null),
 ('Da verificare', 270, $r$^Spett\.le ChefLine - Marchio Eurodet Professional$r$, 'lettera a ChefLine (Eurodet)', null, null, null, null, null),
 ('Da verificare', 280, $r$^Spett\.Le Italforni Waico$r$, 'lettera a Italforni Waico', null, null, null, null, null),
 ('Da verificare', 290, $r$ai fini della registrazione a MyAnpal$r$, 'istruzioni per la registrazione a MyAnpal', null, null, null, null, null),
 ('Auto e noleggio', 20, $r$^[^[:alnum:]]{10,}$r$, 'testo illeggibile (da leggere come immagine)', null, null, null, null, null)
) as v(categoria, ordine, pattern, sottotipo, data_re, importo_re, numero_re, periodo_re, extra_re)
where not exists (select 1 from public.regole_riconoscimento x where x.categoria = v.categoria and x.pattern = v.pattern);
