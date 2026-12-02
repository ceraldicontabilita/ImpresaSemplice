-- La tastiera della cassa è una configurazione condivisa, non un catalogo Menu.
create or replace function public.cassa_pasticceria_leggi()
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v text;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  select valore into v from public.impostazioni where chiave='cassa_pasticceria_tasti';
  return jsonb_build_object('tasti',coalesce(v::jsonb,'[]'::jsonb),'versione',md5(coalesce(v,'')));
end $$;
create or replace function public.cassa_pasticceria_salva(p_tasti jsonb, p_versione text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v text; t jsonb;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_tasti is null or jsonb_typeof(p_tasti)<>'array' then raise exception 'elenco pulsanti non valido'; end if;
  if jsonb_array_length(p_tasti)>500 then raise exception 'massimo 500 pulsanti'; end if;
  for t in select value from jsonb_array_elements(p_tasti) loop
    if jsonb_typeof(t)<>'object' or jsonb_typeof(t->'nome') is distinct from 'string'
      or length(btrim(t->>'nome')) not between 1 and 60
      or jsonb_typeof(t->'centesimi') is distinct from 'number'
      or (t->>'centesimi') !~ '^[0-9]{1,6}$'
      or (t->>'centesimi')::integer not between 1 and 999999
      or jsonb_typeof(t->'categoria') is distinct from 'string'
      or length(btrim(t->>'categoria')) not between 1 and 30
      or coalesce(t->>'colore','') not in ('#267548','#009b83','#c96d13','#13a7bd','#987638','#745699')
    then raise exception 'dicitura, prezzo, reparto o colore non valido'; end if;
  end loop;
  perform pg_advisory_xact_lock(hashtext('cassa_pasticceria_tasti'));
  select valore into v from public.impostazioni where chiave='cassa_pasticceria_tasti';
  if p_versione is distinct from md5(coalesce(v,'')) then raise exception 'Configurazione modificata da un’altra postazione. Riapri la cassa prima di salvare.'; end if;
  insert into public.impostazioni(chiave,valore) values('cassa_pasticceria_tasti',p_tasti::text)
    on conflict(chiave) do update set valore=excluded.valore;
  return jsonb_build_object('tasti',p_tasti,'versione',md5(p_tasti::text));
end $$;
revoke all on function public.cassa_pasticceria_leggi() from public, anon;
revoke all on function public.cassa_pasticceria_salva(jsonb,text) from public, anon;
grant execute on function public.cassa_pasticceria_leggi() to authenticated, service_role;
grant execute on function public.cassa_pasticceria_salva(jsonb,text) to authenticated, service_role;
