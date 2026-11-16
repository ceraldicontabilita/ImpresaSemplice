-- Partitario stipendi (partita Italia) per CERALDI VALERIO e CERALDI VINCENZO, da dicembre 2022.
-- Dare: cedolini (netto ufficiale della busta, data = fine mese di competenza).
-- Avere: acconti = bonifici in favore del dipendente (data = data contabile del movimento).
-- Saldo progressivo: positivo = ancora da pagare, negativo = acconti in più.
-- Bonifici a SPESE (ADD.SPE, commissioni bancarie) esclusi. Bonifici prima del 1/12/2022 esclusi.

create table if not exists public.partitario_stipendi (
  id bigserial primary key,
  dipendente text not null,
  data date not null,
  tipo text not null check (tipo in ('cedolino', 'acconto')),
  riferimento text,
  importo numeric(12,2) not null check (importo >= 0),
  cedolino_id uuid references public.cedolini(id),
  movimento_id bigint references public.movimenti_banca(id),
  nota text,
  creato_il timestamptz not null default now(),
  constraint partitario_stipendi_cedolino_unico unique (cedolino_id),
  constraint partitario_stipendi_movimento_unico unique (movimento_id)
);

alter table public.partitario_stipendi enable row level security;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'partitario_stipendi' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.partitario_stipendi
      for select using ((select ammesso()));
  end if;
end $$;

-- Cedolini: netto ufficiale = "NETTO DEL MESE" letto dal testo della busta;
-- se la riga non si legge, netto = TOTALE COMPETENZE - TOTALE TRATTENUTE.
insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, cedolino_id, nota)
select
  case when x.nominativo ilike '%VALERIO%' then 'CERALDI VALERIO' else 'CERALDI VINCENZO' end,
  (make_date(x.anno, x.mese, 1) + interval '1 month' - interval '1 day')::date,
  'cedolino',
  x.tipo || ' ' || lpad(x.mese::text, 2, '0') || '/' || x.anno,
  coalesce(x.nb, x.comp - x.tr),
  x.id,
  case when x.nb is null then 'netto calcolato: competenze meno trattenute' end
from (
  select c.id, c.nominativo, c.anno, c.mese, c.tipo,
    replace(replace((regexp_match(t.testo, 'NETTO.{0,4}DEL.{0,4}MESE\s*([0-9.]+,[0-9]{2})'))[1], '.', ''), ',', '.')::numeric as nb,
    replace(replace((regexp_match(t.testo, 'TOTALE.{0,4}COMPETENZE\s*([0-9.]+,[0-9]{2})'))[1], '.', ''), ',', '.')::numeric as comp,
    replace(replace((regexp_match(t.testo, 'TOTALE.{0,4}TRATTENUTE\s*([0-9.]+,[0-9]{2})'))[1], '.', ''), ',', '.')::numeric as tr
  from public.cedolini c
  left join public.documenti_testo t on t.documento_id = c.documento_id
  where (c.nominativo ilike '%ceraldi%vincenzo%' or c.nominativo ilike '%vincenzo%ceraldi%'
      or c.nominativo ilike '%ceraldi%valerio%' or c.nominativo ilike '%valerio%ceraldi%')
    and c.anno * 100 + c.mese >= 202212
) x
where coalesce(x.nb, x.comp - x.tr) is not null
on conflict (cedolino_id) do nothing;

-- Acconti: bonifici e disposizioni in favore dei due dipendenti (esclusi i costi di commissione).
insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, movimento_id, nota)
select
  case when m.descrizione ilike '%VALERIO%' then 'CERALDI VALERIO' else 'CERALDI VINCENZO' end,
  m.data_contabile,
  'acconto',
  'bonifico ' || to_char(m.data_contabile, 'DD/MM/YYYY'),
  -m.importo,
  m.id,
  case
    when m.descrizione ilike '%STIPENDIO%' then 'causale stipendio'
    when m.descrizione ilike '%NOTPROVIDE%' then 'causale non fornita: verificare'
    when -m.importo > 3000 then 'importo alto senza causale: verificare se e stipendio'
    else 'bonifico senza causale: probabile acconto'
  end
from public.movimenti_banca m
where m.importo < 0
  and m.data_contabile >= date '2022-12-01'
  and m.descrizione ilike '%CERALDI%'
  and (m.descrizione ilike '%VALERIO%' or m.descrizione ilike '%VINCENZO%')
  and not (m.descrizione ilike '%VALERIO%' and m.descrizione ilike '%VINCENZO%')
  and m.descrizione not ilike '%ADD.SPE%'
  and m.descrizione not ilike '%DISTRIBUZI%'
on conflict (movimento_id) do nothing;

-- Vista con saldo progressivo: a ogni riga il residuo da pagare fino a quella data.
create or replace view public.partitario_stipendi_saldo as
select
  p.id,
  p.dipendente,
  p.data,
  p.tipo,
  p.riferimento,
  case when p.tipo = 'cedolino' then p.importo else 0 end as dare,
  case when p.tipo = 'acconto' then p.importo else 0 end as avere,
  sum(case when p.tipo = 'cedolino' then p.importo else -p.importo end)
    over (partition by p.dipendente order by p.data, case when p.tipo = 'cedolino' then 0 else 1 end, p.id) as saldo_progressivo,
  p.nota
from public.partitario_stipendi p;
