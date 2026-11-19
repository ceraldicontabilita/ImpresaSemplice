-- 0404: contratti di noleggio per veicolo, letti uno per uno dai documenti (19/11/2026, titolare: «Sì, leggi i contratti dei noleggiatori»).
-- Già applicato sul database il 19/11/2026 (migrazione noleggi_contratti_e_offerte); questo file lo conserva. Si può rieseguire senza duplicati. Nessuna parola di cancellazione.
-- Ogni dato è scritto nel documento citato in «fonti»; quello che il documento non scrive resta vuoto. 9 veicoli, 6 offerte (Mazda, Autorally).
-- Letti: FR788JG LeasePlan (Peugeot 3008, 442,50 €/mese + IVA, 07/07/2018-06/01/2022); FS135MG ALD (fine locazione 10/10/2019); GA308TA Free2Move Lease (DS 7, restituita 20/05/2021, 17.257 km);
-- GA304TA DS 7 (restituita 20/05/2021, 11.792 km, noleggiatore non scritto); GG262JA Arval (Mazda CX-5, contratto 1568555, restituita 11/11/2024, 39.150 km); GE911SC (risolto per insoluti 30/11/2022, società non scritta);
-- GX037HJ LeasePlan/Ayvens (BMW 230, risolto per insoluti 17/09/2025 e 24/11/2025); GG782PN Leasys (Alfa Romeo Stelvio, assicurazione fino al 31/10/2026);
-- HB411GV Leasys (BMW X3 xDrive 20d Msport, contratto 1203652735, 36 mesi, 45.000 km, diffida del 23/06/2026: 4.572,18 €).
create table if not exists public.noleggi_contratti (
  id bigint generated always as identity primary key,
  targa text not null, noleggiatore text, marca_modello text, numero_contratto text, codice_cliente text,
  durata_mesi integer, km_contrattuali integer, data_inizio date, data_fine date, km_restituzione integer,
  canone_mensile_imponibile numeric, stato text, note text,
  fonti uuid[] not null default '{}', creato_il timestamptz not null default now(),
  unique (targa, numero_contratto)
);
create table if not exists public.noleggi_offerte (
  offerta text primary key, veicolo text, canone_mensile numeric, durata_mesi integer, km_totali integer, listino numeric, anticipo numeric, valida_fino date,
  accettata boolean not null default false, documento_id uuid references public.documenti(id), note text
);
alter table public.noleggi_contratti enable row level security;
alter table public.noleggi_offerte enable row level security;
do $p$ declare t text; begin
  foreach t in array array['noleggi_contratti', 'noleggi_offerte'] loop
    if not exists (select 1 from pg_policy where polrelid = ('public.' || t)::regclass and polname = 'lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select using ((select public.ammesso()))', t);
    end if;
  end loop;
end $p$;
insert into public.noleggi_contratti (targa, noleggiatore, marca_modello, numero_contratto, codice_cliente, durata_mesi, km_contrattuali, data_inizio, data_fine, km_restituzione, canone_mensile_imponibile, stato, note, fonti)
select v.targa, v.noleggiatore, v.marca_modello, v.numero_contratto, v.codice_cliente, v.durata_mesi, v.km_contrattuali, v.data_inizio::date, v.data_fine::date, v.km_restituzione, v.canone, v.stato, v.note,
       (select coalesce(array_agg(id), '{}') from public.documenti where nome_file = any (v.file))
