-- 0424: codice MB delle ricevute di bonifico riletto dal testo (19/11/2026).
-- Errore trovato: la tabella `ricevute_bonifico_mb` (0167, 15/11/2026) cercava il codice solo dopo «RIF. INTERNO»; in molte ricevute il codice sta prima
-- («DATA 16/03/2026 MB0B30867928 RIF. INTERNO …»): 691 righe erano rimaste vuote. Ora si cercano le tre forme; i collegamenti movimento ↔ ricevuta si rifanno.
update public.ricevute_bonifico_mb r set mb = x.mb_new
from (
  select d.id,
         coalesce((regexp_match(t.testo,'RIF\.\s*INTERNO\s*(MB[0-9A-Z]{8,12})'))[1],
                  (regexp_match(t.testo,'(MB[0-9A-Z]{8,12})\s+RIF\.\s*INTERNO'))[1],
                  (regexp_match(t.testo,'DATA\s+\d\d/\d\d/\d{4}\s+(MB[0-9A-Z]{8,12})'))[1]) as mb_new
  from public.documenti d join public.documenti_testo t on t.documento_id = d.id
  where d.categoria = 'Banca - bonifici e contabili') x
where r.documento_id = x.id and r.mb is null and x.mb_new is not null;

insert into public.collegamenti(da_tipo, da_id, a_tipo, a_id, relazione, fonte, nota)
select distinct 'movimento', m.movimento_id::text, 'documento', r.documento_id::text,
  case when mv.descrizione !~ 'FAVORE' and mv.descrizione ~* '(SPESE|COMM|PERC)' then 'commissione del bonifico' else 'ricevuta di bonifico' end,
  'riordino 19/11/2026', 'stesso codice MB ' || r.mb
from public.ricevute_bonifico_mb r join public.movimenti_banca_mb m using (mb) join public.movimenti_banca mv on mv.id = m.movimento_id
where not exists (select 1 from public.collegamenti c where c.da_tipo = 'movimento' and c.da_id = m.movimento_id::text and c.a_id = r.documento_id::text);
