-- 0388: schede degli ex dipendenti lette dai loro documenti e collegamento dei file (19/11/2026).
-- Titolare: «Sì, crea le schede e lega i file». Già applicato sul database il 19/11/2026; questo file lo conserva.
-- Si può rieseguire senza duplicati. Nessuna parola di cancellazione.
-- Create 23 persone «non più in servizio» (origine «documenti») con nome e codice fiscale scritti in comunicazioni obbligatorie,
-- dimissioni, dichiarazioni dei dipendenti o CU da lavoro dipendente. NON create: professionisti con CU per provvigioni/prestazioni,
-- CU senza nome leggibile, CERALDI MICHELE (CU 2019 da dipendente/pensionato) e STRAZZULLO LILIANA (assunzione dal 19/11/2026: persona nuova, non ex).
insert into public.dipendenti (nominativo, codice_fiscale, attivo, origine) values
 ('BETTIPILIPPUGE VIRAJ MADUWANTHA', 'BTTVJM98H23Z209L', false, 'documenti'),
 ('COPPOLA STEFANIA', 'CPPSFN75P45C129E', false, 'documenti'),
 ('GAUDIOSO ANNA', 'GDSNNA93L49F839I', false, 'documenti'),
 ('GRECO ISABELLA', 'GRCSLL89P67M208E', false, 'documenti'),
 ('GIATTINI ILENIA', 'GTTLNI73T51F839S', false, 'documenti'),
 ('LUBRANO DI DIEGO ANTONIO', 'LBRNTN63L25F839I', false, 'documenti'),
 ('LIQUORI SABRINA', 'LQRSRN87R51F839Y', false, 'documenti'),
 ('MAURO MARIANO', 'MRAMRN76C24F839A', false, 'documenti'),
 ('NAHALLAGE LALITHA WIJEGUNAWARDHANA', 'NHLLTH67A06Z209W', false, 'documenti'),
 ('PELLICCIA ROSA', 'PLLRSO93E64F839B', false, 'documenti'),
 ('PELLEGRINO SALVATORE', 'PLLSVT75R14F912H', false, 'documenti'),
 ('PELUSO ANTONIO', 'PLSNTN81C08F839C', false, 'documenti'),
 ('APPUHAMY UDADEWA ARACHCHIGE PUJITHA NIRANTHA', 'PPHDWR67L16Z209O', false, 'documenti'),
 ('PARENTE GENNARO', 'PRNGNR82S08F839B', false, 'documenti'),
 ('PATELLA SIMONE', 'PTLSMN93R29F839W', false, 'documenti'),
 ('QUARATO FEDERICA', 'QRTFRC92A41A564E', false, 'documenti'),
 ('RABUKKANA MAGGONAGE KUSAL PRASANGA', 'RBKKLP99H19Z209E', false, 'documenti'),
 ('IRIWARA HEWAGE PERCY PALTHA', 'RWRPCY55A15Z209K', false, 'documenti'),
 ('SAPIO VINCENZO', 'SPAVCN91R13F839X', false, 'documenti'),
 ('SAVARESE GIOVANNI', 'SVRGNN90L14F839H', false, 'documenti'),
 ('THALWATTAGE SAJEEWANI', 'THLSWN69P48Z209X', false, 'documenti'),
 ('TRABUCCO DARIO', 'TRBDRA77B16F839A', false, 'documenti'),
 ('ZIMBALDI LUIGI', 'ZMBLGU90H21F839N', false, 'documenti')
on conflict (codice_fiscale) do nothing;

insert into public.documenti_persone (documento_id, dipendente_id, fonte, multipla)
select s.documento_id, d.id, 'codice fiscale nel testo',
       (count(*) over (partition by s.documento_id)) > 1
  from public.documenti_senza_persona s
  join public.documenti_testo t on t.documento_id = s.documento_id
  join public.dipendenti d on d.codice_fiscale is not null and position(upper(d.codice_fiscale) in upper(t.testo)) > 0
on conflict (documento_id, dipendente_id) do nothing;
