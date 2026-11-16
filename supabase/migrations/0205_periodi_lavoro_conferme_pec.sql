-- Conferme dei periodi di lavoro dai moduli di recesso ricevuti in PEC (Ministero del Lavoro, dimissioni volontarie).
-- Moscato: dimissioni trasmesse 30/06/2026, decorrenza 01/07/2026. Luglio 2026 non dovuto; agosto 2026 = conteggio finale (netto 12.721,62).
update public.periodi_lavoro set stato = 'letta', nota = 'confermato da modulo dimissioni (PEC 30/06/2026, decorrenza 01/07/2026). Luglio 2026 non dovuto; agosto 2026 = conteggio finale.' where nominativo = 'MOSCATO EMANUELE' and assunzione = date '2012-03-13';
update public.periodi_lavoro set nota = 'confermato da modulo dimissioni (PEC 30/07/2026, decorrenza 31/08/2026).' where nominativo = 'POCCI SALVATORE' and assunzione = date '2025-03-25';
update public.periodi_lavoro set nota = 'confermato da modulo dimissioni (PEC 15/10/2026, decorrenza 01/11/2026; contratto a termine dal 13/12/2025).' where nominativo = 'RUSSO CARMINE' and assunzione = date '2025-12-13';
update public.periodi_lavoro set nota = 'confermato da modulo dimissioni (PEC 03/03/2025, decorrenza 04/03/2025; contratto a termine).' where nominativo = 'MORRA ANTONIO' and assunzione = date '2025-01-08';
update public.periodi_lavoro set nota = 'confermato da modulo dimissioni (PEC 01/04/2025, decorrenza 02/04/2025; contratto a termine).' where nominativo = 'DI STASIO SALVATORE' and assunzione = date '2025-03-25';
update public.periodi_lavoro set nota = 'confermato da modulo dimissioni (PEC 10/10/2023, decorrenza 11/10/2023).' where nominativo = 'ARIANTE MARCELLA' and assunzione = date '2022-07-12';
update public.periodi_lavoro set nota = 'confermato da modulo dimissioni (PEC 10/10/2023, decorrenza 11/10/2023).' where nominativo = 'CAROTENUTO ANTONELLA' and assunzione = date '2022-07-12';
