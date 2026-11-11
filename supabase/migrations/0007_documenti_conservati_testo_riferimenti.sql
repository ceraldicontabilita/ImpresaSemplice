-- Nessun documento si scarta (titolare, 11/11/2026): ogni file letto resta in documenti, con il suo
-- testo e i riferimenti che contiene, per poterlo agganciare quando arrivano altri documenti.
-- «scartato» resta solo per la copia di un fatto gia' presente (stessa fattura da un altro file).
alter table public.documenti drop constraint documenti_esito_lettura_check;
alter table public.documenti add constraint documenti_esito_lettura_check check (esito_lettura in
 ('da_leggere','letto','conservato','scartato','errore'));

create table public.documenti_testo (
  documento_id uuid primary key references public.documenti(id) on delete cascade,
  testo text not null,
  pagine integer,
  creato_il timestamptz not null default now()
);

create table public.documenti_riferimenti (
  id bigint generated always as identity primary key,
  documento_id uuid not null references public.documenti(id) on delete cascade,
  tipo text not null check (tipo in ('iban','partita_iva','codice_fiscale','codice_avviso','targa')),
  valore text not null,
  unique (documento_id, tipo, valore)
);
create index documenti_riferimenti_valore_idx on public.documenti_riferimenti(tipo, valore);

alter table public.documenti_testo enable row level security;
alter table public.documenti_riferimenti enable row level security;
create policy lettura_ammessi on public.documenti_testo for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.documenti_riferimenti for select to authenticated using ((select public.ammesso()));
revoke insert, update, delete, truncate on public.documenti_testo, public.documenti_riferimenti from anon, authenticated;

create function public.registra_testo(p_documento uuid, p_testo text, p_pagine integer default null) returns void
language plpgsql set search_path = ''
as $$
declare t text := upper(coalesce(p_testo, ''));
begin
  if btrim(coalesce(p_testo, '')) = '' then return; end if;
  insert into public.documenti_testo(documento_id, testo, pagine) values (p_documento, p_testo, p_pagine)
  on conflict (documento_id) do update set testo = excluded.testo, pagine = excluded.pagine;
  insert into public.documenti_riferimenti(documento_id, tipo, valore)
  select p_documento, k, v from (
    select 'iban' k, m[1] v from regexp_matches(regexp_replace(t, '(IT\d{2}) ?([A-Z]) ?(\d{5}) ?(\d{5}) ?([0-9A-Z]{12})', '\1\2\3\4\5', 'g'), '\m(IT\d{2}[A-Z]\d{10}[0-9A-Z]{12})\M', 'g') m
    union select 'partita_iva', m[1] from regexp_matches(t, '(?:P\.? ?IVA|PARTITA IVA|IVA:?|IT)\s*:?\s*(\d{11})\M', 'g') m
    -- XML (fatture, corrispettivi, metadati SdI): partita IVA e codice fiscale nei loro campi
    union select 'partita_iva', m[1] from regexp_matches(t, '<(?:[A-Z0-9]+:)?(?:IDCODICE|PARTITAIVA|IDFISCALEIVA)>\s*(\d{11})\s*<', 'g') m
    union select 'codice_fiscale', m[1] from regexp_matches(t, '<(?:[A-Z0-9]+:)?CODICEFISCALE>\s*([A-Z0-9]{11,16})\s*<', 'g') m
    union select 'codice_fiscale', m[1] from regexp_matches(t, '\m([A-Z]{6}\d{2}[A-EHLMPRST]\d{2}[A-Z]\d{3}[A-Z])\M', 'g') m
    union select 'codice_avviso', m[1] from regexp_matches(regexp_replace(t, '(\d{4}) (\d{4}) (\d{4}) (\d{4}) (\d{2})', '\1\2\3\4\5', 'g'), '\m([0-3]\d{17})\M', 'g') m
    union select 'targa', m[1] from regexp_matches(t, '\m([A-HJ-NPR-TV-Z]{2}\d{3}[A-HJ-NPR-TV-Z]{2})\M', 'g') m
  ) r
  on conflict do nothing;
end $$;
revoke execute on function public.registra_testo(uuid, text, integer) from public, anon, authenticated;

-- Un PDF puo' contenere piu' estratti (file uniti).
alter table public.estratti drop constraint estratti_documento_id_key;
alter table public.estratti add column indice integer not null default 1;
alter table public.estratti add constraint estratti_documento_indice_key unique (documento_id, indice);

-- Documento PDF letto dal lettore della banca: lo registra SEMPRE (testo e riferimenti) e vi aggiunge
-- gli estratti che quadrano; un estratto gia' presente con gli stessi saldi conta come gia' presente.
create function public.carica_documento_banca(p jsonb) returns jsonb
language plpgsql set search_path = ''
as $fn$
declare
  v_sha text := p->>'sha256';
  v_docid uuid; v_esito text; x jsonb; v_idx int := 0;
  v_conto uuid; v_estr uuid; v_ini numeric; v_fin numeric; v_somma numeric; v_esist record;
  n_ok int := 0; n_gia int := 0; n_no int := 0; note text[] := '{}';
