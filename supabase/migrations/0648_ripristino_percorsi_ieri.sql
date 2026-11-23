-- 0648 (23/11/2026): il titolare ordina «riporta tutto allo stato di ieri mattina».
-- La cartella del PC è stata riportata ai percorsi di ieri: le fatture estere sono di nuovo in «01 Fatture/Estere/<anno>».
-- Si annulla la parte di 0641 che cambiava i percorsi (gli id delle cartelle su Drive non cambiano).
-- Restano: la regola dell'intestatario e del paese (fonti_dati) e i lavori di spostamento fermi (0647).
update public.cartelle_drive
   set percorso = '01 Fatture/Estere' || substr(percorso, length('01 Fatture/Ricevute/Fatture estere') + 1)
 where percorso = '01 Fatture/Ricevute/Fatture estere' or percorso like '01 Fatture/Ricevute/Fatture estere/%';

update public.censimento_contenuto
   set cartella = '01 Fatture/Estere' || substr(cartella, length('01 Fatture/Ricevute/Fatture estere') + 1)
 where cartella like '01 Fatture/Ricevute/Fatture estere/%';

update public.drive_pdf
   set spostato_in = '01 Fatture/Estere' || substr(spostato_in, length('01 Fatture/Ricevute/Fatture estere') + 1)
 where spostato_in like '01 Fatture/Ricevute/Fatture estere/%';

do $$
declare d text;
begin
  select pg_get_functiondef('public.cartella_di_categoria'::regproc) into d;
  execute replace(d, '''01 Fatture/Ricevute/Fatture estere/''', '''01 Fatture/Estere/''');
  select pg_get_functiondef('public.leggi_fatture_estere'::regproc) into d;
  execute replace(d, '''01 Fatture/Ricevute/Fatture estere%''', '''01 Fatture/Estere%''');
end $$;

update public.fonti_dati
   set cartella_drive = '01 Fatture/Estere/<anno>', aggiornato_il = now()
 where chiave = 'fatture_estere';
