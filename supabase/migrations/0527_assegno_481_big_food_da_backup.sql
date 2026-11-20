-- 0527: assegno n. 0208769481 del 31/08/2026 (movimento banca 4622, 778,54 €) = fatture Big Food V1058209 (767,48 €) + V1058376 (11,06 €) del 25/08/2026.
-- Fonte: backup delle fatture del titolare (backup_fatture_ceraldi_2026-11-20.json): le due fatture risultano pagate con l'assegno 0208769481-11 il 31/08/2026 («pagamento di gruppo», totale 778,54 €).
-- Controllo: 767,48 + 11,06 = 778,54 € = importo del movimento in banca, al centesimo. Il movimento in banca dice «VOSTRO ASSEGNO N. 0208769481».
insert into public.banca_collegamenti (fonte, movimento_id, data_pagamento, fattura_id, importo, esito, motivo)
select 'banca', 4622, date '2026-08-31', v.fid::uuid, v.imp, 'titolare',
  'backup fatture del titolare 20/11/2026: assegno 0208769481 del 31/08/2026 pagamento di gruppo V1058209 (767,48) + V1058376 (11,06) = 778,54 €'
from (values ('119b623c-be1c-4eba-a497-b3ca6eccb7be', 767.48::numeric), ('ece7f72e-c071-4e8c-9573-6462bdf8bb28', 11.06::numeric)) v(fid, imp)
where not exists (select 1 from public.banca_collegamenti b where b.annullato_il is null and b.fattura_id = v.fid::uuid);
