-- Mesi senza cedolino dichiarati dal titolare (10/12/2026).
-- Una dichiarazione del titolare non è una prova: si conserva come dichiarazione, con autore, data e motivo.
-- Serve ai controlli per non chiedere un cedolino che non esiste perché in quel mese la persona non è stata pagata.
insert into public.albero_tabelle (tabella, ramo, ruolo, nota)
values ('cedolini_non_dovuti', 'Personale', 'dati', 'mesi senza cedolino dichiarati dal titolare')
on conflict (tabella) do nothing;
insert into public.albero_relazioni (da_tabella, da_colonna, a_tabella, a_colonna, protezione)
values ('cedolini_non_dovuti', 'dipendente_id', 'dipendenti', 'id', 'chiave esterna')
on conflict (da_tabella, da_colonna) do nothing;

create table if not exists public.cedolini_non_dovuti (
  id bigint generated always as identity primary key,
  dipendente_id uuid not null references public.dipendenti(id),
  anno integer not null,
  mese integer not null check (mese between 1 and 12),
  motivo text not null,
  fonte text not null default 'dichiarazione del titolare',
  dichiarato_il timestamptz not null default now(),
  revocato_il timestamptz,
  unique (dipendente_id, anno, mese)
);
alter table public.cedolini_non_dovuti enable row level security;
create policy cedolini_non_dovuti_lettura on public.cedolini_non_dovuti for select to authenticated using (public.ammesso());
revoke all on public.cedolini_non_dovuti from anon;

-- Ceraldi Vincenzo e Ceraldi Valerio: gennaio-aprile 2026 non pagati (titolare, chat del 10/12/2026).
insert into public.cedolini_non_dovuti (dipendente_id, anno, mese, motivo)
select d.id, 2026, m, 'in forza ma non retribuito in questo mese (dichiarazione del titolare del 10/12/2026)'
  from public.dipendenti d cross join generate_series(1, 4) m
 where d.codice_fiscale in ('CRLVCN74L15F839W', 'CRLVLR88H14F839O')
on conflict (dipendente_id, anno, mese) do nothing;

-- «Da caricare» non chiede le buste paga dei mesi dichiarati senza cedolino.
create or replace function privato.da_caricare_interna() returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare
  v jsonb := '[]'::jsonb;
  gt integer; rec boolean;
  ult date; prec date := (date_trunc('month', current_date) - interval '1 month')::date;
  fine_prec date := (date_trunc('month', current_date) - interval '1 day')::date;
  n integer; elenco text;
