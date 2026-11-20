-- 0477: ultime 4 risposte del titolare sui bonifici SumUp (20/11/2026). Prova fatta prima (righe attese 2, 2, 3, 1, 1, 1: coincise).
-- 1) Vincenzo 26/10 e i bonifici del 01/11 (Vincenzo e Valerio) sono rimborsi di finanziamento: esclusi dal partitario, Vincenzo 26/10 era già in finanziamenti_soci.
-- 2) Iazzetta 11/09: il pagamento è di agosto (nota). 3) Vandemoortele 995,95: 540,27 + 396,97 (fattura 8528020169, riga 625) + 58,71 (riga 931 della 8528021612, prima banca/da_verificare senza movimento) = 995,95: ricevuta agganciata.
-- Nessun drop, nessuna cancellazione.
insert into public.finanziamenti_soci (socio, direzione, data, importo, riferimento, movimento_id, fonte, nota)
select v.socio, 'rimborso_a_socio', date '2026-11-01', 1500.00, 'bonifico SumUp 01/11/2026 rimborso finanziamento', null, 'conto SumUp (risposta del titolare 20/11/2026)', 'movimento del conto SumUp, senza ricevuta; non negli estratti della banca'
from (values ('CERALDI VINCENZO'), ('CERALDI VALERIO')) v(socio)
where not exists (select 1 from public.finanziamenti_soci f where f.socio = v.socio and f.data = date '2026-11-01' and f.importo = 1500.00 and f.direzione = 'rimborso_a_socio');

insert into public.movimenti_soci (socio, categoria, data, periodo, causale, importo, movimento_id, fonte, nota)
select v.socio, 'rimborso_finanziamento', date '2026-11-01', 'novembre 2026', 'rimborso finanziamento', 1500.00, null, 'conto SumUp (risposta del titolare 20/11/2026)', 'movimento del conto SumUp, senza ricevuta'
from (values ('CERALDI VINCENZO'), ('CERALDI VALERIO')) v(socio)
where not exists (select 1 from public.movimenti_soci m where m.socio = v.socio and m.data = date '2026-11-01' and m.importo = 1500.00 and m.categoria = 'rimborso_finanziamento');

update public.partitario_stipendi
set escluso = true, motivo_esclusione = 'rimborso finanziamento soci (risposta del titolare 20/11/2026): registrato in finanziamenti_soci, non è stipendio'
where tipo = 'acconto' and not escluso
  and riferimento in ('bonifico 26/10/2026 SumUp C9ZXKBL3P2', 'bonifico 01/11/2026 SumUp COWG5RBQ7P', 'bonifico 01/11/2026 SumUp C9ZXMQB2LW');

update public.partitario_stipendi
set nota = nota || ' | Il titolare (20/11/2026): la causale «paga ottobre 2026» è sbagliata, il pagamento è di agosto (importo del cedolino di agosto).'
where riferimento = 'bonifico 11/09/2026 SumUp CDK4E4ZMZW' and nota not like '%la causale «paga ottobre 2026» è sbagliata%';

update public.prima_nota
set riferimento = 'ricevuta SumUp 36338843cb04',
    nota = concat_ws(' | ', nullif(nota, ''), 'bonifico dal conto SumUp del 06/08/2026 di 995.95 € (fatture 8528015144, 8528018470, 8528018771 + 8528020169 + 58,71 € della 8528021612; risposta del titolare 20/11/2026)')
where id = 625 and registro = 'sumup' and riferimento is null and annullato_il is null;

update public.prima_nota
set registro = 'sumup', esito = 'dichiarato', riferimento = 'ricevuta SumUp 36338843cb04',
    nota = concat_ws(' | ', nullif(nota, ''), 'era «banca / da_verificare» senza movimento: è la quota di 58,71 € del bonifico SumUp del 06/08/2026 di 995.95 € (risposta del titolare 20/11/2026; 540,27 + 396,97 + 58,71 = 995,95)')
where id = 931 and registro = 'banca' and esito = 'da_verificare' and importo = -58.71 and annullato_il is null;

update public.promemoria_titolare
set stato = 'chiuso', dettaglio = dettaglio || E'\n\nCHIUSO il 20/11/2026 (migrazione 0477): Vincenzo 26/10 e bonifici del 01/11 = rimborso finanziamento; Iazzetta 11/09 = agosto; Vandemoortele 995,95 = 3 fatture + 8528020169 (396,97) + 58,71 della 8528021612 (la riga di 58,71 era «banca / da_verificare» senza movimento, ora è agganciata alla ricevuta SumUp). Resta solo il cedolino di fine rapporto di Pocci.'
where argomento like 'Bonifici SumUp: restano 4 punti da chiarire%' and stato = 'aperto';

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-27', 'Pocci: manca il cedolino di fine rapporto (20/11/2026)',
$t$Il bonifico di 4.062,76 € del 06/11/2026 a Salvatore Pocci («Saldo Stipendi») comprende il fine rapporto (risposta del titolare), ma nel database non c'è il cedolino di fine rapporto: il partitario mostra solo 2.991,76 € dovuti, quindi 1.071,00 € non hanno il cedolino. Domanda: mi puoi mettere il cedolino finale (e il TFR) in «00 DA LEGGERE» su Drive?$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Pocci: manca il cedolino di fine rapporto%');
