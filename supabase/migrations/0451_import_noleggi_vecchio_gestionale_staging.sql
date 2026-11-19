-- 0451: dati dei noleggi dal vecchio gestionale, STAGING (19/11/2026).
-- File del titolare «Dati_noleggi_gestionale.xlsx», fogli Veicoli, Driver per periodo, Verbali (gestionale).
-- Qui i dati sono copiati tali e quali, senza toccare le tabelle di lavoro: servono per il CONTROLLO (confronto con documenti, banca e verbali già letti).
-- Solo dopo il controllo i dati verificati passano nelle tabelle vere (migrazione successiva). Nessun drop, nessuna cancellazione.
create table if not exists public.import_noleggi_veicoli (
  targa text primary key, marca text, modello text, noleggiatore text, partita_iva text, codice_cliente text, centro_fatturazione text,
  contratto text, inizio date, fine date, stato_contratto text, driver_ultimo text, canone_mensile numeric, n_periodi_driver int,
  note text, n_documenti_drive int, importato_il timestamptz not null default now());
create table if not exists public.import_noleggi_driver (
  id bigint generated always as identity primary key, targa text not null, driver text not null, dal date not null, al date, in_corso boolean not null default false,
  importato_il timestamptz not null default now());
create table if not exists public.import_noleggi_verbali (
  id bigint generated always as identity primary key, numero text, targa text, data_infrazione date, notifica_pec date, importo numeric, stato_importo text, stato text,
  driver text, importo_pagato numeric, data_pagamento date, metodo text, codice_avviso text, importato_il timestamptz not null default now());
alter table public.import_noleggi_veicoli enable row level security;
alter table public.import_noleggi_driver enable row level security;
alter table public.import_noleggi_verbali enable row level security;
do $$ declare t text; begin
  foreach t in array array['import_noleggi_veicoli','import_noleggi_driver','import_noleggi_verbali'] loop
    if not exists (select 1 from pg_policies where tablename = t and policyname = 'lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select to authenticated using ((select public.ammesso()))', t);
    end if;
  end loop;
end $$;

