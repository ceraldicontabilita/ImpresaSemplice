-- 0367: HR, «Foglio presenze» e «Turni» (19/11/2026, richiesta del titolare).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire senza duplicati.
-- Nessuna parola di cancellazione: una cella svuotata resta come riga con voce vuota.
--
-- FOGLIO PRESENZE
--  presenze                 = il foglio del titolare: una voce per persona e giorno, scritta dalla pagina (nessun dato inventato: cella vuota = non indicato).
--  presenze_consulente      = le «stampe di controllo» dello studio paghe (333 PDF del personale, una per persona e mese), lette dal testo dei PDF:
--                             per ogni giorno il codice del giustificativo e le ore, così come scritti nel documento.
--  presenze_codici          = che cosa significa ogni codice dello studio. Il significato non è scritto nei documenti: FE e RL sono segnati «da confermare»,
--                             gli altri codici (AI, AH, PN, MO, PL) restano senza significato finché il titolare non lo dice (promemoria).
--  presenze_invii           = registro degli invii del foglio al consulente.
-- TURNI
--  turni_tipi, turni        = i turni li decide il titolare (nessun documento da leggere): turni configurabili, un turno per persona e giorno, sostituzioni,
--                             e «genera settimana» che copia i turni di una settimana in un'altra.

create table if not exists public.presenze (
  id bigint generated always as identity primary key,
  dipendente_id uuid not null references public.dipendenti(id),
  data date not null,
  voce text check (voce is null or voce in ('presente', 'assente', 'ferie', 'permesso', 'permesso non retribuito', 'malattia', 'ROL', 'chiuso', 'riposo settimanale', 'festività non lavorata', 'assenza ingiustificata')),
  nota text,
  aggiornato_il timestamptz not null default now(),
  unique (dipendente_id, data)
);
create table if not exists public.presenze_consulente (
  documento_id uuid not null references public.documenti(id),
  dipendente_id uuid not null references public.dipendenti(id),
  data date not null,
  codice text, ore text, ore2 text, riga text,
  primary key (documento_id, data)
);
create table if not exists public.presenze_codici (
  codice text primary key,
  voce text,
  certo boolean not null default false,
  nota text
);
create table if not exists public.presenze_invii (
  id bigint generated always as identity primary key,
  mese date not null,
  inviato_il timestamptz not null default now(),
  canale text,
  nota text
);
create table if not exists public.turni_tipi (
  id uuid primary key default gen_random_uuid(),
  nome text not null unique,
  inizio time, fine time,
  attivo boolean not null default true,
  creato_il timestamptz not null default now()
);
create table if not exists public.turni (
  id bigint generated always as identity primary key,
  data date not null,
  dipendente_id uuid not null references public.dipendenti(id),
  tipo_id uuid references public.turni_tipi(id),
  sostituisce_id uuid references public.dipendenti(id),
  nota text,
  aggiornato_il timestamptz not null default now(),
  unique (data, dipendente_id)
);
do $p$
declare t text;
begin
  foreach t in array array['presenze', 'presenze_consulente', 'presenze_codici', 'presenze_invii', 'turni_tipi', 'turni'] loop
    execute format('alter table public.%I enable row level security', t);
    if not exists (select 1 from pg_policy where polrelid = ('public.' || t)::regclass and polname = 'lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select using ((select public.ammesso()))', t);
    end if;
  end loop;
end $p$;
create index if not exists presenze_data_idx on public.presenze (data);
create index if not exists presenze_consulente_data_idx on public.presenze_consulente (data);
create index if not exists turni_data_idx on public.turni (data);

-- Codici dello studio paghe visti nelle stampe: solo FE e RL hanno un significato probabile, da confermare.
insert into public.presenze_codici (codice, voce, certo, nota) values
  ('FE', 'ferie', false, 'significato probabile, da confermare dal titolare'),
  ('RL', 'ROL', false, 'significato probabile, da confermare dal titolare'),
  ('AI', null, false, null), ('AH', null, false, null), ('PN', null, false, null), ('MO', null, false, null), ('PL', null, false, null)
on conflict (codice) do nothing;

