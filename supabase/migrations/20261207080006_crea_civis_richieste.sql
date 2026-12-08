-- Registrazione nell'albero eseguita subito prima della migrazione (07/12/2026).
insert into public.albero_tabelle (tabella,ramo,ruolo,nota) values ('civis_richieste','Fisco e tributi','dati','Richieste CIVIS all''Agenzia delle Entrate (correzione F24, comunicazioni di irregolarità, cartelle) lette dalla consultazione richieste: pratica, modello, esito, ufficio.') on conflict do nothing;
insert into public.albero_relazioni (da_tabella,da_colonna,a_tabella,a_colonna,protezione,nota) values ('civis_richieste','protocollo_f24','cassetto_f24_versamenti','protocollo','per testo: da sistemare','F24 di cui si chiede la correzione, quando il portale ne mostra il protocollo') on conflict do nothing;
create table public.civis_richieste (
 pratica text primary key, tipo text not null check (tipo in ('F24','Comunicazione','Cartella','Altro')),
 utente_richiedente text, identificativo text, modello text, anno_o_data text, data_versamento date,
 protocollo_f24 text, stato text, esito text, ufficio text, dettaglio_letto boolean not null default false, nota text,
 letto_il timestamptz not null default now());
alter table public.civis_richieste enable row level security;
create policy lettura_ammessi on public.civis_richieste for select to authenticated using ((select ammesso()));
insert into public.civis_richieste (pratica,tipo,utente_richiedente,identificativo,modello,anno_o_data,data_versamento,protocollo_f24,stato,esito,ufficio,nota) values
('2026052011223','Comunicazione','FRRFLV67P12F839R','T231029074451187540000007/D','7','2022',null,null,'CHIUSA','SGRAVIO PARZIALE','UT NOLA (TEV)',null),
('2026050507926','Comunicazione','MRTRSR70T60F839Z','25645524601','Unico Società di Capitali','2023',null,null,'CHIUSA','COMUNICAZIONE PARZIALMENTE REGOLARIZZATA','UT NOLA (TEV)',null),
('2026022505082','Comunicazione','MRTRSR70T60F839Z','T231129162006256340000001/D','IRAP','2022',null,null,'CHIUSA','SGRAVIO PARZIALE','UT NAPOLI 3 (TET)',null),
('2025090902734','F24','MRTRSR70T60F839Z','25032434074651117/000001',null,'24/03/2025','2025-03-24','25032434074651117/000001','CHIUSA','ACCOLTA',null,'nel Cassetto l''F24 riporta 1701 06/2023 per 11,68: probabile correzione dell''anno'),
('2024051305727','Comunicazione','MRTRSR70T60F839Z','36417422602','Unico Società di Capitali','2021',null,null,'CHIUSA','COMUNICAZIONE REGOLARIZZATA','UT EBOLI (TEM)',null),
('2023051703135','Comunicazione','MRTRSR70T60F839Z','T190429125035598280000001/D','H','2018',null,null,'CHIUSA','SGRAVIO PARZIALE','UT NOLA (TEV)',null),
('2022062001530','Comunicazione','FRRFLV67P12F839R','51308119701','770 Ordinario','2018',null,null,'CHIUSA','COMUNICAZIONE REGOLARIZZATA','SEZIONE DI ASSISTENZA MULTICANALE DI ROMA (257)',null),
('2021121704571','Comunicazione','FRRFLV67P12F839R','55608818701','770 Ordinario','2017',null,null,'CHIUSA','COMUNICAZIONE CON IRREGOLARITA'' CONFERMATE','UT PAGANI (TEX)',null),
('2020092801235','F24','04523831214',null,null,'17/07/2019','2019-07-17',null,'CHIUSA','ACCOLTA',null,'F24 del 17/07/2019 nel Cassetto: 1001 12/2018 2.049,55 + 8906 76,56'),
('2020060400325','F24','04523831214','20052337411957109/000001',null,'25/05/2020','2020-05-25','20052337411957109/000001','CHIUSA','NON TRATTABILE - PRESENZA DI ABBINAMENTO','UT NAPOLI 3 (TET)',null),
('2020052800335','F24','04523831214','20021737382656700/000001',null,'30/04/2020','2020-04-30','20021737382656700/000001','CHIUSA','ACCOLTA','UT NAPOLI 3 (TET)','F24 rata avviso bonario 9001/9002 anno 2012'),
('2019071203378','Comunicazione','FRRFLV67P12F839R','18311317701','770 Ordinario','2016',null,null,'CHIUSA','COMUNICAZIONE CON IRREGOLARITA'' CONFERMATE','SEZIONE DI ASSISTENZA MULTICANALE DI PESCARA (256)',null),
('2018122102680','F24','04523831214',null,null,'16/10/2018','2018-10-16',null,'CHIUSA','ACCOLTA','UT CASTELLAMMARE DI STABIA (TEL)','quel giorno 4 F24 nel Cassetto, tra cui IVA 6008/6009 2018 e acconti IRES/IRAP'),
('2018101101679','Comunicazione','04523831214','86801216701','770 Semplificato','2015',null,null,'CHIUSA','COMUNICAZIONE CON IRREGOLARITA'' CONFERMATE','SEZIONE DI ASSISTENZA MULTICANALE DI TORINO (259)',null),
('2018040502391','F24','LBSGPP67R06C495P',null,null,'19/03/2018','2018-03-19',null,'CHIUSA','ACCOLTA',null,'quel giorno nel Cassetto: 1040 03/2018 260 e RC01 12/2017 5.130'),
('2014110500716','Cartella','04523831214','T110805165814443380000001/D','2010','2010',null,null,'CHIUSA',null,'UT NAPOLI 3 (TET)',null);
