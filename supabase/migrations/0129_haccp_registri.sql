-- Lotti › HACCP (regole del vecchio AGENT_RULES, «Ricettario, produzione e HACCP»):
--  • quattordici registri, tutti nel piano (il manuale è composto da tutti questi controlli); un registro senza punti di controllo è «da configurare»;
--  • mai valori finti: la misura arriva da una persona; zero esplicito è diverso dal campo vuoto; la firma viene dall'identità autenticata (mai dal client);
--  • l'esito è «conforme» solo con una soglia documentata (con la sua fonte) e una misura; altrimenti «non valutabile»; nessuna soglia di un sito commerciale è un requisito;
--  • una rettifica conserva valore precedente, autore e motivo; l'archiviazione richiede motivo e conserva tutto; lo stesso comando (request_id) non registra due volte;
--  • una non conformità apre un'anomalia collegata alla registrazione: si chiude solo con azione correttiva e verifica positiva; archiviare non la chiude.
create table if not exists public.haccp_registri (
  codice text primary key, nome text not null, ordine integer not null, misura text not null check (misura in ('temperatura','si_no','testo','quantita')), unita text, descrizione text
);
insert into public.haccp_registri (codice, nome, ordine, misura, unita, descrizione) values
 ('temperature', 'Temperature di conservazione', 1, 'temperatura', '°C', 'Frigoriferi, congelatori e celle'),
 ('sanificazione', 'Sanificazione', 2, 'si_no', null, 'Sanificazione di attrezzature e superfici'),
 ('abbattimento', 'Abbattimento e congelamento', 3, 'temperatura', '°C', 'Temperatura raggiunta dall''abbattitore'),
 ('cottura', 'Cottura', 4, 'temperatura', '°C', 'Temperatura al cuore della cottura'),
 ('mantenimento_caldo', 'Mantenimento a caldo', 5, 'temperatura', '°C', 'Temperatura dei prodotti mantenuti caldi'),
 ('scongelamento', 'Scongelamento', 6, 'temperatura', '°C', 'Scongelamento dei prodotti'),
 ('olio', 'Olio di frittura', 7, 'testo', null, 'Controllo e cambio dell''olio'),
 ('ricezione', 'Ricezione merci', 8, 'temperatura', '°C', 'Controllo della merce alla consegna'),
 ('pulizie', 'Pulizie dei locali', 9, 'si_no', null, 'Piano di pulizia dei locali'),
 ('infestanti', 'Infestanti', 10, 'si_no', null, 'Controllo e disinfestazione'),
 ('manutenzioni', 'Manutenzioni e tarature', 11, 'si_no', null, 'Attrezzature e strumenti'),
 ('smaltimenti', 'Smaltimenti', 12, 'quantita', 'kg', 'Oli e altri rifiuti'),
 ('checklist', 'Checklist apertura e chiusura', 13, 'si_no', null, 'Controlli di apertura e di chiusura'),
 ('reclami', 'Reclami clienti', 14, 'testo', null, 'Reclami ricevuti e azioni')
on conflict (codice) do nothing;