-- Lettura delle stampe di controllo dello studio paghe (solo quelle con una sola persona, scritte dentro il documento).
-- Per ogni giorno: codice = primo codice di due lettere, ore = prima cifra, ore2 = seconda cifra, riga = tutto ciò che c'è scritto nel giorno.
create or replace function public.presenze_consulente_leggi()
returns integer language plpgsql security definer set search_path to '' as $f$
declare v_n integer;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  with doc as (
    select d.id as doc, dp.dipendente_id, regexp_replace(t.testo, '\s+', ' ', 'g') as testo
      from public.documenti d
      join public.documenti_testo t on t.documento_id = d.id
      join public.documenti_persone dp on dp.documento_id = d.id
     where d.categoria = 'Personale - presenze' and not dp.multipla
       and regexp_replace(t.testo, '\s+', ' ', 'g') ~ '^ ?AZIENDA CERALDI GROUP'
  ), per as (
    select doc, dipendente_id,
           (regexp_match(testo, '(Gennaio|Febbraio|Marzo|Aprile|Maggio|Giugno|Luglio|Agosto|Settembre|Ottobre|Novembre|Dicembre) (20[0-9]{2}) Lavoro dipendente')) as m,
           split_part(regexp_replace(testo, '^.*ENTRATA USCITA ', ''), ' STAMPA DI', 1) as resto
      from doc
  ), tk as (
    select doc, dipendente_id, m, n, w from per, regexp_split_to_table(resto, ' ') with ordinality as x(w, n) where w <> ''
  ), mk as (
    select *, (w in ('LU', 'MA', 'ME', 'GI', 'VE', 'SA', 'DO') and lead(w) over (partition by doc order by n) ~ '^[0-9]{1,2}$') as is_wd from tk
  ), g as (
    select *, sum(case when is_wd then 1 else 0 end) over (partition by doc order by n) as k, lag(is_wd) over (partition by doc order by n) as dopo from mk
  ), gg as (
    select doc, dipendente_id, m, k,
           max(case when coalesce(dopo, false) and w ~ '^[0-9]{1,2}$' then w::int end) as giorno,
           array_agg(w order by n) filter (where not is_wd and not coalesce(dopo, false) and (w ~ '^[A-Z]{2}$' or w ~ '^[0-9]+,[0-9]{2}$')) as voci
      from g where k > 0 and m is not null group by doc, dipendente_id, m, k
  ), ins as (
    insert into public.presenze_consulente (documento_id, dipendente_id, data, codice, ore, ore2, riga)
    select gg.doc, gg.dipendente_id,
           make_date(gg.m[2]::int, array_position(array['Gennaio','Febbraio','Marzo','Aprile','Maggio','Giugno','Luglio','Agosto','Settembre','Ottobre','Novembre','Dicembre'], gg.m[1]), gg.giorno),
           (select x from unnest(gg.voci) x where x ~ '^[A-Z]{2}$' limit 1),
           (select x from unnest(gg.voci) x where x ~ ',' limit 1),
           (select x from (select x, row_number() over () rn from unnest(gg.voci) x where x ~ ',') y where rn = 2),
           array_to_string(gg.voci, ' ')
      from gg
     where gg.giorno between 1 and 31 and gg.voci is not null
       and gg.giorno <= extract(day from (make_date(gg.m[2]::int, array_position(array['Gennaio','Febbraio','Marzo','Aprile','Maggio','Giugno','Luglio','Agosto','Settembre','Ottobre','Novembre','Dicembre'], gg.m[1]), 1) + interval '1 month' - interval '1 day'))
    on conflict do nothing
    returning 1)
  select count(*) into v_n from ins;
  return v_n;
end $f$;

-- Ultima stampa dello studio per ogni persona e giorno (se lo stesso mese è stato stampato più volte vale la più recente), con il file originale.
create or replace view public.presenze_consulente_ultimo with (security_invoker = true) as
select distinct on (pc.dipendente_id, pc.data) pc.dipendente_id, pc.data, pc.codice, pc.ore, pc.ore2, pc.riga, pc.documento_id,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = pc.documento_id order by x.id limit 1) as drive_id
  from public.presenze_consulente pc join public.documenti d on d.id = pc.documento_id
 order by pc.dipendente_id, pc.data, d.creato_il desc;

-- Scrivere una voce nel foglio del titolare (voce vuota = cella svuotata).
create or replace function public.presenza_imposta(p_dip uuid, p_data date, p_voce text, p_nota text default null)
returns void language plpgsql security definer set search_path to '' as $f$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_data is null then raise exception 'manca la data'; end if;
  insert into public.presenze (dipendente_id, data, voce, nota)
  values (p_dip, p_data, nullif(btrim(p_voce), ''), nullif(btrim(p_nota), ''))
  on conflict (dipendente_id, data) do update set voce = excluded.voce, nota = excluded.nota, aggiornato_il = now();
end $f$;

-- Stessa voce per più giorni di fila (per esempio ferie dal 10 al 20), al massimo 62 giorni.
create or replace function public.presenza_imposta_periodo(p_dip uuid, p_dal date, p_al date, p_voce text)
returns integer language plpgsql security definer set search_path to '' as $f$
declare g date; n integer := 0;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_dal is null or p_al is null or p_al < p_dal then raise exception 'date non valide'; end if;
  if p_al - p_dal > 61 then raise exception 'al massimo 62 giorni per volta'; end if;
  for g in select generate_series(p_dal, p_al, interval '1 day')::date loop
    perform public.presenza_imposta(p_dip, g, p_voce, null); n := n + 1;
  end loop;
  return n;
end $f$;

