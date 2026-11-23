-- 0668 (23/11/2026, richiesta del titolare: «riaccendi cedolini-dividi e leggi-cedolini»): si riaccendono i due lavori dei cedolini, spenti nel ritorno allo «stato di ieri mattina».
--   leggi-cedolini (id 10): ogni minuto, legge dal CONTENUTO i cedolini nuovi (carica_cedolino).
--   cedolini-dividi (id 64): ogni 15 minuti, 2 PDF per giro, divide i PDF con più dipendenti (vista cedolini_da_dividere, 47 PDF in attesa).
select cron.alter_job(10, active := true);
select cron.alter_job(64, active := true);
