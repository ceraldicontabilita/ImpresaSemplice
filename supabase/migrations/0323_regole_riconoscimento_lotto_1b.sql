-- 0323: regole del motore di riconoscimento (lotto 1b): affinamenti per Entratel, Finanziamenti, PEC e Utenze. 18/11/2026.
-- Solo inserimenti e aggiornamenti di regole (tabella regole_riconoscimento, vedi 0322). Nessuna parola di cancellazione.

-- correzioni a regole esistenti
update public.regole_riconoscimento set data_re = $r$Inviato: \w+ (\d{1,2} \w+ \d{4})$r$
 where categoria = 'PEC e comunicazioni' and pattern = $r$^Serial ID: \w{3}-\d{2}-\d{4}$r$;
update public.regole_riconoscimento set data_re = $r$(\d{1,2} \w+ \d{4}) alle ore$r$
 where categoria = 'PEC e comunicazioni' and pattern = $r$^\d{2}/\d{2}/\d{2}, \d{2}:\d{2} Gmail - ACCETTAZIONE:$r$;
update public.regole_riconoscimento set data_re = null, periodo_re = $r$Torino, (\w+ \d{4})$r$
 where categoria = 'Utenze' and pattern = $r$RAI-Radiotelevisione italiana Spa$r$;

insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, data_re, importo_re, numero_re, periodo_re, extra_re)
select v.* from (values
 ('F24 - ricevute Entratel', 15, $r$^Esito versamento unificato - F24 Il pagamento telematico con protocollo .* ha effettuato l.addebito richiesto$r$,
   'esito F24: addebito effettuato dalla banca', $r$ del (\d{2}/\d{2}/\d{4}) $r$, null, $r$protocollo (\d+) prog$r$, null, $r$ABI (\d{5})$r$),
 ('Finanziamenti e mutui', 9, $r$^Filiale \S+ Finanziamento n\. \d+/\d+ Data .* tramite EUR [0-9.,]+ INTERESSI CAPITALE EUR [0-9.,]+$r$,
   'mutuo: avviso di addebito della rata (solo interessi o formato a colonne)', $r$Data (\d{2}/\d{2}/\d{4})$r$, $r$CAPITALE EUR ([0-9.,]+) ADDEBITO$r$, $r$Finanziamento n\. (\d+/\d+)$r$, $r$RATA N\. (\d+) SCADENTE$r$, $r$tramite EUR ([0-9.,]+) INTERESSI$r$)
) as v(categoria, ordine, pattern, sottotipo, data_re, importo_re, numero_re, periodo_re, extra_re)
where not exists (select 1 from public.regole_riconoscimento x where x.categoria = v.categoria and x.pattern = v.pattern);

insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, data_re, importo_re, extra_re)
select v.* from (values
 ('PEC e comunicazioni', 15, $r$^Ricevuta di avvenuta consegna Il giorno \d{2}/\d{2}/\d{4}$r$, 'PEC: ricevuta di avvenuta consegna (testo della ricevuta)', $r$Il giorno (\d{2}/\d{2}/\d{4})$r$, null, $r$il messaggio "(.{3,100}?)" proveniente$r$),
 ('PEC e comunicazioni', 16, $r$^Ricevuta di accettazione Il giorno \d{2}/\d{2}/\d{4}$r$, 'PEC: ricevuta di accettazione (testo della ricevuta)', $r$Il giorno (\d{2}/\d{2}/\d{4})$r$, null, $r$il messaggio "(.{3,100}?)" proveniente$r$),
 ('PEC e comunicazioni', 85, $r$^Serial ID: .* Oggetto: CONSEGNA:$r$, 'PEC: ricevuta di avvenuta consegna (stampa)', $r$Inviato: \w+ (\d{1,2} \w+ \d{4})$r$, null, $r$Oggetto: CONSEGNA: (.{3,100}?) Allegati$r$),
 ('PEC e comunicazioni', 86, $r$^Serial ID: .* Oggetto: ACCETTAZIONE:$r$, 'PEC: ricevuta di accettazione (stampa)', $r$Inviato: \w+ (\d{1,2} \w+ \d{4})$r$, null, $r$Oggetto: ACCETTAZIONE: (.{3,100}?) Allegati$r$),
 ('PEC e comunicazioni', 81, $r$^\d{2}/\d{2}/\d{2}, \d{2}:\d{2} Gmail - CONSEGNA:$r$, 'PEC: ricevuta di avvenuta consegna (stampa da Gmail)', $r$(\d{1,2} \w+ \d{4}) alle ore$r$, null, null),
 ('PEC e comunicazioni', 82, $r$^\d{2}/\d{2}/\d{2}, \d{2}:\d{2} Gmail - POSTA CERTIFICATA:$r$, 'PEC: messaggio di posta certificata (stampa da Gmail)', $r$(\d{1,2} \w+ \d{4}) alle ore$r$, null, null),
 ('PEC e comunicazioni', 130, $r$^ESITO DELLA SPEDIZIONE$r$, 'spedizione postale: esito (raccomandata)', null, null, null),
 ('PEC e comunicazioni', 140, $r$^InfoCert Servizio Assistenza Clienti Richiesta Nuova Password$r$, 'Legalmail: richiesta di nuova password', null, null, null),
 ('PEC e comunicazioni', 150, $r$^Ricevuta di Protocollo \(D\.P\.R\. n\. 445/2000\)$r$, 'ricevuta di protocollo (Ministero dello Sviluppo Economico)', null, null, null),
 ('PEC e comunicazioni', 160, $r$^(<VEC>|<MADD>)$r$, 'ricevuta postale (codici VEC di una raccomandata)', null, null, null)
) as v(categoria, ordine, pattern, sottotipo, data_re, importo_re, extra_re)
where not exists (select 1 from public.regole_riconoscimento x where x.categoria = v.categoria and x.pattern = v.pattern);

