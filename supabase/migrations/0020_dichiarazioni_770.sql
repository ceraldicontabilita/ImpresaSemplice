-- Modello 770: quadri ST (ritenute erariali e addizionale regionale) e SV (addizionale comunale).
-- Ogni rigo dice: periodo, ritenute operate, importo versato, codice tributo, data di versamento.
-- L'Agenzia confronta questi righi con le quietanze F24: se manca il versamento manda l'avviso
-- (tributo non pagato), se il versamento è arrivato tardi senza ravvedimento chiede la sanzione.
-- Qui si fa lo stesso confronto con gli F24 letti.

create table public.dichiarazioni_770 (
  id uuid primary key default gen_random_uuid(),
  identificativo text not null unique,          -- «Identificativo dichiarazione» della stampa
  progressivo text,
  data_invio date not null,
  anno_modello int not null,                    -- 770/2025 = ritenute dell'anno 2024
  anno_imposta int generated always as (anno_modello - 1) stored,
  creato_il timestamptz not null default now()
);

create table public.d770_quadri (
  id uuid primary key default gen_random_uuid(),
  dichiarazione_id uuid not null references public.dichiarazioni_770(id) on delete cascade,
  quadro text not null check (quadro in ('ST', 'SV')),
  modulo int not null default 1,
  documento_id uuid not null references public.documenti(id),
  unique (dichiarazione_id, quadro, modulo)
);

create table public.d770_righi (
  quadro_id uuid not null references public.d770_quadri(id) on delete cascade,
  n int not null,
  sezione text,                                 -- I erario, II addizionale regionale, (SV) comunale
  mese int not null check (mese between 1 and 12),
  anno int not null,
  ritenute numeric(14,2),
  crediti numeric(14,2),
  versato numeric(14,2),
  interessi numeric(14,2),
  ravvedimento boolean not null default false,
  note text,
  tributo text,
  regione text,
  data_versamento date,
  sospeso numeric(14,2),
  testo text,
  primary key (quadro_id, n)
);
create index on public.d770_righi (tributo, data_versamento);

alter table public.dichiarazioni_770 enable row level security;
alter table public.d770_quadri enable row level security;
alter table public.d770_righi enable row level security;

alter table public.documenti drop constraint documenti_tipo_check;
alter table public.documenti add constraint documenti_tipo_check check (tipo = any (array['fattura_xml','corrispettivo_xml','estratto_conto','f24','quietanza_f24','cedolino','cedolino_pregresso','dichiarazione_770','cartella','avviso_bonario','verbale','altro','da_classificare']));

