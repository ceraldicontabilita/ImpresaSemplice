-- I fogli di calcolo grandi non stanno in memoria insieme: una chiamata separata per ogni file in coda (ognuna ha la sua memoria).
create or replace function public.avvia_leggi_altri_tutti(p_quanti integer default 25)
returns integer language plpgsql security definer set search_path to '' as $$
declare v_chiave text; i integer;
begin
  if coalesce(auth.role(), '') in ('anon', 'authenticated') then raise exception 'non autorizzato'; end if;
  select valore into strict v_chiave from public.impostazioni where chiave = 'chiave_giro';
  for i in 0 .. p_quanti - 1 loop
    perform net.http_post(
      url := 'https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/drive-leggi-altri',
      headers := jsonb_build_object('Content-Type', 'application/json', 'x-chiave', v_chiave),
      body := jsonb_build_object('limite', 1, 'salta', i), timeout_milliseconds := 120000);
  end loop;
  return p_quanti;
end $$;
