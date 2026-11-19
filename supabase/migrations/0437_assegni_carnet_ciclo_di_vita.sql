-- 0437: logica canonica «Carnet e assegni» (titolare, 19/11/2026): carnet, ciclo di vita dell'assegno, storico, riconciliazione, prima nota provvisoria.
-- Principi: un assegno compilato o fotografato prova l'emissione, non l'addebito; la banca è l'unica prova dell'addebito; nulla si cancella;
-- i numeri annullati restano consumati; i dati riconciliati non si sovrascrivono (rettifica con storico).
-- La tabella `assegni` esiste già (vuota): si aggiungono colonne. Il vecchio campo `stato` (compilato/emesso/incassato/annullato/stornato) resta e si allinea a `stato_ciclo`.

-- 1) Carnet
create table if not exists public.assegni_carnet (
  id uuid primary key default gen_random_uuid(),
  conto_id uuid not null references public.conti(id),
  nome text not null,
  prefisso text not null default '',
  primo_numero text not null check (primo_numero ~ '^\d+$'),
  larghezza integer not null check (larghezza between 1 and 18),
  quantita integer not null check (quantita between 1 and 500),
  ultimo_numero text not null,
  data_apertura date,
  stato text not null default 'attivo' check (stato in ('attivo','esaurito','sospeso','annullato','archiviato')),
  foto_copertina text,
  foto_pagina_iniziale text,
  nota text,
  creato_il timestamptz not null default now(),
  creato_da text not null default 'titolare',
  unique (conto_id, prefisso, primo_numero)
);

-- 2) Assegni: colonne del ciclo di vita
alter table public.assegni
  add column if not exists carnet_id uuid references public.assegni_carnet(id),
  add column if not exists conto_id uuid references public.conti(id),
  add column if not exists stato_ciclo text not null default 'disponibile',
  add column if not exists origine text not null default 'carnet',
  add column if not exists data_compilazione date,
  add column if not exists data_emissione date,
  add column if not exists foto_fronte text,
  add column if not exists foto_retro text,
  add column if not exists movimento_id bigint,
  add column if not exists data_addebito date,
  add column if not exists sostituisce_id uuid references public.assegni(id),
  add column if not exists sostituito_da_id uuid references public.assegni(id),
  add column if not exists aggiornato_il timestamptz;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'assegni_stato_ciclo_check') then
    alter table public.assegni add constraint assegni_stato_ciclo_check check (stato_ciclo in
      ('disponibile','compilato','documento_mancante','emesso','associato_a_fattura','parzialmente_assegnato','provvisorio','in_attesa_banca','candidato_bancario','da_verificare','pagato_riconciliato','annullato','scaduto','respinto','stornato','sostituito','archiviato'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'assegni_origine_check') then
    alter table public.assegni add constraint assegni_origine_check check (origine in ('carnet','banca'));
  end if;
end $$;
create unique index if not exists assegni_conto_numero_key on public.assegni (conto_id, numero) where conto_id is not null;
create index if not exists assegni_carnet_idx on public.assegni (carnet_id);
create index if not exists assegni_stato_ciclo_idx on public.assegni (stato_ciclo);

-- 3) Storico di ogni modifica (mai cancellato)
create table if not exists public.assegni_storico (
  id bigserial primary key,
  assegno_id uuid not null references public.assegni(id),
  quando timestamptz not null default now(),
  utente text not null,
  azione text not null,
  campo text,
  prima text,
  dopo text,
  motivo text,
  effetto text
);
create index if not exists assegni_storico_assegno_idx on public.assegni_storico (assegno_id, quando);

-- 4) Prove bancarie collegate all'assegno
create table if not exists public.assegni_riconciliazioni (
  assegno_id uuid not null references public.assegni(id),
  movimento_id bigint not null,
  esito text not null check (esito in ('certo','ambiguo','confermato','rilevato_da_banca','storno')),
  creato_il timestamptz not null default now(),
  creato_da text not null default 'sistema',
  nota text,
  primary key (assegno_id, movimento_id)
);
-- lo stesso prelievo non può essere due volte un addebito di assegno
create unique index if not exists assegni_riconciliazioni_un_addebito on public.assegni_riconciliazioni (movimento_id) where esito in ('certo','confermato','rilevato_da_banca');

