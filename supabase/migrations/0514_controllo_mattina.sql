-- 0514: controllo di ogni mattina (richiesta del titolare 20/11/2026): «Ancora da pagare» e «Addebiti diretti non ancora scaduti».
-- Vista controllo_mattina (sempre aggiornata, solo lettura): fatture fornitori ricevute del 2026 non chiuse (da collegare alla banca, miste da decidere, senza metodo, pagate in parte).
--  • tipo «addebito_diretto_atteso»: fornitore che di solito paga con addebito diretto (almeno 2 fatture già collegate a un addebito SDD in banca, esclusi PayPal e carte Nexi) e fattura di 45 giorni o meno: si aspetta l'addebito, nessuna azione;
--  • tipo «addebito_diretto_in_ritardo»: stessa cosa ma la fattura ha più di 45 giorni e l'addebito non è arrivato: da controllare;
--  • tipo «ancora_da_pagare»: tutto il resto (da pagare, da decidere, pagate in parte).
-- Tabella controllo_mattina_giorni: una riga per giorno, scritta ogni mattina alle 05:30 (UTC, cioè le 06:30 d'inverno e le 07:30 d'estate in Italia) dal lavoro «controllo-mattina».
-- La pagina «Cosa devo fare oggi» legge la vista. Nessun drop, nessuna cancellazione.
create or replace view public.controllo_mattina with (security_invoker = true) as
with sdd as (
  select f.soggetto_id, count(*) as n, max(m.data_contabile) as ultimo_addebito
  from public.banca_collegamenti b
  join public.movimenti_banca m on m.id = b.movimento_id
  join public.fatture f on f.id = b.fattura_id
  where b.annullato_il is null
    and (m.descrizione ~* '^sdd ' or m.descrizione ~* 'addebito diretto')
    and m.descrizione !~* 'paypal' and m.descrizione !~* 'nexi'
  group by f.soggetto_id
  having count(*) >= 2
)
select c.id as fattura_id, c.numero, c.data, c.soggetto_id, c.denominazione, c.dovuto, c.collegato, c.dichiarato, c.stato,
  greatest(c.dovuto - c.collegato - c.dichiarato - c.compensato, 0)::numeric(14,2) as residuo,
  (current_date - c.data) as giorni,
  case
    when s.soggetto_id is not null and c.stato = 'banca_da_collegare' and (current_date - c.data) <= 45 then 'addebito_diretto_atteso'
    when s.soggetto_id is not null and c.stato = 'banca_da_collegare' then 'addebito_diretto_in_ritardo'
    else 'ancora_da_pagare'
  end as tipo,
  s.ultimo_addebito
from public.fatture_pagamento_controllo c
left join sdd s on s.soggetto_id = c.soggetto_id
where c.stato in ('banca_da_collegare', 'misto_da_decidere', 'senza_metodo', 'pagata_in_parte');

create table if not exists public.controllo_mattina_giorni (
  data date primary key,
  creato_il timestamptz not null default now(),
  n_da_pagare integer not null,
  tot_da_pagare numeric(14,2) not null,
  n_addebiti_attesi integer not null,
  tot_addebiti_attesi numeric(14,2) not null,
  n_addebiti_ritardo integer not null,
  tot_addebiti_ritardo numeric(14,2) not null,
  dettaglio jsonb not null default '[]'::jsonb
);
alter table public.controllo_mattina_giorni enable row level security;
do $mig$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'controllo_mattina_giorni' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.controllo_mattina_giorni for select using ((select public.ammesso()));
  end if;
end $mig$;

create or replace function public.controllo_mattina_esegui()
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_oggi date := (now() at time zone 'Europe/Rome')::date; r record;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato';
  elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  insert into public.controllo_mattina_giorni (data, n_da_pagare, tot_da_pagare, n_addebiti_attesi, tot_addebiti_attesi, n_addebiti_ritardo, tot_addebiti_ritardo, dettaglio)
  select v_oggi,
    count(*) filter (where tipo = 'ancora_da_pagare'), coalesce(sum(residuo) filter (where tipo = 'ancora_da_pagare'), 0),
    count(*) filter (where tipo = 'addebito_diretto_atteso'), coalesce(sum(residuo) filter (where tipo = 'addebito_diretto_atteso'), 0),
    count(*) filter (where tipo = 'addebito_diretto_in_ritardo'), coalesce(sum(residuo) filter (where tipo = 'addebito_diretto_in_ritardo'), 0),
    coalesce(jsonb_agg(jsonb_build_object('tipo', tipo, 'fornitore', denominazione, 'numero', numero, 'data', data, 'residuo', residuo, 'giorni', giorni) order by tipo, data), '[]'::jsonb)
  from public.controllo_mattina
  on conflict (data) do update set creato_il = now(), n_da_pagare = excluded.n_da_pagare, tot_da_pagare = excluded.tot_da_pagare,
    n_addebiti_attesi = excluded.n_addebiti_attesi, tot_addebiti_attesi = excluded.tot_addebiti_attesi,
    n_addebiti_ritardo = excluded.n_addebiti_ritardo, tot_addebiti_ritardo = excluded.tot_addebiti_ritardo, dettaglio = excluded.dettaglio;
  select * into r from public.controllo_mattina_giorni where data = v_oggi;
  return jsonb_build_object('data', r.data, 'da_pagare', r.n_da_pagare, 'tot_da_pagare', r.tot_da_pagare, 'addebiti_attesi', r.n_addebiti_attesi,
    'tot_addebiti_attesi', r.tot_addebiti_attesi, 'addebiti_in_ritardo', r.n_addebiti_ritardo, 'tot_addebiti_in_ritardo', r.tot_addebiti_ritardo);
end $$;
revoke all on function public.controllo_mattina_esegui() from public, anon;
grant execute on function public.controllo_mattina_esegui() to authenticated;

select cron.schedule('controllo-mattina', '30 5 * * *', $cron$select public.controllo_mattina_esegui()$cron$);
