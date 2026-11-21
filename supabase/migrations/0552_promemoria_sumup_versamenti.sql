-- 0552: domanda per il titolare (21/11/2026), emersa dal resoconto SumUp mensile (migrazione 0551).
-- Settembre 2026: SumUp ha «depositato» 61.381,53 € (lordo 124.640,24, commissioni 548,29, in attesa 62.710,42), ma in banca non c'è nessun accredito con causale SumUp
-- (solo due giroconti da 10.000 € del 15 e 30/09, senza la parola SumUp). Agosto: depositato 22.303,18 contro 8.000 € «GIROCONTO DA SUMUP»; ottobre: 48.434,38 contro 25.000 €.
insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio)
select date '2026-11-23', 'SumUp: dove vanno a finire i versamenti?',
       'SumUp segna come depositato 22.303 € ad agosto, 61.381 € a settembre, 48.434 € a ottobre. In banca (BPM) risultano giroconti da SumUp per 8.000 € ad agosto e 25.000 € a ottobre; a settembre solo due giroconti da 10.000 € senza la parola SumUp. Il resto resta nel saldo del conto SumUp, va su un altro conto o ha un''altra causale? Serve l''estratto del conto SumUp (saldo e bonifici in uscita) per chiudere la differenza.'
where not exists (select 1 from public.promemoria_titolare where argomento = 'SumUp: dove vanno a finire i versamenti?');
