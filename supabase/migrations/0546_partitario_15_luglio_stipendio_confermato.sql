-- 0546: bonifico 15/07/2026 di 1.000 € a Vincenzo Ceraldi (mov. 4329). La ricevuta MB0T19228577 non scrive la natura (causale solo «Vincenzo ceraldi»).
-- Il titolare (21/11/2026) conferma: stipendio.
update public.partitario_stipendi
set nota = 'ricevuta banca MB0T19228577 del 15/07/2026: causale «Vincenzo ceraldi» (solo il nome). Natura CONFERMATA dal titolare il 21/11/2026: stipendio (non letta nel documento)'
where id = 1662;
