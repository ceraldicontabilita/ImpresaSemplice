-- 0483: Iazzetta Francesco, paga di luglio 2026 (cedolino 1.380,00 €) risultava senza pagamento (20/11/2026).
-- Il titolare dice «è stato pagato»: trovato il bonifico bancario del 06/08/2026 di 1.380,00 € (movimento banca 4507, ricevuta Banco BPM MB0B00927281 «a favore di Iazzetta Francesco»,
-- avviso della banca in Gmail delle 17:18). Non era nel partitario. Prova fatta prima (1 riga + 1 riferimento). Nessun drop, nessuna cancellazione.
with ins as (
  insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, movimento_id, nota)
  select 'IAZZETTA FRANCESCO', date '2026-08-06', 'acconto', 'bonifico 06/08/2026', 1380.00, 4507,
         'bonifico bancario del 06/08/2026 a favore di Iazzetta Francesco (ricevuta Banco BPM MB0B00927281, avviso della banca in Gmail); paga di luglio 2026; risposta del titolare 20/11/2026'
  where not exists (select 1 from public.partitario_stipendi p where p.dipendente = 'IAZZETTA FRANCESCO' and p.data = date '2026-08-06' and p.tipo = 'acconto')
  returning id
)
insert into public.pagamenti_riferimenti (partitario_id, riferimento, dipendente, data, importo, movimento_id, codice_banca, documento_id, causale, fonti, certezza, nota)
select ins.id, 'MB0B00927281', 'IAZZETTA FRANCESCO', date '2026-08-06', 1380.00, 4507, 'MB0B00927281', '4c31608b-e0f6-4081-9863-21c23a66231a'::uuid, null,
       'estratto conto; ricevuta bonifico Banco BPM; avviso della banca (Gmail)', 'certo', 'ricevuta «a favore di Iazzetta Francesco», 1.380,00 € del 06/08/2026'
from ins;
