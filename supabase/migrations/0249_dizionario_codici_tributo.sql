-- 0249: dizionario dei codici tributo (F24, causali INPS, voci INAIL), 17/11/2026.
-- Fonte: pacchetto «Estratto utile dal vecchio GestionaleCloud» (eccezione decisa dal titolare il 17/11/2026: si riusano codice, logiche e regole, non i dati).
-- Qui entrano solo dati pubblici o dell'elenco del titolare: le etichette scelte dal titolare (25/10/2026) e, per i codici senza etichetta, le descrizioni ufficiali dell'Agenzia
-- delle Entrate (elenco acquisito il 20/08/2026) per i codici che compaiono nei nostri F24; per tutti si prende dall'elenco dell'Agenzia anche il tipo di imposta e di contribuente. Le descrizioni dell'Agenzia nel file hanno gli accenti rovinati: dove c'è l'etichetta del titolare (pulita) si usa quella. Elenco completo dell'Agenzia: 2.576 voci, non caricato.
-- Prima il nuovo gestionale mostrava solo il codice («1001»): ora si può mostrare anche che cosa è.
-- Righe: 136 (128 dal titolare + 8 dall'Agenzia per codici in uso). Codici in uso senza descrizione al 17/11/2026: 112T e 8906. I codici «1», «2» e «X» erano caselle spuntate lette per errore dal lettore: corretti con la migrazione 0262.
-- Nelle righe dei dati l'ultimo numero indica la fonte: 1 = elenco del titolare, 2 = elenco del titolare + tipo dall'Agenzia, 3 = solo elenco dell'Agenzia.
-- Tabella nuova con RLS e policy lettura_ammessi. Solo insert ... where not exists: nessuna parola di cancellazione.

create table if not exists public.codici_tributo (
  tipo text not null check (tipo in ('codice_tributo', 'causale_inps', 'voce_inail')),
  codice text not null,
  etichetta text,
  descrizione_ade text,
  tipo_imposta text,
  tipo_contribuente text,
  fonte text,
  aggiornato_il date not null default current_date,
  primary key (tipo, codice)
);
alter table public.codici_tributo enable row level security;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'codici_tributo' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.codici_tributo for select using ((select public.ammesso()));
  end if;
end $$;
comment on table public.codici_tributo is 'Dizionario dei codici tributo F24, causali INPS e voci INAIL: etichetta del titolare e descrizione ufficiale dell''Agenzia delle Entrate.';

insert into public.codici_tributo (tipo, codice, etichetta, descrizione_ade, tipo_imposta, tipo_contribuente, fonte)
select v.tipo, v.codice, v.etichetta, v.descrizione_ade, v.tipo_imposta, v.tipo_contribuente,
  case v.f when 1 then 'elenco del titolare 25/10/2026' when 2 then 'elenco del titolare 25/10/2026 + tipo dall''elenco Agenzia delle Entrate 20/08/2026' else 'elenco Agenzia delle Entrate 20/08/2026' end
from (values
  ('codice_tributo', '1001', 'RITENUTE SU RETRIBUZIONI  PENSIONI  TRASFERTE  MENSILITA'' AGGIUNTIVE E RELATIVO CONGUAGLIO', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1002', 'RITENUTE SU EMOLUMENTI ARRETRATI', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1012', 'RITENUTE SU INDENNITA'' PER CESSAZIONE DI RAPPORTO DI LAVORO E PRESTAZIONI IN FORMA DI CAPITALE SOGGETTE A TASSAZIONE SEPARATA', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1035', 'RITENUTE SU UTILI DISTRIBUITI DA SOCIETA''  RITENUTE A TITOLO D''ACCONTO', null, 'Imposte sostitutive', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1040', 'RITENUTE SU REDDITI DI LAVORO AUTONOMO COMPENSI PER L''ESERCIZIO DI ARTI E PROFESSIONI', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1075', 'Imposta sostitutiva dell''IRPEF e delle addizionali regionali e comunali sugli incrementi retributivi corrisposti ai lavoratori dipendenti - Sostituto di imposta - articolo 1, comma 7, legge 30 dicembre 2025, n. 199', null, 'Imposte sostitutive', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1550', 'ATTI PRIVATI - IMPOSTA DI REGISTRO', null, 'Altri tributi', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '1552', 'ATTI PRIVATI -  IMPOSTA DI BOLLO', null, 'Altri tributi', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '1627', 'ECCEDENZA DI VERSAMENTI DI RITENUTE DA LAVORO DIPENDENTE E ASSIMILATI - ART. 15, COMMA 1, LETTERA B) D.LGS. N. 175/2014', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1631', 'SOMME A TITOLO DI IMPOSTE ERARIALI RIMBORSATE DAL SOSTITUTO D''IMPOSTA  A SEGUITO DI ASSISTENZA  FISCALE - ART.15, COMMA 1, LETT. A)  D.LGS.N.175/2014', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1655', 'RECUPERO DA PARTE DEI SOSTITUTI DIMPOSTA DELLE SOMME EROGATE AI SENSI DELL''ARTICOLO 1 DEL DECRETO-LEGGE 24 APRILE 2014, N. 66', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1668', 'INTERESSI PAGAMENTO DILAZIONATO IMPORTI RATEIZZABILI SEZIONE 2 DEL MODELLO DI VERSAMENTO UNITARIO', null, 'Altri tributi / IRES / IRPEF / IVA / Imposte sostitutive', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '1671', 'ECCEDENZA DI VERSAMENTI DI ADDIZIONALE COMUNALE ALL''IRPEF TRATTENUTA DAL SOSTITUTO D''IMPOSTA - ART. 15, COMMA 1, LETTERA B) D.LGS. N. 175/2014', null, 'Addizionale comunale IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1699', 'RECUPERO DA PARTE DEI SOSTITUTI D''IMPOSTA DEL PREMIO EROGATO AI DIPENDENTI AI SENSI DELL''ARTICOLO 63 DEL DECRETO-LEGGE N. 18 DEL 2020', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1701', 'CREDITO MATURATO DAI SOSTITUTI D''IMPOSTA PER L''EROGAZIONE DEL TRATTAMENTO INTEGRATIVO - ART.1, COMMA 4, DEL DECRETO-LEGGE 5 FEBBRAIO 2020, N. 3', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1702', 'Credito maturato dai sostituti di imposta per l''erogazione del trattamento integrativo speciale per lavoro notturno e straordinario effettuato nei giorni festivi dai dipendenti di strutture turistico-alberghiere', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1703', 'Credito maturato dai sostituti d''imposta per l''erogazione del bonus ai lavoratori dipendenti - articolo 2-bis del decreto-legge 9 agosto 2024, n. 113', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1704', 'Credito maturato dai sostituti di imposta per l''erogazione ai lavoratori dipendenti della somma di cui all''articolo 1, comma 4, della legge 30 dicembre 2024, n. 207', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1712', 'ACCONTO DELL''IMPOSTA SOSTITUTIVA SUI REDDITI DERIVANTI DALLE RIVALUTAZIONI DEL TRATTAMENTO DI FINE RAPPORTO VERSATA DAL SOSTITUTO DI IMPOSTA', null, 'Imposte sostitutive', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1713', 'SALDO DELL''IMPOSTA SOSTITUTIVA SUI REDDITI DERIVANTI DALLE RIVALUTAZIONI DEL TRATTAMENTO DI FINE RAPPORTO VERSATA DAL SOSTITUTO D''IMPOSTA', null, 'Imposte sostitutive', 'Sostituto d''imposta', 2),
  ('codice_tributo', '1989', 'INTERESSI SUL RAVVEDIMENTO  IRPEF - ART. 13 D. LGS. N. 472 DEL 18/12/1997, RIS. N. 109E DEL 22/05/2007', null, 'IRPEF', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '1990', 'INTERESSI SUL RAVVEDIMENTO IRES - ART. 13 D.LGS. N. 472 DEL 18/12/1997, RIS. N. 109E DEL 22/05/2007', null, 'IRES', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '1991', 'INTERESSI SUL RAVVEDIMENTO IVA - ART. 13 D.LGS. N. 472 DEL 18/12/1997, RIS. N. 109E DEL 22/05/2007', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '1993', 'INTERESSI SUL RAVVEDIMENTO IRAP - ART. 13 D.LGS. N. 472 DEL 18/12/1997, RIS. N. 109E DEL 22/05/2007', null, 'IRAP', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '1994', 'INTERESSI SUL RAVVEDIMENTO ADDIZIONALE REGIONALE IRPEF - ART. 13 D.LGS. N. 472 DEL 18/12/1997, RIS. N. 109E DEL 22/05/2007', null, 'Addizionale regionale IRPEF', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '2001', 'IRES - ACCONTO PRIMA  RATA - ART.72 DEL DPR 917/86 COSI C0ME MODIFICATO DAL DLGS 344/03 - RISOLUZIONE N.76/E DEL 27/05/04', null, 'IRES', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '2002', 'IRES- ACCONTO SECONDA RATA O IN UNICA SOLUZIONE-ART.72 DEL DPR 917/86 COSI COME MODIFICATO DAL DLGS 344/03- RISOLUZIONE N.76/E DEL 27/05/04', null, 'IRES', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '2003', 'IRES SALDO- ARTICOLO 72 DEL DPR 917/86 COSI COME MODIFICATO DAL DLGS 344/03- RISOLUZIONE N.76/E DEL 27/05/04', null, 'IRES', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '2019', 'MAGGIORAZIONE IRES - ACCONTO SECONDA RATA O IN UNICA SOLUZIONE -  ART. 2, C. DA 36-QUINQUIES A 36-NOVIES, DEL DL 13/08/2011, N. 138, CONV., CON MOD., DALLA L. 14/09/2011, N. 148, E SUCC. MODIF.', null, 'IRES', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '2020', 'MAGGIORAZIONE IRES - SALDO - ART. 2, C. DA 36-QUINQUIES A 36-NOVIES, DEL DL 13/08/2011, N. 138, CONV., CON MOD., DALLA L. 14/09/2011, N. 148, E SUCC. MODIF.', null, 'IRES', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '2022', 'Recupero IRES per decadenza dalle agevolazioni a favore delle imprese che avviano una nuova attività economica nelle ZES - Soggetto consolidato o trasparente ''– art. 1, commi 173-176, della legge 30 dicembre 2020, n. 178', null, 'IRES', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '2501', 'IMPOSTA DI BOLLO SU LIBRI, REGISTRI ED ALTRI DOCUMENTI RILEVANTI AI FINI TRIBUTARI - ARTICOLO 6 DEL DECRETO 17 GIUGNO 2014', null, 'Altri tributi', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '2502', 'IMPOSTA DI BOLLO SU LIBRI, REGISTRI ED ALTRI DOCUMENTI RILEVANTI AI FINI TRIBUTARI - ART. 6, DECRETO 17 GIUGNO 2014 - SANZIONI', null, 'Altri tributi', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '2503', 'IMPOSTA DI BOLLO SU LIBRI, REGISTRI ED ALTRI DOCUMENTI RILEVANTI AI FINI TRIBUTARI - ART. 6, DECRETO 17 GIUGNO 2014 - INTERESSI', null, 'Altri tributi', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3796', 'SOMME A TITOLO DI ADDIZIONALE REGIONALE ALL''IRPEF RIMBORSATE DAL SOSTITUTO D''IMPOSTA A SEGUITO DI ASSISTENZA FISCALE - ART.15, COMMA 1, LETT. A) D. LGS. N. 175/2014', null, 'Addizionale regionale IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '3797', 'SOMME A TITOLO DI ADDIZIONALE COMUNALE ALL''IRPEF RIMBORSATE DAL SOSTITUTO D''IMPOSTA ASEGUITO DI ASSISTENZA FISCALE - ART.15, COMMA 1, LETT. A) D. LGS. N. 175/2014', null, 'Addizionale comunale IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '3800', 'IMPOSTA REGIONALE SULLE ATTIVITA'' PRODUTTIVE  SALDO', null, 'IRAP', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3802', 'ADDIZIONALE REGIONALE ALL''IMPOSTA SUL REDDITO DELLE PERSONE FISICHE  SOSTITUTI D''IMPOSTA', null, 'Addizionale regionale IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '3803', 'ADDIZIONALE REGIONALE ALL''IRPEF TRATTENUTA DAL SOSTITUTO D''IMPOSTA A SEGUITO DI ASSISTENZA FISCALE', null, 'Addizionale regionale IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '3805', 'INTERESSI PAGAMENTO DILAZIONATO TRIBUTI REGIONALI', null, 'Addizionale regionale IRPEF / IRAP', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3812', 'IRAP ACCONTO  PRIMA RATA', null, 'IRAP', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3813', 'IRAP ACCONTO  SECONDA RATA O ACCONTO IN UNICA SOLUZIONE', null, 'IRAP', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3845', 'ADDIZIONALE COMUNALE ALL''IRPEF TRATTENUTA DAL SOSTITUTO D''IMPOSTA -MOD. 730- ACCONTO  -  RIS. N. 368/E  DEL 12/12/2007', null, 'Addizionale comunale IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '3846', 'ADDIZIONALE COMUNALE ALL''IRPEF TRATTENUTA DAL SOSTITUTO D''IMPOSTA -MOD. 730- SALDO RIS. N. 368/E DEL 12/12/2007', null, 'Addizionale comunale IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '3847', 'ADDIZIONALE COMUNALE ALL''IRPEF TRATTENUTA DAL SOSTITUTO D''IMPOSTA- ACCONTO - RIS. N. 368/E DEL 12/12/2007', null, 'Addizionale comunale IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '3848', 'ADDIZIONALE COMUNALE ALL''IRPEF TRATTENUTA DAL SOSTITUTO D''IMPOSTA - SALDO  - RIS. N. 368/E DEL 12/12/2007', null, 'Addizionale comunale IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '3850', 'DIRITTO CAMERALE', null, 'Altri tributi', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3851', 'INTERESSI PER OMESSO O TARDIVO VERSAMENTO DEL DIRITTO CAMERALE ANNUALE', null, 'Altri tributi', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3852', 'SANZIONI PER OMESSO O TARDIVO VERSAMENTO DEL DIRITTO CAMERALE ANNUALE', null, 'Altri tributi', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3918', 'IMU - IMPOSTA MUNICIPALE PROPRIA PER GLI ALTRI FABBRICATI - COMUNE', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3931', 'TASSA/CANONE PER L''OCCUPAZIONE PERMANENTE DI SPAZI ED AREE PUBBLICHE (TOSAP/COSAP)', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3944', 'TARI - TASSA SUI RIFIUTI - ART. 1, C. 639, L. N. 147/2013 - TARES – ART. 14 DL N. 201/2011', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3945', 'TARI - TASSA SUI RIFIUTI - ART. 1, C. 639, L. N. 147/2013 - TARES - ART. 14 DL N. 201/2011 – INTERESSI', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3946', 'TARI – TASSA SUI RIFIUTI - ART. 1, C. 639, L. N. 147/2013- TARES – ART. 14 DL N. 201/2011 - SANZIONI', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3958', 'TASI- TRIBUTO PER I SERVIZI INDIVISIBILI SU ABITAZIONE PRINCIPALE E RELATIVE PERTINENZE ART.1.C.639-L.N.147/2013 E SUCCESSIVE MODIFICAZIONI', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3959', 'TASI- TRIBUTO PER I SERVIZI INDIVISIBILI PER FABBRICATI RURALI AD USO STRUMENTALE-ART.1.C.639-L.N.147/2013 E SUCCESSIVE MODIFICAZIONI', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3960', 'TASI- TRIBUTO PER I SERVIZI INDIVISIBILI PER LE AREE FABBRICABILI -ART.1.C.639-L.N.147/2013 E SUCCESSIVE MODIFICAZIONI', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3961', 'TASI- TRIBUTO PER I SERVIZI INDIVISIBILI PER ALTRI FABBRICATI -ART.1.C.639-L.N.147/2013 E SUCCESSIVE MODIFICAZIONI', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3962', 'TASI- TRIBUTO PER I  SERVIZI INDIVISIBILI -ART.1.C.639-L.N.147/2013 E SUCCESSIVE MODIFICHE-INTERESSI', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3963', 'TASI- TRIBUTO PER I SERVIZI INDIVISIBILI -ART.1.C.639-L.N.147/2013 E SUCCESSIVE MODIFICAZIONI-SANZIONI', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3964', 'Imposta comunale sulla pubblicità/canone per l’installazione di mezzi pubblicitari (ICP DPA/CIMP)', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3965', 'Imposta comunale sulla pubblicità/canone per l’installazione di mezzi pubblicitari (ICP DPA/CIMP) - Interessi', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '3966', 'Imposta comunale sulla pubblicità/canone per l’installazione di mezzi pubblicitari (ICP DPA/CIMP) - Sanzioni', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '4034', 'IRPEF ACCONTO  SECONDA RATA O ACCONTO IN UNICA SOLUZIONE', null, 'IRPEF', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '4730', 'IRPEF IN ACCONTO TRATTENUTA DAL SOSTITUTO D''IMPOSTA', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '4731', 'IRPEF A SALDO TRATTENUTA DAL SOSTITUTO D''IMPOSTA', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '6001', 'VERSAMENTO IVA MENSILE GENNAIO', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6002', 'VERSAMENTO IVA MENSILE FEBBRAIO', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6003', 'VERSAMENTO IVA MENSILE MARZO', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6004', 'VERSAMENTO IVA MENSILE APRILE', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6005', 'VERSAMENTO IVA MENSILE MAGGIO', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6006', 'VERSAMENTO IVA MENSILE GIUGNO', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6007', 'VERSAMENTO IVA MENSILE LUGLIO', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6008', 'VERSAMENTO IVA MENSILE AGOSTO', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6009', 'VERSAMENTO IVA MENSILE SETTEMBRE', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6010', 'VERSAMENTO IVA MENSILE OTTOBRE', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6011', 'VERSAMENTO IVA MENSILE NOVEMBRE', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6012', 'VERSAMENTO IVA MENSILE DICEMBRE', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6013', 'VERSAMENTO ACCONTO PER IVA MENSILE', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6031', 'VERSAMENTO IVA TRIMESTRALE  1 TRIMESTRE', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6032', 'VERSAMENTO IVA TRIMESTRALE  2 TRIMESTRE', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6033', 'VERSAMENTO IVA TRIMESTRALE  3 TRIMESTRE', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6034', 'VERSAMENTO IVA QUARTO TRIMESTRE', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6035', 'VERSAMENTO IVA ACCONTO', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6036', 'CREDITO IVA ART. 38BIS  COMMA 2  DPR 633/1972  1  TRIMESTRE', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6099', 'VERSAMENTO IVA SULLA BASE DELLA DICHIARAZIONE ANNUALE', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6494', 'ISA - INDICI SINTETICI DI AFFIDABILITA'' FISCALE  INTEGRAZIONE IVA', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6781', 'ECCEDENZA DI VERSAMENTI DI RITENUTE DI LAVORO DIPENDENTE, ASSIMILATI E ASSISTENZA FISCALE SCATURENTE DALLA DICHIARAZIONE DEL SOSTITUTO D''IMPOSTA - MOD. 770 SEMPLIFICATO (RISOLUZIONE N. 9/E DEL 18 GENNAIO 2005)', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '6782', 'ECCEDENZA DI VERSAMENTI DI RITENUTE DI LAVORO AUTONOMO, PROVVIGIONI E REDDITI DIVERSI SCATURENTE DALLA DICHIARAZIONE DEL SOSTITUTO D''IMPOSTA - MOD. 770 SEMPLIFICATO (RISOLUZIONE N. 9/E DEL 18 GENNAIO 2005)', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '6869', 'CREDITO D''IMPOSTA PER GLI INVESTIMENTI NEL MEZZOGIORNO  ARTICOLO 1,COMMI 98- 108-LEGGE 28 DICEMBRE 2015 - N.208', null, 'Crediti d''imposta da agevolazioni', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6897', 'CREDITO D''IMPOSTA PER LE SPESE  DI FORMAZIONE DEL PERSONALE  DIPENDENTE NEL SETTORE DELLE TECNOLOGIE PREVISTE DAL PIANO NAZIONALE INDUSTRIA 4.0-ART. 1, COMMI DA 46 A 56 DELLA LEGGE  N. 205/2017 E ART. 1, COMMI DA 78 A 81 DELLA LEGGE  N. 145/2018', null, 'Crediti d''imposta da agevolazioni', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6917', 'CREDITO D''IMPOSTA SANIFICAZIONE E ACQUISTO DISPOSITIVI DI PROTEZIONE - ARTICOLO 125 DECRETO LEGGE N.34/2020', null, 'Crediti d''imposta da agevolazioni', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '6918', 'CREDITO D''IMPOSTA ADEGUAMENTO AMBIENTI DI LAVORO - ART. 120 DL N.34/2020', null, null, null, 1),
  ('codice_tributo', '7085', 'TASSA ANNUALE VIDIMAZIONE LIBRI SOCIALI', null, 'Altri tributi', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '8901', 'SANZIONE PECUNIARIA IRPEF', null, 'IRPEF', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '8902', 'SANZIONE PECUNIARIA ADDIZIONALE REGIONALE ALL''IRPEF', null, 'Addizionale regionale IRPEF', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '8904', 'SANZIONE PECUNIARIA IVA', null, 'IVA', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '8907', 'SANZIONE PECUNIARIA  IRAP', null, 'IRAP', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '8911', 'SANZIONI PECUNIARIE PER ALTRE VIOLAZIONI TRIBUTARIE RELATIVE ALLE IMPOSTE SUI REDDITI ALLE IMPOSTE SOSTITUTIVE ALL''IRAP E ALL''IVA', null, 'Altri tributi', 'Contribuente per imposte proprie / Sostituto d''imposta', 2),
  ('codice_tributo', '8918', 'IRES - SANZIONE PECUNIARIA - DLGS 472/97- RISOLUZIONE N.76/E DEL 27/05/2004', null, 'IRES', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '8926', 'SANZIONE ADDIZIONALE COMUNALE ALL''IRPEF - RAVVEDIMENTO', null, 'Addizionale comunale IRPEF', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '8947', 'SANZIONE PER RAVVEDIMENTO SU RITENUTE ERARIALI - REDDITI DI LAVORO DIPENDENTE, ASSIMILATI E ASSISTENZA FISCALE', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '8948', 'SANZIONE PER RAVVEDIMENTO SU RITENUTE ERARIALI - REDDITI DI LAVORO AUTONOMO, PROVVIGIONI, REDDITI DIVERSI E LOCAZIONI BREVI', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '8949', 'SANZIONE PER RAVVEDIMENTO SU RITENUTE ERARIALI - REDDITI DI CAPITALE', null, 'IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '8950', 'SANZIONE PER RAVVEDIMENTO ADDIZIONALE REGIONALE IRPEF TRATTENUTA DAI SOSTITUTI DIMPOSTA - REDDITI DI LAVORO DIPENDENTE, ASSIMILATI E ASSISTENZA FISCALE', null, 'Addizionale regionale IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '8952', 'SANZIONE PER RAVVEDIMENTO ADDIZIONALE COMUNALE IRPEF TRATTENUTA DAI SOSTITUTI DIMPOSTA - REDDITI DI LAVORO DIPENDENTE, ASSIMILATI E ASSISTENZA FISCALE', null, 'Addizionale comunale IRPEF', 'Sostituto d''imposta', 2),
  ('codice_tributo', '9400', 'SPESE DI NOTIFICA PER ATTI IMPOSITIVI', null, 'Addizionale comunale IRPEF / Addizionale regionale IRPEF / Altri tributi / IRAP / IRPEF / IVA / Imposte sostitutive', 'Contribuente per imposte proprie / Sostituto d''imposta', 2),
  ('codice_tributo', '9614', 'SANZIONE PECUNIARIA PER ATTI EMESSI DALLA GUARDIA DI FINANZA  DEFINIZIONE DELLE SOLE SANZIONI', null, 'Altri tributi', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', '9001', 'CONTROLLI DA 36 BIS', null, null, null, 1),
  ('codice_tributo', '9002', 'INTER. RATEIZZ. SOMME (COD.TRIB.9001) EX ART.36BIS DPR600/73 E 54BIS DPR633/72', null, null, null, 1),
  ('codice_tributo', '9100', 'CONTROLLI DA 36 BIS', null, null, null, 1),
  ('codice_tributo', 'TEFA', 'TEFA - tributo per l''esercizio delle funzioni di tutela, protezione e igiene dell''ambiente', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', 'TEFN', 'TEFA - tributo per l''esercizio delle funzioni di tutela, protezione e igiene dell''ambiente - interessi', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('codice_tributo', 'TEFZ', 'TEFA - tributo per l''esercizio delle funzioni di tutela, protezione e igiene dell''ambiente - sanzioni', null, 'IMU/ICI e altri tributi comunali', 'Contribuente per imposte proprie', 2),
  ('causale_inps', 'DM10', 'DM10 attivi, passivi, insoluti', null, null, null, 1),
  ('causale_inps', 'DMRA', 'DMRA rettificativi', null, null, null, 1),
  ('causale_inps', 'RC01', 'Crediti previdenziali', null, null, null, 1),
  ('causale_inps', 'CF', 'Artigiani e Commercianti - contributi sul minimale e correnti', null, null, null, 1),
  ('causale_inps', 'C10', 'Gestione Committenti', null, null, null, 1),
  ('causale_inps', 'CXX', 'Gestione Committenti', null, null, null, 1),
  ('causale_inps', 'COC', 'Gestione committenti - recupero crediti', null, null, null, 1),
  ('causale_inps', 'COS', 'Gestione committenti - sanzioni', null, null, null, 1),
  ('causale_inps', 'COSI', 'Gestione committenti - interessi', null, null, null, 1),
  ('codice_tributo', '5100', null, null, null, null, 1),
  ('voce_inail', 'INAIL', null, null, null, null, 1),
  ('voce_inail', 'P', null, null, null, null, 1),
  ('codice_tributo', '8906', null, null, null, null, 1),
  ('codice_tributo', '3968', null, null, null, null, 1),
  ('codice_tributo', '1998', null, 'Interessi sul ravvedimento-addizionale comunale all''IRPEF-autotassazione-art.13 dlgs. 472 del 18/12/1997 - ris. n. 368/e del 12.12 2007', 'Addizionale comunale IRPEF', 'Contribuente per imposte proprie', 3),
  ('codice_tributo', '3801', null, 'Addizionale regionale all''imposta sul reddito delle persone fisiche', 'Addizionale regionale IRPEF', 'Contribuente per imposte proprie', 3),
  ('codice_tributo', '3843', null, 'Addizionale comunale all''IRPEF-autotassazione-acconto (ris. n. 368 /e del 12/12/2007)', 'Addizionale comunale IRPEF', 'Contribuente per imposte proprie', 3),
  ('codice_tributo', '3844', null, 'Addizionale comunale all''IRPEF - autotassazione - saldo - risoluzione n. 368/e del 12/12/2007', 'Addizionale comunale IRPEF', 'Contribuente per imposte proprie', 3),
  ('codice_tributo', '3857', null, 'Interessi pagamento dilazionato- autotassazione- addizionale comunale all''IRPEF (ris. n. 368/e del 12/12/2007)', 'Addizionale comunale IRPEF', 'Contribuente per imposte proprie', 3),
  ('codice_tributo', '4001', null, 'IRPEF saldo', 'IRPEF', 'Contribuente per imposte proprie', 3),
  ('codice_tributo', '4033', null, 'IRPEF acconto prima rata', 'IRPEF', 'Contribuente per imposte proprie', 3),
  ('codice_tributo', '6817', null, 'Credito d''imposta in favore delle imprese che effettuano acquisizione di beni strumentali nuovi destinati a strutture produttive ubicate nelle aree svantaggiate - art. 1, c.271-279 legge 27 Dicembre 2006, n. 296.', 'Crediti d''imposta da agevolazioni', 'Contribuente per imposte proprie', 3)
) as v(tipo, codice, etichetta, descrizione_ade, tipo_imposta, tipo_contribuente, f)
where not exists (select 1 from public.codici_tributo c where c.tipo = v.tipo and c.codice = v.codice);

create or replace function public.descrizione_codice_tributo(p_codice text)
returns text
language sql
stable
set search_path to ''
as $$
  select coalesce(nullif(c.etichetta, ''), c.descrizione_ade)
  from public.codici_tributo c
  where c.codice = p_codice
  order by (c.tipo = 'codice_tributo') desc, (c.etichetta is not null) desc
  limit 1
$$;
comment on function public.descrizione_codice_tributo(text) is 'Che cosa è un codice tributo: etichetta del titolare, altrimenti descrizione dell''Agenzia delle Entrate.';
