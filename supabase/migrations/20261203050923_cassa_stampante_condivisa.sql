-- Un solo profilo di stampa per la cassa. I link esistenti conservano la propria identità.
create function cassa_privata.stampante_corrente()
returns jsonb language sql stable set search_path = '' as $$
  select coalesce(
    (select valore::jsonb from public.impostazioni where chiave = 'cassa_pasticceria_stampante'),
    (select jsonb_build_object('ip', min(host(ip)), 'dispositivo', min(dispositivo))
     from (select distinct ip, dispositivo from cassa_privata.link_dipendente) stampanti
     having count(*) = 1)
  )
$$;
revoke all on function cassa_privata.stampante_corrente() from public, anon, authenticated;

create function public.cassa_stampante_leggi()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if public.ammesso() is not true then raise exception 'Accesso negato'; end if;
  return cassa_privata.stampante_corrente();
end
$$;

create function public.cassa_stampante_salva(p_ip inet, p_dispositivo text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare configurazione jsonb;
begin
  if public.ammesso() is not true then raise exception 'Accesso negato'; end if;
  if p_ip is null or family(p_ip) <> 4 or masklen(p_ip) <> 32 or
     p_dispositivo is null or p_dispositivo !~ '^[A-Za-z0-9_.-]{1,30}$' then
    raise exception 'Stampante non valida';
  end if;
  configurazione := jsonb_build_object('ip', host(p_ip), 'dispositivo', p_dispositivo);
  insert into public.impostazioni (chiave, valore)
  values ('cassa_pasticceria_stampante', configurazione::text)
  on conflict (chiave) do update set valore = excluded.valore;
  return configurazione;
end
$$;

revoke all on function public.cassa_stampante_leggi(), public.cassa_stampante_salva(inet,text) from public, anon, authenticated;
grant execute on function public.cassa_stampante_leggi(), public.cassa_stampante_salva(inet,text) to authenticated;

create or replace function public.cassa_dipendente_leggi(p_token text)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare destinazione cassa_privata.link_dipendente;
begin
  if p_token ~ '^[0-9a-f]{64}$' then
    select * into destinazione from cassa_privata.link_dipendente
      where impronta = encode(sha256(convert_to(p_token,'UTF8')),'hex');
  end if;
  if destinazione.impronta is null then raise exception 'Link non valido o revocato'; end if;
  return coalesce(cassa_privata.stampante_corrente(),
    jsonb_build_object('ip', host(destinazione.ip), 'dispositivo', destinazione.dispositivo))
    || jsonb_build_object('tasti', coalesce(
      (select valore::jsonb from public.impostazioni where chiave = 'cassa_pasticceria_tasti'), '[]'::jsonb));
end
$$;