do $$ declare t text; begin
  foreach t in array array['assegni_carnet','assegni_storico','assegni_riconciliazioni'] loop
    execute format('alter table public.%I enable row level security', t);
    if not exists (select 1 from pg_policies where schemaname='public' and tablename=t and policyname='lettura_ammessi') then
      execute format('create policy lettura_ammessi on public.%I for select using ((select public.ammesso()))', t);
    end if;
  end loop;
end $$;

-- 5) Storico automatico delle modifiche ai campi che contano
create or replace function public.assegni_storico_trigger() returns trigger language plpgsql security definer set search_path = public as $$
declare u text := coalesce(nullif(auth.jwt() ->> 'email', ''), 'sistema'); m text := nullif(current_setting('assegni.motivo', true), ''); e text := nullif(current_setting('assegni.effetto', true), '');
  c text; v_old text; v_new text;
begin
  if tg_op = 'INSERT' then
    insert into public.assegni_storico (assegno_id, utente, azione, dopo, motivo) values (new.id, u, 'creato', new.numero || ' · ' || new.stato_ciclo, m);
    return new;
  end if;
  foreach c in array array['numero','importo','beneficiario','causale','soggetto_id','data_compilazione','data_emissione','data_consegna','stato_ciclo','foto_fronte','foto_retro','movimento_id','data_addebito','conto_id','nota','motivo_annullo','sostituisce_id','sostituito_da_id'] loop
    execute format('select ($1).%I::text, ($2).%I::text', c, c) into v_old, v_new using old, new;
    if v_old is distinct from v_new then
      insert into public.assegni_storico (assegno_id, utente, azione, campo, prima, dopo, motivo, effetto) values (new.id, u, 'modificato', c, v_old, v_new, m, e);
    end if;
  end loop;
  new.aggiornato_il := now();
  return new;
end $$;
create or replace trigger assegni_storico_t after insert on public.assegni for each row execute function public.assegni_storico_trigger();
create or replace trigger assegni_storico_u before update on public.assegni for each row execute function public.assegni_storico_trigger();

-- 6) Corrispondenza tra stato canonico e vecchio campo `stato`
create or replace function public.assegno_stato_vecchio(p text) returns text language sql immutable as $$
  select case when p in ('disponibile','compilato','documento_mancante') then 'compilato'
              when p = 'pagato_riconciliato' then 'incassato'
              when p in ('annullato') then 'annullato'
              when p in ('stornato','respinto') then 'stornato'
              else 'emesso' end $$;

