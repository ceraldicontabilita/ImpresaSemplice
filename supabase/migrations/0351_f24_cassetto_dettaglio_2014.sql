-- 0351: dati dei versamenti F24 dell'anno 2014 scaricati dal cassetto fiscale (19/11/2026), caricati «così come sono» su richiesta del titolare.
-- Fonte: file F24_dettaglio_versamenti_2014.json (Cassetto fiscale › Versamenti › dettaglio per sezione). Contiene 37 versamenti e 123 righe.
-- ATTENZIONE: nel file la data del versamento, il saldo e il protocollo telematico NON ci sono («undefined» e «-») e le quietanze PDF non sono scaricate.
-- Per questo i dati stanno in tabelle a parte (data, saldo, protocollo e quietanza restano vuoti): non entrano in `f24` e non cambiano i calcoli dei tributi.
-- La vista f24_cassetto_riscontro confronta, per codice e periodo, ciò che il cassetto dice versato con ciò che l'archivio ha come quietanza.
-- Tutto ripetibile senza duplicati. Nessuna parola di cancellazione.
create table if not exists public.f24_cassetto_versamenti (
  id uuid primary key default gen_random_uuid(),
  anno_acquisizione integer not null,
  indice integer not null,
  data_versamento date,
  saldo numeric,
  protocollo text,
  quietanza_pdf text,
  totale_debito numeric not null,
  totale_credito numeric not null,
  righe integer not null,
  origine text not null,
  creato_il timestamptz not null default now(),
  unique (anno_acquisizione, indice)
);
create table if not exists public.f24_cassetto_righe (
  id bigint generated always as identity primary key,
  versamento_id uuid not null references public.f24_cassetto_versamenti(id),
  riga integer not null,
  sezione text not null,
  ente text,
  codice text,
  descrizione text,
  riferimento text,
  mese integer,
  anno_rif integer,
  periodo_da text,
  periodo_a text,
  debito numeric not null,
  credito numeric not null,
  unique (versamento_id, riga)
);
alter table public.f24_cassetto_versamenti enable row level security;
alter table public.f24_cassetto_righe enable row level security;
do $p$ begin
  if not exists (select 1 from pg_policy where polname = 'lettura_ammessi' and polrelid = 'public.f24_cassetto_versamenti'::regclass) then
    create policy lettura_ammessi on public.f24_cassetto_versamenti for select to authenticated using ((select public.ammesso()));
  end if;
  if not exists (select 1 from pg_policy where polname = 'lettura_ammessi' and polrelid = 'public.f24_cassetto_righe'::regclass) then
    create policy lettura_ammessi on public.f24_cassetto_righe for select to authenticated using ((select public.ammesso()));
  end if;
