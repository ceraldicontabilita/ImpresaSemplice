-- 0467 (NESSUN EFFETTO: applicata ma ha trovato 0 righe, perché le 103 ricevute sono già nel censimento approvato; la correzione vera è nella 0468): 103 ricevute di bonifico Banco BPM (sottotipo ricevuta_bonifico_banco_bpm) erano nella categoria «POS e pagamenti elettronici»:
-- sono ricevute di bonifico a favore di Ceraldi Group (letto il testo: «BONIFICO RICEVUTA PER BENEFICIARIO», banca 06009 01788, 102 da Satispay Europe e 1 giroconto da SumUp da 8.000 €).
-- Decisione del titolare del 18/11/2026: vanno in «Banca - bonifici e contabili». Cambia la categoria, registra la correzione e rimette in coda lo spostamento dei soli 103 originali su Drive
-- (le 25 copie restano in «99 Copie da eliminare/Copie identiche»). Nessun drop, nessuna cancellazione.
with m as (
  select d.id
  from public.documenti d
  join public.documenti_testo t on t.documento_id = d.id
  where d.categoria = 'POS e pagamenti elettronici'
    and d.sottotipo = 'ricevuta_bonifico_banco_bpm'
    and t.testo ~* 'ricevuta per beneficiario' and t.testo ~* 'ceraldi group'
    and not exists (select 1 from public.censimento_contenuto c where c.documento_id = d.id and c.approvato_il is not null)
), ins as (
  insert into public.categorie_correzioni (documento_id, da, a, motivo)
  select m.id, 'POS e pagamenti elettronici', 'Banca - bonifici e contabili',
         'ricevuta di bonifico Banco BPM a favore di Ceraldi Group, letta dal testo (decisione del titolare 18/11/2026; ricevute bonifico BPM fuori da POS, 20/11/2026)'
  from m
  where not exists (select 1 from public.categorie_correzioni x where x.documento_id = m.id and x.a = 'Banca - bonifici e contabili' and x.motivo like '%ricevute bonifico BPM fuori da POS, 20/11/2026%')
  returning documento_id
), upd as (
  update public.documenti d set categoria = 'Banca - bonifici e contabili'
  from m where d.id = m.id and d.categoria = 'POS e pagamenti elettronici'
  returning d.id
)
update public.drive_pdf f
set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
from public.documenti_posizioni p
where p.drive_id = f.drive_id
  and p.documento_id in (select id from upd)
  and p.id = (select min(p2.id) from public.documenti_posizioni p2 where p2.documento_id = p.documento_id)
  and f.stato = 'fatto' and f.esito not in ('copia', 'gia_presente');
