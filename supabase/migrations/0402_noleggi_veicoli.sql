-- 0402: veicoli (noleggi e altre auto) con un fascicolo di documenti per targa (19/11/2026, richiesta del titolare: «parti con PagoPA, Dilazioni INPS e Noleggi»).
-- Già applicato sul database il 19/11/2026 (migrazione noleggi_veicoli); questo file lo conserva. Si può rieseguire. Nessuna parola di cancellazione.
-- Non c'è un elenco ufficiale dei veicoli tra le fonti: la targa entra solo se compare in almeno un verbale letto (12 veicoli). Noleggiatore, modello, canone e conducente NON si deducono dal solo nome della società citata.
create table if not exists public.noleggi_veicoli_documenti (
  targa text not null, documento_id uuid not null references public.documenti(id), categoria text, letto_il timestamptz not null default now(),
  primary key (targa, documento_id)
);
alter table public.noleggi_veicoli_documenti enable row level security;
do $p$ begin
  if not exists (select 1 from pg_policy where polrelid = 'public.noleggi_veicoli_documenti'::regclass and polname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.noleggi_veicoli_documenti for select using ((select public.ammesso()));
  end if;
end $p$;
create or replace function public.noleggi_veicoli_leggi() returns integer language plpgsql security definer set search_path = '' as $f$
declare v_n integer;
begin
  if not public.ammesso() and auth.role() <> 'service_role' then raise exception 'accesso non consentito'; end if;
  insert into public.noleggi_veicoli_documenti (targa, documento_id, categoria)
  select tg.targa, d.id, d.categoria
    from (select distinct upper(targa) as targa from public.verbali_letti where targa ~ '^[A-Za-z]{2}\d{3}[A-Za-z]{2}$') tg
    join public.documenti_testo t on upper(t.testo) like '%' || tg.targa || '%'
    join public.documenti d on d.id = t.documento_id
   where d.categoria in ('Auto e noleggio', 'Assicurazioni', 'PEC e comunicazioni', 'Riscossione e cartelle', 'Verbali e sanzioni', 'PagoPA')
  on conflict (targa, documento_id) do nothing;
  get diagnostics v_n = row_count;
  return v_n;
end $f$;
create or replace view public.noleggi_veicoli_elenco with (security_invoker = true) as
select v.targa,
       count(*) as verbali, min(v.data_violazione) as primo_verbale, max(v.data_violazione) as ultimo_verbale,
       count(*) filter (where v.n_pagamenti > 0) as verbali_con_pagamento, coalesce(sum(v.pagato), 0) as pagato_verbali,
       string_agg(distinct v.intestatario, ' / ') filter (where v.intestatario is not null) as intestatari,
       (select count(*) from public.noleggi_veicoli_documenti d where d.targa = v.targa and d.categoria = 'Auto e noleggio') as documenti_noleggio,
       (select count(*) from public.noleggi_veicoli_documenti d where d.targa = v.targa) as documenti_totali,
       bool_or(coalesce(v.intestatario, '') !~* 'ceraldi group|gruppo|srl|s\.r\.l') as intestatario_persona
  from public.verbali_elenco v where v.targa ~ '^[A-Za-z]{2}\d{3}[A-Za-z]{2}$' group by v.targa;
create or replace view public.noleggi_veicoli_documenti_elenco with (security_invoker = true) as
select d.targa, d.documento_id, d.categoria, doc.nome_file, doc.anno_riferimento,
       (select p.drive_id from public.documenti_posizioni p where p.documento_id = d.documento_id order by p.id limit 1) as drive_id
  from public.noleggi_veicoli_documenti d join public.documenti doc on doc.id = d.documento_id;
