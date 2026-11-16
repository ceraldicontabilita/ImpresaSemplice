-- 1) Acconti «da verificare» confermati dal titolare come stipendi (regola: il titolare decide).
update public.partitario_stipendi
set nota = 'stipendio (confermato dal titolare)'
where tipo = 'acconto' and not escluso
  and (nota like '%verificare%' or nota like '%alto%');

-- 2) Bonifici a «TAIANI LUIGI» (nome scritto con errore): sono di Taiano Luigi, confermato dal titolare.
--    Tre bonifici distinti, con riferimenti bancari diversi (MB0B81310147, MB0B07147199, MB0B39603652).
insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, movimento_id, nota)
select 'TAIANO LUIGI', m.data_contabile, 'acconto',
  'bonifico ' || to_char(m.data_contabile, 'DD/MM/YYYY'), -m.importo, m.id,
  'nome scritto TAIANI nella causale: stesso dipendente (confermato dal titolare)'
from public.movimenti_banca m
where m.id in (5556, 5707, 78)
on conflict (movimento_id) do nothing;

-- 3) Netti negativi: il dipendente deve restituire somme avute in piu'. Il vincolo importo >= 0 non
--    permette di scriverli in importo, quindi si usa la colonna importo_firmato (nullable, nessun vincolo).
alter table public.partitario_stipendi add column if not exists importo_firmato numeric(12,2);

insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, cedolino_id, importo_firmato, nota)
select c.nominativo,
  (make_date(c.anno, c.mese, 1) + interval '1 month' - interval '1 day')::date,
  'cedolino',
  c.tipo || ' ' || lpad(c.mese::text, 2, '0') || '/' || c.anno,
  0, c.id, c.netto,
  'netto negativo: il dipendente deve restituire'
from public.cedolini c
where c.netto < 0 and c.anno * 100 + c.mese >= 202301
on conflict (cedolino_id) do nothing;

-- Vista: il dovuto usa importo_firmato quando presente (netto negativo riduce il dovuto).
create or replace view public.partitario_stipendi_saldo as
select
  p.id,
  p.dipendente,
  p.data,
  p.tipo,
  p.riferimento,
  case when p.tipo = 'cedolino' then coalesce(p.importo_firmato, p.importo) else 0 end as dare,
  case when p.tipo = 'acconto' then p.importo else 0 end as avere,
  sum(case when p.tipo = 'acconto' then p.importo else -coalesce(p.importo_firmato, p.importo) end)
    over (partition by p.dipendente order by p.data, case when p.tipo = 'cedolino' then 0 else 1 end, p.id) as saldo_progressivo,
  p.nota
from public.partitario_stipendi p
where not p.escluso;
