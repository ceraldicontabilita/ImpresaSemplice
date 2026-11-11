-- Cedolini (Libro Unico del Lavoro): un cedolino per codice fiscale e mese.
-- Regola del titolare: si tengono da 12/2022 per Ceraldi Vincenzo e Ceraldi Valerio, da 01/2023 per tutti gli altri;
-- i cedolini precedenti vanno in «Copie da eliminare/Cedolini precedenti al 2023» (non entrano nel gestionale).
-- I PDF con più dipendenti (Libro Unico intero del mese) si divideranno per codice fiscale: per ora restano fermi.
-- cartelle create dal titolare
insert into public.cartelle_drive(percorso, drive_id) values
 ('Personale', '1sXYqA3oC5SrN3AdNbsOS_ErbPUSEYhuk'),
 ('Personale/Cedolini', '1vweaCwfxOgsn2bk2x0Mvd7g2ytn0UsMw'),
 ('Copie da eliminare/Cedolini precedenti al 2023', '11Bce8FHYMPVQCJKbtFWTWBpIOAsVBssU')
on conflict (percorso) do nothing;

create table public.cedolini (
  id uuid primary key default gen_random_uuid(),
  documento_id uuid not null references public.documenti(id),
  codice_fiscale text not null,
  nominativo text,
  anno integer not null,
  mese integer not null check (mese between 1 and 14),  -- 13 = tredicesima, 14 = quattordicesima
  netto numeric(14,2),                                   -- vuoto se non letto, mai zero inventato
  formato text,
  creato_il timestamptz not null default now(),
  unique (codice_fiscale, anno, mese)
);
alter table public.cedolini enable row level security;
create policy lettura_ammessi on public.cedolini for select to authenticated using ((select public.ammesso()));
revoke insert, update, delete, truncate on public.cedolini from anon, authenticated;

insert into public.impostazioni(chiave, valore) values
 ('cedolini_da_12_2022', 'CRLVCN74L15F839W,CRLVLR88H14F839O'),
 ('cedolini_inizio', '2023-01')
on conflict (chiave) do update set valore = excluded.valore;

create or replace function public.mese_numero(t text) returns integer language sql immutable set search_path = '' as $$
  select array_position(array['GENNAIO','FEBBRAIO','MARZO','APRILE','MAGGIO','GIUGNO','LUGLIO','AGOSTO','SETTEMBRE',
                              'OTTOBRE','NOVEMBRE','DICEMBRE','TREDICESIMA','QUATTORDICESIMA'], upper(t))
$$;

