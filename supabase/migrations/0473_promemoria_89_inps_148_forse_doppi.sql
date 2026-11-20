-- Promemoria 89 (titolare, 20/11/2026): dopo la revoca della dilazione INPS del 02/12/2020
-- risultano pagati sia un F24 di 148,00 (03/02/2022) sia il resto dell'avviso di addebito
-- 371 2022 00002766 08 000 (144,48 con PagoPA il 20/10/2022). Da verificare se è un doppione.
-- Il testo completo è nel database; qui resta la traccia della modifica.
insert into public.promemoria_titolare (argomento, dettaglio, stato, da_riproporre_il)
select 'INPS: 148,00 euro forse pagati due volte dopo la revoca della dilazione di dicembre 2020 (20/11/2026)',
       'Dilazione INPS del 02/12/2020 revocata il 27/12/2021; ottava rata pagata il 28/12/2021; avviso di addebito 371 2022 00002766 08 000 di 909,06, sgravio 764,89, resto 144,48 pagato con PagoPA il 20/10/2022. Il 03/02/2022 pagato anche un F24 RC01 2/2020-8/2020 di 148,00 che non compare tra gli sgravi: chiedere al consulente del lavoro se nel Cassetto previdenziale risulta a credito.',
       'aperto', date '2026-11-21'
 where not exists (select 1 from public.promemoria_titolare where argomento like 'INPS: 148,00 euro forse pagati due volte%');
