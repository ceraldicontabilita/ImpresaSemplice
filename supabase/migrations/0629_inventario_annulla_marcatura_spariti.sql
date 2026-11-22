-- 0629: il primo giro dell'inventario di Drive (0622, 22/11/2026) segnò 39.432 file come «spariti» ma 4 campioni su 4 controllati con il connettore Drive
-- esistevano ancora (spostati e rinominati dal gestionale, non nel cestino). L'elenco per cartella non basta per dire che un file non c'è più.
-- 1) si annulla la marcatura (sparito_il tornato vuoto per tutte le righe: le tre viste tornano come prima);
-- 2) la funzione del giro non marca più nessun file: si segnerà «sparito» solo chiedendo a Drive di ogni file se esiste ancora (da costruire).
-- Le 13.723 copie «non trovata su Drive» in 99 Copie da eliminare/Copie identiche risultano davvero cancellate (3 campioni su 3 non trovati anche dal connettore del titolare).
update public.drive_inventario set sparito_il = null where sparito_il is not null;
update public.impostazioni set valore = '2026-11-22: giro ANNULLATO (i file segnati spariti esistevano ancora su Drive: spostati e rinominati). Nessun file segnato.' where chiave = 'drive_inventario_ultimo_giro';

create or replace function public.drive_inventario_giro() returns text
language plpgsql security definer set search_path = public as $fn$
declare v_inizio timestamptz; v_testo text; v_da_vedere integer; v_errori integer; v_vecchi integer;
begin
  select valore into v_testo from public.impostazioni where chiave = 'drive_inventario_giro_inizio';
  if coalesce(v_testo, '') = '' then
    perform cron.alter_job((select jobid from cron.job where jobname = 'drive-inventario-giro'), active := false);
    return 'nessun giro in corso';
  end if;
  v_inizio := v_testo::timestamptz;
  select count(*) into v_da_vedere from public.drive_inventario_cartelle where stato = 'da_vedere';
  if v_da_vedere > 0 then
    perform public.avvia_inventario('passo', null, 60);
    return format('passo: %s cartelle ancora da vedere', v_da_vedere);
  end if;
  select count(*) into v_errori from public.drive_inventario_cartelle where stato = 'errore';
  select count(*) into v_vecchi from public.drive_inventario where sparito_il is null and visto_il < v_inizio;
  insert into public.impostazioni(chiave, valore)
    values ('drive_inventario_ultimo_giro', format('%s: giro finito, nessun file segnato spariti (da verificare uno per uno); cartelle con errore %s; file non rivisti %s', now()::date, v_errori, v_vecchi))
    on conflict (chiave) do update set valore = excluded.valore;
  update public.impostazioni set valore = '' where chiave = 'drive_inventario_giro_inizio';
  perform cron.alter_job((select jobid from cron.job where jobname = 'drive-inventario-giro'), active := false);
  return format('giro finito senza marcare spariti: cartelle con errore %s, non rivisti %s', v_errori, v_vecchi);
end $fn$;
