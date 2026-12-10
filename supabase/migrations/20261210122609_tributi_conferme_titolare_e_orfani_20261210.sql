-- Conferme del titolare del 10/12/2026 (chat): abbinamenti tributi con prova ufficiale
-- e pulizia di 3 record senza collegamento (riscontro ALBERO_RELAZIONI del 03/12/2026).

update public.tributi_f24_abbinamenti
   set da_confermare = false,
       confermato_il = now(),
       nota = concat_ws(' · ', nullif(nota, ''), 'Confermato dal titolare il 10/12/2026: prova nel Cassetto fiscale')
 where da_confermare
   and esito in ('pagato_trovato_in_cassetto','pagato_in_ritardo','differenza_arrotondamento',
                 'pagato_con_altro_anno','pagato_con_altro_periodo','rettificato_da_dichiarazione',
                 'pagato_parziale_differenza');

update public.tributi_cartelle_abbinamenti
   set da_confermare = false,
       confermato_il = now(),
       nota = concat_ws(' · ', nullif(nota, ''), 'Confermato dal titolare il 10/12/2026: prova nella cartella')
 where da_confermare
   and esito in ('pagato_con_cartella','sgravato_tributo_gia_pagato','chiuso_con_cartella_pagato_o_sgravato');

-- Righe vuote in fondo al foglio Excel paghe: nessun nome, anno 0, importo 0. Non sono pagamenti.
delete from public.prima_nota_excel_pagamenti
 where dipendente_id is null and anno = 0 and coalesce(importo, 0) = 0
   and upper(coalesce(dipendente, '')) = 'SENZA NOME';

-- Proposta di categoria per un documento che non esiste più in nessuna tabella.
delete from public.categorie_proposte c
 where c.documento_id is not null
   and not exists (select 1 from public.documenti d where d.id = c.documento_id);

alter table public.categorie_proposte validate constraint categorie_proposte_documento_id_albero_fk;