from (values
 ('FR788JG', 'LeasePlan Italia S.p.A.', 'Peugeot 3008 BlueHDi 130 EAT8 S&S GT Line', null, '700913195', 42, null, '2018-07-07', '2022-01-06', null::int, 442.50, 'terminato (data prevista dal contratto)',
  'Ordine 005665218. Canone finanziario 312,03 + canone assistenza operativa 130,47 = 442,50 € al mese più IVA 22% (539,85 €). Letto da 3 fatture di noleggio lungo termine (luglio, agosto e settembre 2018).',
  array['18297704.pdf', '18345698.pdf', '18391264.pdf']),
 ('FS135MG', 'ALD Automotive Italia S.r.l.', null, null, '40546392', null, null, null, '2019-10-10', null, null, 'terminato (fine locazione indicata nella ricevuta)',
  'Ricevuta di locazione (art. 94) emessa a Roma l''11/10/2018: fine locazione 10/10/2019. Dopo la fine, Starcredit ha scritto per conto di ALD per insoluti sul codice cliente 40546392 (11/11/2021, 14/06/2022, 13/09/2022, 21/02/2023, 03/09/2024); modello e canone non scritti nei documenti letti.',
  array['Ricevute art. 94 - 40546392.pdf', '2021-11-11_280@daticontabili.it_CERALDI.pdf', '2022-06-14_280@daticontabili.it_CERALDI.pdf', '2022-09-13_280@daticontabili.it_CERALDI.pdf', '2023-02-21_280@daticontabili.it_CERALDI.pdf', 'CERALDI GROUP S.R.L.PDF']),
 ('GA308TA', 'Free2Move Lease (marchio di PSA Renting S.p.A.)', 'DS 7 Crossback Grand Chic BlueHDi', null, null, null, null, null, '2021-05-12', 17257, null, 'restituito il 20/05/2021',
  'Lettera di scadenza contrattuale: scadenza 12/05/2021, centro di riconsegna Campania Motori. Verbale di restituzione del 20/05/2021 alle 15:14: 17.257 km, prima immatricolazione 28/02/2020, colore Nero Perla.',
  array['Verbale_GA308TA.pdf', '2021-04-28_free2movelease.italy@dekra (1).com_Comunicazione_Cliente_2.pdf']),
 ('GA304TA', null, 'DS 7 Crossback BlueHDi 180 aut. Gr. Chic', null, null, null, null, null, null, 11792, null, 'restituito il 20/05/2021',
  'Verbale di restituzione del 20/05/2021 alle 14:44: 11.792 km, prima immatricolazione 28/02/2020. Il verbale non nomina il noleggiatore (è dello stesso formato di quello della GA308TA, ma non lo deduco).',
  array['Verbale_GA304TA.pdf', '2021-05-20_verbali.italy@dekra.com_Verbale_GA304TA_2_3.pdf']),
 ('GG262JA', 'Arval Service Lease Italia S.p.A.', 'Mazda CX-5 / 2017 / 5P / SUV (diesel)', '1568555', null, null, null, null, '2024-11-11', 39150, null, 'restituito l''11/11/2024',
  'Lettera di fine noleggio: ritiro previsto il 29/10/2024. Verbale di restituzione dell''11/11/2024 alle 14:39: 39.150 km, prima immatricolazione 30/06/2021; annotazioni Arval: vettura incidentata sul lato destro, danni da grandine, batteria scarica.',
  array['GG262JA - RICEVUTO IL 11-11-2024.pdf', 'LETTERA FINE NOLEGGIO GENERICA 1 - RICEVUTO IL 21-10-2024.pdf']),
 ('GE911SC', null, null, null, '41599054', null, null, null, null, null, null, 'risolto per insoluti (lettera del 30/11/2022)',
  'Lettera di Roma del 30/11/2022: risoluzione di diritto per inadempimento del contratto di noleggio a lungo termine e invito a restituire la vettura entro 10 giorni. La lettera nel testo letto non nomina la società.',
  array['2022-11-30_Comunicazione_recupero_GE911SC.pdf']),
 ('GX037HJ', 'LeasePlan Italia S.p.A. (Ayvens)', 'BMW 230', null, '700913195', null, null, null, null, null, null, 'risolto per insoluti (lettere del 17/09/2025 e del 24/11/2025)',
  'Due lettere da Roma (17/09/2025 e 24/11/2025) con codice cliente 700913195, lo stesso delle fatture LeasePlan del 2018: risoluzione di diritto per inadempimento e invito a restituire la vettura entro 10 giorni. Certificato di assicurazione Unipol con contraente ALD Automotive Italia (canale broker Aon, LeasePlan): copertura dal 31/10/2025.',
  array['700913195 - RICEVUTO IL 17-09-2025.pdf', '700913195 - RICEVUTO IL 24-11-2025.pdf', 'GX037HJ - RICEVUTO IL 24-10-2025.pdf']),
 ('GG782PN', 'Leasys Italia S.p.A.', 'Alfa Romeo Stelvio', null, '1184586404', null, null, null, null, null, null, 'in corso (assicurazione fino al 31/10/2026)',
  'Certificato di assicurazione n. 028305466, contraente Leasys Italia S.p.A. (proprietaria): copertura dal 31/10/2025 al 31/10/2026. Il codice cliente 1184586404 è quello del contratto quadro Leasys indicato nelle lettere di diffida.',
  array['2025-10-16_posta-certificata@pec.aruba.it_GG782PN.pdf']),
 ('HB411GV', 'Leasys Italia S.p.A.', 'BMW X3 xDrive 20d Msport', '1203652735', '1184586404', 36, 45000, null, null, null, null, 'diffidato il 23/06/2026',
  'Verbale di consegna: immatricolazione 13/10/2025, ritirato da Vincenzo Ceraldi come assegnatario delegato, riferimento 1184586404-5020682842. Diffida di pagamento del 23/06/2026: capitale 4.258,29 € + spese di recupero 313,89 € = 4.572,18 € entro 15 giorni, altrimenti risoluzione del contratto quadro. Assicurazione n. 150001864, contraente Leasys: dal 03/07/2026 al 03/07/2027.',
  array['VDC APP HB411GV - RICEVUTO IL 04-12-2025.pdf', '2026-06-23_Diffida_Leasys_pratica_1184586404.pdf', 'Leasys - Allegato D Diffida aggancio RID-SDD.pdf', 'HB411GV - assicurazione.pdf', '2025-09-01_dse@eumail (1).docusign.net_RENT.pdf'])
) as v(targa, noleggiatore, marca_modello, numero_contratto, codice_cliente, durata_mesi, km_contrattuali, data_inizio, data_fine, km_restituzione, canone, stato, note, file)
on conflict (targa, numero_contratto) do nothing;

