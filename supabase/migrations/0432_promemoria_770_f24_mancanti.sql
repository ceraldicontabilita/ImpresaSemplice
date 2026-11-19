-- 0432: domanda per il titolare sui versamenti del 770 senza F24 (19/11/2026).
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-26', 'Modello 770: 51 versamenti senza F24 nell''archivio (19/11/2026)',
$t$Ho riconfrontato i versamenti dei modelli 770 con gli F24 letti (anche sommando le righe dello stesso F24 e cercando lo stesso importo con periodo diverso). Da 79 «F24 non trovato» sono passati a 51; 8 hanno un F24 con stesso importo ma periodo diverso (codice 1701 del 2024: nel F24 è scritto il 2023; 1712 e 4731: periodo spostato) e 20 sono tornati a posto sommando le righe (per esempio 3848: 63,08 + 10,50 = 73,58).
Restano senza F24: 30 versamenti del 2014 (7.886 €, codici 1001, 1012, 1040, 3802: nell'archivio ci sono solo 7 F24 del 2014), 1 del 2016, 1 del 2017, 3 del 2018 (1.216 €), 3 del 2020, 4 del 2021, 6 del 2022 (1.365 €, codici 3802, 3847, 3848), 2 del 2023 e 1 del 2024.
Domanda: hai gli F24 del 2014 (febbraio-novembre) e questi pochi altri? Vanno chiesti al commercialista o scaricati dal cassetto fiscale. Senza, resta scritto «F24 non trovato», non «non pagato».
Inoltre 102 versamenti risultano pagati in ritardo senza ravvedimento: sono dati del 770, nessun F24 manca.$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Modello 770: 51 versamenti senza F24%');
