# Posta: parole chiave da cercare, leggere e salvare (proposta del 21/11/2026)

**Stato: PROPOSTA, da confermare dal titolare. Nulla è ancora costruito.**

## Perché
Il tirocinio di Murolo era nella posta ma il gestionale non lo sapeva. Oggi la lettura della posta (`supabase/functions/posta-leggi`):
- prende **solo i mittenti** dell'elenco `mittenti_attendibili` (circa 20 indirizzi);
- scarica **solo gli allegati PDF e XML** in «00 DA LEGGERE»;
- **non salva né l'oggetto né il testo** del messaggio (`posta_letti` ha solo identificativo, mittente, numero di allegati, data);
- il mittente delle mail del tirocinio (studio Ferrantini, indirizzo principale) è nell'elenco ma **spento**; il promotore del tirocinio (DA.DIF. Consulting) non c'è.

I dati importanti stavano nel **testo** della mail (date UNILAV, retribuzione), non solo negli allegati.

## Proposta: regole nel database, non un altro script
Non serve un nuovo programma Google: la lettura della posta usa già IMAP, e Gmail via IMAP accetta la stessa ricerca di Gmail (`X-GM-RAW`). Si fa così:
1. Tabella `posta_regole` (parola o frase, area, che cosa fare): `leggi_testo` (salva oggetto e testo), `scarica_allegati`, `avvisa` (mette in un elenco «Posta da leggere» del gestionale con il motivo).
2. Tabella `posta_messaggi`: mittente, data, oggetto, testo, regole che sono scattate, allegati scaricati, stato (da leggere / letto / collegato a persona o pratica).
3. `posta-leggi` cerca **per parola chiave in oggetto, testo e nome dell'allegato, da qualunque mittente**, oltre ai mittenti attendibili. Mai cancella, mai sposta, mai etichetta (resta in sola lettura).
4. Pagina «Posta da leggere»: i messaggi scattati, con il motivo («perché è qui: tirocinio»), il testo, gli allegati su Drive, e il pulsante «collega a una persona / pratica». Il titolare decide: niente scritture automatiche.
5. Le parole si aggiungono da una pagina semplice (una riga per parola), senza toccare il codice.

## Elenco di partenza (da correggere)
**Personale**: tirocinio, tirocinante, UNILAV, comunicazione obbligatoria, proroga, assunzione, cessazione, dimissioni, licenziamento, convenzione, progetto formativo, registro presenze, infortunio, malattia, certificato medico, busta paga, cedolino, TFR, CU, 770.
**Fisco e riscossione**: cartella esattoriale, intimazione, avviso bonario, accertamento, rateizzazione, rottamazione, ravvedimento, cassetto fiscale, F24, delega, sollecito, diffida, decreto ingiuntivo, pignoramento, Agenzia delle Entrate-Riscossione, DURC, DM10, INAIL, INPS.
**Contratti e utenze**: disdetta, rinnovo, scadenza, polizza, assicurazione, canone, locazione, noleggio, contratto, bolletta.
**Verbali e tributi locali**: verbale, contravvenzione, preavviso, PagoPA, TARI, IMU, COSAP.
**Banca e finanziamenti**: mutuo, finanziamento, rata, fido, estratto conto, addebito, SDD.
**Legale**: PEC, atto giudiziario, notifica, citazione, ricorso.

## Domande al titolare (una alla volta)
1. L'elenco va bene o vuoi togliere/aggiungere parole?
2. Per quali parole vuoi **anche gli allegati** (tutte, o solo Personale, Fisco, Verbali)?
3. Il testo delle mail resta nel database del gestionale (accesso solo agli utenti ammessi): va bene?