insert into public.regole_riconoscimento (categoria, ordine, pattern, sottotipo, data_re, importo_re, periodo_re)
select v.* from (values
 ('Utenze', 5, $r$^Enel Energia .* Roma ?\d{2}/\d{2}/\d{4} Oggetto: Bentornato$r$, 'Enel Energia: lettera di ripristino del contratto', $r$Roma ?(\d{2}/\d{2}/\d{4}) Oggetto$r$, null, null),
 ('Utenze', 90, $r$^NGOM Stampa A4 Page 1 of 1 Scheda Ordine Di Lavoro$r$, 'scheda ordine di lavoro (linea telefonica)', null, null, null),
 ('Utenze', 100, $r$Condizioni per le offerte Easy Pay$r$, 'condizioni dell''offerta e mandato di addebito (Easy Pay)', null, null, null),
 ('Utenze', 110, $r$VODAFONE OMNITEL$r$, 'bollettino pagato: Vodafone (testo OCR)', null, $r$^([0-9.,]+) \d{12} VODAFONE$r$, null),
 ('Utenze', 120, $r$WIND TELECOMUNICAZIONI$r$, 'bollettino pagato: Wind (testo OCR)', null, $r$^([0-9.,]+) \d+ CAI-SUC$r$, null),
 ('Utenze', 130, $r$RICHIESTA RETTIFICA FATTURAZIONE$r$, 'ABC Napoli: richiesta di rettifica della fatturazione', null, null, null),
 ('Utenze', 140, $r$^Allegato 4C - Modello di Accordo di pagamento parziale$r$, 'accordo di pagamento parziale (utenza)', null, null, null),
 ('Utenze', 150, $r$^AUT\. DB/SISB/G \d+ DEL \d{2}/\d{2}/\d{4}$r$, 'bolletta: pagina del bollettino postale', $r$DEL (\d{2}/\d{2}/\d{4})$r$, null, null),
 ('Utenze', 160, $r$^Consorzio Idrico Terra di Lavoro .* MODULO RICHIESTE$r$, 'modulo richieste del consorzio idrico', null, null, null),
 ('Utenze', 170, $r$ALLEGATO ECONOMICO MERCATO LIBERO LUCE$r$, 'contratto luce: allegato economico (offerta)', $r$OFFERTA VALIDA FINO AL (\d{2}/\d{2}/\d{4})$r$, null, null),
 ('Utenze', 180, $r$^Infrastrutture e Reti Italia Customer Engagement$r$, 'e-distribuzione: comunicazione sul contatore o sulla connessione', null, null, null),
 ('Utenze', 190, $r$^NA/ST D \d+ ABCON .*Oggetto: Canone Radiotelevisivo$r$, 'canone RAI: comunicazione', $r$NAPOLI, (\d{2}/\d{2}/\d{4})$r$, null, null),
 ('Utenze', 200, $r$^PROMECO AZIENDA SPECIALE$r$, 'certificato di taratura dei contatori (Promeco)', null, null, null),
 ('Utenze', 210, $r$^Rinnova il tuo Importo [0-9.,]+ € abbonamento di musica$r$, 'abbonamento musica d''ambiente: rinnovo', null, $r$Importo ([0-9.,]+) €$r$, null)
) as v(categoria, ordine, pattern, sottotipo, data_re, importo_re, periodo_re)
where not exists (select 1 from public.regole_riconoscimento x where x.categoria = v.categoria and x.pattern = v.pattern);
