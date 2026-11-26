update public.documenti_posizioni p set percorso = 'cestino (copia di un cedolino già presente, 23/11/2026)'
from public.documenti_parti q
where q.parte_id = p.documento_id and q.documento_id = '5d811b6b-8b04-4852-88dd-1e161c0e1891';
update public.documenti d set motivo = d.motivo || ': PDF cestinato su Drive (la pagina resta nel PDF originale)'
from public.documenti_parti q
where q.parte_id = d.id and q.documento_id = '5d811b6b-8b04-4852-88dd-1e161c0e1891' and d.esito_lettura = 'scartato' and d.motivo not like '%cestinato%';

select cron.schedule('cedolini-dividi', '9-59/15 * * * *',
  $$select public.avvia_funzione('cedolini-dividi', '{"limite":2}'::jsonb) where exists (select 1 from public.cedolini_da_dividere)$$);