create or replace function public.carica_cedolino(p_documento uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  t text; v_cfs text[]; v_cf text; m text[]; v_anno int; v_mese int; v_nome text; v_netto numeric; v_formato text;
  v_eccezioni text[]; v_tenere boolean; v_esist record;
begin
  select testo into t from public.documenti_testo where documento_id = p_documento;
  -- è un cedolino solo se il Libro Unico è nell'intestazione (i contratti lo citano nel testo)
  if t is null or left(t, 400) !~* 'LIBRO UNICO DEL LAVORO|BOLLO ISTITUTO|Autorizzazione numerazione unitaria' then
    return 'non è un cedolino';
  end if;
  select array_agg(distinct x[1]) into v_cfs from regexp_matches(t, '([A-Z]{6}\d{2}[A-Z]\d{2}[A-Z]\d{3}[A-Z])', 'g') x;
  if v_cfs is null then return 'codice fiscale non letto'; end if;
  if array_length(v_cfs, 1) > 1 then return 'più dipendenti nello stesso PDF: da dividere'; end if;
  v_cf := v_cfs[1];
  m := regexp_match(t, '(?i)(GENNAIO|FEBBRAIO|MARZO|APRILE|MAGGIO|GIUGNO|LUGLIO|AGOSTO|SETTEMBRE|OTTOBRE|NOVEMBRE|DICEMBRE|TREDICESIMA|QUATTORDICESIMA) (\d{4})');
  if m is null then return 'mese non letto'; end if;
  v_mese := public.mese_numero(m[1]); v_anno := m[2]::int;
  v_formato := case when t ~ 'Zucchetti' then 'Zucchetti' when t ~* 'Autorizzazione numerazione unitaria' then 'formato A'
                    when t ~ 'DATA: \d\d/\d\d/\d{4} ORA' then 'formato B' else 'altro' end;
  v_nome := substring(t from '\d\d/\d\d/\d{4} ([A-Z'' ]+?) \d\d/\d\d/\d{4} ' || v_cf);
  v_netto := public.importo_it(substring(t from 'TOTALE NETTO\s*\n[-\d.,]+ [-\d.,]+ ([\d.]+,\d{2})[+]'));

  select string_to_array(valore, ',') into v_eccezioni from public.impostazioni where chiave = 'cedolini_da_12_2022';
  v_tenere := (v_anno, v_mese) >= (2023, 1) or (v_cf = any(v_eccezioni) and (v_anno, v_mese) >= (2022, 12));

  if not v_tenere then
    update public.documenti set tipo = 'cedolino_pregresso', esito_lettura = 'conservato', categoria = null,
      motivo = format('cedolino %s/%s di %s: precedente al periodo tenuto, va eliminato', lpad(v_mese::text, 2, '0'), v_anno, v_cf)
    where id = p_documento;
  else
    select * into v_esist from public.cedolini where codice_fiscale = v_cf and anno = v_anno and mese = v_mese;
    if found then
      if v_esist.documento_id = p_documento then return 'già letto'; end if;
      update public.documenti set tipo = 'cedolino', esito_lettura = 'scartato',
        motivo = format('stesso cedolino %s/%s di %s già presente da un altro file', lpad(v_mese::text, 2, '0'), v_anno, v_cf)
      where id = p_documento;
    else
      insert into public.cedolini(documento_id, codice_fiscale, nominativo, anno, mese, netto, formato)
      values (p_documento, v_cf, v_nome, v_anno, v_mese, v_netto, v_formato);
      update public.documenti set tipo = 'cedolino', esito_lettura = 'letto', motivo = null, categoria = null where id = p_documento;
    end if;
  end if;
  -- i file finiti per errore in un'altra cartella di Documenti si rispostano
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p where p.documento_id = p_documento and p.drive_id = f.drive_id and f.spostato_in like 'Documenti/%';
  return format('cedolino %s/%s %s', lpad(v_mese::text, 2, '0'), v_anno, case when v_tenere then 'tenuto' else 'da eliminare' end);
end $$;
revoke execute on function public.carica_cedolino(uuid) from public, anon, authenticated;

create or replace function public.leggi_cedolini() returns integer
language plpgsql security definer set search_path = '' as $$
declare d uuid; n int := 0; esito text;
begin
  for d in select doc.id from public.documenti doc join public.documenti_testo t on t.documento_id = doc.id
           where doc.tipo = 'da_classificare' and doc.esito_lettura = 'conservato'
             and left(t.testo, 400) ~* 'LIBRO UNICO DEL LAVORO|BOLLO ISTITUTO|Autorizzazione numerazione unitaria'
             and (doc.motivo is null or doc.motivo not like 'cedolino:%')
  loop
    esito := public.carica_cedolino(d);
    if esito like 'cedolino %' then n := n + 1;
    elsif esito <> 'già letto' then
      -- non letto (per esempio più dipendenti nello stesso PDF): si annota e non si riprova a ogni giro
      update public.documenti set motivo = 'cedolino: ' || esito where id = d;
    end if;
  end loop;
  return n;
end $$;
revoke execute on function public.leggi_cedolini() from public, anon, authenticated;
select cron.schedule('leggi-cedolini', '*/5 * * * *', $$select public.leggi_cedolini()$$);

-- Cartelle: Personale/Cedolini/<anno>; i cedolini precedenti in Copie da eliminare.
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
      when esito_lettura = 'letto' and tipo = 'cedolino' then
        (select 'Personale/Cedolini/' || min(c.anno) from public.cedolini c where c.documento_id = d.documento_id)
      when tipo = 'cedolino_pregresso' then 'Copie da eliminare/Cedolini precedenti al 2023'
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


-- nuovo tipo di documento: cedolino precedente al periodo tenuto
alter table public.documenti drop constraint documenti_tipo_check;
alter table public.documenti add constraint documenti_tipo_check check (tipo = any (array['fattura_xml','corrispettivo_xml','estratto_conto','f24','quietanza_f24','cedolino','cedolino_pregresso','cartella','avviso_bonario','verbale','altro','da_classificare']));
select cron.schedule('leggi-cedolini', '*/5 * * * *', $$select public.leggi_cedolini()$$);
