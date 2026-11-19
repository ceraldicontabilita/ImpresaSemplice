-- 0363: Posta, stato della lettura per la pagina «Posta in arrivo» e ritmo più veloce (19/11/2026, indicazione del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire senza duplicati.
-- Nessuna parola di cancellazione. La casella resta in SOLA LETTURA: qui si legge solo lo stato scritto da posta-leggi.
--
-- 1) posta_stato(): fase, messaggi trovati / letti / rimasti, in lavorazione (-1), da riprovare (-2), bloccati (-3), file ancora in «00 DA LEGGERE»,
--    ritmo dell'ultima ora, stima di fine e se la fase «giornaliera» sarebbe ammessa. La fase la cambia il titolare, solo se la funzione dice «pronta».
--    Pronta = storico, rimasti 0, conteggio completo, nessun messaggio a -1, -2 o -3, nessun file in «00 DA LEGGERE».
create or replace function public.posta_stato()
returns jsonb language plpgsql stable security definer set search_path to '' as $f$
declare
  s jsonb; v_cartella text; v_da_leggere integer; v_letti integer; v_ora integer; v_err integer; v_lav integer; v_blocc integer; v_allegati bigint;
  v_rimasti integer; v_fase text; v_comp text; v_pronta boolean; v_elenco jsonb;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  select coalesce(jsonb_object_agg(chiave, trim(both '"' from valore)), '{}'::jsonb) into s from public.impostazioni where chiave like 'posta\_%';
  select trim(both '"' from valore) into v_cartella from public.impostazioni where chiave = 'cartella_da_leggere';
  select count(*) filter (where allegati >= 0), count(*) filter (where allegati >= 0 and letto_il > now() - interval '1 hour'),
         count(*) filter (where allegati = -2), count(*) filter (where allegati = -1), count(*) filter (where allegati = -3),
         coalesce(sum(allegati) filter (where allegati > 0), 0)
    into v_letti, v_ora, v_err, v_lav, v_blocc, v_allegati from public.posta_letti;
  select (select count(*) from public.drive_pdf where parent_id = v_cartella and spostato_il is null)
       + (select count(*) from public.drive_file where parent_id = v_cartella and spostato_il is null) into v_da_leggere;
  v_fase := coalesce(s ->> 'posta_fase', 'storico'); v_comp := s ->> 'posta_conteggio_completo';
  v_rimasti := nullif(s ->> 'posta_rimasti', '')::integer;
  v_pronta := v_fase = 'storico' and v_rimasti = 0 and coalesce(v_comp, '') = 'si' and v_err = 0 and v_lav = 0 and v_blocc = 0 and v_da_leggere = 0;
  select coalesce(jsonb_agg(jsonb_build_object('mittente', mittente, 'stato', allegati, 'letto_il', letto_il) order by letto_il desc), '[]'::jsonb)
    into v_elenco from (select mittente, allegati, letto_il from public.posta_letti where allegati in (-1, -2, -3) order by letto_il desc limit 50) x;
  return jsonb_build_object(
    'fase', v_fase, 'casella', s ->> 'posta_casella', 'trovati', nullif(s ->> 'posta_trovati', '')::integer, 'rimasti', v_rimasti,
    'conteggio_completo', v_comp = 'si', 'ultimo_giro', s ->> 'posta_ultimo_giro', 'storico_completato_il', s ->> 'posta_storico_completato_il',
    'messaggi_letti', v_letti, 'allegati_caricati', v_allegati, 'ultima_ora', v_ora,
    'ore_alla_fine', case when v_rimasti > 0 and v_ora > 0 then round(v_rimasti::numeric / v_ora, 1) end,
    'in_lavorazione', v_lav, 'da_riprovare', v_err, 'bloccati', v_blocc, 'da_leggere_in_drive', v_da_leggere,
    'pronta_giornaliera', v_pronta, 'problemi', v_elenco);
end $f$;

-- 2) Ritmo: la funzione impiega 17-45 secondi per giro (3 messaggi, nessun errore 546 nelle ultime ore): il cron passa da ogni 10 a ogni 5 minuti
--    (da 18 a 36 messaggi l'ora). I messaggi per giro restano 3: con messaggi grandi è il limite di risorse a decidere.
select cron.alter_job((select jobid from cron.job where jobname = 'posta-leggi'), schedule := '*/5 * * * *');
