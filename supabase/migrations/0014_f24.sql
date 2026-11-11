-- F24: un versamento per protocollo telematico (unico, da qualunque file arrivi) e le sue righe tributo.
-- Prima fonte: le quietanze dell'Agenzia delle Entrate («QUIETANZA DI VERSAMENTO»), lette dal testo conservato.
-- Il versamento entra solo se la somma dei debiti meno i crediti è uguale al saldo scritto in testa.
create table public.f24 (
  id uuid primary key default gen_random_uuid(),
  documento_id uuid not null references public.documenti(id),
  protocollo text not null unique,
  data_versamento date not null,
  saldo numeric(14,2) not null,
  totale_debito numeric(14,2) not null,
  totale_credito numeric(14,2) not null,
  abi text, cab text,
  codice_fiscale text,
  fonte text not null,
  creato_il timestamptz not null default now()
);
create table public.f24_righe (
  f24_id uuid not null references public.f24(id) on delete cascade,
  riga integer not null,
  sezione text not null,
  ente text,
  codice text,
  riferimento text,
  mese integer,
  anno integer,
  debito numeric(14,2) not null,
  credito numeric(14,2) not null,
  testo text not null,
  primary key (f24_id, riga)
);
create index f24_righe_codice_idx on public.f24_righe (codice, anno);
alter table public.f24 enable row level security;
alter table public.f24_righe enable row level security;
create policy lettura_ammessi on public.f24 for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.f24_righe for select to authenticated using ((select public.ammesso()));
revoke insert, update, delete, truncate on public.f24, public.f24_righe from anon, authenticated;

-- Importo italiano «1.307,25» -> 1307.25
create or replace function public.importo_it(t text) returns numeric language sql immutable set search_path = '' as $$
  select case when t ~ '^\d{1,3}(\.\d{3})*,\d{2}$' then replace(replace(t, '.', ''), ',', '.')::numeric end
$$;

