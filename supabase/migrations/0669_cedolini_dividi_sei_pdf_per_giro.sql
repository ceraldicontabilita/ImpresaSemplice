-- 0669 (23/11/2026, richiesta del titolare: «aumenta i PDF per giro»): `cedolini-dividi` divide 6 PDF per giro invece di 2 (il massimo della funzione è 10; il primo giro con 2 PDF è durato circa 13 secondi).
-- Resta ogni 15 minuti (minuti 9, 24, 39, 54): i 45 PDF in attesa finiscono in circa 2 ore.
select cron.alter_job(64, command := $c$select public.avvia_funzione('cedolini-dividi', '{"limite":6}'::jsonb) where exists (select 1 from public.cedolini_da_dividere)$c$);