insert into public.import_noleggi_veicoli (targa,marca,modello,noleggiatore,partita_iva,codice_cliente,centro_fatturazione,contratto,inizio,fine,stato_contratto,driver_ultimo,canone_mensile,n_periodi_driver,note,n_documenti_drive) values
('FR788JG','Peugeot','3008 BlueHDi 130 EAT8 GT Line','LeasePlan Italia','02615080963','700913195',null,'5665218','2018-07-07','2022-01-06','cessato','VALERIO CERALDI',null,1,'Sollecito LeasePlan 01/09/2020: 564,25 €. Fine effettiva da confermare.',7),
('FS135MG','Ford','Edge 2.0 TDCI 210 CV AWD Powershift Vignale','ALD Automotive','01924961004','40546392',null,'40254099','2018-10-11','2020-01-31','cessato','VINCENZO CERALDI',null,1,'Riconsegna gennaio 2020 (giorno non indicato).',2),
('GA304TA','DS','DS7 Crossback BlueHDi 180 Grand Chic','PSA Renting Italia (Free2Move Lease)','05836290964',null,null,'7507840825','2020-05-13','2021-05-20','cessato','VINCENZO CERALDI',null,1,'12 mesi, 20.000 km. Inizio ricavato dalla scadenza 12/05/2021. Danni a restituzione 1.386,34 IVA esclusa.',5),
('GA308TA','DS','DS7 Crossback BlueHDi 180 Business','PSA Renting Italia (Free2Move Lease)','05836290964',null,null,'7507840835','2020-07-01','2021-05-20','cessato','Giuseppina Pane',399.95,1,'Danni extra-usura 1.852,88 € (fattura FA00085558 del 20/07/2021) insoluti SDD AM04: verificare pagamento. | Perizia Dekra e verbale di restituzione 20/05/2021 (PEC 21/03/2022); estratto conto PSA 18/03/2022.',11),
('GE911SC','Mazda','CX-5 Diesel 2.2L 150cv 2WD 6MT Exclusive','ALD Automotive','01924961004','41599054',null,'40634991','2021-03-08',null,null,null,null,4,'Fino a 10/2021 Valerio Ceraldi, poi Marina Liuzza, poi Giuseppina Pane, da 05/2024 pool.',3),
('GG262JA','Mazda','CX-5 2017','Arval Service Lease Italia','04911190488','F78224','F88724','1568555','2021-07-13','2024-11-11','cessato','VALERIO CERALDI',null,1,'Restituita 11/11/2024, km 39.150. Annotazioni Arval: danni, grandine, batteria.',3),
('GG782PN','Alfa Romeo','Stelvio 2.2 Turbo Diesel 190CV Sprint AT','Leasys Italia S.p.A','06714021000','1184586404',null,'1202101854','2022-09-24','2025-12-04','cessato','VINCENZO CERALDI',null,1,'Contratti 1202101854, 1203666378, 1203834221. Sostituita da HB411GV il 04/12/2025. Furto parziale 08/02/2023. | Assicurazione Leasys/Generali polizza 028305466 valida 31/10/2025-31/10/2026 (immatricolata 30/11/2021). Denuncia Leasys furto parziale 01-03/12/2025 a Napoli (paraurti, portellone, cerchio, porta, specchietto, parafango, tetto), denunciante Vincenzo Ceraldi.',9),
('GW980EP','Mazda','CX-60 3.3 e-Skyactiv Homura','ARVAL SERVICE LEASE ITALIA SPA','04911190488','K22018','K26858','2637658','2024-08-09',null,'attivo','ANTONIETTA CERALDI',594.11,1,'Ritiro/consegna fatto da Vincenzo Ceraldi come delegato. Sinistro 08/08/2026 (tamponata da Fiat Panda EZ717HR). | Denuncia sinistro Arval 12/08/2026 (testimonianza allegata).',3),
('GX037HJ','BMW','X1 sDrive 18d X-Line DCT','ALD Automotive Italia S.r.l.','01924961004','700913195',null,'6074667','2025-01-11','2029-01-10','attivo','VALERIO CERALDI',697,1,'Assicurazione ALD/Unipol polizza 230/118954410 valida 01/11/2025-30/04/2026. Estratto conto Ayvens del 05/12/2025: scaduto 977,24 (INR1273583 850,34 + RLR0426210 126,90) + spese recupero 97,72 = 1.074,96: verificare pagamento. | Verbale Polizia Stradale SCV 0008277707 del 18/08/2026 (avviso pagoPA 300826230000901780): 121,10 € entro 5 giorni, 173,00 € 6-60 gg, 347,00 € oltre; pagato il 23/08/2026 con pagoPA (ricevuta 124,60 € con commissione). Non e'' nel registro verbali: il lettore non riconosce questo formato di numero.',4),
('HB411GV','BMW','X3 xDrive 20d Msport','Leasys Italia S.p.A','06714021000','1184586404',null,'1203652735','2025-12-04','2028-12-04','attivo','VINCENZO CERALDI',917.61,1,'36 mesi, 45.000 km. Sostituisce GG782PN. Diffida Leasys del 23/06/2026: verificare saldo. | Delega art. 94 c.4-bis firmata 01/09/2025; verbale di consegna 04/12/2025 (rif. 1184586404-5020682842); polizza Generali 150001864 03/07/2026-03/07/2027.',9),
('QW980EP','Mazda','CX-60 (stessa auto di GW980EP)','Arval Service Lease Italia','04911190488','K22018',null,'2637658','2024-08-09',null,null,'ANTONIETTA CERALDI',null,1,'TARGA ERRATA: QW980EP e'' un errore di battitura (ricevuta pagoPA del verbale A25110920081 del 21/05/2025). Il veicolo reale e'' GW980EP. Registrata su indicazione del titolare del 04/10/2026.',0)
on conflict (targa) do nothing;