-- 7) Funzioni (tutte richiedono l'accesso del titolare)
create or replace function public.assegni_controllo() returns void language plpgsql stable as $$
begin
  if not (auth.role() = 'service_role' or public.ammesso()) then raise exception 'non autorizzato'; end if;
end $$;

-- Nuovo carnet: primo numero (con gli zeri), quantità oppure ultimo numero; genera tutti gli assegni in sequenza.
create or replace function public.assegni_carnet_crea(p_conto uuid, p_nome text, p_prefisso text, p_primo text, p_quantita integer default null, p_ultimo text default null, p_apertura date default current_date, p_nota text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; w integer; q integer; v_pre text := coalesce(p_prefisso, ''); v_primo bigint; v_ult text; v_dup text;
begin
  perform public.assegni_controllo();
  if p_primo is null or p_primo !~ '^\d+$' then raise exception 'Il primo numero deve avere solo cifre (con gli zeri iniziali)'; end if;
  w := length(p_primo); v_primo := p_primo::bigint;
  if p_ultimo is not null and p_ultimo <> '' then
    if p_ultimo !~ '^\d+$' then raise exception 'L''ultimo numero deve avere solo cifre'; end if;
    q := (p_ultimo::bigint - v_primo + 1)::integer;
  else q := p_quantita; end if;
  if q is null or q < 1 or q > 500 then raise exception 'Quantità non valida (da 1 a 500 moduli)'; end if;
  v_ult := v_pre || lpad((v_primo + q - 1)::text, w, '0');
  select numero into v_dup from public.assegni a
   where a.conto_id = p_conto and a.numero in (select v_pre || lpad((v_primo + g)::text, w, '0') from generate_series(0, q - 1) g) limit 1;
  if v_dup is not null then raise exception 'Il numero % esiste già su questo conto: nessun numero può esistere due volte', v_dup; end if;
  select numero into v_dup from public.assegni a
   where a.numero in (select v_pre || lpad((v_primo + g)::text, w, '0') from generate_series(0, q - 1) g) limit 1;
  if v_dup is not null then raise exception 'Il numero % esiste già', v_dup; end if;
  insert into public.assegni_carnet (conto_id, nome, prefisso, primo_numero, larghezza, quantita, ultimo_numero, data_apertura, nota, creato_da)
  values (p_conto, p_nome, v_pre, p_primo, w, q, v_ult, p_apertura, p_nota, coalesce(nullif(auth.jwt() ->> 'email', ''), 'titolare')) returning id into v_id;
  insert into public.assegni (numero, stato, stato_ciclo, carnet, carnet_id, conto_id, origine)
  select v_pre || lpad((v_primo + g)::text, w, '0'), 'compilato', 'disponibile', p_nome, v_id, p_conto, 'carnet' from generate_series(0, q - 1) g;
  return v_id;
end $$;

create or replace function public.assegni_carnet_stato(p_carnet uuid, p_stato text, p_motivo text default null) returns void language plpgsql security definer set search_path = public as $$
declare n integer;
begin
  perform public.assegni_controllo();
  if p_stato not in ('attivo','sospeso','archiviato','annullato') then raise exception 'Stato non valido'; end if;
  if p_stato = 'annullato' then
    select count(*) into n from public.assegni where carnet_id = p_carnet and stato_ciclo not in ('disponibile','annullato');
    if n > 0 then raise exception 'Il carnet ha % assegni già usati: annulla solo i singoli moduli inutilizzati', n; end if;
    perform set_config('assegni.motivo', coalesce(p_motivo, 'carnet annullato'), true);
    update public.assegni set stato_ciclo = 'annullato', stato = 'annullato', motivo_annullo = coalesce(p_motivo, 'carnet annullato') where carnet_id = p_carnet and stato_ciclo = 'disponibile';
  end if;
  update public.assegni_carnet set stato = p_stato where id = p_carnet;
end $$;

-- Compilazione ed emissione (prima della banca). Importo al centesimo; foto facoltativa ma, se manca, «Documento mancante».
create or replace function public.assegno_emetti(p_id uuid, p_data_compilazione date, p_data_emissione date, p_importo numeric, p_beneficiario text, p_causale text default null, p_soggetto uuid default null, p_nota text default null)
returns text language plpgsql security definer set search_path = public as $$
declare a public.assegni; v_stato text; c public.assegni_carnet;
begin
  perform public.assegni_controllo();
  select * into a from public.assegni where id = p_id for update; if not found then raise exception 'Assegno non trovato'; end if;
  if a.stato_ciclo in ('pagato_riconciliato','annullato','stornato','respinto','sostituito','archiviato','scaduto') then
    raise exception 'Questo assegno è «%»: i dati non si sovrascrivono (usa la rettifica, l''annullamento o il sostitutivo)', a.stato_ciclo; end if;
  if a.carnet_id is not null then select * into c from public.assegni_carnet where id = a.carnet_id; if c.stato in ('sospeso','annullato') then raise exception 'Il carnet è «%»: non si possono emettere assegni', c.stato; end if; end if;
  if p_importo is null or p_importo <= 0 or p_importo <> round(p_importo, 2) then raise exception 'L''importo deve essere positivo e al centesimo'; end if;
  if coalesce(trim(p_beneficiario), '') = '' then raise exception 'Il beneficiario è obbligatorio'; end if;
  v_stato := case when p_data_emissione is null then 'compilato' when a.foto_fronte is null then 'documento_mancante' else 'in_attesa_banca' end;
  perform set_config('assegni.motivo', 'compilazione', true);
  update public.assegni set importo = p_importo, beneficiario = trim(p_beneficiario), causale = p_causale, soggetto_id = coalesce(p_soggetto, soggetto_id), nota = p_nota,
         data_compilazione = coalesce(p_data_compilazione, current_date), data_emissione = p_data_emissione, data_consegna = coalesce(p_data_emissione, data_consegna),
         stato_ciclo = v_stato, stato = public.assegno_stato_vecchio(v_stato) where id = p_id;
  return v_stato;
end $$;

-- Foto dell'assegno (fronte o retro): il file è già nell'archivio privato `assegni`
create or replace function public.assegno_foto(p_id uuid, p_lato text, p_percorso text) returns text language plpgsql security definer set search_path = public as $$
declare a public.assegni; v_stato text;
begin
  perform public.assegni_controllo();
  if p_lato not in ('fronte','retro') then raise exception 'Lato non valido'; end if;
  select * into a from public.assegni where id = p_id for update; if not found then raise exception 'Assegno non trovato'; end if;
  perform set_config('assegni.motivo', 'foto ' || p_lato, true);
  if p_lato = 'fronte' then update public.assegni set foto_fronte = p_percorso where id = p_id; else update public.assegni set foto_retro = p_percorso where id = p_id; end if;
  select stato_ciclo into v_stato from public.assegni where id = p_id;
  if v_stato = 'documento_mancante' and p_lato = 'fronte' then
    perform set_config('assegni.motivo', 'foto aggiunta', true);
    update public.assegni set stato_ciclo = 'in_attesa_banca', stato = 'emesso' where id = p_id; v_stato := 'in_attesa_banca';
  end if;
  return v_stato;
end $$;

-- Associazione a una fattura (con quota). Mai una fattura già pagata, mai un fornitore diverso, mai oltre il residuo.
create or replace function public.assegno_associa_fattura(p_id uuid, p_fattura uuid, p_quota numeric default null) returns void language plpgsql security definer set search_path = public as $$
declare a public.assegni; f record; v_assegnato numeric; v_banca numeric; v_altri numeric; v_quota numeric;
begin
  perform public.assegni_controllo();
  select * into a from public.assegni where id = p_id for update; if not found then raise exception 'Assegno non trovato'; end if;
  if a.stato_ciclo in ('annullato','stornato','respinto','sostituito','archiviato') then raise exception 'Assegno «%»: non si può associare a una fattura', a.stato_ciclo; end if;
  if a.importo is null then raise exception 'Compila prima l''importo dell''assegno'; end if;
  select id, soggetto_id, numero, totale into f from public.fatture where id = p_fattura; if not found then raise exception 'Fattura non trovata'; end if;
  if a.soggetto_id is not null and f.soggetto_id is distinct from a.soggetto_id then raise exception 'La fattura è di un altro fornitore'; end if;
  select coalesce(sum(k.importo), 0) into v_banca from public.banca_collegamenti k where k.fattura_id = p_fattura and k.annullato_il is null;
  select coalesce(sum(af.importo), 0) into v_altri from public.assegni_fatture af join public.assegni x on x.id = af.assegno_id
   where af.fattura_id = p_fattura and af.assegno_id <> p_id and x.stato_ciclo not in ('annullato','stornato','respinto','sostituito');
  if greatest(v_banca, v_altri) >= f.totale - 0.005 then raise exception 'La fattura % risulta già pagata o già coperta da altri assegni', f.numero; end if;
  v_quota := coalesce(p_quota, least(a.importo, f.totale - greatest(v_banca, v_altri)));
  if v_quota <= 0 or v_quota <> round(v_quota, 2) then raise exception 'Quota non valida'; end if;
  select coalesce(sum(importo), 0) into v_assegnato from public.assegni_fatture where assegno_id = p_id and fattura_id <> p_fattura;
  if v_assegnato + v_quota > a.importo + 0.005 then raise exception 'Le quote (%) superano l''importo dell''assegno (%)', v_assegnato + v_quota, a.importo; end if;
  if v_quota > f.totale - greatest(v_banca, v_altri) + 0.005 then raise exception 'La quota supera il residuo della fattura'; end if;
  insert into public.assegni_fatture (assegno_id, fattura_id, importo) values (p_id, p_fattura, v_quota)
  on conflict (assegno_id, fattura_id) do update set importo = excluded.importo;
  if a.soggetto_id is null then update public.assegni set soggetto_id = f.soggetto_id where id = p_id; end if;
  insert into public.assegni_storico (assegno_id, utente, azione, campo, dopo, effetto)
  values (p_id, coalesce(nullif(auth.jwt() ->> 'email', ''), 'sistema'), 'fattura associata', 'fattura', f.numero || ' · quota ' || v_quota, 'nessun movimento di banca creato');
end $$;

create or replace function public.assegno_dissocia_fattura(p_id uuid, p_fattura uuid, p_motivo text) returns void language plpgsql security definer set search_path = public as $$
declare a public.assegni;
begin
  perform public.assegni_controllo();
  select * into a from public.assegni where id = p_id; if not found then raise exception 'Assegno non trovato'; end if;
  if a.stato_ciclo = 'pagato_riconciliato' then raise exception 'Assegno riconciliato: usa la rettifica'; end if;
  delete from public.assegni_fatture where assegno_id = p_id and fattura_id = p_fattura;
  insert into public.assegni_storico (assegno_id, utente, azione, campo, prima, motivo, effetto) values (p_id, coalesce(nullif(auth.jwt() ->> 'email', ''), 'sistema'), 'fattura tolta', 'fattura', p_fattura::text, p_motivo, 'residuo della fattura riaperto');
end $$;

-- Annullamento: solo se non addebitato; il numero resta consumato
create or replace function public.assegno_annulla(p_id uuid, p_motivo text, p_foto text default null) returns void language plpgsql security definer set search_path = public as $$
declare a public.assegni;
begin
  perform public.assegni_controllo();
  if coalesce(trim(p_motivo), '') = '' then raise exception 'Il motivo dell''annullamento è obbligatorio'; end if;
  select * into a from public.assegni where id = p_id for update; if not found then raise exception 'Assegno non trovato'; end if;
  if a.stato_ciclo in ('pagato_riconciliato') or a.movimento_id is not null then raise exception 'Assegno già addebitato in banca: non si annulla, si storna'; end if;
  if a.stato_ciclo in ('annullato','stornato','respinto') then raise exception 'Assegno già «%»', a.stato_ciclo; end if;
  perform set_config('assegni.motivo', p_motivo, true); perform set_config('assegni.effetto', 'proposta di pagamento annullata, residuo fattura riaperto, nessuna scrittura di banca', true);
  update public.assegni set stato_ciclo = 'annullato', stato = 'annullato', motivo_annullo = p_motivo, foto_fronte = coalesce(foto_fronte, p_foto) where id = p_id;
end $$;

-- Storno / respinto: solo dopo l'addebito; collegato al movimento originario
create or replace function public.assegno_storna(p_id uuid, p_motivo text, p_movimento_storno bigint default null, p_respinto boolean default false) returns void language plpgsql security definer set search_path = public as $$
declare a public.assegni; v_nuovo text := case when p_respinto then 'respinto' else 'stornato' end;
begin
  perform public.assegni_controllo();
  if coalesce(trim(p_motivo), '') = '' then raise exception 'Il motivo è obbligatorio'; end if;
  select * into a from public.assegni where id = p_id for update; if not found then raise exception 'Assegno non trovato'; end if;
  if a.stato_ciclo <> 'pagato_riconciliato' then raise exception 'Si storna solo un assegno già addebitato e riconciliato (stato attuale: %)', a.stato_ciclo; end if;
  perform set_config('assegni.motivo', p_motivo, true); perform set_config('assegni.effetto', 'residuo della fattura riaperto per la quota stornata; nessun dato cancellato', true);
  update public.assegni set stato_ciclo = v_nuovo, stato = 'stornato' where id = p_id;
  if p_movimento_storno is not null then
    insert into public.assegni_riconciliazioni (assegno_id, movimento_id, esito, creato_da, nota) values (p_id, p_movimento_storno, 'storno', coalesce(nullif(auth.jwt() ->> 'email', ''), 'titolare'), p_motivo) on conflict do nothing;
  end if;
end $$;

-- Assegno sostitutivo: un altro numero, con la sua foto; i due restano collegati
create or replace function public.assegno_sostituisci(p_vecchio uuid, p_nuovo uuid) returns void language plpgsql security definer set search_path = public as $$
declare v public.assegni; n public.assegni;
begin
  perform public.assegni_controllo();
  select * into v from public.assegni where id = p_vecchio for update; select * into n from public.assegni where id = p_nuovo for update;
  if v.id is null or n.id is null then raise exception 'Assegno non trovato'; end if;
  if v.stato_ciclo not in ('annullato','stornato','respinto','scaduto') then raise exception 'Si sostituisce un assegno annullato, stornato, respinto o scaduto (stato attuale: %)', v.stato_ciclo; end if;
  if n.stato_ciclo not in ('disponibile','compilato','documento_mancante') then raise exception 'Il sostitutivo deve essere un modulo libero o appena compilato'; end if;
  perform set_config('assegni.motivo', 'sostituzione', true);
  update public.assegni set sostituito_da_id = p_nuovo where id = p_vecchio;
  update public.assegni set sostituisce_id = p_vecchio where id = p_nuovo;
end $$;

-- Rettifica di un assegno già riconciliato (o in generale): il vecchio valore resta nello storico
create or replace function public.assegno_rettifica(p_id uuid, p_campo text, p_valore text, p_motivo text) returns void language plpgsql security definer set search_path = public as $$
declare a public.assegni; v_ric boolean;
begin
  perform public.assegni_controllo();
  if coalesce(trim(p_motivo), '') = '' then raise exception 'Il motivo è obbligatorio'; end if;
  select * into a from public.assegni where id = p_id for update; if not found then raise exception 'Assegno non trovato'; end if;
  if a.stato_ciclo in ('annullato','stornato','respinto','sostituito') then raise exception 'Assegno «%»: nessuna rettifica', a.stato_ciclo; end if;
  v_ric := a.stato_ciclo = 'pagato_riconciliato';
  perform set_config('assegni.motivo', p_motivo, true);
  perform set_config('assegni.effetto', case when p_campo = 'importo' then 'ricalcolati quota e residuo; riconciliazione da verificare' else 'nessun effetto su fattura e banca' end, true);
  if p_campo = 'importo' then
    if p_valore::numeric <= 0 or p_valore::numeric <> round(p_valore::numeric, 2) then raise exception 'Importo non valido'; end if;
    update public.assegni set importo = p_valore::numeric, stato_ciclo = case when v_ric then 'da_verificare' else stato_ciclo end, stato = case when v_ric then 'emesso' else stato end where id = p_id;
  elsif p_campo = 'beneficiario' then update public.assegni set beneficiario = p_valore where id = p_id;
  elsif p_campo = 'causale' then update public.assegni set causale = p_valore where id = p_id;
  elsif p_campo = 'data_emissione' then update public.assegni set data_emissione = p_valore::date, data_consegna = p_valore::date where id = p_id;
  elsif p_campo = 'nota' then update public.assegni set nota = p_valore where id = p_id;
  else raise exception 'Campo non rettificabile: %', p_campo; end if;
end $$;

-- Conferma di una riconciliazione ambigua: il titolare sceglie il movimento
create or replace function public.assegno_conferma_riconciliazione(p_id uuid, p_movimento bigint) returns void language plpgsql security definer set search_path = public as $$
declare a public.assegni; m record;
begin
  perform public.assegni_controllo();
  select * into a from public.assegni where id = p_id for update; if not found then raise exception 'Assegno non trovato'; end if;
  select id, data_contabile, abs(importo) as importo, conto_id into m from public.movimenti_banca where id = p_movimento and importo < 0; if not found then raise exception 'Movimento non trovato'; end if;
  if exists (select 1 from public.assegni_riconciliazioni r where r.movimento_id = p_movimento and r.assegno_id <> p_id and r.esito in ('certo','confermato','rilevato_da_banca')) then raise exception 'Questo prelievo è già collegato a un altro assegno'; end if;
  perform set_config('assegni.motivo', 'riconciliazione confermata dal titolare', true);
  insert into public.assegni_riconciliazioni (assegno_id, movimento_id, esito, creato_da) values (p_id, p_movimento, 'confermato', coalesce(nullif(auth.jwt() ->> 'email', ''), 'titolare')) on conflict (assegno_id, movimento_id) do update set esito = 'confermato';
  update public.assegni set movimento_id = p_movimento, data_addebito = m.data_contabile, conto_id = coalesce(conto_id, m.conto_id), stato_ciclo = 'pagato_riconciliato', stato = 'incassato' where id = p_id;
end $$;

-- Riconciliazione: certa solo se numero, conto e importo coincidono; altrimenti «da verificare» (mai una scelta da sola)
create or replace function public.assegni_riconcilia() returns jsonb language plpgsql security definer set search_path = public as $$
declare r record; n_certi integer := 0; n_dubbi integer := 0;
begin
  perform public.assegni_controllo();
  for r in
    select a.id as assegno_id, a.importo as imp_a, a.conto_id as conto_a, m.movimento_id, m.importo as imp_m, mb.conto_id as conto_m, m.data, m.volte
    from public.assegni a join public.assegni_banca m on m.numero = a.numero join public.movimenti_banca mb on mb.id = m.movimento_id
    where a.origine = 'carnet' and a.stato_ciclo in ('compilato','documento_mancante','emesso','provvisorio','in_attesa_banca','candidato_bancario','da_verificare','associato_a_fattura','parzialmente_assegnato')
      and not exists (select 1 from public.assegni_riconciliazioni x where x.movimento_id = m.movimento_id and x.esito in ('certo','confermato','rilevato_da_banca'))
  loop
    if r.volte = 1 and r.imp_a = r.imp_m and r.conto_a is not distinct from r.conto_m then
      perform set_config('assegni.motivo', 'numero, conto e importo coincidono con l''estratto conto', true);
      insert into public.assegni_riconciliazioni (assegno_id, movimento_id, esito) values (r.assegno_id, r.movimento_id, 'certo') on conflict do nothing;
      update public.assegni set movimento_id = r.movimento_id, data_addebito = r.data, stato_ciclo = 'pagato_riconciliato', stato = 'incassato' where id = r.assegno_id;
      n_certi := n_certi + 1;
    else
      perform set_config('assegni.motivo', 'numero trovato in banca ma importo, conto o ripetizione non coincidono', true);
      insert into public.assegni_riconciliazioni (assegno_id, movimento_id, esito, nota) values (r.assegno_id, r.movimento_id, 'ambiguo', 'importo registrato ' || coalesce(r.imp_a::text, '—') || ' · banca ' || r.imp_m) on conflict do nothing;
      update public.assegni set stato_ciclo = 'da_verificare', stato = 'emesso' where id = r.assegno_id and stato_ciclo <> 'da_verificare';
      n_dubbi := n_dubbi + 1;
    end if;
  end loop;
  return jsonb_build_object('certi', n_certi, 'da_verificare', n_dubbi);
end $$;

-- Assegni visti solo in banca: scheda «rilevato da banca — documento da recuperare» (numero e importo veri, niente foto, beneficiario o fattura inventati)
create or replace function public.assegni_rileva_da_banca() returns integer language plpgsql security definer set search_path = public as $$
declare n integer := 0; r record; v_id uuid;
begin
  perform public.assegni_controllo();
  for r in
    select distinct on (b.numero) b.numero, b.movimento_id, b.data, b.importo, b.volte, mb.conto_id
    from public.assegni_banca b join public.movimenti_banca mb on mb.id = b.movimento_id
    where not exists (select 1 from public.assegni a where a.numero = b.numero)
    order by b.numero, b.data
  loop
    perform set_config('assegni.motivo', 'rilevato dall''estratto conto', true);
    insert into public.assegni (numero, importo, stato, stato_ciclo, origine, conto_id, movimento_id, data_addebito, nota)
    values (r.numero, r.importo, 'incassato', 'da_verificare', 'banca', r.conto_id, r.movimento_id, r.data,
            'Assegno rilevato da banca — documento da recuperare.' || case when r.volte > 1 then ' Il numero compare ' || r.volte || ' volte nell''estratto conto.' else '' end)
    returning id into v_id;
    insert into public.assegni_riconciliazioni (assegno_id, movimento_id, esito, nota) values (v_id, r.movimento_id, 'rilevato_da_banca', 'dall''estratto conto: documento da recuperare') on conflict do nothing;
    n := n + 1;
  end loop;
  return n;
end $$;

do $$ declare f text; begin
  foreach f in array array[
    'assegni_controllo()','assegni_storico_trigger()','assegni_carnet_crea(uuid,text,text,text,integer,text,date,text)','assegni_carnet_stato(uuid,text,text)',
    'assegno_emetti(uuid,date,date,numeric,text,text,uuid,text)','assegno_foto(uuid,text,text)','assegno_associa_fattura(uuid,uuid,numeric)','assegno_dissocia_fattura(uuid,uuid,text)',
    'assegno_annulla(uuid,text,text)','assegno_storna(uuid,text,bigint,boolean)','assegno_sostituisci(uuid,uuid)','assegno_rettifica(uuid,text,text,text)',
    'assegno_conferma_riconciliazione(uuid,bigint)','assegni_riconcilia()','assegni_rileva_da_banca()'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated, service_role', f);
  end loop;
end $$;
