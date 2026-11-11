-- Passo 3: banca dagli estratti conto PDF ufficiali.
create table public.conti (
  id uuid primary key default gen_random_uuid(),
  banca text not null,
  iban text not null unique check (iban ~ '^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$'),
  intestazione text,
  creato_il timestamptz not null default now()
);

create table public.estratti (
  id uuid primary key default gen_random_uuid(),
  documento_id uuid not null unique references public.documenti(id) on delete restrict,
  conto_id uuid not null references public.conti(id) on delete restrict,
  data_inizio date not null,
  data_fine date not null,
  saldo_iniziale numeric(14,2) not null,
  saldo_finale numeric(14,2) not null,
  creato_il timestamptz not null default now(),
  check (data_fine >= data_inizio),
  unique (conto_id, data_fine)
);
create index estratti_conto_idx on public.estratti(conto_id);
comment on table public.estratti is 'Un estratto ufficiale entra solo se saldo iniziale + movimenti = saldo finale, al centesimo.';

create table public.movimenti_banca (
  id bigint generated always as identity primary key,
  estratto_id uuid not null references public.estratti(id) on delete cascade,
  conto_id uuid not null references public.conti(id) on delete restrict,
  riga integer not null,
  data_contabile date not null,
  data_valuta date,
  importo numeric(14,2) not null check (importo <> 0),
  descrizione text not null,
  unique (estratto_id, riga)
);
create index movimenti_banca_conto_data_idx on public.movimenti_banca(conto_id, data_contabile);

-- PDF candidati a essere estratti conto, visti su Drive.
create table public.drive_pdf (
  drive_id text primary key,
  nome text not null,
  md5 text,
  dimensione bigint,
  parent_id text,
  stato text not null default 'da_leggere' check (stato in ('da_leggere','fatto','errore')),
  esito text,
  motivo text,
  tentativi integer not null default 0,
  visto_il timestamptz not null default now(),
  aggiornato_il timestamptz not null default now()
);
create index drive_pdf_stato_idx on public.drive_pdf(stato, drive_id);

alter table public.conti enable row level security;
alter table public.estratti enable row level security;
alter table public.movimenti_banca enable row level security;
alter table public.drive_pdf enable row level security;
create policy lettura_ammessi on public.conti for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.estratti for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.movimenti_banca for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.drive_pdf for select to authenticated using ((select public.ammesso()));
revoke insert, update, delete, truncate on public.conti, public.estratti, public.movimenti_banca, public.drive_pdf from anon, authenticated;

-- Scrive UN estratto gia' letto dal PDF. Tutto o niente; il database ricontrolla che quadri.
create function public.carica_estratto(p jsonb) returns jsonb
language plpgsql set search_path = ''
as $fn$
declare
  v_sha text := p->>'sha256';
  v_docid uuid; v_esito text; v_motivo text; v_conto uuid; v_estr uuid;
  v_somma numeric; v_ini numeric; v_fin numeric; v_n int := 0;
