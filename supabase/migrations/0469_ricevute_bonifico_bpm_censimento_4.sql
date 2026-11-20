-- 0469 (completa la 0468: 4 ricevute Satispay con spazi particolari nel testo, 24/04, 29/04, 18/04 e 22/04/2024, lette una per una): le 103 ricevute di bonifico Banco BPM (sottotipo ricevuta_bonifico_banco_bpm) erano in «POS e pagamenti elettronici».
-- Il testo di tutte dice «BONIFICO RICEVUTA PER BENEFICIARIO», banca 06009 01788, a favore di Ceraldi Group (102 da Satispay Europe, 1 giroconto da SumUp di 8.000 €).
-- Decisione del titolare del 18/11/2026: vanno in «Banca - bonifici e contabili». Sono già nel censimento approvato (con il nome scritto dal contenuto):
-- cambio la cartella nel censimento e rinnovo l'approvazione, così la coda drive_da_spostare le porta nella cartella giusta. Le 25 copie restano dove sono.
-- Nessun drop, nessuna cancellazione.
with m as (
  select d.id
  from public.documenti d
  join public.censimento_contenuto c on c.documento_id = d.id and c.approvato_il is not null
  join public.documenti_testo t on t.documento_id = d.id
  where d.categoria = 'POS e pagamenti elettronici'
    and d.sottotipo = 'ricevuta_bonifico_banco_bpm'
    and t.testo ~* 'ricevuta\W+per\W+beneficiario' and t.testo ~* 'ceraldi group'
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
update public.censimento_contenuto c
set cartella = '03 Banca e pagamenti/Bonifici e contabili', approvato_il = now(),
    nota = concat_ws('; ', c.nota, 'spostata da POS a Bonifici e contabili (decisione del titolare 18/11/2026, 20/11/2026)')
from upd where c.documento_id = upd.id;