insert into public.noleggi_offerte (offerta, veicolo, canone_mensile, durata_mesi, km_totali, listino, anticipo, valida_fino, accettata, documento_id, note)
select o.offerta, o.veicolo, public.inps_importo(o.canone), o.mesi, o.km, o.listino, public.inps_importo(o.anticipo), to_date(o.validita, 'DD/MM/YYYY'), o.accettata,
       (select id from public.documenti where nome_file = o.nome and categoria = 'Auto e noleggio' order by id limit 1), o.note
from (values
  ('12748175 / 1', 'Mazda CX-60 3.3L e-Skyactiv MHEV Takumi', '1.056,31', 36, 75000, 53793.44, null, '04/04/2024', false, '2024-03-07_izzo@autorally.it_Proposta cx60 36 mesi.pdf', 'proposta'),
  ('12748175 / 2', 'Mazda CX-60 3.3L e-Skyactiv MHEV Takumi', '1.001,63', 48, 100000, 53793.44, null, '04/04/2024', false, '2024-03-07_izzo@autorally.it_Proposta_di_noleggio cx60 48 mesi.pdf', 'proposta'),
  ('12748199 / 2', 'Mazda CX-5 2.2L 184cv AWD 6AT Takumi', '643,07', 24, 30000, 43096.72, null, '04/04/2024', false, 'PROPOSTA DI NOLEGGIO CX5 24 MESI - RICEVUTO IL 07-03-2024.pdf', 'proposta'),
  ('12748199 / 3', 'Mazda CX-5 2.2L 184cv AWD 6AT Takumi', '597,97', 36, 45000, 43096.72, null, '04/04/2024', false, 'PROPOSTA DI NOLEGGIO CX5 36 MESI - RICEVUTO IL 07-03-2024.pdf', 'proposta'),
  ('13216357 / 1', 'Mazda CX-60 3.3L e-Skyactiv MHEV', '594,11', 48, 80000, 49572.13, null, '25/07/2024', false, 'PROPOSTA DI NOLEGGIO CX60 - RICEVUTO IL 28-06-2024.pdf', 'proposta'),
  ('13216357 / 3', 'Mazda CX-60 3.3L e-Skyactiv MHEV Homura Auto (colore Machine Gray)', '682,17', 48, 80000, 49572.13, '5.500', '25/07/2024', true, '956982_Accettazione_20Proposta_20di_20Noleggio.pdf', 'accettata: lettera «Accettazione proposta di noleggio»; anticipo 5.500 € + IVA; quota locazione 373,60 e quota servizi 308,57 (IVA esclusa); segue l''accettazione del contratto quadro Arval del 12/07/2024 (K26858)')
) as o(offerta, veicolo, canone, mesi, km, listino, anticipo, validita, accettata, nome, note)
on conflict (offerta) do nothing;