end $p$;
insert into public.f24_cassetto_versamenti (anno_acquisizione, indice, totale_debito, totale_credito, righe, origine)
select 2014, v.i, v.d, v.c, v.n, 'Cassetto fiscale, dettaglio versamenti F24 2014 (data, saldo e protocollo non indicati nel file)'
from (values
  (1,1761.09,0.00,5),
  (2,4000.00,0.00,1),
  (3,3586.40,269.22,6),
  (4,309.87,0.00,1),
  (5,2001.10,0.00,6),
  (6,1512.64,0.00,5),
  (7,124.81,0.00,2),
  (8,700.00,0.00,1),
  (9,295.50,0.00,2),
  (10,633.93,0.00,1),
  (11,1744.03,0.00,6),
  (12,2195.14,160.00,4),
  (13,1634.49,0.00,3),
  (14,41.38,0.00,1),
  (15,1634.79,0.00,3),
  (16,2023.06,0.00,3),
  (17,2548.16,0.00,3),
  (18,553.39,0.00,2),
  (19,28.44,28.44,2),
  (20,291.00,0.00,1),
  (21,2047.92,0.00,1),
  (22,1444.08,160.00,4),
  (23,1115.67,0.00,6),
  (24,575.04,0.00,6),
  (25,1.78,0.00,1),
  (26,3273.54,160.00,8),
  (27,2495.05,160.00,8),
  (28,562.67,0.00,1),
  (29,3734.89,160.00,6),
  (30,1799.15,0.00,3),
  (31,561.63,0.00,5),
  (32,1999.40,0.00,3),
  (33,20.00,0.00,1),
  (34,652.17,0.00,2),
  (35,254.43,0.00,2),
  (36,363.83,160.00,7),
  (37,2100.00,0.00,1)
) as v(i,d,c,n)
on conflict (anno_acquisizione, indice) do nothing;
insert into public.f24_cassetto_righe (versamento_id, riga, sezione, ente, codice, descrizione, riferimento, mese, anno_rif, periodo_da, periodo_a, debito, credito)
select c.id, r.riga, r.sezione, r.ente, r.codice, r.descrizione, r.rif, r.mese, r.anno, r.da, r.a, r.deb, r.cred
from (values
  (1,1,'ERARIO',null,'1712','ACCONTO DELL''IMPOSTA SOSTITUTIVA SUI REDDITI DERIVANTI DALLE RIVALUTAZIONI DEL T','12',12,2013,null,null,36.75::numeric,0.00::numeric),
  (1,2,'INPS','5100','RC01',null,'5124776507',11,2013,'11/2013','11/2013',1351.98::numeric,0.00::numeric),
  (1,3,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 11',11,2013,null,null,275.03::numeric,0.00::numeric),
  (1,4,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 11',11,2012,null,null,87.52::numeric,0.00::numeric),
  (1,5,'ENTI LOCALI','F839','3848','ADD. COMUNALE ALL''IRPEF TRATTENUTA DAL SOSTITUTO D''IMPOSTA - SALDO','00 / 11',11,2012,null,null,9.81::numeric,0.00::numeric),
  (2,1,'INPS','5100','RC01',null,'5124776507',12,2013,'12/2013','12/2013',4000.00::numeric,0.00::numeric),
  (3,1,'ERARIO',null,'1001','RITENUTE SU RETRIBUZIONI PENSIONI TRASFERTE MENSILITA'' AGGIUNTIVE E RELATIVO','01',1,2014,null,null,696.44::numeric,0.00::numeric),
  (3,2,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','01',1,2014,null,null,12.53::numeric,0.00::numeric),
  (3,3,'ERARIO',null,'6781','ECCEDENZA VERS. RIT. LAVORO DIP., ASSIM. E ASSIST. FISC.-DICH. MOD.770 SEMPLIF.','00 / 00',null::integer,2013,null,null,0.00::numeric,269.22::numeric),
  (3,4,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','01',1,2013,null,null,0.75::numeric,0.00::numeric),
  (3,5,'INPS','5100','RC01',null,'5124776507',1,2014,'01/2014','01/2014',2835.00::numeric,0.00::numeric),
  (3,6,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 01',1,2013,null,null,41.68::numeric,0.00::numeric),
  (4,1,'ERARIO',null,'7085','TASSA ANNUALE VIDIMAZIONE LIBRI SOCIALI',null,null::integer,2014,null,null,309.87::numeric,0.00::numeric),
  (5,1,'ERARIO',null,'1001','RITENUTE SU RETRIBUZIONI PENSIONI TRASFERTE MENSILITA'' AGGIUNTIVE E RELATIVO','02',2,2014,null,null,105.00::numeric,0.00::numeric),
  (5,2,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','02',2,2014,null,null,3.15::numeric,0.00::numeric),
  (5,3,'INPS','5100','RC01',null,'5124776507',2,2014,'02/2014','02/2014',1850.00::numeric,0.00::numeric),
  (5,4,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 02',2,2013,null,null,41.67::numeric,0.00::numeric),
  (5,5,'REGIONI','05','8902','SANZIONE PECUNIARIA ADDIZIONALE REGIONALE ALL''IRPEF','00 / 00',null::integer,2013,null,null,1.25::numeric,0.00::numeric),
  (5,6,'REGIONI','05','1994','INTERESSI SUL RAVVEDIMENTO ADDIZIONALE REGIONALE','00 / 00',null::integer,2013,null,null,0.03::numeric,0.00::numeric),
  (6,1,'ERARIO',null,'1040','RITENUTE SU REDDITI DI LAVORO AUTONOMO COMPENSI PER L''ESERCIZIO DI ARTI E PROFES','03',3,2014,null,null,210.00::numeric,0.00::numeric),
  (6,2,'ERARIO',null,'1012','INDENNITA'' PER CESSAZIONE DI RAPPORTO DI LAVORO','03',3,2014,null,null,317.60::numeric,0.00::numeric),
  (6,3,'ERARIO',null,'1001','RITENUTE SU RETRIBUZIONI PENSIONI TRASFERTE MENSILITA'' AGGIUNTIVE E RELATIVO','03',3,2014,null,null,15.37::numeric,0.00::numeric),
  (6,4,'INPS','5100','DM10',null,'5124776507',3,2014,'03/2014','/',928.00::numeric,0.00::numeric),
  (6,5,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 03',3,2013,null,null,41.67::numeric,0.00::numeric),
  (7,1,'ERARIO',null,'1040','RITENUTE SU REDDITI DI LAVORO AUTONOMO COMPENSI PER L''ESERCIZIO DI ARTI E PROFES','01',1,2014,null,null,120.31::numeric,0.00::numeric),
  (7,2,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','01',1,2014,null,null,4.50::numeric,0.00::numeric),
  (8,1,'ERARIO',null,'1040','RITENUTE SU REDDITI DI LAVORO AUTONOMO COMPENSI PER L''ESERCIZIO DI ARTI E PROFES','04',4,2014,null,null,700.00::numeric,0.00::numeric),
  (9,1,'ERARIO',null,'1040','RITENUTE SU REDDITI DI LAVORO AUTONOMO COMPENSI PER L''ESERCIZIO DI ARTI E PROFES','10',10,2013,null,null,284.89::numeric,0.00::numeric),
  (9,2,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','10',10,2013,null,null,10.61::numeric,0.00::numeric),
  (10,1,'INAIL','33400','P','n. rif. 902014','13882560 91',null::integer,null::integer,null,null,633.93::numeric,0.00::numeric),
  (11,1,'ERARIO',null,'1001','RITENUTE SU RETRIBUZIONI PENSIONI TRASFERTE MENSILITA'' AGGIUNTIVE E RELATIVO','04',4,2014,null,null,240.89::numeric,0.00::numeric),
  (11,2,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','04',4,2014,null,null,9.02::numeric,0.00::numeric),
  (11,3,'INPS','5100','RC01',null,'5124776507',4,2014,'04/2014','04/2014',792.43::numeric,0.00::numeric),
  (11,4,'INAIL','33400','P','n. rif. 902014','13882560 91',null::integer,null::integer,null,null,658.38::numeric,0.00::numeric),
  (11,5,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 04',4,2013,null,null,41.75::numeric,0.00::numeric),
  (11,6,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 04',4,2013,null,null,1.56::numeric,0.00::numeric),
  (12,1,'ERARIO',null,'1001','RITENUTE SU RETRIBUZIONI PENSIONI TRASFERTE MENSILITA'' AGGIUNTIVE E RELATIVO','05',5,2014,null,null,420.54::numeric,0.00::numeric),
  (12,2,'ERARIO',null,'1655','RECUPERO DA PARTE DEL SOSTITUT. D''IMPOSTA SOMME EROGATE - ART. 1 D.L. N. 66/2014','05',5,2014,null,null,0.00::numeric,160.00::numeric),
  (12,3,'INPS','5100','RC01',null,'5124776507',5,2014,'05/2014','05/2014',1732.30::numeric,0.00::numeric),
  (12,4,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 05',5,2013,null,null,42.30::numeric,0.00::numeric),
  (13,1,'ERARIO',null,'6001','VERSAMENTO IVA MENSILE GENNAIO',null,null::integer,2014,null,null,1570.10::numeric,0.00::numeric),
  (13,2,'ERARIO',null,'8904','SANZIONE PECUNIARIA IVA',null,null::integer,2014,null,null,58.88::numeric,0.00::numeric),
  (13,3,'ERARIO',null,'1991','INTERESSI SUL RAVVEDIMENTO IVA',null,null::integer,2014,null,null,5.51::numeric,0.00::numeric),
  (14,1,'INPS','5100','DMRA',null,'5124776507',5,2013,'05/2013','/',41.38::numeric,0.00::numeric),
  (15,1,'ERARIO',null,'6001','VERSAMENTO IVA MENSILE GENNAIO',null,null::integer,2014,null,null,1570.10::numeric,0.00::numeric),
  (15,2,'ERARIO',null,'8904','SANZIONE PECUNIARIA IVA',null,null::integer,2014,null,null,58.88::numeric,0.00::numeric),
  (15,3,'ERARIO',null,'1991','INTERESSI SUL RAVVEDIMENTO IVA',null,null::integer,2014,null,null,5.81::numeric,0.00::numeric),
  (16,1,'ERARIO',null,'6006','VERSAMENTO IVA MENSILE GIUGNO',null,null::integer,2013,null,null,1919.30::numeric,0.00::numeric),
  (16,2,'ERARIO',null,'8904','SANZIONE PECUNIARIA IVA',null,null::integer,2013,null,null,71.97::numeric,0.00::numeric),
  (16,3,'ERARIO',null,'1991','INTERESSI SUL RAVVEDIMENTO IVA',null,null::integer,2013,null,null,31.79::numeric,0.00::numeric),
  (17,1,'ERARIO',null,'6007','VERSAMENTO IVA MENSILE LUGLIO',null,null::integer,2013,null,null,2421.52::numeric,0.00::numeric),
  (17,2,'ERARIO',null,'8904','SANZIONE PECUNIARIA IVA',null,null::integer,2013,null,null,90.81::numeric,0.00::numeric),
  (17,3,'ERARIO',null,'1991','INTERESSI SUL RAVVEDIMENTO IVA',null,null::integer,2013,null,null,35.83::numeric,0.00::numeric),
  (18,1,'ERARIO',null,'2003','IRES SALDO','01 / 05',null::integer,2013,null,null,14.71::numeric,0.00::numeric),
  (18,2,'ERARIO',null,'2001','IRES ACCONTO PRIMA RATA','01 / 05',null::integer,2014,null,null,538.68::numeric,0.00::numeric),
  (19,1,'ERARIO',null,'2003','IRES SALDO','01 / 01',null::integer,2013,null,null,28.44::numeric,0.00::numeric),
  (19,2,'REGIONI','05','3800','IMPOSTA REGIONALE SULLE ATTIVITA'' PRODUTTIVE SALDO',null,null::integer,2013,null,null,0.00::numeric,28.44::numeric),
  (20,1,'CAMERE','NA','3850','DIRITTO CAMERALE','00 / 00',null::integer,2014,null,null,291.00::numeric,0.00::numeric),
  (21,1,'ERARIO',null,'1040','RITENUTE SU REDDITI DI LAVORO AUTONOMO COMPENSI PER L''ESERCIZIO DI ARTI E PROFES','06',6,2014,null,null,2047.92::numeric,0.00::numeric),
  (22,1,'ERARIO',null,'1001','RITENUTE SU RETRIBUZIONI PENSIONI TRASFERTE MENSILITA'' AGGIUNTIVE E RELATIVO','06',6,2014,null,null,252.41::numeric,0.00::numeric),
  (22,2,'ERARIO',null,'1655','RECUPERO DA PARTE DEL SOSTITUT. D''IMPOSTA SOMME EROGATE - ART. 1 D.L. N. 66/2014','06',6,2014,null,null,0.00::numeric,160.00::numeric),
  (22,3,'INPS','5100','DM10',null,'5124776507',6,2014,'06/2014','/',1150.00::numeric,0.00::numeric),
  (22,4,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 06',6,2013,null,null,41.67::numeric,0.00::numeric),
  (23,1,'ERARIO',null,'1668','INTERESSI PAGAMENTO DILAZIONATO IMPORTI RATEIZZABILI SEZIONE 2 DEL MODELLO DI VE',null,null::integer,2014,null,null,5.33::numeric,0.00::numeric),
  (23,2,'ERARIO',null,'1668','INTERESSI PAGAMENTO DILAZIONATO IMPORTI RATEIZZABILI SEZIONE 2 DEL MODELLO DI VE',null,null::integer,2014,null,null,3.56::numeric,0.00::numeric),
  (23,3,'ERARIO',null,'2003','IRES SALDO','04 / 05',null::integer,2013,null,null,14.71::numeric,0.00::numeric),
  (23,4,'ERARIO',null,'2003','IRES SALDO','03 / 05',null::integer,2013,null,null,14.71::numeric,0.00::numeric),
  (23,5,'ERARIO',null,'2001','IRES ACCONTO PRIMA RATA','04 / 05',null::integer,2014,null,null,538.68::numeric,0.00::numeric),
  (23,6,'ERARIO',null,'2001','IRES ACCONTO PRIMA RATA','03 / 05',null::integer,2014,null,null,538.68::numeric,0.00::numeric),
  (24,1,'ERARIO',null,'2003','IRES SALDO','02 / 05',null::integer,2013,null,null,14.71::numeric,0.00::numeric),
  (24,2,'ERARIO',null,'8918','IRES - SANZIONE PECUNIARIA',null,null::integer,2013,null,null,0.55::numeric,0.00::numeric),
  (24,3,'ERARIO',null,'1990','INTERESSI SUL RAVVEDIMENTO IRES',null,null::integer,2013,null,null,0.05::numeric,0.00::numeric),
  (24,4,'ERARIO',null,'2001','IRES ACCONTO PRIMA RATA','02 / 05',null::integer,2014,null,null,538.68::numeric,0.00::numeric),
  (24,5,'ERARIO',null,'8918','IRES - SANZIONE PECUNIARIA',null,null::integer,2014,null,null,20.20::numeric,0.00::numeric),
  (24,6,'ERARIO',null,'1990','INTERESSI SUL RAVVEDIMENTO IRES',null,null::integer,2014,null,null,0.85::numeric,0.00::numeric),
  (25,1,'ERARIO',null,'1668','INTERESSI PAGAMENTO DILAZIONATO IMPORTI RATEIZZABILI SEZIONE 2 DEL MODELLO DI VE',null,null::integer,2014,null,null,1.78::numeric,0.00::numeric),
  (26,1,'ERARIO',null,'1001','RITENUTE SU RETRIBUZIONI PENSIONI TRASFERTE MENSILITA'' AGGIUNTIVE E RELATIVO','07',7,2014,null,null,750.00::numeric,0.00::numeric),
  (26,2,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','07',7,2014,null,null,27.94::numeric,0.00::numeric),
  (26,3,'ERARIO',null,'1012','INDENNITA'' PER CESSAZIONE DI RAPPORTO DI LAVORO','07',7,2014,null,null,16.00::numeric,0.00::numeric),
  (26,4,'ERARIO',null,'1655','RECUPERO DA PARTE DEL SOSTITUT. D''IMPOSTA SOMME EROGATE - ART. 1 D.L. N. 66/2014','07',7,2014,null,null,0.00::numeric,160.00::numeric),
  (26,5,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','07',7,2014,null,null,1.00::numeric,0.00::numeric),
  (26,6,'INPS','5100','RC01',null,'5124776507',7,2014,'07/2014','07/2014',2115.00::numeric,0.00::numeric),
  (26,7,'INAIL','33400','P','n. rif. 902014','13882560 91',null::integer,null::integer,null,null,318.60::numeric,0.00::numeric),
  (26,8,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 07',7,2013,null,null,45.00::numeric,0.00::numeric),
  (27,1,'ERARIO',null,'1012','INDENNITA'' PER CESSAZIONE DI RAPPORTO DI LAVORO','09',9,2014,null,null,70.42::numeric,0.00::numeric),
  (27,2,'ERARIO',null,'1001','RITENUTE SU RETRIBUZIONI PENSIONI TRASFERTE MENSILITA'' AGGIUNTIVE E RELATIVO','09',9,2014,null,null,46.94::numeric,0.00::numeric),
  (27,3,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','09',9,2014,null,null,0.84::numeric,0.00::numeric),
  (27,4,'ERARIO',null,'1655','RECUPERO DA PARTE DEL SOSTITUT. D''IMPOSTA SOMME EROGATE - ART. 1 D.L. N. 66/2014','09',9,2014,null,null,0.00::numeric,160.00::numeric),
  (27,5,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','09',9,2014,null,null,0.56::numeric,0.00::numeric),
  (27,6,'INPS','5100','RC01',null,'5124776507',9,2014,'09/2014','09/2014',2334.11::numeric,0.00::numeric),
  (27,7,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 09',9,2013,null,null,41.68::numeric,0.00::numeric),
  (27,8,'REGIONI','05','8902','SANZIONE PECUNIARIA ADDIZIONALE REGIONALE ALL''IRPEF','00 / 00',null::integer,2013,null,null,0.50::numeric,0.00::numeric),
  (28,1,'ERARIO',null,'9001','ART.36 BIS - CONTROLLI DA 36 BIS -',null,null::integer,2011,null,null,562.67::numeric,0.00::numeric),
  (29,1,'ERARIO',null,'1001','RITENUTE SU RETRIBUZIONI PENSIONI TRASFERTE MENSILITA'' AGGIUNTIVE E RELATIVO','08',8,2014,null,null,571.26::numeric,0.00::numeric),
  (29,2,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','08',8,2014,null,null,21.36::numeric,0.00::numeric),
  (29,3,'ERARIO',null,'1655','RECUPERO DA PARTE DEL SOSTITUT. D''IMPOSTA SOMME EROGATE - ART. 1 D.L. N. 66/2014','08',8,2014,null,null,0.00::numeric,160.00::numeric),
  (29,4,'INPS','5100','RC01',null,'5124776507',8,2014,'08/2014','08/2014',3098.97::numeric,0.00::numeric),
  (29,5,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 08',8,2013,null,null,41.74::numeric,0.00::numeric),
  (29,6,'REGIONI','05','8902','SANZIONE PECUNIARIA ADDIZIONALE REGIONALE ALL''IRPEF','00 / 00',null::integer,2013,null,null,1.56::numeric,0.00::numeric),
  (30,1,'ERARIO',null,'6008','VERSAMENTO IVA MENSILE AGOSTO',null,null::integer,2013,null,null,1707.59::numeric,0.00::numeric),
  (30,2,'ERARIO',null,'8904','SANZIONE PECUNIARIA IVA',null,null::integer,2013,null,null,64.03::numeric,0.00::numeric),
  (30,3,'ERARIO',null,'1991','INTERESSI SUL RAVVEDIMENTO IVA',null,null::integer,2013,null,null,27.53::numeric,0.00::numeric),
  (31,1,'ERARIO',null,'1668','INTERESSI PAGAMENTO DILAZIONATO IMPORTI RATEIZZABILI SEZIONE 2 DEL MODELLO DI VE',null,null::integer,2014,null,null,7.11::numeric,0.00::numeric),
  (31,2,'ERARIO',null,'2003','IRES SALDO','05 / 05',null::integer,2013,null,null,14.72::numeric,0.00::numeric),
  (31,3,'ERARIO',null,'2001','IRES ACCONTO PRIMA RATA','05 / 05',null::integer,2014,null,null,538.68::numeric,0.00::numeric),
  (31,4,'ERARIO',null,'8918','IRES - SANZIONE PECUNIARIA',null,null::integer,2014,null,null,1.11::numeric,0.00::numeric),
  (31,5,'ERARIO',null,'1990','INTERESSI SUL RAVVEDIMENTO IRES',null,null::integer,2014,null,null,0.01::numeric,0.00::numeric),
  (32,1,'ERARIO',null,'6010','VERSAMENTO IVA MENSILE OTTOBRE',null,null::integer,2013,null,null,1905.27::numeric,0.00::numeric),
  (32,2,'ERARIO',null,'8904','SANZIONE PECUNIARIA IVA',null,null::integer,2013,null,null,71.45::numeric,0.00::numeric),
  (32,3,'ERARIO',null,'1991','INTERESSI SUL RAVVEDIMENTO IVA',null,null::integer,2013,null,null,22.68::numeric,0.00::numeric),
  (33,1,'ERARIO',null,'1040','RITENUTE SU REDDITI DI LAVORO AUTONOMO COMPENSI PER L''ESERCIZIO DI ARTI E PROFES','11',11,2014,null,null,20.00::numeric,0.00::numeric),
  (34,1,'ERARIO',null,'1040','RITENUTE SU REDDITI DI LAVORO AUTONOMO COMPENSI PER L''ESERCIZIO DI ARTI E PROFES','09',9,2014,null,null,628.62::numeric,0.00::numeric),
  (34,2,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','09',9,2014,null,null,23.55::numeric,0.00::numeric),
  (35,1,'ERARIO',null,'1040','RITENUTE SU REDDITI DI LAVORO AUTONOMO COMPENSI PER L''ESERCIZIO DI ARTI E PROFES','09',9,2014,null,null,245.24::numeric,0.00::numeric),
  (35,2,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','09',9,2014,null,null,9.19::numeric,0.00::numeric),
  (36,1,'ERARIO',null,'1001','RITENUTE SU RETRIBUZIONI PENSIONI TRASFERTE MENSILITA'' AGGIUNTIVE E RELATIVO','10',10,2014,null,null,1.47::numeric,0.00::numeric),
  (36,2,'ERARIO',null,'1655','RECUPERO DA PARTE DEL SOSTITUT. D''IMPOSTA SOMME EROGATE - ART. 1 D.L. N. 66/2014','10',10,2014,null,null,0.00::numeric,160.00::numeric),
  (36,3,'ERARIO',null,'8906','SANZIONE PECUNIARIA SOSTITUTI DI IMPOSTA','10',10,2014,null,null,0.01::numeric,0.00::numeric),
  (36,4,'INAIL','33400','P','n. rif. 902014','13882560 91',null::integer,null::integer,null,null,320.25::numeric,0.00::numeric),
  (36,5,'REGIONI','05','3802','ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE SOSTITUTI D','00 / 10',10,2013,null,null,41.67::numeric,0.00::numeric),
  (36,6,'REGIONI','05','8902','SANZIONE PECUNIARIA ADDIZIONALE REGIONALE ALL''IRPEF','00 / 00',null::integer,2013,null,null,0.42::numeric,0.00::numeric),
  (36,7,'REGIONI','05','1994','INTERESSI SUL RAVVEDIMENTO ADDIZIONALE REGIONALE','00 / 00',null::integer,2013,null,null,0.01::numeric,0.00::numeric),
  (37,1,'INPS','5100','RC01',null,'5124776507',10,2014,'10/2014','10/2014',2100.00::numeric,0.00::numeric)
) as r(i,riga,sezione,ente,codice,descrizione,rif,mese,anno,da,a,deb,cred)
join public.f24_cassetto_versamenti c on c.anno_acquisizione = 2014 and c.indice = r.i
on conflict (versamento_id, riga) do nothing;
create or replace view public.f24_cassetto_riscontro with (security_invoker = true) as
with c as (
  select r.codice, r.anno_rif as anno, r.mese, min(r.sezione) as sezione, sum(r.debito) as cassetto_versato, count(distinct r.versamento_id) as versamenti
  from public.f24_cassetto_righe r where r.codice ~ '^[0-9]{4}$' and r.mese is not null and r.anno_rif is not null and r.debito > 0
  group by r.codice, r.anno_rif, r.mese
)
select c.codice, c.anno, c.mese, c.sezione, c.cassetto_versato, c.versamenti, t.pagato as archivio_pagato, t.dovuto,
  case when t.pagato is not null and t.pagato >= c.cassetto_versato - 0.005 then 'confermato dall''archivio'
       when t.pagato is not null then 'archivio diverso dal cassetto'
       else 'versato secondo il cassetto, quietanza assente' end as esito
from c left join public.tributi_dovuto_versato t on t.codice = c.codice and t.anno = c.anno and t.mese = c.mese;
grant select on public.f24_cassetto_versamenti, public.f24_cassetto_righe, public.f24_cassetto_riscontro to authenticated;

-- Confronto dei versamenti del cassetto con le copie F24 già in archivio (stesso anno e stesso saldo): 7 su 37 coincidono con copie dello sportello (indici 13, 15, 16, 17, 28, 30, 32).
create or replace view public.f24_cassetto_versamenti_riscontro with (security_invoker = true) as
select v.indice, v.totale_debito - v.totale_credito as saldo_calcolato, f.data_versamento as data_archivio, f.protocollo as protocollo_archivio
from public.f24_cassetto_versamenti v
left join public.f24 f on extract(year from f.data_versamento) = v.anno_acquisizione and f.saldo = v.totale_debito - v.totale_credito;
grant select on public.f24_cassetto_versamenti_riscontro to authenticated;
