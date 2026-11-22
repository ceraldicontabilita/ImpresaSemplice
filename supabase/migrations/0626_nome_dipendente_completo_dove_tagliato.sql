-- 0626: nelle 5 tabelle degli stipendi il nome tagliato a 30 caratteri (limite del lettore dei cedolini) diventa il nome intero della STESSA persona
-- (quella dell'id compilato in 0623/0625; per «RABUKKKANA» vale la conferma del titolare del 22/11/2026). Il testo resta l'etichetta, l'id è il legame.
update public.partitario_stipendi t set dipendente = d.nominativo from public.dipendenti d where d.id = t.dipendente_id and upper(trim(t.dipendente)) <> upper(trim(d.nominativo));
update public.pagamenti_riferimenti t set dipendente = d.nominativo from public.dipendenti d where d.id = t.dipendente_id and upper(trim(t.dipendente)) <> upper(trim(d.nominativo));
update public.cedolini_storici_drive t set dipendente = d.nominativo from public.dipendenti d where d.id = t.dipendente_id and upper(trim(t.dipendente)) <> upper(trim(d.nominativo));
update public.prima_nota_excel_mensile t set dipendente = d.nominativo from public.dipendenti d where d.id = t.dipendente_id and upper(trim(t.dipendente)) <> upper(trim(d.nominativo));
update public.prima_nota_excel_pagamenti t set dipendente = d.nominativo from public.dipendenti d where d.id = t.dipendente_id and upper(trim(t.dipendente)) <> upper(trim(d.nominativo));