create table if not exists public.haccp_punti (
  id bigserial primary key, registro text not null references public.haccp_registri (codice), nome text not null check (btrim(nome) <> ''), sede text, frequenza text,
  misura text check (misura in ('temperatura','si_no','testo','quantita')), unita text, soglia_min numeric, soglia_max numeric, soglia_fonte text,
  attivo boolean not null default true, versione integer not null default 1, creato_da text, creato_il timestamptz not null default now(), aggiornato_il timestamptz not null default now()
);
create table if not exists public.haccp_punti_storia (
  id bigserial primary key, punto_id bigint not null references public.haccp_punti (id), versione integer not null, dati jsonb not null, autore text, il timestamptz not null default now()
);
create table if not exists public.haccp_registrazioni (
  id bigserial primary key, request_id uuid not null unique, punto_id bigint not null references public.haccp_punti (id), registro text not null references public.haccp_registri (codice),
  misurata_il timestamptz not null, valore_num numeric, valore_testo text, esito text not null check (esito in ('conforme','non_conforme','non_valutabile')), nota text,
  operatore text not null, versione integer not null default 1, archiviata_il timestamptz, archiviata_motivo text, archiviata_da text, creato_il timestamptz not null default now(),
  check ((archiviata_il is null) = (archiviata_motivo is null))
);
create index if not exists haccp_registrazioni_punto on public.haccp_registrazioni (punto_id, misurata_il desc);
create table if not exists public.haccp_registrazioni_storia (
  id bigserial primary key, registrazione_id bigint not null references public.haccp_registrazioni (id), versione integer not null, valore_num numeric, valore_testo text, esito text, nota text,
  motivo text not null, autore text not null, il timestamptz not null default now()
);
create table if not exists public.haccp_anomalie (
  id bigserial primary key, registrazione_id bigint not null references public.haccp_registrazioni (id), descrizione text not null, azione_correttiva text, azione_il timestamptz, azione_da text,
  verifica_esito text check (verifica_esito in ('positivo','negativo','sconosciuto')), verifica_il timestamptz, chiusa_il timestamptz, creato_il timestamptz not null default now()
);
do $$ declare t text; begin
  foreach t in array array['haccp_registri','haccp_punti','haccp_punti_storia','haccp_registrazioni','haccp_registrazioni_storia','haccp_anomalie'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy lettura_ammessi on public.%I for select to authenticated using (public.ammesso())', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
end $$;

create or replace function public.haccp_valuta(p_punto bigint, p_num numeric, p_testo text) returns text
language plpgsql stable security definer set search_path = '' as $$
declare pt public.haccp_punti; rg public.haccp_registri; m text;
begin
  select * into pt from public.haccp_punti where id = p_punto; select * into rg from public.haccp_registri where codice = pt.registro;
  m := coalesce(pt.misura, rg.misura);
  if m in ('temperatura','quantita') then
    if p_num is null then raise exception 'la misura è obbligatoria (zero va scritto: il campo vuoto non è zero)'; end if;
    if m = 'quantita' or pt.soglia_fonte is null or (pt.soglia_min is null and pt.soglia_max is null) then return 'non_valutabile'; end if;
    return case when (pt.soglia_min is null or p_num >= pt.soglia_min) and (pt.soglia_max is null or p_num <= pt.soglia_max) then 'conforme' else 'non_conforme' end;
  elsif m = 'si_no' then
    if p_testo not in ('si','no') then raise exception 'rispondi sì o no'; end if;
    return case when p_testo = 'si' then 'conforme' else 'non_conforme' end;
  else
    if nullif(btrim(coalesce(p_testo, '')), '') is null then raise exception 'scrivi cosa hai rilevato'; end if;
    return 'non_valutabile';
  end if;
end $$;
revoke all on function public.haccp_valuta(bigint, numeric, text) from public, anon, authenticated;

create or replace function public.haccp_punto_salva(p_id bigint, p_campi jsonb) returns bigint
language plpgsql security definer set search_path = '' as $$
declare v_id bigint := p_id; v_old public.haccp_punti; v_ut text := auth.jwt()->>'email';
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if v_ut is null then raise exception 'identità non valida'; end if;
  if v_id is null then
    insert into public.haccp_punti (registro, nome, sede, frequenza, misura, unita, soglia_min, soglia_max, soglia_fonte, creato_da)
    values (p_campi->>'registro', btrim(p_campi->>'nome'), nullif(btrim(p_campi->>'sede'), ''), nullif(btrim(p_campi->>'frequenza'), ''), nullif(p_campi->>'misura', ''), nullif(btrim(p_campi->>'unita'), ''),
            nullif(p_campi->>'soglia_min', '')::numeric, nullif(p_campi->>'soglia_max', '')::numeric, nullif(btrim(p_campi->>'soglia_fonte'), ''), v_ut) returning id into v_id;
    return v_id;
  end if;
  select * into v_old from public.haccp_punti where id = v_id for update;
  if not found then raise exception 'punto inesistente'; end if;
  insert into public.haccp_punti_storia (punto_id, versione, dati, autore) values (v_id, v_old.versione, to_jsonb(v_old), v_ut);
  update public.haccp_punti set nome = coalesce(nullif(btrim(p_campi->>'nome'), ''), nome),
    sede = case when p_campi ? 'sede' then nullif(btrim(p_campi->>'sede'), '') else sede end,
    frequenza = case when p_campi ? 'frequenza' then nullif(btrim(p_campi->>'frequenza'), '') else frequenza end,
    soglia_min = case when p_campi ? 'soglia_min' then nullif(p_campi->>'soglia_min', '')::numeric else soglia_min end,
    soglia_max = case when p_campi ? 'soglia_max' then nullif(p_campi->>'soglia_max', '')::numeric else soglia_max end,
    soglia_fonte = case when p_campi ? 'soglia_fonte' then nullif(btrim(p_campi->>'soglia_fonte'), '') else soglia_fonte end,
    attivo = coalesce((p_campi->>'attivo')::boolean, attivo), versione = versione + 1, aggiornato_il = now() where id = v_id;
  return v_id;
end $$;
revoke all on function public.haccp_punto_salva(bigint, jsonb) from public, anon;
grant execute on function public.haccp_punto_salva(bigint, jsonb) to authenticated;

create or replace function public.haccp_registra(p_request uuid, p_punto bigint, p_num numeric, p_testo text, p_nota text, p_quando timestamptz default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_ut text := auth.jwt()->>'email'; pt public.haccp_punti; v_esito text; v_id bigint; e public.haccp_registrazioni;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if v_ut is null then raise exception 'identità non valida: la firma viene dall''accesso'; end if;
  select * into e from public.haccp_registrazioni where request_id = p_request;
  if found then
    if e.punto_id = p_punto and e.valore_num is not distinct from p_num and e.valore_testo is not distinct from p_testo then return jsonb_build_object('esito', 'gia_registrata', 'id', e.id); end if;
    raise exception 'conflitto: lo stesso comando è già stato usato con dati diversi';
  end if;
  select * into pt from public.haccp_punti where id = p_punto;
  if not found or not pt.attivo then raise exception 'punto di controllo non attivo'; end if;
  if coalesce(p_quando, now()) > now() + interval '5 minutes' then raise exception 'la data della misura non può essere nel futuro'; end if;
  v_esito := public.haccp_valuta(p_punto, p_num, p_testo);
  insert into public.haccp_registrazioni (request_id, punto_id, registro, misurata_il, valore_num, valore_testo, esito, nota, operatore)
  values (p_request, p_punto, pt.registro, coalesce(p_quando, now()), p_num, nullif(btrim(coalesce(p_testo, '')), ''), v_esito, nullif(btrim(coalesce(p_nota, '')), ''), v_ut) returning id into v_id;
  if v_esito = 'non_conforme' then
    insert into public.haccp_anomalie (registrazione_id, descrizione) values (v_id, 'Non conformità: ' || pt.nome || coalesce(' (' || pt.sede || ')', ''));
  end if;
  return jsonb_build_object('esito', 'registrata', 'id', v_id, 'esito_controllo', v_esito);
end $$;
revoke all on function public.haccp_registra(uuid, bigint, numeric, text, text, timestamptz) from public, anon;
grant execute on function public.haccp_registra(uuid, bigint, numeric, text, text, timestamptz) to authenticated;

create or replace function public.haccp_rettifica(p_id bigint, p_versione integer, p_num numeric, p_testo text, p_motivo text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_ut text := auth.jwt()->>'email'; e public.haccp_registrazioni; v_esito text;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if v_ut is null then raise exception 'identità non valida'; end if;
  if btrim(coalesce(p_motivo, '')) = '' then raise exception 'scrivi il motivo della rettifica'; end if;
  select * into e from public.haccp_registrazioni where id = p_id for update;
  if not found then raise exception 'registrazione inesistente'; end if;
  if e.versione <> p_versione then raise exception 'la registrazione è cambiata nel frattempo: ricarica'; end if;
  if e.archiviata_il is not null then raise exception 'registrazione archiviata'; end if;
  v_esito := public.haccp_valuta(e.punto_id, p_num, p_testo);
  insert into public.haccp_registrazioni_storia (registrazione_id, versione, valore_num, valore_testo, esito, nota, motivo, autore) values (p_id, e.versione, e.valore_num, e.valore_testo, e.esito, e.nota, btrim(p_motivo), v_ut);
  update public.haccp_registrazioni set valore_num = p_num, valore_testo = nullif(btrim(coalesce(p_testo, '')), ''), esito = v_esito, versione = versione + 1 where id = p_id;
  if v_esito = 'non_conforme' and not exists (select 1 from public.haccp_anomalie where registrazione_id = p_id and chiusa_il is null) then
    insert into public.haccp_anomalie (registrazione_id, descrizione) values (p_id, 'Non conformità dopo rettifica');
  end if;
  return jsonb_build_object('esito', 'rettificata', 'esito_controllo', v_esito);
end $$;
revoke all on function public.haccp_rettifica(bigint, integer, numeric, text, text) from public, anon;
grant execute on function public.haccp_rettifica(bigint, integer, numeric, text, text) to authenticated;

create or replace function public.haccp_archivia(p_id bigint, p_versione integer, p_motivo text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_ut text := auth.jwt()->>'email'; e public.haccp_registrazioni;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if v_ut is null then raise exception 'identità non valida'; end if;
  if btrim(coalesce(p_motivo, '')) = '' then raise exception 'scrivi il motivo dell''archiviazione'; end if;
  select * into e from public.haccp_registrazioni where id = p_id for update;
  if not found then raise exception 'registrazione inesistente'; end if;
  if e.versione <> p_versione then raise exception 'la registrazione è cambiata nel frattempo: ricarica'; end if;
  update public.haccp_registrazioni set archiviata_il = now(), archiviata_motivo = btrim(p_motivo), archiviata_da = v_ut where id = p_id and archiviata_il is null;
end $$;
revoke all on function public.haccp_archivia(bigint, integer, text) from public, anon;
grant execute on function public.haccp_archivia(bigint, integer, text) to authenticated;

create or replace function public.haccp_anomalia_azione(p_id bigint, p_azione text, p_verifica text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_ut text := auth.jwt()->>'email'; v_chiusa boolean := false;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if v_ut is null then raise exception 'identità non valida'; end if;
  if btrim(coalesce(p_azione, '')) = '' then raise exception 'scrivi l''azione correttiva'; end if;
  if p_verifica not in ('positivo','negativo','sconosciuto') then raise exception 'scegli l''esito della verifica'; end if;
  v_chiusa := p_verifica = 'positivo';
  update public.haccp_anomalie set azione_correttiva = btrim(p_azione), azione_il = now(), azione_da = v_ut, verifica_esito = p_verifica, verifica_il = now(), chiusa_il = case when v_chiusa then now() else null end
   where id = p_id and chiusa_il is null;
  if not found then raise exception 'anomalia inesistente o già chiusa'; end if;
  return jsonb_build_object('chiusa', v_chiusa);
end $$;
revoke all on function public.haccp_anomalia_azione(bigint, text, text) from public, anon;
grant execute on function public.haccp_anomalia_azione(bigint, text, text) to authenticated;
