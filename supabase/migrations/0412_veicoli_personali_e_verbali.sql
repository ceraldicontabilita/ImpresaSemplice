-- Verbali: è la targa a dire se il documento è dell'azienda o personale (titolare, 19/11/2026). Sul database: 0412_veicoli_personali_e_verbali.
-- Le targhe dei veicoli personali le ha indicate il titolare; tutte le altre targhe lette nei verbali sono dell'azienda.
create table if not exists public.veicoli_personali (
  targa text primary key,
  nota text,
  indicato_il timestamptz not null default now()
);
alter table public.veicoli_personali enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'veicoli_personali' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.veicoli_personali for select using ((select public.ammesso()));
  end if;
end $$;
insert into public.veicoli_personali (targa, nota) values
  ('DW730ZF', 'veicolo personale (titolare, 19/11/2026); non è tra i noleggi della società'),
  ('DW203YV', 'veicolo personale (titolare, 19/11/2026); non è tra i noleggi della società')
on conflict (targa) do nothing;

-- I verbali e i loro avvisi con una targa personale passano a «File personali - altri intestatari».
-- Le quietanze della banca (categoria dei bonifici) non cambiano categoria: restano lette tra i movimenti bancari.
with x as (
  select distinct d.id, d.categoria da, l.targa
  from public.verbali_letti l join public.documenti d on d.id = l.documento_id
  join public.veicoli_personali p on p.targa = l.targa
  where d.categoria in ('Verbali e sanzioni', 'PagoPA', 'PEC e comunicazioni', 'Riscossione e cartelle')
), reg as (
  insert into public.categorie_correzioni (documento_id, da, a, motivo)
  select id, da, 'File personali - altri intestatari', 'targa ' || targa || ' letta nel documento: veicolo personale (titolare, 19/11/2026)' from x
  returning documento_id
)
update public.documenti d set categoria = 'File personali - altri intestatari', guardato_il = now()
from reg where reg.documento_id = d.id;

-- censimento e spostamento
select public.censimento_giro(1500);
update public.censimento_contenuto c set approvato_il = now()
from public.censimento_confronto v
where v.documento_id = c.documento_id and c.approvato_il is null and v.stato = 'cartella diversa' and v.cartella_attuale is not null
  and c.cartella = '95 File personali'
  and c.documento_id in (select documento_id from public.categorie_correzioni where motivo like 'targa % letta nel documento: veicolo personale%');
