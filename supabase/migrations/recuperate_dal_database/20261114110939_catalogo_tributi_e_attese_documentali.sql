-- Recuperata dal database il 22/11/2026 (supabase_migrations.schema_migrations, versione 20261114110939): applicata ma non salvata nel repository quando fu eseguita.
create table if not exists catalogo_tributi (
  famiglia text primary key,
  codici text[] not null,
  descrizione text not null,
  natura text not null check (natura in ('ritenuta','imposta','contributo','tributo locale','sanzione/interessi','credito','atto dell''ente','altro')),
  origine text not null,
  prove_attese jsonb not null,
  controlli text not null,
  fonte text not null,
  da_confermare boolean not null default true,
  aggiornato_il timestamptz not null default now()
);
comment on table catalogo_tributi is 'Per ogni famiglia di codici tributo: cosa è, da quale documento nasce, quali prove servono per dire se è dovuto, pagato bene, pagato male o in eccesso. È la guida del commercialista: i collegamenti restano candidati finché non li conferma il titolare (AGENT_RULES: nessun collegamento per solo importo, data o nome file).';

create table if not exists attese_documentali (
  id bigserial primary key,
  famiglia text not null references catalogo_tributi(famiglia),
  periodo text not null,
  attesa text not null,
  esito text not null check (esito in ('candidato','non_trovato','da_chiedere')),
  candidati uuid[] not null default '{}',
  note text,
  creato_il timestamptz not null default now(),
  unique (famiglia, periodo, attesa)
);
comment on table attese_documentali is 'Per ogni obbligazione e periodo, le prove attese e cosa risulta in archivio: candidato (file da confermare), non_trovato (prova non presente in archivio: non è un omesso pagamento), da_chiedere (richiesta al titolare o al commercialista).';
alter table catalogo_tributi enable row level security;
alter table attese_documentali enable row level security;

insert into catalogo_tributi(famiglia,codici,descrizione,natura,origine,prove_attese,controlli,fonte,da_confermare) values
('dividendi','{1035,1550,1552}','Distribuzione di utili ai soci: ritenuta a titolo d''imposta sui dividendi (1035), imposta di registro (1550) e bollo (1552) del verbale','ritenuta','Delibera dell''assemblea dei soci che distribuisce utili di un esercizio approvato',
 '[{"tipo":"verbale_delibera","descrizione":"verbale di assemblea con la distribuzione, esercizio dell''utile e importo per socio","obbligatoria":true},{"tipo":"registrazione","descrizione":"registrazione del verbale (modello 69 o ricevuta) e quietanza 1550/1552","obbligatoria":true},{"tipo":"bonifici","descrizione":"bonifici del netto ai soci, con causale dividendi o utili","obbligatoria":true},{"tipo":"f24_1035","descrizione":"quietanza F24 1035 del periodo del pagamento (entro il 16 del mese dopo il trimestre)","obbligatoria":true},{"tipo":"cupe","descrizione":"certificazione CUPE al socio entro il 16 marzo dell''anno dopo","obbligatoria":true},{"tipo":"bilancio","descrizione":"bilancio approvato da cui nasce l''utile","obbligatoria":false}]',
 'L''utile esisteva ed era distribuibile? Verbale registrato prima del pagamento? Ritenuta del 26% calcolata sul lordo e versata nel termine? Utili ante 2017 in regime transitorio: ritenuta da verificare col commercialista. Certificazione consegnata?',
 'AGENT_RULES «Soci: dividendi e ritenuta 1035»',false),
('ritenute_dipendenti','{1001,1002,1012,3802,3847,3848,1712,1713}','Ritenute IRPEF sui redditi di lavoro dipendente e assimilati, addizionali regionale e comunale trattenute, imposta sostitutiva sulla rivalutazione del TFR','ritenuta','Cedolini del mese (LUL) con le trattenute operate',
 '[{"tipo":"cedolini","descrizione":"cedolini e libro unico del mese di competenza","obbligatoria":true},{"tipo":"f24_modello","descrizione":"modello F24 del consulente paghe","obbligatoria":false},{"tipo":"quietanza","descrizione":"quietanza F24 (entro il 16 del mese dopo)","obbligatoria":true},{"tipo":"770","descrizione":"770 (quadri ST, SV, SX) che dichiara il versato","obbligatoria":true},{"tipo":"cu","descrizione":"certificazioni uniche dei dipendenti","obbligatoria":false}]',
 'Il versato coincide con le ritenute dei cedolini al centesimo? Versamento nei termini o ravveduto (sanzione 8947 dal 03/07/2023, interessi)? 770 coerente con i cedolini?',
 'AGENT_RULES «Avvisi bonari e compliance» e «Ravvedimento»',false),
