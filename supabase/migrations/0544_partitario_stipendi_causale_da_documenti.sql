-- 0544: causale dei 4 bonifici a Ceraldi Vincenzo / Valerio (luglio-agosto 2026) letta dalle RICEVUTE della banca, non dalle regole.
-- Contesto (titolare, 20/11/2026): «Natura: acconto stipendio» veniva dalla regola «bonifico senza causale: probabile acconto» (migrazione 0186)
-- e dai nomi delle notifiche Gmail «Info Bonifico». Il dato va letto dai documenti ufficiali. Cambiano solo le note; il tipo resta com'è finché il titolare non conferma.
-- Ricevute lette: MB0T15649337 (10/07, «Vincenzo ceraldi stipendi»), MB0T19228577 (15/07, «Vincenzo ceraldi», nessuna natura),
-- MB0B98112736 (03/08, «Ceraldi Vincenzo stip luglio 2026»), MB0B98112681 (03/08, «Ceraldi Valerio stip luglio 2026»).
update public.partitario_stipendi set nota = 'causale letta nella ricevuta banca MB0T15649337 del 10/07/2026: «Vincenzo ceraldi stipendi». Il tipo «acconto» resta da confermare (importo alto)' where id = 1661;
update public.partitario_stipendi set nota = 'ricevuta banca MB0T19228577 del 15/07/2026: causale «Vincenzo ceraldi» (solo il nome, nessuna natura scritta). Natura DA CONFERMARE dal titolare' where id = 1662;
update public.partitario_stipendi set nota = 'causale letta nella ricevuta banca MB0B98112736 del 03/08/2026: «Ceraldi Vincenzo stip luglio 2026». Il tipo «acconto» resta da confermare' where id = 1755;
update public.partitario_stipendi set nota = 'causale letta nella ricevuta banca MB0B98112681 del 03/08/2026: «Ceraldi Valerio stip luglio 2026». Il tipo «acconto» resta da confermare' where id = 137;
