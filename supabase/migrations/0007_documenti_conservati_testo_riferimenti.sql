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

-- carica_documento_banca(p jsonb): registra SEMPRE il PDF (testo e riferimenti) e vi aggiunge gli
-- estratti che quadrano. Corpo identico a quello applicato nel progetto (vedi pg_get_functiondef).
-- Nel lettore delle fatture: un XML che non entra resta «conservato» con il suo testo
-- (i corrispettivi XML con tipo corrispettivo_xml). Modifica applicata con replace sul corpo della funzione.
-- Dati: i documenti non entrati letti prima di questa regola sono stati rimessi in coda per conservarli per intero.
