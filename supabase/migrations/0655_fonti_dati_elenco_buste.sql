-- 0655: «Da dove arrivano i dati»: elenco delle buste paga dello studio (lettore 0654).
insert into public.fonti_dati (chiave, gruppo, dato, arriva_da, cartella_drive, si_legge_da, lavori, tabelle, viste, pagine, associazione)
values ('elenco_buste_paga', 'Personale', 'Elenco delle buste paga dello studio (Lista buste paga)', 'Foglio Excel scaricato dal portale dello studio paghe (posta o cartella).', '—',
        'Contenuto del foglio: persona, mese o «Tredicesima»/«Quattordicesima», anno, data di emissione, netto.', array['elenco-buste-leggi']::text[], 'documenti_testo, partitario_stipendi', 'paghe_cedolini',
        'Fascicolo paghe', 'Le 13ª e 14ª sono buste separate: se dal 2023 non sono nei cedolini né nel partitario si scrivono nel partitario con il netto dell''elenco; la persona si riconosce solo se il nome dell''elenco entra nel nominativo di una sola persona. I mesi normali non si toccano: hanno il PDF.')
on conflict (chiave) do nothing;
