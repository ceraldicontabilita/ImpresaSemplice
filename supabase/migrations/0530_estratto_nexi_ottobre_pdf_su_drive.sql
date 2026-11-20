-- 0530: il PDF dell'estratto Nexi con chiusura 31/10/2026 è stato messo su Drive (03 Banca e pagamenti/Carte di credito) e collegato al documento.
insert into public.documenti_posizioni (documento_id, drive_id, percorso, visto_il)
select d.id, '1MQ8TkhkKChqQpGq7JAK9AoJBA5UyUa_j', '1i2-dSeAocKAjezXHE6vV1j8wEeOKevaI', now()
from public.documenti d
where d.sha256 = '6031f104945392e923e95b45e42c5f3d57711afad668b3e1054c4b8c03ac909e'
  and not exists (select 1 from public.documenti_posizioni p where p.documento_id = d.id);