-- p = { documento_id, identificativo, progressivo, data_invio, anno_modello, quadro, modulo, righi: [...], da_controllare: [...] }
create or replace function public.carica_770(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_dic uuid; v_q uuid; v_esist uuid; r jsonb; i int := 0;
begin
  insert into public.dichiarazioni_770(identificativo, progressivo, data_invio, anno_modello)
  values (p->>'identificativo', p->>'progressivo', (p->>'data_invio')::date, (p->>'anno_modello')::int)
  on conflict (identificativo) do update set progressivo = excluded.progressivo
  returning id into v_dic;

  select id into v_esist from public.d770_quadri
  where dichiarazione_id = v_dic and quadro = p->>'quadro' and modulo = coalesce((p->>'modulo')::int, 1);
  if v_esist is not null then
    if (select documento_id from public.d770_quadri where id = v_esist) = (p->>'documento_id')::uuid then
      return jsonb_build_object('esito', 'gia_letto');
    end if;
    -- lo stesso quadro scaricato due volte (file diversi, stessi dati): si conserva come copia
    update public.documenti set tipo = 'dichiarazione_770', esito_lettura = 'scartato',
      motivo = format('stesso quadro %s modulo %s della dichiarazione %s già presente da un altro file', p->>'quadro', coalesce(p->>'modulo', '1'), p->>'identificativo')
    where id = (p->>'documento_id')::uuid;
    return jsonb_build_object('esito', 'copia');
  end if;

  insert into public.d770_quadri(dichiarazione_id, quadro, modulo, documento_id)
  values (v_dic, p->>'quadro', coalesce((p->>'modulo')::int, 1), (p->>'documento_id')::uuid) returning id into v_q;

  for r in select * from jsonb_array_elements(p->'righi') loop
    i := i + 1;
    insert into public.d770_righi(quadro_id, n, sezione, mese, anno, ritenute, crediti, versato, interessi, ravvedimento,
      note, tributo, regione, data_versamento, sospeso, testo)
    values (v_q, i, r->>'sezione', (r->>'mese')::int, (r->>'anno')::int, (r->>'ritenute')::numeric, (r->>'crediti')::numeric,
      (r->>'versato')::numeric, (r->>'interessi')::numeric, coalesce((r->>'ravvedimento')::boolean, false), r->>'note',
      r->>'tributo', r->>'regione', (r->>'data_versamento')::date, (r->>'sospeso')::numeric, r->>'testo');
  end loop;

  update public.documenti set tipo = 'dichiarazione_770', esito_lettura = 'letto', categoria = null,
    anno_riferimento = (p->>'anno_modello')::int - 1,
    motivo = case when jsonb_array_length(coalesce(p->'da_controllare', '[]')) > 0
                  then 'da controllare: ' || (select string_agg(x, '; ') from jsonb_array_elements_text(p->'da_controllare') x) end
  where id = (p->>'documento_id')::uuid;
  return jsonb_build_object('esito', 'letto', 'righi', i);
end $$;
revoke execute on function public.carica_770(jsonb) from public, anon, authenticated;

-- Scadenza delle ritenute: il 16 del mese dopo (agosto: il 20); se cade di sabato o domenica, il lunedì.
create or replace function public.scadenza_ritenuta(p_mese int, p_anno int) returns date
language sql immutable set search_path = '' as $$
  select case extract(isodow from d) when 6 then d + 2 when 7 then d + 1 else d end
  from (select make_date(p_anno + (p_mese = 12)::int, p_mese % 12 + 1, case when p_mese = 7 then 20 else 16 end) as d) x
$$;

-- Confronto rigo per rigo con gli F24 letti.
-- Per l'erario (1001, 1040, 1012…) l'F24 riporta lo stesso mese e anno del 770.
-- Per le addizionali (3802, 3847, 3848) l'F24 riporta l'anno d'imposta e la rata, non il mese:
-- si confrontano codice, data e importo.
create or replace view public.controllo_770 as
with r as (
  select d.anno_imposta, d.identificativo, d.data_invio, q.quadro, q.modulo, x.*,
         public.scadenza_ritenuta(x.mese, x.anno) as scadenza
  from public.d770_righi x join public.d770_quadri q on q.id = x.quadro_id join public.dichiarazioni_770 d on d.id = q.dichiarazione_id
), f as (
  select f.data_versamento, r.codice, r.mese, r.anno, sum(r.debito) as debito
  from public.f24_righe r join public.f24 f on f.id = r.f24_id
  group by 1, 2, 3, 4
), anni_f24 as (
  select min(data_versamento) as dal, max(data_versamento) as al from public.f24
)
select r.anno_imposta, r.identificativo, r.data_invio, r.quadro, r.modulo, r.n, r.sezione, r.mese, r.anno, r.tributo,
  r.ritenute, r.versato, r.interessi, r.ravvedimento, r.data_versamento, r.scadenza,
  coalesce(r.data_versamento > r.scadenza, false) as in_ritardo,
  m.debito as f24_importo, m.data_versamento as f24_data,
  case
    when r.versato is null or r.versato = 0 then 'non versato'
    when r.data_versamento < (select dal from anni_f24) or r.data_versamento > (select al from anni_f24) then 'F24 non ancora scaricato'
    when m.debito is null then 'F24 non trovato'
    when m.debito <> r.versato then 'importo diverso'
    when r.data_versamento > r.scadenza and not r.ravvedimento then 'in ritardo senza ravvedimento'
    when r.data_versamento > r.scadenza then 'in ritardo, ravveduto'
    else 'pagato'
  end as esito
from r
left join lateral (
  select f.debito, f.data_versamento from f
  where f.codice = r.tributo and f.data_versamento = r.data_versamento
    and (f.debito = r.versato or (f.mese = r.mese and f.anno = r.anno))
  order by (f.debito = r.versato) desc, (f.mese = r.mese and f.anno = r.anno) desc limit 1
) m on true;
revoke all on public.controllo_770 from anon, authenticated;

-- Cartella: Dichiarazioni/770/<anno d'imposta>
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
      when esito_lettura = 'letto' and tipo = 'dichiarazione_770' then 'Dichiarazioni/770/' || anno_riferimento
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
