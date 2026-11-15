-- Rilettura dei PDF in errore (funzione drive-leggi-errori): si avvia a mano, come avvia_ordina. Non cancella niente.
-- Niente revoke (regola del progetto): la funzione rifiuta le chiamate da anon e authenticated.
create or replace function public.avvia_leggi_errori(p_limite integer default 5, p_motivo text default 'database 400')
returns bigint language plpgsql security definer set search_path to '' as $$
declare v_chiave text; v_id bigint;
begin
  if coalesce(auth.role(), '') in ('anon', 'authenticated') then raise exception 'non autorizzato'; end if;
  select valore into strict v_chiave from public.impostazioni where chiave = 'chiave_giro';
  select net.http_post(
    url := 'https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/drive-leggi-errori',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-chiave', v_chiave),
    body := jsonb_build_object('limite', p_limite, 'motivo', p_motivo),
    timeout_milliseconds := 120000) into v_id;
  return v_id;
end $$;
