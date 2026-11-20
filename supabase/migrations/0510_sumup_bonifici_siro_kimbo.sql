-- 0510: bonifici SumUp a fornitori trovati nel resoconto transazioni SumUp (movimenti_sumup) e confermati dal backup dell'app «Fatture Ceraldi» del 20/11/2026.
-- Stesso importo al centesimo e stesso fornitore: Siro 2/3293 (672,00, 04/11), Siro 2/3362 (610,00, 11/11), Kimbo 0070037401 (751,38, 12/11).
-- Stesso schema delle altre ricevute SumUp già registrate (prima_nota registro «sumup», esito «dichiarato»). CORREGGE quanto detto prima: Siro non era «senza pagamento», mancava solo il conto SumUp.
-- Nessun drop, nessuna cancellazione.
insert into public.prima_nota (registro, data, importo, fattura_id, riferimento, metodo, esito, nota, fonte)
select 'sumup', v.d, -v.imp, v.fid, 'SumUp ' || v.cod, 'bonifico', 'dichiarato',
  'bonifico SumUp del ' || to_char(v.d,'DD/MM/YYYY') || ' di ' || v.imp || ' € a ' || v.ben || ' (codice ' || v.cod || ', nel resoconto transazioni SumUp del 16/11/2026); stesso importo della fattura ' || v.num,
  'resoconto SumUp del titolare (16/11/2026), controllo 20/11/2026'
from (values
  (date '2026-11-04', 672.00::numeric, '56ce77f6-b7d0-4830-909b-7948d8cd3731'::uuid, 'CO5N5276JV', 'Siro srl', '2/3293'),
  (date '2026-11-11', 610.00::numeric, 'bf054008-75d5-4126-856c-dccd7a39dbe5'::uuid, 'C9YREX3N7X', 'Siro srl', '2/3362'),
  (date '2026-11-12', 751.38::numeric, 'e8df7532-fb49-45a3-8acf-bf24e33d03c4'::uuid, 'CDEZJ6XQJ2', 'Kimbo Spa', '0070037401')
) as v(d, imp, fid, cod, ben, num)
where not exists (select 1 from public.prima_nota p where p.fattura_id = v.fid and p.annullato_il is null and p.esito = 'dichiarato');