-- Legge una quietanza F24 dell'Agenzia dal testo conservato del documento.
create or replace function public.carica_f24_quietanza(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  t text; m text[]; v_prot text; v_saldo numeric; v_data date; v_abi text; v_cab text; v_cf text;
  v_id uuid; r text; n int := 0; tok text[]; v_sez text; v_resto text; v_deb numeric; v_cre numeric;
  v_ente text; v_cod text; v_per text; v_anno int; v_mese int; v_tot_d numeric := 0; v_tot_c numeric := 0; v_esist record;
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  if t is null or t !~ 'QUIETANZA DI VERSAMENTO' or t !~ 'PROTOCOLLO TELEMATICO' then return 'non è una quietanza F24'; end if;
  -- «26021611115538828 000001 7.465,,5 5»: protocollo, progressivo, saldo (sporco: si tengono solo le cifre)
  m := regexp_match(t, 'PROTOCOLLO TELEMATICO\s*\n(\d{17}) (\d{6}) ([0-9., ]+)\n');
  if m is null then return 'protocollo non letto'; end if;
  v_prot := m[1] || '/' || m[2];
  v_saldo := (regexp_replace(m[3], '\D', '', 'g'))::numeric / 100;
  m := regexp_match(t, 'DATA DEL VERSAMENTO ((?:\d ){8})(\d{5}) (\d{5})');
  if m is null then return 'data del versamento non letta'; end if;
  m[1] := replace(m[1], ' ', '');
  v_data := make_date(substr(m[1],5,4)::int, substr(m[1],3,2)::int, substr(m[1],1,2)::int);
  v_abi := nullif(m[2], '00000'); v_cab := nullif(m[3], '00000');
  v_cf := replace(substring(t from 'CONTRIBUENTE\s*\nCODICE FISCALE ([0-9A-Z ]+)\n'), ' ', '');

  select * into v_esist from public.f24 where protocollo = v_prot;
  if found then
    if v_esist.documento_id = p_documento then return 'già letto'; end if;
    -- stesso F24 in un altro file (l'Agenzia rigenera il PDF a ogni scarico): non si crea un secondo F24
    update public.documenti set tipo = 'f24', esito_lettura = 'scartato', categoria = 'F24',
      motivo = 'stesso F24 già presente da un altro file (protocollo ' || v_prot || ')' where id = p_documento;
    return 'stesso F24 già presente (protocollo ' || v_prot || ')';
  end if;

  insert into public.f24(documento_id, protocollo, data_versamento, saldo, totale_debito, totale_credito, abi, cab, codice_fiscale, fonte)
  values (p_documento, v_prot, v_data, v_saldo, 0, 0, v_abi, v_cab, v_cf, 'quietanza Agenzia delle Entrate')
  returning id into v_id;

  for r in select x from regexp_split_to_table(t, '\n') x
           where x ~ '^(ERARIO|INPS|INAIL|REGIONI|TRIB\.LOCALI|IMU|ALTRI ENTI|ENTI PREV) .* \d[\d.]*,\d{2} \d[\d.]*,\d{2}$' loop
    n := n + 1;
    m := regexp_match(r, '^(ERARIO|INPS|INAIL|REGIONI|TRIB\.LOCALI|IMU|ALTRI ENTI|ENTI PREV) (.*) (\d[\d.]*,\d{2}) (\d[\d.]*,\d{2})$');
    v_sez := m[1]; v_resto := m[2]; v_deb := public.importo_it(m[3]); v_cre := public.importo_it(m[4]);
    if v_deb is null or v_cre is null then raise exception 'importo non letto nella riga: %', r; end if;
    tok := regexp_split_to_array(v_resto, ' ');
    v_ente := null; v_cod := null; v_mese := null;
    if v_sez = 'ERARIO' then v_cod := tok[1];
    elsif v_sez = 'INAIL' then v_ente := tok[1];
    else v_ente := tok[1]; v_cod := tok[2]; end if;
    -- periodo: si guarda solo dopo i codici (un codice tributo come 2001 o 2003 sembra un anno)
    v_per := array_to_string(tok[(case v_sez when 'ERARIO' then 1 when 'INPS' then 3 when 'INAIL' then 99 else 2 end) + 1:], ' ');
    -- anno: il primo anno a 4 cifre del periodo; mese: il numero subito prima (ERARIO «01 2026», INPS «1 2026»)
    v_anno := (substring(v_per from '(?:^| )((?:19|20)\d{2})(?: |$)'))::int;
    if v_sez in ('ERARIO', 'INPS') then
      v_mese := (substring(v_per from '(?:^| )(\d{1,2}) (?:19|20)\d{2}(?: |$)'))::int;
      if v_mese not between 1 and 12 then v_mese := null; end if;
    end if;
    insert into public.f24_righe(f24_id, riga, sezione, ente, codice, riferimento, mese, anno, debito, credito, testo)
    values (v_id, n, v_sez, v_ente, v_cod, v_resto, v_mese, v_anno, v_deb, v_cre, r);
    v_tot_d := v_tot_d + v_deb; v_tot_c := v_tot_c + v_cre;
  end loop;

  if n = 0 then raise exception 'nessuna riga tributo letta'; end if;
  if v_tot_d - v_tot_c <> v_saldo then
    raise exception 'non quadra: debiti % - crediti % = %, saldo scritto %', v_tot_d, v_tot_c, v_tot_d - v_tot_c, v_saldo;
  end if;
  update public.f24 set totale_debito = v_tot_d, totale_credito = v_tot_c where id = v_id;
  update public.documenti set tipo = 'f24', esito_lettura = 'letto', motivo = null, categoria = 'F24' where id = p_documento;
  return 'letto: ' || v_prot || ', ' || n || ' righe';
exception when others then
  -- niente entra a metà: il documento resta conservato con il motivo
  update public.documenti set motivo = 'F24 non letto: ' || sqlerrm where id = p_documento;
  return 'non letto: ' || sqlerrm;
end $$;
revoke execute on function public.carica_f24_quietanza(uuid) from public, anon, authenticated;

-- Legge le quietanze F24 conservate non ancora lette.
create or replace function public.leggi_f24_quietanze() returns integer
language plpgsql security definer set search_path = '' as $$
declare d uuid; n int := 0; esito text;
begin
  for d in select doc.id from public.documenti doc join public.documenti_testo t on t.documento_id = doc.id
           where doc.esito_lettura = 'conservato' and doc.tipo = 'da_classificare'
             and (doc.motivo is null or doc.motivo not like 'F24 non letto:%')
             and t.testo ~ 'QUIETANZA DI VERSAMENTO' and t.testo ~ 'PROTOCOLLO TELEMATICO'
  loop
    esito := public.carica_f24_quietanza(d);
    if esito like 'letto:%' then n := n + 1; end if;
  end loop;
  return n;
end $$;
revoke execute on function public.leggi_f24_quietanze() from public, anon, authenticated;
select cron.schedule('leggi-f24', '*/5 * * * *', $$select public.leggi_f24_quietanze()$$);

-- Vista per anno e codice tributo: versato (debito) e compensato (credito).
create view public.f24_per_codice with (security_invoker = true) as
select extract(year from f.data_versamento)::int anno_versamento, r.sezione, r.codice, r.anno anno_riferimento,
       count(*) righe, sum(r.debito) versato, sum(r.credito) compensato
from public.f24 f join public.f24_righe r on r.f24_id = f.id
group by 1, 2, 3, 4;

-- Le quietanze F24 lette vanno in F24/<anno del versamento>.
create or replace view public.drive_da_spostare as
with f as (
  select 'xml' as coda, drive_id, nome, esito, tentativi_spostamento from public.drive_file
  where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
  union all
  select 'pdf', drive_id, nome, esito, tentativi_spostamento from public.drive_pdf
  where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
), d as (
  select f.*, doc.id as documento_id, doc.tipo, doc.esito_lettura, doc.categoria, doc.anno_riferimento,
         (select min(p2.id) from public.documenti_posizioni p2 where p2.documento_id = doc.id) = p.id as originale
  from f
  join public.documenti_posizioni p on p.drive_id = f.drive_id
  join public.documenti doc on doc.id = p.documento_id
), dest as (
  select coda, drive_id, nome, documento_id, tentativi_spostamento,
    case
      when esito in ('copia', 'gia_presente') or not originale then 'Copie da eliminare/Copie identiche'
      when esito_lettura = 'scartato' then 'Copie da eliminare/Stesso documento, file diverso'
      when esito_lettura = 'letto' and tipo = 'fattura_xml' then
        (select case when min(fa.verso) = 'emessa' then 'Fatture emesse/' else 'Fatture ricevute/' end || extract(year from min(fa.data))::int
         from public.fatture fa where fa.documento_id = d.documento_id)
      when esito_lettura = 'letto' and tipo = 'corrispettivo_xml' then
        (select 'Corrispettivi/' || extract(year from c.data)::int from public.corrispettivi c where c.documento_id = d.documento_id)
      when esito_lettura = 'letto' and tipo = 'estratto_conto' then
        (select 'Estratti conto/' || min(co.banca) || ' ' || right(min(co.iban), 4)
         from public.estratti e join public.conti co on co.id = e.conto_id where e.documento_id = d.documento_id)
      when esito_lettura = 'letto' and tipo = 'f24' then
        (select 'F24/' || extract(year from min(x.data_versamento))::int from public.f24 x where x.documento_id = d.documento_id)
      when esito_lettura = 'conservato' and tipo = 'estratto_conto' then 'Conservati da classificare/Estratti che non quadrano'
      when esito_lettura = 'conservato' and tipo = 'corrispettivo_xml' then 'Conservati da classificare/Corrispettivi non letti'
      when esito_lettura = 'conservato' and coda = 'xml' then 'Conservati da classificare/XML'
      when esito_lettura = 'conservato' and categoria = 'altro' then 'Conservati da classificare/PDF'
      when esito_lettura = 'conservato' and categoria is not null then
        'Documenti/' || categoria || coalesce('/' || anno_riferimento, '')
    end as destinazione
  from d
)
select coda, drive_id, nome, documento_id, destinazione, tentativi_spostamento from dest where destinazione is not null;
revoke all on public.drive_da_spostare from anon, authenticated;

select cron.schedule('leggi-f24', '*/5 * * * *', $$select public.leggi_f24_quietanze()$$);
