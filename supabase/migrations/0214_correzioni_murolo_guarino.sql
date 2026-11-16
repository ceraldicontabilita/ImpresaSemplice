-- Correzioni confermate dal titolare: Murolo nov 2025 netto 121,00 (cedolino); Guarino nov 2024 netto 0,00 (cedolino; il valore 2.344,86 del LUL non era di Guarino).
update public.voci_mese_certificate set netto = 121.00 where nominativo = 'MUROLO MARIO' and anno = 2025 and mese = 11 and netto = 345.17;
update public.voci_mese_certificate set netto = 0.00 where nominativo = 'GUARINO GIULIANO' and anno = 2024 and mese = 11 and netto = 2344.86;
