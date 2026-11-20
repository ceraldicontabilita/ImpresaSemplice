-- 0487: ogni cedolino agganciato ai suoi bonifici (20/11/2026, richiesta del titolare: «agganciare tutti i cedolini ai bonifici per avere un quadro chiaro»).
-- Tabella cedolini_abbinamenti (mai cancellata: ogni giro marca «valido = false» i vecchi abbinamenti e ne scrive di nuovi), funzione abbina_cedolini_pagamenti(),
-- viste cedolini_pagamento_stato (un cedolino con i suoi bonifici), pagamenti_cedolino_stato (un bonifico con i suoi cedolini) e partitario_stipendi_saldo_tutto
-- (tutto lo storico con la colonna nel_perimetro = regola del 06/11/2026, da dicembre 2022). Tre passi: 1) «esatto»: bonifico uguale al netto del cedolino, da 20 giorni
-- prima a 75 giorni dopo la fine del mese; 2) «somma»: due bonifici che sommati fanno il netto; 3) «finestra»: i bonifici restanti coprono i cedolini restanti, in ordine di data,
-- da 20 giorni prima a 120 giorni dopo. Non cancella niente, non cambia i dati del partitario. Nessun drop, nessuna cancellazione.
create table if not exists public.cedolini_abbinamenti (
  id bigserial primary key,
  giro bigint not null,
  cedolino_id bigint not null references public.partitario_stipendi(id),
  pagamento_id bigint not null references public.partitario_stipendi(id),
  importo numeric(12,2) not null check (importo > 0),
  metodo text not null check (metodo in ('esatto', 'somma', 'finestra')),
  valido boolean not null default true,
  creato_il timestamptz not null default now()
);
create index if not exists cedolini_abbinamenti_ced_idx on public.cedolini_abbinamenti (cedolino_id) where valido;
create index if not exists cedolini_abbinamenti_pag_idx on public.cedolini_abbinamenti (pagamento_id) where valido;
create index if not exists cedolini_abbinamenti_giro_idx on public.cedolini_abbinamenti (giro);
alter table public.cedolini_abbinamenti enable row level security;
do $mig$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'cedolini_abbinamenti' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.cedolini_abbinamenti for select using ((select public.ammesso()));
  end if;
end $mig$;

create or replace function public.abbina_cedolini_pagamenti()
returns jsonb
language plpgsql
security definer
set search_path = public
as $f$
declare
  g bigint;
  c record;
  a record;
  pid bigint;
  p1 bigint;
  p2 bigint;
  rem_c numeric;
  rem_p numeric;
  take numeric;
  n_esatto int := 0;
  n_somma int := 0;
  n_fin int := 0;
begin
  if not (coalesce(auth.role(), '') = 'service_role' or (select public.ammesso())) then
    raise exception 'non ammesso';
  end if;
  g := (extract(epoch from clock_timestamp()) * 1000)::bigint;
  update public.cedolini_abbinamenti set valido = false where valido;

  -- 1) esatto
  for c in select p.id, p.dipendente, p.data, coalesce(p.importo_firmato, p.importo) as imp
             from public.partitario_stipendi p
            where p.tipo = 'cedolino' and not p.escluso and coalesce(p.importo_firmato, p.importo) > 0
            order by p.dipendente, p.data, p.id
  loop
    pid := null;
    select a2.id into pid from public.partitario_stipendi a2
     where a2.dipendente = c.dipendente and a2.tipo = 'acconto' and not a2.escluso and a2.importo = c.imp
       and a2.data between c.data - 20 and c.data + 75
       and not exists (select 1 from public.cedolini_abbinamenti x where x.giro = g and x.pagamento_id = a2.id)
     order by abs(a2.data - (c.data + 6)), a2.id limit 1;
    if pid is not null then
      insert into public.cedolini_abbinamenti (giro, cedolino_id, pagamento_id, importo, metodo) values (g, c.id, pid, c.imp, 'esatto');
      n_esatto := n_esatto + 1;
    end if;
  end loop;

  -- 2) somma di due bonifici
  for c in select p.id, p.dipendente, p.data, coalesce(p.importo_firmato, p.importo) as imp
             from public.partitario_stipendi p
            where p.tipo = 'cedolino' and not p.escluso and coalesce(p.importo_firmato, p.importo) > 0
              and not exists (select 1 from public.cedolini_abbinamenti x where x.giro = g and x.cedolino_id = p.id)
            order by p.dipendente, p.data, p.id
  loop
    p1 := null; p2 := null;
    select b1.id, b2.id into p1, p2
      from public.partitario_stipendi b1
      join public.partitario_stipendi b2 on b2.dipendente = b1.dipendente and b2.id > b1.id
     where b1.dipendente = c.dipendente and b1.tipo = 'acconto' and b2.tipo = 'acconto' and not b1.escluso and not b2.escluso
       and b1.importo + b2.importo = c.imp
       and b1.data between c.data - 20 and c.data + 75 and b2.data between c.data - 20 and c.data + 75
       and not exists (select 1 from public.cedolini_abbinamenti x where x.giro = g and x.pagamento_id in (b1.id, b2.id))
     order by abs(b1.data - (c.data + 6)) + abs(b2.data - (c.data + 6)), b1.id limit 1;
    if p1 is not null then
      insert into public.cedolini_abbinamenti (giro, cedolino_id, pagamento_id, importo, metodo)
        select g, c.id, z.id, z.importo, 'somma' from public.partitario_stipendi z where z.id in (p1, p2);
      n_somma := n_somma + 1;
    end if;
  end loop;

  -- 3) finestra: i bonifici restanti coprono i cedolini restanti, in ordine di data
  for c in select p.id, p.dipendente, p.data, coalesce(p.importo_firmato, p.importo) as imp
             from public.partitario_stipendi p
            where p.tipo = 'cedolino' and not p.escluso and coalesce(p.importo_firmato, p.importo) > 0
            order by p.dipendente, p.data, p.id
  loop
    rem_c := c.imp - coalesce((select sum(x.importo) from public.cedolini_abbinamenti x where x.giro = g and x.cedolino_id = c.id), 0);
    continue when rem_c <= 0;
    for a in select a2.id, a2.importo
               from public.partitario_stipendi a2
              where a2.dipendente = c.dipendente and a2.tipo = 'acconto' and not a2.escluso
                and a2.data between c.data - 20 and c.data + 120
              order by a2.data, a2.id
    loop
      exit when rem_c <= 0;
      rem_p := a.importo - coalesce((select sum(x.importo) from public.cedolini_abbinamenti x where x.giro = g and x.pagamento_id = a.id), 0);
      continue when rem_p <= 0;
      take := least(rem_c, rem_p);
      insert into public.cedolini_abbinamenti (giro, cedolino_id, pagamento_id, importo, metodo) values (g, c.id, a.id, take, 'finestra');
      rem_c := rem_c - take;
      n_fin := n_fin + 1;
    end loop;
  end loop;

  return jsonb_build_object('giro', g, 'esatti', n_esatto, 'somme', n_somma, 'finestra', n_fin);