('ritenute_autonomi','{1040}','Ritenute d''acconto sui compensi dei professionisti e lavoratori autonomi','ritenuta','Parcella o fattura del professionista con ritenuta, pagata',
 '[{"tipo":"fattura_parcella","descrizione":"fattura con la ritenuta indicata","obbligatoria":true},{"tipo":"pagamento","descrizione":"pagamento del netto (il mese del pagamento fissa il mese del 1040)","obbligatoria":true},{"tipo":"quietanza","descrizione":"quietanza F24 1040","obbligatoria":true},{"tipo":"cu_770","descrizione":"CU lavoro autonomo e 770","obbligatoria":true}]',
 'La ritenuta versata coincide con quella delle fatture pagate nel mese? Versata nel mese giusto? Compenso pagato nell''anno e certificato?',
 'AGENT_RULES «Ritenute 1040»',false),
('iva_periodica','{6001,6002,6003,6004,6005,6006,6007,6008,6009,6010,6011,6012,6013,6099}','Versamenti IVA periodici (mensili 6001-6012), acconto di dicembre (6013) e saldo annuale (6099)','imposta','Liquidazione periodica IVA dai registri',
 '[{"tipo":"lipe","descrizione":"LIPE del trimestre (periodo e importo da versare o a credito)","obbligatoria":true},{"tipo":"registri_iva","descrizione":"registri IVA e fatture del periodo","obbligatoria":true},{"tipo":"quietanza","descrizione":"quietanza con il codice del mese e l''anno","obbligatoria":true},{"tipo":"dichiarazione_iva","descrizione":"dichiarazione IVA annuale","obbligatoria":true}]',
 'Il versamento corrisponde al saldo della LIPE? Scadenza il 16 del mese dopo; pagato in ritardo con ravvedimento (sanzione e interessi nella stessa delega)? Credito riportato correttamente?',
 'AGENT_RULES «LIPE e IVA»',false),
('ires_irap','{2001,2002,2003,3800,3812,3813,4033,4034}','IRES (acconti e saldo) e IRAP (acconti e saldo) della società','imposta','Dichiarazione dei redditi della società (Redditi SC e IRAP) e bilancio',
 '[{"tipo":"bilancio","descrizione":"bilancio approvato dell''esercizio","obbligatoria":true},{"tipo":"verbale_approvazione","descrizione":"verbale dell''assemblea che approva il bilancio (da cui scade il termine)","obbligatoria":true},{"tipo":"dichiarazione","descrizione":"Redditi SC e IRAP con ricevuta di invio","obbligatoria":true},{"tipo":"f24_modello","descrizione":"F24 di saldo e acconti calcolato dal fiscalista","obbligatoria":false},{"tipo":"quietanza","descrizione":"quietanze di saldo e acconti","obbligatoria":true}]',
 'Saldo e acconti coincidono col rigo della dichiarazione? Acconti calcolati sul metodo storico? Scadenze 30/06 (o 30/07 con maggiorazione) e 30/11; compensazioni con crediti dell''anno prima?',
 'prassi fiscale generale: da confermare col commercialista',true),
('tributi_locali','{3843,3844,3845,3846,3850,3851,3852,3857,3918,3931,3944,3945,3946,TEFA,TEFN,TEFZ}','IMU, TARI e tributo provinciale (TEFA) versati al Comune con F24','tributo locale','Avviso di pagamento del Comune (TARI), visure e rendite degli immobili (IMU), delibere comunali',
 '[{"tipo":"avviso_comune","descrizione":"avviso di pagamento TARI o atto di accertamento","obbligatoria":true},{"tipo":"visura_immobili","descrizione":"visura e rendita degli immobili (IMU)","obbligatoria":true},{"tipo":"quietanza","descrizione":"quietanza F24 con codice, comune e anno","obbligatoria":true},{"tipo":"autotutela_risposta","descrizione":"eventuali istanze di autotutela e risposte","obbligatoria":false}]',
 'L''importo pagato corrisponde all''avviso al centesimo (acconto e saldo)? Immobile intestato alla società e posseduto nel periodo? Pagato oltre la scadenza (sanzione)? Duplicati con gli intestati a persone fisiche da tenere separati.',
 'prassi generale: da confermare col commercialista',true),
