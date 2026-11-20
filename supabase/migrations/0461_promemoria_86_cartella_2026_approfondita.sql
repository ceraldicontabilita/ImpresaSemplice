-- Promemoria 86: approfondimento sulla cartella 071 2026 00472218 30 (titolare, 20/11/2026).
-- Solo dati, già applicato sul database (testo completo nel promemoria e in docs/PROMEMORIA_APERTI.md).
update public.promemoria_titolare set dettaglio = dettaglio || ' APPROFONDIMENTO SULLA CARTELLA 071 2026 00472218 30 (20/11/2026): vedi docs/PROMEMORIA_APERTI.md, promemoria 86.'
 where argomento like 'Cartelle: 0,14 euro rimasti sulla cartella del 770/2020%' and dettaglio not like '%APPROFONDIMENTO SULLA CARTELLA 071 2026%';