end
$f$;

create or replace view public.cedolini_pagamento_stato with (security_invoker = true) as
select c.id as cedolino_id, c.dipendente, c.data, c.riferimento,
       coalesce(c.importo_firmato, c.importo) as netto,
       coalesce(a.pagato, 0) as pagato,
       greatest(coalesce(c.importo_firmato, c.importo) - coalesce(a.pagato, 0), 0) as residuo,
       case when coalesce(c.importo_firmato, c.importo) <= 0 then 'netto zero o negativo'
            when coalesce(a.pagato, 0) >= coalesce(c.importo_firmato, c.importo) then 'pagato'
            when coalesce(a.pagato, 0) > 0 then 'pagato in parte'
            when c.data < date '2018-01-01' then 'prima del registro dei bonifici'
            else 'senza pagamento' end as stato,
       coalesce(a.n_pagamenti, 0) as n_pagamenti, a.prima_data, a.ultima_data, a.metodi,
       not c.storico as nel_perimetro, c.storici_drive_id, c.cedolino_id as cedolino_pdf_id
from public.partitario_stipendi c
left join lateral (
  select sum(x.importo) as pagato, count(*) as n_pagamenti, min(p.data) as prima_data, max(p.data) as ultima_data, string_agg(distinct x.metodo, ', ') as metodi
    from public.cedolini_abbinamenti x join public.partitario_stipendi p on p.id = x.pagamento_id
   where x.cedolino_id = c.id and x.valido) a on true
where c.tipo = 'cedolino' and not c.escluso;

create or replace view public.pagamenti_cedolino_stato with (security_invoker = true) as
select p.id as pagamento_id, p.dipendente, p.data, p.riferimento, p.importo,
       coalesce(a.abbinato, 0) as abbinato,
       greatest(p.importo - coalesce(a.abbinato, 0), 0) as non_abbinato,
       case when coalesce(a.abbinato, 0) >= p.importo then 'abbinato'
            when coalesce(a.abbinato, 0) > 0 then 'abbinato in parte'
            else 'senza cedolino' end as stato,
       coalesce(a.n_cedolini, 0) as n_cedolini, a.cedolini, a.metodi,
       not p.storico as nel_perimetro, p.movimento_id
from public.partitario_stipendi p
left join lateral (
  select sum(x.importo) as abbinato, count(*) as n_cedolini, string_agg(distinct c.riferimento, ' ; ') as cedolini, string_agg(distinct x.metodo, ', ') as metodi
    from public.cedolini_abbinamenti x join public.partitario_stipendi c on c.id = x.cedolino_id
   where x.pagamento_id = p.id and x.valido) a on true
where p.tipo = 'acconto' and not p.escluso;

create or replace view public.partitario_stipendi_saldo_tutto with (security_invoker = true) as
select id, dipendente, data, tipo, riferimento,
       case when tipo = 'cedolino' then coalesce(importo_firmato, importo) else 0::numeric end as dare,
       case when tipo = 'acconto' then importo else 0::numeric end as avere,
       sum(case when tipo = 'acconto' then importo else -coalesce(importo_firmato, importo) end)
         over (partition by dipendente order by data, case when tipo = 'cedolino' then 0 else 1 end, id) as saldo_progressivo,
       nota, not storico as nel_perimetro
from public.partitario_stipendi p
where not escluso;