begin
  select id, esito_lettura into v_docid, v_esito from public.documenti where sha256 = v_sha;
  if found and v_esito = 'letto' then
    if p->>'drive_id' is not null then
      insert into public.documenti_posizioni(documento_id, drive_id, percorso, md5)
      values (v_docid, p->>'drive_id', p->>'parent_id', p->>'md5') on conflict (drive_id) do nothing;
    end if;
    return jsonb_build_object('esito', 'gia_presente', 'documento_id', v_docid);
  elsif found then
    delete from public.documenti_posizioni where documento_id = v_docid;
    delete from public.documenti where id = v_docid;
  end if;
  v_esito := null; v_docid := null;

  begin
    if p->>'motivo_scarto' is not null then
      raise exception 'SCARTO:%', p->>'motivo_scarto';
    end if;
    v_ini := (p->>'saldo_iniziale')::numeric; v_fin := (p->>'saldo_finale')::numeric;
    if v_ini is null or v_fin is null then raise exception 'SCARTO:saldo iniziale o finale non letto'; end if;
    select coalesce(sum((m->>'i')::numeric), 0), count(*) into v_somma, v_n from jsonb_array_elements(p->'movimenti') m;
    if v_ini + v_somma <> v_fin then
      raise exception 'SCARTO:non quadra: saldo iniziale % + movimenti % = %, ma il saldo finale scritto è % (differenza %)',
        v_ini, v_somma, v_ini + v_somma, v_fin, v_fin - v_ini - v_somma;
    end if;

    insert into public.conti(banca, iban, intestazione) values (p->>'banca', p->>'iban', p->>'intestazione')
    on conflict (iban) do nothing;
    select id into strict v_conto from public.conti where iban = p->>'iban';

    insert into public.documenti(sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura)
    values (v_sha, 'estratto_conto', p->>'nome', 'application/pdf', (p->>'dimensione')::bigint, now(), 'letto')
    returning id into v_docid;

    insert into public.estratti(documento_id, conto_id, data_inizio, data_fine, saldo_iniziale, saldo_finale)
    values (v_docid, v_conto, (p->>'data_inizio')::date, (p->>'data_fine')::date, v_ini, v_fin)
    returning id into v_estr;

    insert into public.movimenti_banca(estratto_id, conto_id, riga, data_contabile, data_valuta, importo, descrizione)
    select v_estr, v_conto, o::int, (m->>'d')::date, nullif(m->>'v', '')::date, (m->>'i')::numeric, m->>'t'
    from jsonb_array_elements(p->'movimenti') with ordinality as t(m, o);
    v_esito := 'letto';
  exception
    when unique_violation then
      v_esito := 'scartato'; v_motivo := 'stesso estratto (conto e data di chiusura) già presente da un altro file';
    when others then
      if sqlerrm like 'SCARTO:%' then v_esito := 'scartato'; v_motivo := substr(sqlerrm, 8);
      else v_esito := 'errore'; v_motivo := sqlstate || ' ' || sqlerrm; end if;
  end;

  if v_esito <> 'letto' then
    insert into public.documenti(sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, motivo)
    values (v_sha, 'estratto_conto', p->>'nome', 'application/pdf', (p->>'dimensione')::bigint, now(), v_esito, v_motivo)
    returning id into v_docid;
    v_n := 0;
  end if;
  if p->>'drive_id' is not null then
    insert into public.documenti_posizioni(documento_id, drive_id, percorso, md5)
    values (v_docid, p->>'drive_id', p->>'parent_id', p->>'md5') on conflict (drive_id) do nothing;
  end if;
  return jsonb_build_object('esito', v_esito, 'motivo', v_motivo, 'documento_id', v_docid, 'movimenti', v_n);
end
$fn$;
revoke execute on function public.carica_estratto(jsonb) from public, anon, authenticated;

create function public.avvia_estratti(p_azione text, p_limite integer default 1) returns bigint
language plpgsql security definer set search_path = ''
as $$
declare v_chiave text; v_id bigint;
begin
  select valore into strict v_chiave from public.impostazioni where chiave = 'chiave_giro';
  select net.http_post(
    url := 'https://qswbzkfyphpzivjogthe.supabase.co/functions/v1/drive-estratti',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-chiave', v_chiave),
    body := jsonb_build_object('azione', p_azione, 'limite', p_limite),
    timeout_milliseconds := 120000
  ) into v_id;
  return v_id;
end $$;
revoke execute on function public.avvia_estratti(text, integer) from public, anon, authenticated;

-- Giro di lettura degli estratti: un file ogni 10 secondi, finche' c'e' coda.
-- select cron.schedule('giro-estratti', '10 seconds',
--   $$select public.avvia_estratti('leggi', 1) where exists (select 1 from public.drive_pdf where stato = 'da_leggere')$$);