begin
  select id, esito_lettura into v_docid, v_esito from public.documenti where sha256 = v_sha;
  if found and v_esito in ('letto', 'conservato') and not coalesce((p->>'rileggi')::boolean, false) then
    if p->>'drive_id' is not null then
      insert into public.documenti_posizioni(documento_id, drive_id, percorso, md5)
      values (v_docid, p->>'drive_id', p->>'parent_id', p->>'md5') on conflict (drive_id) do nothing;
    end if;
    return jsonb_build_object('esito', 'gia_presente', 'documento_id', v_docid);
  end if;
  if v_docid is null then
    insert into public.documenti(sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura)
    values (v_sha, 'da_classificare', p->>'nome', 'application/pdf', (p->>'dimensione')::bigint, now(), 'conservato')
    returning id into v_docid;
  else
    update public.documenti set letto_il = now(), motivo = null where id = v_docid;
  end if;
  if p->>'drive_id' is not null then
    insert into public.documenti_posizioni(documento_id, drive_id, percorso, md5)
    values (v_docid, p->>'drive_id', p->>'parent_id', p->>'md5') on conflict (drive_id) do nothing;
  end if;
  perform public.registra_testo(v_docid, p->>'testo', (p->>'pagine')::int);

  for x in select value from jsonb_array_elements(coalesce(p->'estratti', '[]'::jsonb)) loop
    v_idx := v_idx + 1;
    begin
      if x->>'motivo_scarto' is not null then raise exception 'NO:%', x->>'motivo_scarto'; end if;
      v_ini := (x->>'saldo_iniziale')::numeric; v_fin := (x->>'saldo_finale')::numeric;
      select coalesce(sum((m->>'i')::numeric), 0) into v_somma from jsonb_array_elements(x->'movimenti') m;
      if v_ini is null or v_fin is null then raise exception 'NO:saldo iniziale o finale non letto'; end if;
      if v_ini + v_somma <> v_fin then
        raise exception 'NO:non quadra: % + % = %, saldo finale scritto % (differenza %)', v_ini, v_somma, v_ini + v_somma, v_fin, v_fin - v_ini - v_somma;
      end if;
      insert into public.conti(banca, iban, intestazione) values (x->>'banca', x->>'iban', x->>'intestazione') on conflict (iban) do nothing;
      select id into strict v_conto from public.conti where iban = x->>'iban';
      select e.saldo_iniziale, e.saldo_finale, e.documento_id into v_esist from public.estratti e
      where e.conto_id = v_conto and e.data_fine = (x->>'data_fine')::date;
      if found then
        if v_esist.saldo_iniziale = v_ini and v_esist.saldo_finale = v_fin then
          n_gia := n_gia + 1;
        else
          raise exception 'NO:estratto al % già presente da un altro file con saldi diversi (%, %): da verificare', x->>'data_fine', v_esist.saldo_iniziale, v_esist.saldo_finale;
        end if;
        continue;
      end if;
      insert into public.estratti(documento_id, indice, conto_id, data_inizio, data_fine, saldo_iniziale, saldo_finale)
      values (v_docid, v_idx, v_conto, (x->>'data_inizio')::date, (x->>'data_fine')::date, v_ini, v_fin)
      returning id into v_estr;
      insert into public.movimenti_banca(estratto_id, conto_id, riga, data_contabile, data_valuta, importo, descrizione)
      select v_estr, v_conto, o::int, (m->>'d')::date, nullif(m->>'v', '')::date, (m->>'i')::numeric, m->>'t'
      from jsonb_array_elements(x->'movimenti') with ordinality as t(m, o);
      n_ok := n_ok + 1;
    exception when others then
      n_no := n_no + 1;
      note := note || (coalesce(x->>'iban', '?') || ' al ' || coalesce(x->>'data_fine', '?') || ': ' ||
              case when sqlerrm like 'NO:%' then substr(sqlerrm, 4) else sqlstate || ' ' || sqlerrm end);
    end;
  end loop;

  if n_ok + n_gia > 0 then
    update public.documenti set tipo = 'estratto_conto', esito_lettura = 'letto',
      motivo = case when n_gia + n_no = 0 then null else concat_ws('; ',
        case when n_gia > 0 then n_gia || ' estratti già presenti da altri file' end,
        case when n_no > 0 then n_no || ' non entrati: ' || array_to_string(note, '; ') end) end
    where id = v_docid;
    v_esito := 'letto';
  else
    update public.documenti set esito_lettura = 'conservato',
      tipo = case when jsonb_array_length(coalesce(p->'estratti', '[]'::jsonb)) > 0 then 'estratto_conto' else 'da_classificare' end,
      motivo = coalesce(nullif(array_to_string(note, '; '), ''), p->>'motivo', 'conservato con testo e riferimenti, in attesa di un lettore')
    where id = v_docid;
    v_esito := 'conservato';
  end if;
  return jsonb_build_object('esito', v_esito, 'documento_id', v_docid, 'estratti_entrati', n_ok,
    'gia_presenti', n_gia, 'non_entrati', n_no, 'note', to_jsonb(note));
end
$fn$;
revoke execute on function public.carica_documento_banca(jsonb) from public, anon, authenticated;
-- (carica_estratto della 0005 non e' piu' usata dal lettore.)