('inps_dm10','{DM10,DMRA,CXX,COS,COC,COSI}','Contributi INPS dei dipendenti (DM10/UniEmens), gestione separata e rateazioni','contributo','Elaborazione paghe del mese (UniEmens/DM10) e comunicazioni INPS',
 '[{"tipo":"uniemens_dm10","descrizione":"denuncia mensile e riepilogo contributi","obbligatoria":true},{"tipo":"quietanza","descrizione":"quietanza o archivio INPS dei versamenti","obbligatoria":true},{"tipo":"durc","descrizione":"DURC e regolarità contributiva","obbligatoria":false},{"tipo":"avviso_addebito","descrizione":"avvisi di addebito, note di rettifica e piani di rateazione","obbligatoria":false}]',
 'Il versato coincide con il totale dei cedolini? Note di rettifica INPS applicate? Rata della dilazione puntuale?',
 'AGENT_RULES «Ravvedimento» e archivio INPS',false),
('sanzioni_interessi','{8901,8902,8904,8906,8907,8918,8926,8947,8948,8949,8950,8952,1989,1990,1991,1993,1994,1998,7085,9001,9002}','Sanzioni da ravvedimento, interessi, avvisi bonari e rateazioni','sanzione/interessi','Pagamento tardivo (ravvedimento) o comunicazione dell''Agenzia (avviso bonario, compliance)',
 '[{"tipo":"obbligazione_originaria","descrizione":"il tributo originario non pagato o pagato in ritardo","obbligatoria":true},{"tipo":"lettera_ente","descrizione":"lettera di compliance o avviso bonario con codice atto e anno","obbligatoria":false},{"tipo":"quietanza_con_sanzione","descrizione":"quietanza con codice sanzione e interessi nella stessa delega","obbligatoria":true},{"tipo":"dichiarazione","descrizione":"dichiarazione che porta il dovuto","obbligatoria":false}]',
 'La sanzione e gli interessi corrispondono ai giorni di ritardo (ravvedimento) o alla lettera? Il 9001 riporta codice atto e anno? Eccedenza uguale solo agli interessi legali?',
 'AGENT_RULES «Avvisi bonari e compliance», «Ravvedimento»',false),
('crediti_compensazione','{1627,1631,1655,1668,1671,1699,1701,1702,1703,1704,6099,6494,6781,6782,6817,6869,6897,6917,6918}','Crediti usati in compensazione nell''F24 (IVA, ritenute, altri crediti)','credito','Dichiarazione o comunicazione da cui nasce il credito (IVA annuale, Redditi, 770)',
 '[{"tipo":"dichiarazione_origine","descrizione":"dichiarazione che genera il credito, con ricevuta di invio","obbligatoria":true},{"tipo":"f24_compensazione","descrizione":"F24 con il credito a compensazione","obbligatoria":true},{"tipo":"visto_conformita","descrizione":"visto di conformità se il credito supera la soglia","obbligatoria":false}]',
 'Il credito esisteva e non è già stato usato? F24 a saldo zero: nessun addebito atteso. Credito oltre soglia con visto?',
 'AGENT_RULES «Quietanza e pagamento» (compensazioni a saldo zero)',true),
('registro_atti','{1550,1552,1551,1553}','Imposta di registro e bollo su atti e verbali','imposta','Atto registrato (verbale, contratto)',
 '[{"tipo":"atto","descrizione":"l''atto registrato (verbale, contratto)","obbligatoria":true},{"tipo":"richiesta_registrazione","descrizione":"modello 69 o richiesta telematica","obbligatoria":true},{"tipo":"quietanza","descrizione":"quietanza dell''imposta","obbligatoria":true}]',
 'L''atto registrato è identificabile (numero di registrazione, data)? Pagata entro il termine?',
 'AGENT_RULES «Soci: dividendi»',false)
on conflict (famiglia) do update set codici=excluded.codici, descrizione=excluded.descrizione, natura=excluded.natura, origine=excluded.origine, prove_attese=excluded.prove_attese, controlli=excluded.controlli, fonte=excluded.fonte, da_confermare=excluded.da_confermare, aggiornato_il=now();