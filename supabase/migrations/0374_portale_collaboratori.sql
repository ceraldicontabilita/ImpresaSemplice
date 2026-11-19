-- 0374: HR, «Portale collaboratori» (19/11/2026, richiesta del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire. Nessuna parola di cancellazione.
-- Il collaboratore apre la pagina pubblica portale.html, scrive il suo PIN (quello dell'Anagrafica) e vede solo i suoi dati: turni, timbrature, cedolini,
-- documenti personali, richieste di ferie. Funzioni chiamabili solo dalla funzione di servizio «portale» (controllo del ruolo service_role dentro ogni funzione).
--  - Il PIN apre una sessione di 30 minuti che si rinnova a ogni uso; il token si conserva solo come impronta. Dopo 10 PIN sbagliati in 15 minuti l'accesso si blocca.
--  - Documenti: solo quelli di una persona sola (mai Libro unico, prospetti, CU multiple) e di tipi sicuri; i bonifici restano fuori (una distinta può nominare altri).
--  - Timbratura: si registra anche se la posizione è lontana dalla sede (segnata «fuori raggio»); doppio tocco entro 60 secondi ignorato.
--  - Richieste di assenza: restano «in attesa» finché il titolare le approva in Ferie e permessi.
create table if not exists public.portale_sessioni (
  token text primary key,
  dipendente_id uuid not null references public.dipendenti(id),
  creato_il timestamptz not null default now(),
  scade_il timestamptz not null
);
create table if not exists public.portale_pin_errori (id bigint generated always as identity primary key, il timestamptz not null default now());
alter table public.portale_sessioni enable row level security;
alter table public.portale_pin_errori enable row level security;

create or replace function public.portale_solo_servizio() returns void language plpgsql set search_path to '' as $f$
begin
  if coalesce(auth.role(), '') <> 'service_role' then raise exception 'accesso non consentito'; end if;
end $f$;

create or replace function public.portale_entra(p_pin text) returns jsonb language plpgsql security definer set search_path to '' as $f$
declare d record; v_token text;
begin
  perform public.portale_solo_servizio();
  if (select count(*) from public.portale_pin_errori where il > now() - interval '15 minutes') >= 10 then return jsonb_build_object('esito', 'bloccato'); end if;
  if coalesce(p_pin, '') !~ '^\d{6}$' then insert into public.portale_pin_errori default values; return jsonb_build_object('esito', 'pin_errato'); end if;
  select id, nominativo into d from public.dipendenti where attivo and pin_hash is not null and extensions.crypt(p_pin, pin_hash) = pin_hash limit 1;
  if not found then insert into public.portale_pin_errori default values; return jsonb_build_object('esito', 'pin_errato'); end if;
  v_token := encode(extensions.gen_random_bytes(24), 'hex');
  insert into public.portale_sessioni (token, dipendente_id, scade_il) values (encode(extensions.digest(v_token, 'sha256'), 'hex'), d.id, now() + interval '30 minutes');
  return jsonb_build_object('esito', 'ok', 'token', v_token, 'nome', d.nominativo);
end $f$;

-- Sessione valida: rinnova la scadenza e dà la persona; altrimenti «sessione scaduta».
create or replace function public.portale_sessione(p_token text) returns uuid language plpgsql security definer set search_path to '' as $f$
declare v uuid;
begin
  perform public.portale_solo_servizio();
  update public.portale_sessioni set scade_il = now() + interval '30 minutes'
   where token = encode(extensions.digest(coalesce(p_token, ''), 'sha256'), 'hex') and scade_il > now() returning dipendente_id into v;
  if v is null then raise exception 'sessione scaduta'; end if;
  return v;
end $f$;

create or replace function public.portale_esci(p_token text) returns void language plpgsql security definer set search_path to '' as $f$
begin
  perform public.portale_solo_servizio();
  update public.portale_sessioni set scade_il = now() where token = encode(extensions.digest(coalesce(p_token, ''), 'sha256'), 'hex');
end $f$;

-- Gruppo di un documento personale (come la vista documenti_personali); quelli ammessi nel portale sono solo i primi sei.
create or replace function public.portale_dati(p_token text) returns jsonb language plpgsql security definer set search_path to '' as $f$
declare v uuid; r jsonb;
begin
  v := public.portale_sessione(p_token);
  select jsonb_build_object(
    'nome', (select nominativo from public.dipendenti where id = v),
    'sede_configurata', exists (select 1 from public.sedi where attiva and lat is not null and lon is not null),
    'turni', coalesce((select jsonb_agg(jsonb_build_object('data', t.data, 'turno', ti.nome, 'inizio', ti.inizio, 'fine', ti.fine, 'per', sd.nominativo) order by t.data)
                         from public.turni t join public.turni_tipi ti on ti.id = t.tipo_id left join public.dipendenti sd on sd.id = t.sostituisce_id
                        where t.dipendente_id = v and t.data >= current_date and t.data < current_date + 15), '[]'::jsonb),
    'timbrature', coalesce((select jsonb_agg(jsonb_build_object('momento', x.momento, 'tipo', x.tipo, 'fuori_raggio', x.fuori_raggio) order by x.momento desc)
                              from (select momento, tipo, fuori_raggio from public.timbrature where dipendente_id = v and not annullata and momento > now() - interval '7 days' order by momento desc limit 30) x), '[]'::jsonb),
    'richieste', coalesce((select jsonb_agg(jsonb_build_object('tipo', q.tipo, 'dal', q.dal, 'al', q.al, 'stato', q.stato, 'nota', q.nota_decisione) order by q.creata_il desc)
                             from (select tipo, dal, al, stato, nota_decisione, creata_il from public.richieste_assenza where dipendente_id = v order by creata_il desc limit 20) q), '[]'::jsonb),
    'cedolini', coalesce((select jsonb_agg(jsonb_build_object('documento_id', c.documento_id, 'anno', c.anno, 'mese', c.mese, 'tipo', c.tipo, 'netto', c.netto) order by c.anno desc, c.mese desc)
                            from (select ce.documento_id, ce.anno, ce.mese, ce.tipo, ce.netto from public.cedolini ce join public.dipendenti d on d.codice_fiscale = ce.codice_fiscale and d.id = v where ce.documento_id is not null order by ce.anno desc, ce.mese desc limit 36) c), '[]'::jsonb),
    'documenti', coalesce((select jsonb_agg(jsonb_build_object('documento_id', x.id, 'gruppo', x.gruppo, 'nome', x.nome_file, 'anno', x.anno_riferimento) order by x.gruppo, x.creato_il desc)
                             from (select d.id, d.nome_file, d.anno_riferimento, d.creato_il,
                                          case when d.categoria = 'Personale - certificazioni uniche' then 'CU'
                                               when d.categoria = 'Personale - comunicazioni obbligatorie' then 'Comunicazioni obbligatorie (Unilav)'
                                               when d.categoria = 'Personale - contratti' then 'Contratti'
                                               when d.categoria = 'Personale - dichiarazioni dei dipendenti' then 'Dimissioni e dichiarazioni'
                                               when d.categoria in ('Personale - formazione', 'Formazione 4.0', 'Fondo nuove competenze', 'Tirocini') then 'Formazione e attestati'
                                               when d.categoria = 'Personale - presenze' then 'Fogli presenze' end as gruppo
                                     from public.documenti_persone dp join public.documenti d on d.id = dp.documento_id
                                    where dp.dipendente_id = v and not dp.multipla and dp.fonte = 'codice fiscale nel testo') x
                            where x.gruppo is not null), '[]'::jsonb)) into r;
  return r;
end $f$;

create or replace function public.portale_timbra(p_token text, p_tipo text, p_lat numeric default null, p_lon numeric default null) returns jsonb language plpgsql security definer set search_path to '' as $f$
declare v uuid; s record; d integer; fuori boolean := false; v_sede uuid; v_nota text; v_id bigint; v_momento timestamptz := now();
begin
  v := public.portale_sessione(p_token);
  if p_tipo not in ('entrata', 'uscita') then raise exception 'tipo non valido'; end if;
  if exists (select 1 from public.timbrature where dipendente_id = v and tipo = p_tipo and not annullata and momento > now() - interval '60 seconds') then return jsonb_build_object('esito', 'gia_registrata'); end if;
  if p_lat is not null and p_lon is not null and p_lat between -90 and 90 and p_lon between -180 and 180 then
    select id, raggio_m,
           round(2 * 6371000 * asin(sqrt(power(sin(radians(p_lat - lat) / 2), 2) + cos(radians(lat)) * cos(radians(p_lat)) * power(sin(radians(p_lon - lon) / 2), 2)))) as dist
      into s from public.sedi where attiva and lat is not null and lon is not null order by 3 limit 1;
    if s.id is not null then v_sede := s.id; d := s.dist; fuori := s.raggio_m is not null and d > s.raggio_m; end if;
    if v_sede is null then v_nota := 'nessuna sede configurata'; end if;
  else
    p_lat := null; p_lon := null;
    v_nota := case when exists (select 1 from public.sedi where attiva) then 'posizione non inviata dal telefono' else 'nessuna sede configurata' end;
  end if;
  insert into public.timbrature (dipendente_id, momento, tipo, sede_id, lat, lon, distanza_m, fuori_raggio, fonte, nota)
  values (v, v_momento, p_tipo, v_sede, p_lat, p_lon, d, fuori, 'portale', v_nota) returning id into v_id;
  return jsonb_build_object('esito', 'ok', 'momento', v_momento, 'tipo', p_tipo, 'fuori_raggio', fuori, 'distanza_m', d, 'nota', v_nota);
end $f$;

create or replace function public.portale_richiesta(p_token text, p_tipo text, p_dal date, p_al date, p_ore numeric default null, p_motivo text default null) returns bigint language plpgsql security definer set search_path to '' as $f$
declare v uuid; v_id bigint;
begin
  v := public.portale_sessione(p_token);
  if p_tipo not in ('ferie', 'permesso', 'permesso non retribuito', 'ROL', 'malattia') then raise exception 'tipo non valido'; end if;
  if p_dal is null or p_al is null or p_al < p_dal then raise exception 'date non valide'; end if;
  if p_al - p_dal > 61 then raise exception 'al massimo 62 giorni per volta'; end if;
  if p_dal < current_date - 7 and p_tipo <> 'malattia' then raise exception 'la data di inizio è troppo indietro: parlane con il titolare'; end if;
  if p_ore is not null and (p_ore <= 0 or p_ore > 24) then raise exception 'ore non valide'; end if;
  insert into public.richieste_assenza (dipendente_id, tipo, dal, al, ore, motivo, origine) values (v, p_tipo, p_dal, p_al, p_ore, left(nullif(btrim(p_motivo), ''), 300), 'portale') returning id into v_id;
  return v_id;
end $f$;

-- Il file Drive di un documento, solo se è della persona della sessione e di un tipo ammesso.
create or replace function public.portale_documento(p_token text, p_documento_id uuid) returns text language plpgsql security definer set search_path to '' as $f$
declare v uuid; v_drive text;
begin
  v := public.portale_sessione(p_token);
  if exists (select 1 from public.cedolini ce join public.dipendenti d on d.codice_fiscale = ce.codice_fiscale and d.id = v where ce.documento_id = p_documento_id)
     or exists (select 1 from public.documenti_persone dp join public.documenti d on d.id = dp.documento_id
                 where dp.dipendente_id = v and dp.documento_id = p_documento_id and not dp.multipla and dp.fonte = 'codice fiscale nel testo'
                   and d.categoria in ('Personale - certificazioni uniche', 'Personale - comunicazioni obbligatorie', 'Personale - contratti', 'Personale - dichiarazioni dei dipendenti', 'Personale - formazione', 'Formazione 4.0', 'Fondo nuove competenze', 'Tirocini', 'Personale - presenze')) then
    select x.drive_id into v_drive from public.documenti_posizioni x where x.documento_id = p_documento_id order by x.id limit 1;
  end if;
  if v_drive is null then raise exception 'documento non disponibile'; end if;
  return v_drive;
end $f$;