insert into public.import_noleggi_driver (targa,driver,dal,al,in_corso)
select targa, driver, dal::date, al::date, in_corso from (values
('FR788JG','Valerio Ceraldi','2018-07-07','2022-01-06',false),
('FS135MG','Vincenzo Ceraldi','2018-10-11','2020-01-31',false),
('GA304TA','Vincenzo Ceraldi','2020-05-13','2021-05-20',false),
('GA308TA','Giuseppina Pane','2020-07-01','2021-05-20',false),
('GE911SC','Valerio Ceraldi','2021-03-08','2021-10-26',false),
('GE911SC','Marina Liuzza','2021-10-27','2023-12-26',false),
('GE911SC','Giuseppina Pane','2023-12-27','2024-04-30',false),
('GE911SC','(DRIVER POOL)','2024-05-01',null,true),
('GG262JA','Valerio Ceraldi','2021-07-13','2024-11-11',false),
('GG782PN','Vincenzo Ceraldi','2022-09-24','2025-12-04',false),
('GW980EP','Antonietta Ceraldi','2024-08-09',null,true),
('GX037HJ','Valerio Ceraldi','2025-01-11',null,true),
('HB411GV','Vincenzo Ceraldi','2025-12-04',null,true),
('QW980EP','Antonietta Ceraldi','2024-08-09',null,true)
) v(targa,driver,dal,al,in_corso) where not exists (select 1 from public.import_noleggi_driver);

