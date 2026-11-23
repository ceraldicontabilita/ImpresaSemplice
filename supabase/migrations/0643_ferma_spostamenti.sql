-- 0643 (23/11/2026): il titolare segnala che il riordino ha spostato file già classificati.
-- Fermati tutti i lavori che spostano, cestinano o creano file su Drive (non cancellati, solo sospesi):
-- 3 ordina-sposta, 44 censimento-approva (già fermi), 61 drive-copie-cestina, 4 ordina-nuovi, 43 censimento-contenuto, 64 cedolini-dividi.
select cron.alter_job(61, active := false);
select cron.alter_job(4, active := false);
select cron.alter_job(43, active := false);
select cron.alter_job(64, active := false);
select cron.alter_job(3, active := false);
select cron.alter_job(44, active := false);
