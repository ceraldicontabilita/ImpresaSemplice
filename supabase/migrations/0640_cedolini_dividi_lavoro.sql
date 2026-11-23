-- 0640 (23/11/2026): lavoro pianificato `cedolini-dividi` (ogni 15 minuti, 2 PDF per giro, solo se ce ne sono da dividere)
-- e pulizia della prima prova: 7 parti erano copie di quattordicesime già presenti; i loro PDF (creati da me) sono stati
-- cestinati su Drive (recuperabili 30 giorni). Le righe restano, segnate come cestinate. La funzione ora non carica più
-- su Drive le parti che sono copie di cedolini già nel gestionale.
update public.documenti_posizioni p set percorso = 'cestino (copia di un cedolino già presente, 23/11/2026)'
from public.documenti_parti q
where q.parte_id = p.documento_id and q.documento_id = '5d811b6b-8b04-4852-88dd-1e161c0e1891';
update public.documenti d set motivo = d.motivo || ': PDF cestinato su Drive (la pagina resta nel PDF originale)'
from public.documenti_parti q
where q.parte_id = d.id and q.documento_id = '5d811b6b-8b04-4852-88dd-1e161c0e1891' and d.esito_lettura = 'scartato' and d.motivo not like '%cestinato%';

select cron.schedule('cedolini-dividi', '9-59/15 * * * *',
  $$select public.avvia_funzione('cedolini-dividi', '{"limite":2}'::jsonb) where exists (select 1 from public.cedolini_da_dividere)$$);
