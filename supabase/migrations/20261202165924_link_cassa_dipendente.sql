-- Il link consente solo la lettura del listino e della destinazione di stampa.
create schema if not exists cassa_privata;
revoke all on schema cassa_privata from public, anon, authenticated;
create table cassa_privata.link_dipendente (
  impronta text primary key,
  ip inet not null,
  dispositivo text not null
);
revoke all on cassa_privata.link_dipendente from public, anon, authenticated;
create function public.cassa_crea_link(p_ip inet, p_dispositivo text)
returns text language plpgsql security definer set search_path='' as $$
declare token text := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
begin
  if public.ammesso() is not true then raise exception 'Accesso negato'; end if;
  if family(p_ip) <> 4 or p_dispositivo !~ '^[A-Za-z0-9_.-]{1,30}$' then raise exception 'Stampante non valida'; end if;
  insert into cassa_privata.link_dipendente values (encode(sha256(convert_to(token,'UTF8')),'hex'),p_ip,p_dispositivo);
  return token;
end $$;
create function public.cassa_revoca_link()
returns void language plpgsql security definer set search_path='' as $$
begin
  if public.ammesso() is not true then raise exception 'Accesso negato'; end if;
  delete from cassa_privata.link_dipendente;
end $$;
create function public.cassa_dipendente_leggi(p_token text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare destinazione cassa_privata.link_dipendente;
begin
  if p_token ~ '^[0-9a-f]{64}$' then
    select * into destinazione from cassa_privata.link_dipendente
      where impronta=encode(sha256(convert_to(p_token,'UTF8')),'hex');
  end if;
  if destinazione.impronta is null then raise exception 'Link non valido o revocato'; end if;
  return jsonb_build_object('ip',host(destinazione.ip),'dispositivo',destinazione.dispositivo,
    'tasti',coalesce((select valore::jsonb from public.impostazioni where chiave='cassa_pasticceria_tasti'),'[]'::jsonb));
end $$;
revoke all on function public.cassa_crea_link(inet,text), public.cassa_revoca_link(), public.cassa_dipendente_leggi(text) from public, anon, authenticated;
grant execute on function public.cassa_crea_link(inet,text), public.cassa_revoca_link() to authenticated;
grant execute on function public.cassa_dipendente_leggi(text) to anon, authenticated;
