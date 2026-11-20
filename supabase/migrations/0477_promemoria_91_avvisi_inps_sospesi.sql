-- Promemoria 91 (titolare, 20/11/2026): due avvisi di addebito INPS vecchi ancora sospesi
-- (371 2011 20001963 21 e 371 2012 00047648 48), 9.047,19 euro in tutto al 16/10/2026.
-- Dichiarazione di sospensione legale (SL1) per prescrizione presentata il 28/06/2023: manca l'esito.
-- Il testo completo è nel database; qui resta la traccia della modifica.
insert into public.promemoria_titolare (argomento, dettaglio, stato, da_riproporre_il)
select 'INPS: due avvisi di addebito vecchi ancora «sospesi», 9.047,19 euro in tutto: chiedere l''annullamento (20/11/2026)',
       'Avviso 371 2011 20001963 21 (notificato il 06/07/2011, residuo 4.110,12) e avviso 371 2012 00047648 48 (notificato il 28/05/2012, residuo 4.937,07): sospesi sul portale della riscossione al 16/10/2026. Dichiarazione SL1 per prescrizione presentata il 28/06/2023; nessuna risposta in archivio. Chiedere al consulente se l''INPS ha risposto e, se no, chiedere il discarico.',
       'aperto', date '2026-11-21'
 where not exists (select 1 from public.promemoria_titolare where argomento like 'INPS: due avvisi di addebito vecchi ancora «sospesi»%');
