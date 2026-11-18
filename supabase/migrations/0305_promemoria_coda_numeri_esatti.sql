-- 0305: numeri esatti nel promemoria della coda Lotti (1.458 associati, 122 esclusi).
update public.promemoria_titolare
   set dettaglio = replace(replace(dettaglio, 'circa 1.300 prodotti', '1.458 prodotti'), 'circa 80 righe', '122 righe')
 where argomento = 'Coda Lotti: 23 prodotti non chiari e controllo dei nomi generici';
