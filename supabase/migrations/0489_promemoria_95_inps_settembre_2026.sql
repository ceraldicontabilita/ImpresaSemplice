-- Promemoria 95 (titolare, 20/11/2026): delega INPS di settembre 2026 (6.647,39 €) non risultante pagata.
-- Il testo completo è nel database (promemoria_titolare, id 95).
insert into public.promemoria_titolare (argomento, dettaglio, stato, da_riproporre_il)
select 'INPS settembre 2026: delega di 6.647,39 euro non risulta pagata (20/11/2026)',
       'Delega F24 con scadenza 16/10/2026 (saldo 6.647,39 €). Nessuna quietanza in archivio. Se non è stata pagata va sentito il commercialista per la scadenza; se è stata pagata va caricata la quietanza.',
       'aperto', date '2026-11-21'
 where not exists (select 1 from public.promemoria_titolare where argomento like 'INPS settembre 2026: delega di 6.647,39%');