begin
  -- 1. Estratto conto bancario (conto principale: quello con i movimenti più recenti)
  select max(data_contabile) into ult from public.movimenti_banca
   where conto_id = (select conto_id from public.movimenti_banca group by 1 order by max(data_contabile) desc limit 1);
  if ult is null then
    v := v || jsonb_build_object('chiave','estratto_banca','gravita','rosso',
      'titolo','Carica l''estratto conto bancario',
      'dettaglio','Non c''è nessun movimento bancario in archivio: serve l''estratto fino al ' || to_char(fine_prec,'DD/MM/YYYY') || ' (Saldo e movimenti C/C, PDF, o lista movimenti dell''home banking).',
      'pagina','s3/estratti-tutti');
  elsif ult < fine_prec - 2 then
    v := v || jsonb_build_object('chiave','estratto_banca','gravita','rosso',
      'titolo','Carica l''estratto conto bancario',
      'dettaglio','L''ultimo movimento in archivio è del ' || to_char(ult,'DD/MM/YYYY') || ': serve l''estratto fino al ' || to_char(fine_prec,'DD/MM/YYYY') || ' (Saldo e movimenti C/C, PDF, o lista movimenti dell''home banking).',
      'pagina','s3/estratti-tutti');
  end if;

  -- 2. Corrispettivi XML: giorni senza chiusura negli ultimi 60 giorni, in una sola voce con i periodi
  select count(*), string_agg(case when dal = al then to_char(dal,'DD/MM') else 'dal ' || to_char(dal,'DD/MM') || ' al ' || to_char(al,'DD/MM') end, ', ' order by dal),
         coalesce(sum(giorni),0), bool_or(al >= current_date - 7)
    into n, elenco, gt, rec from (
    with g as (select d::date d from generate_series(current_date - 60, current_date - 1, '1 day') d),
         m as (select g.d from g where not exists (select 1 from public.corrispettivi c where c.data = g.d) and g.d >= date '2026-01-01'),
         x as (select d, d - (row_number() over (order by d))::int grp from m)
    select min(d) dal, max(d) al, count(*) giorni from x group by grp) q;
  if n > 0 then
    v := v || jsonb_build_object('chiave','corrispettivi','gravita', case when rec then 'rosso' else 'giallo' end,
      'titolo','Scarica i corrispettivi XML: ' || gt || ' giorni senza chiusura',
      'dettaglio', elenco || '. Scaricali dal portale Fatture e Corrispettivi (Agenzia delle Entrate) e caricali qui. Se il locale era chiuso, ignora.',
      'pagina','s2/corrispettivi');
  end if;

  -- 3. Buste paga del mese scorso mancanti per chi ha avuto buste di recente
  select count(*), string_agg(initcap(nominativo), ', ' order by nominativo) into n, elenco from (
    select nominativo from public.cedolini
     where coalesce(tipo,'') not in ('13','14','tredicesima','quattordicesima') and anno*12+mese >= extract(year from prec)*12+extract(month from prec) - 2
     group by nominativo
    having max(anno*12+mese) < extract(year from prec)*12+extract(month from prec)) q
   where not exists (select 1 from public.cedolini_non_dovuti nd join public.dipendenti dd on dd.id = nd.dipendente_id
                      where upper(dd.nominativo) = upper(q.nominativo) and nd.revocato_il is null
                        and nd.anno = extract(year from prec) and nd.mese = extract(month from prec));
  if n > 0 then
    v := v || jsonb_build_object('chiave','cedolini_mancanti','gravita','giallo',
      'titolo','Mancano le buste paga di ' || to_char(prec,'MM/YYYY') || ' (' || n || ')',
      'dettaglio', elenco || '. La posta è letta ogni pochi minuti: se arrivano dallo studio si caricano da sole, altrimenti caricale in Paghe.',
      'pagina','s12/cedolini');
  end if;

  -- 4. Fatture estere del 2026 senza pagamento collegato
  select count(*) into n from public.fatture_estere
   where data >= date '2026-01-01' and storica is null and movimento_id is null and paypal_id is null and estratto_carta_id is null
     and movimento_sumup_codice is null and estratto_sumup_id is null and resoconto_commissioni_id is null;
  if n > 0 then
    v := v || jsonb_build_object('chiave','estere_senza_pagamento','gravita','giallo',
      'titolo', n || ' fatture estere senza pagamento collegato',
      'dettaglio','Carica l''estratto della carta o di PayPal/SumUp del mese della fattura: il gestionale le collega da solo.',
      'pagina','s3/estratti-tutti');
  end if;

  -- 5. Lettura della posta ferma da più di un giorno
  select max(d.start_time)::date into ult from cron.job j join cron.job_run_details d on d.jobid = j.jobid
   where j.jobname = 'posta-leggi' and d.status = 'succeeded';
  if ult is null or ult < current_date - 1 then
    v := v || jsonb_build_object('chiave','posta_ferma','gravita','rosso','titolo','La lettura della posta è ferma',
      'dettaglio','Nessuna lettura riuscita dal ' || coalesce(to_char(ult,'DD/MM/YYYY'),'—') || ': fatture estere e buste paga non arrivano.','pagina','s1/importa');
  end if;
  return v;
end $$;
revoke all on function privato.da_caricare_interna() from public, anon, authenticated;