insert into public.import_noleggi_verbali (numero,targa,data_infrazione,notifica_pec,importo,stato_importo,stato,driver,importo_pagato,data_pagamento,metodo,codice_avviso)
select numero, targa, data_infrazione::date, notifica_pec::date, importo::numeric, stato_importo, stato, driver, importo_pagato::numeric, data_pagamento::date, metodo, codice_avviso from (values
('B20124526950','FR788JG','2020-10-03','2020-12-15',34.9,'CONFERMATO_OPERATORE','pagato_attesa_quietanza','Valerio Ceraldi',34.90,'2020-12-17','bonifico',null),
('ZL20170174004','FS135MG','2020-01-12',null,null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('A20111419225','GA304TA','2020-08-18','2021-01-20',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('A20111449781','GA304TA','2020-08-29','2021-01-27',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,'335007950020200066'),
('ZL20172144464','GA304TA','2020-08-30',null,null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('A20111442917','GA304TA','2020-08-31','2021-01-27',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('A20111581170','GA304TA','2020-09-11','2021-02-04',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,'368337860020200066'),
('A20111596121','GA304TA','2020-09-12','2021-02-04',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,'338154860020200066'),
('ZL20172303090','GA304TA','2020-09-13',null,null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('A20111965705','GA304TA','2020-10-26','2021-02-24',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,'354914490020200066'),
('B20124755447','GA304TA','2020-11-14','2021-03-09',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,'094877501020200066'),
('B20125076580','GA304TA','2020-11-18','2021-03-09',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,'349531801020200066'),
('B20125024255','GA308TA','2020-11-12','2021-03-09',null,'DA_VERIFICARE','aperto','Giuseppina Pane',null,null,null,null),
('B20124359436','GA308TA','2020-12-07','2021-03-24',null,'DA_VERIFICARE','aperto','Giuseppina Pane',null,null,null,null),
('BB19140301282','GA308TA','2021-05-17',null,null,'DA_VERIFICARE','aperto','Giuseppina Pane',null,null,null,null),
('S22280043251','GE911SC',null,null,null,'DA_VERIFICARE','riconciliato',null,null,null,'Altro',null),
('B21123222985','GE911SC','2021-06-23','2021-09-10',null,'DA_VERIFICARE','riconciliato','Valerio Ceraldi',null,null,'Altro',null),
('A22111915083','GE911SC','2022-09-07','2022-12-29',null,'DA_VERIFICARE','riconciliato','Marina Liuzza',null,null,'Altro',null),
('B22122620436','GE911SC','2022-10-06','2023-01-24',null,'DA_VERIFICARE','aperto','Marina Liuzza',null,null,null,'052275760220200066'),
('T23264062615','GE911SC','2023-01-12','2023-03-14',null,'DA_VERIFICARE','aperto','Marina Liuzza',null,null,null,null),
('A23110131273','GE911SC','2023-01-15','2023-04-04',null,'DA_VERIFICARE','aperto','Marina Liuzza',null,null,null,null),
('T23260465978','GE911SC','2023-01-26','2023-03-23',null,'DA_VERIFICARE','riconciliato','Marina Liuzza',null,null,'Altro',null),
('B23120493232','GE911SC','2023-03-09','2023-07-25',null,'DA_VERIFICARE','aperto','Marina Liuzza',null,null,null,null),
('B23120067780','GE911SC','2023-04-08','2023-07-31',null,'DA_VERIFICARE','aperto','Marina Liuzza',null,null,null,null),
('T23260589335','GE911SC','2023-06-05','2023-08-18',null,'DA_VERIFICARE','riconciliato','Marina Liuzza',null,null,'Altro',null),
('T22262500113','GG262JA','2022-10-21','2023-02-21',53,'CONFERMATO_OPERATORE','pagato_attesa_quietanza','Valerio Ceraldi',53.00,'2023-02-28','bonifico','028062370220200066'),
('B23120527410','GG262JA','2023-02-10','2023-03-23',34.9,'CONFERMATO_OPERATORE','pagato_attesa_quietanza','Valerio Ceraldi',34.90,'2023-03-28','bonifico',null),
('B23123017923','GG262JA','2023-11-03','2023-12-05',null,'DA_VERIFICARE','aperto','Valerio Ceraldi',null,null,null,null),
('B24120441808','GG262JA','2024-01-17','2024-03-08',null,'DA_VERIFICARE','aperto','Valerio Ceraldi',null,null,null,null),
('ZC24180273336','GG262JA','2024-06-18',null,null,'DA_VERIFICARE','aperto','Valerio Ceraldi',null,null,null,'093944440420200066'),
('B24121564244','GG262JA','2024-06-20','2024-07-23',null,'DA_VERIFICARE','aperto','Valerio Ceraldi',null,null,null,null),
('B22122001157','GG473WT','2022-08-12','2022-09-29',null,'DA_VERIFICARE','aperto',null,null,null,null,null),
('B23122378001','GG782PN','2023-07-24','2023-08-29',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,'039134840320200066'),
('A24110209023','GG782PN','2024-01-27','2024-03-07',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('A24110270032','GG782PN','2024-02-01','2024-03-07',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('A24110662140','GG782PN','2024-03-15','2024-04-18',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('B24122178202','GG782PN','2024-04-25','2024-05-29',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('B24122611528','GG782PN','2024-08-13','2024-09-12',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,'368299450420200066'),
('A24111715544','GG782PN','2024-08-28','2024-10-01',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('B25120309770','GG782PN','2025-01-16','2025-02-18',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('A25110069164','GG782PN','2025-01-20',null,29.4,'CONFERMATO_OPERATORE','pagato','Vincenzo Ceraldi',null,'2025-01-23','PagoPA','302000600005080318'),
('A25110644703','GG782PN','2025-04-14','2025-05-28',34.9,'CONFERMATO_OPERATORE','pagato','Vincenzo Ceraldi',null,'2025-05-29','PagoPA','302000600006215120'),
('A25110648977','GG782PN','2025-04-15','2025-05-28',34.9,'CONFERMATO_OPERATORE','pagato','Vincenzo Ceraldi',null,'2025-05-29','PagoPA','302000600006215322'),
('A25111021004','GG782PN','2025-06-04',null,57.05,'CONFERMATO_OPERATORE','riconciliato','Vincenzo Ceraldi',null,'2025-06-06','PagoPA','302000600006289217'),
('A25111105244','GG782PN','2025-06-17',null,57.05,'CONFERMATO_OPERATORE','riconciliato','Vincenzo Ceraldi',null,'2025-06-19','PayPal (SDD)','302000600006396668'),
('A25111111375','GG782PN','2025-06-17','2025-07-29',62.55,'CONFERMATO_OPERATORE','pagato','Vincenzo Ceraldi',null,'2025-08-04','PagoPA','302000600006698720'),
('A25111100610','GG782PN','2025-06-18',null,57.05,'CONFERMATO_OPERATORE','riconciliato','Vincenzo Ceraldi',null,'2025-06-19','PagoPA','302000600006396971'),
('B25121976344','GG782PN','2025-07-02','2025-08-14',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('A25111385234','GG782PN','2025-09-01',null,68.9,'CONFERMATO_OPERATORE','pagato','Vincenzo Ceraldi',null,'2025-09-04','PagoPA','302000600006848530'),
('A25111437311','GG782PN','2025-09-05',null,68.9,'CONFERMATO_OPERATORE','pagato','Vincenzo Ceraldi',null,'2025-09-10','PagoPA','302000600006900787'),
('B25123429675','GG782PN','2025-12-03','2026-01-14',170.5,'CONFERMATO_OPERATORE','pagato','Vincenzo Ceraldi',null,'2026-01-21','PagoPA','302000600008017401'),
('A26111362533','GW980EP','2026-08-01','2026-09-29',null,'DA_VERIFICARE','pagato','Antonietta Ceraldi',null,null,'Altro',null),
('A24112486034','GW980EP','2024-12-17','2025-01-16',null,'DA_VERIFICARE','aperto','Antonietta Ceraldi',null,null,null,null),
('B24122135755','GW980EP','2024-12-27','2025-01-27',34.9,'CONFERMATO_OPERATORE','pagato','Antonietta Ceraldi',34.90,'2025-01-29','pagopa','302000600005133484'),
('A25110244618','GW980EP','2025-02-28','2025-03-31',null,'DA_VERIFICARE','aperto','Antonietta Ceraldi',null,null,null,'314285600520200066'),
('B25121382028','GW980EP','2025-04-05','2025-05-13',34.9,'CONFERMATO_OPERATORE','pagato','Antonietta Ceraldi',null,'2025-05-15','PagoPA','302000600006098462'),
('A25110553645','GW980EP','2025-04-07',null,37.8,'CONFERMATO_OPERATORE','pagato','Antonietta Ceraldi',null,'2025-04-10','PagoPA','302000600005755877'),
('A25110642958','GW980EP','2025-04-26',null,57.05,'CONFERMATO_OPERATORE','pagato','Antonietta Ceraldi',null,'2025-04-29','PagoPA','302000600005933789'),
('A25110685326','GW980EP','2025-06-12',null,57.05,'CONFERMATO_OPERATORE','pagato','Antonietta Ceraldi',null,'2025-06-16','PagoPA','302000600006366445'),
('A25111856676','GW980EP','2025-11-12',null,29.4,'CONFERMATO_OPERATORE','pagato','Antonietta Ceraldi',null,'2025-11-15','PagoPA','302000600007523483'),
('A25111971292','GW980EP','2025-12-05','2026-01-16',74.4,'CONFERMATO_OPERATORE','pagato','Antonietta Ceraldi',null,'2026-01-21','PagoPA','302000600008017300'),
('B25123609980','GW980EP','2025-12-24','2026-02-03',121,'CONFERMATO_OPERATORE','pagato','Antonietta Ceraldi',null,'2026-02-06','PagoPA','302000600008137990'),
('B26120449023','GW980EP','2026-01-28','2026-03-10',34.9,'CONFERMATO_OPERATORE','pagato','Antonietta Ceraldi',null,'2026-03-12','PagoPA','302000600008408304'),
('A26110369901','GW980EP','2026-02-23','2026-04-07',null,'DA_VERIFICARE','aperto','Antonietta Ceraldi',null,null,null,null),
('B26120386528','GW980EP','2026-02-26','2026-04-07',null,'DA_VERIFICARE','aperto','Antonietta Ceraldi',null,null,null,null),
('B26120386585','GW980EP','2026-03-02','2026-04-14',34.9,'CONFERMATO_OPERATORE','pagato_attesa_quietanza','Antonietta Ceraldi',34.90,'2026-04-15','bonifico',null),
(null,'GX037HJ',null,null,null,'DA_VERIFICARE','salvato',null,null,null,null,'00826230000901780'),
('A25111540620','GX037HJ','2025-09-21','2025-12-04',null,'DA_VERIFICARE','riconciliato','Valerio Ceraldi',null,null,'Altro','033057840520200066'),
('A25112032852','HB411GV','2025-12-15','2026-01-27',null,'DA_VERIFICARE','aperto','Vincenzo Ceraldi',null,null,null,null),
('A26110181643','HB411GV','2026-01-30',null,29.4,'CONFERMATO_OPERATORE','pagato','Vincenzo Ceraldi',null,'2026-01-30','PagoPA','302000600008089874'),
('A26110812778','HB411GV','2026-04-29','2026-06-09',47.5,'CONFERMATO_OPERATORE','pagato_attesa_quietanza','Vincenzo Ceraldi',47.50,'2026-06-17','bonifico',null),
('A25110920081','QW980EP','2025-05-21',null,57.05,'CONFERMATO_OPERATORE','pagato','Antonietta Ceraldi',null,'2025-05-23','PagoPA','302000600006167812')
) v(numero,targa,data_infrazione,notifica_pec,importo,stato_importo,stato,driver,importo_pagato,data_pagamento,metodo,codice_avviso) where not exists (select 1 from public.import_noleggi_verbali);