-- Significato di un codice dello studio (detto dal titolare).
create or replace function public.presenza_codice_imposta(p_codice text, p_voce text, p_certo boolean default true)
returns void language plpgsql security definer set search_path to '' as $f$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if nullif(btrim(p_voce), '') is not null and btrim(p_voce) not in ('presente', 'assente', 'ferie', 'permesso', 'permesso non retribuito', 'malattia', 'ROL', 'chiuso', 'riposo settimanale', 'festività non lavorata', 'assenza ingiustificata') then
    raise exception 'voce non valida'; end if;
  insert into public.presenze_codici (codice, voce, certo, nota) values (upper(btrim(p_codice)), nullif(btrim(p_voce), ''), coalesce(p_certo, true), 'detto dal titolare il ' || to_char(current_date, 'DD/MM/YYYY'))
  on conflict (codice) do update set voce = excluded.voce, certo = excluded.certo, nota = excluded.nota;
end $f$;

-- Registro degli invii del foglio al consulente.
create or replace function public.presenze_invio_registra(p_mese date, p_canale text default null, p_nota text default null)
returns bigint language plpgsql security definer set search_path to '' as $f$
declare v_id bigint;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  insert into public.presenze_invii (mese, canale, nota) values (date_trunc('month', p_mese)::date, nullif(btrim(p_canale), ''), nullif(btrim(p_nota), '')) returning id into v_id;
  return v_id;
end $f$;

-- Turni: tipo di turno (nome e orario). Con p_id vuoto ne crea uno nuovo.
create or replace function public.turno_tipo_salva(p_id uuid, p_nome text, p_inizio time, p_fine time, p_attivo boolean default true)
returns uuid language plpgsql security definer set search_path to '' as $f$
declare v_id uuid := p_id;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if nullif(btrim(p_nome), '') is null then raise exception 'scrivi il nome del turno'; end if;
  begin
    if v_id is null then
      insert into public.turni_tipi (nome, inizio, fine, attivo) values (btrim(p_nome), p_inizio, p_fine, coalesce(p_attivo, true)) returning id into v_id;
    else
      update public.turni_tipi set nome = btrim(p_nome), inizio = p_inizio, fine = p_fine, attivo = coalesce(p_attivo, true) where id = v_id;
    end if;
  exception when unique_violation then raise exception 'esiste già un turno con questo nome';
  end;
  return v_id;
end $f$;

-- Turni: il turno di una persona in un giorno (p_tipo vuoto = nessun turno), con l'eventuale persona sostituita.
create or replace function public.turno_imposta(p_dip uuid, p_data date, p_tipo uuid, p_sostituisce uuid default null, p_nota text default null)
returns void language plpgsql security definer set search_path to '' as $f$
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if p_sostituisce is not null and p_sostituisce = p_dip then raise exception 'una persona non può sostituire se stessa'; end if;
  insert into public.turni (data, dipendente_id, tipo_id, sostituisce_id, nota) values (p_data, p_dip, p_tipo, case when p_tipo is null then null else p_sostituisce end, nullif(btrim(p_nota), ''))
  on conflict (data, dipendente_id) do update set tipo_id = excluded.tipo_id, sostituisce_id = excluded.sostituisce_id, nota = excluded.nota, aggiornato_il = now();
end $f$;

-- Genera settimana: copia i turni della settimana che inizia il lunedì p_da nella settimana che inizia il lunedì p_a, senza toccare i giorni già compilati.
-- Con p_anteprima vero non scrive nulla e dice quanti turni verrebbero copiati.
create or replace function public.turni_genera_settimana(p_da date, p_a date, p_anteprima boolean default true)
returns integer language plpgsql security definer set search_path to '' as $f$
declare v_n integer;
begin
  if not public.ammesso() then raise exception 'accesso non consentito'; end if;
  if extract(isodow from p_da) <> 1 or extract(isodow from p_a) <> 1 then raise exception 'le date devono essere due lunedì'; end if;
  if p_da = p_a then raise exception 'scegli due settimane diverse'; end if;
  if p_anteprima then
    select count(*) into v_n from public.turni o
     where o.data >= p_da and o.data < p_da + 7 and o.tipo_id is not null
       and not exists (select 1 from public.turni x where x.data = o.data - p_da + p_a and x.dipendente_id = o.dipendente_id and x.tipo_id is not null);
    return v_n;
  end if;
  with ins as (
    insert into public.turni (data, dipendente_id, tipo_id, sostituisce_id, nota)
    select o.data - p_da + p_a, o.dipendente_id, o.tipo_id, o.sostituisce_id, o.nota from public.turni o
     where o.data >= p_da and o.data < p_da + 7 and o.tipo_id is not null
    on conflict (data, dipendente_id) do update set tipo_id = excluded.tipo_id, sostituisce_id = excluded.sostituisce_id, nota = excluded.nota, aggiornato_il = now()
      where public.turni.tipo_id is null
    returning 1)
  select count(*) into v_n from ins;
  return v_n;
end $f$;
