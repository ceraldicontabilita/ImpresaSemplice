-- Chi puo' leggere dalle pagine: solo gli indirizzi email in questo elenco, dopo l'accesso.
create table public.utenti_ammessi (
  email text primary key check (email = lower(email)),
  aggiunto_il timestamptz not null default now()
);
alter table public.utenti_ammessi enable row level security;
-- Gli indirizzi ammessi si inseriscono a mano nel database, non stanno nel deposito.

create function public.ammesso() returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.utenti_ammessi u
    where u.email = lower(coalesce((select auth.jwt()) ->> 'email', ''))
  )
$$;
revoke execute on function public.ammesso() from public, anon;
grant execute on function public.ammesso() to authenticated;

-- Sola lettura per gli ammessi. Nessuna scrittura dalle pagine.
create policy lettura_ammessi on public.documenti for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.documenti_posizioni for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.soggetti for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.fatture for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.fatture_righe for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.fatture_iva for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.fatture_scadenze for select to authenticated using ((select public.ammesso()));
create policy lettura_ammessi on public.drive_file for select to authenticated using ((select public.ammesso()));

revoke insert, update, delete, truncate on all tables in schema public from anon, authenticated;
revoke select on public.impostazioni, public.utenti_ammessi from anon, authenticated;

-- Elenco fatture per le pagine. importo: totale scritto nel documento; se manca,
-- imponibile + imposta del riepilogo IVA (totale_scritto = false). Note di credito col segno meno.
create view public.fatture_elenco with (security_invoker = true) as
select f.id, f.verso, f.tipo_documento, f.nota_credito, f.numero, f.data, f.divisa,
       s.denominazione, s.partita_iva, s.codice_fiscale,
       (f.totale is not null) as totale_scritto,
       (case when f.nota_credito then -1 else 1 end) * coalesce(f.totale, f.imponibile + f.imposta) as importo,
       (case when f.nota_credito then -1 else 1 end) * f.imponibile as imponibile,
       (case when f.nota_credito then -1 else 1 end) * f.imposta as imposta,
       f.ritenuta, f.causale, d.nome_file,
       (select p.drive_id from public.documenti_posizioni p where p.documento_id = f.documento_id order by p.id limit 1) as drive_id
from public.fatture f
join public.soggetti s on s.id = f.soggetto_id
join public.documenti d on d.id = f.documento_id;

create view public.fatture_mesi with (security_invoker = true) as
select verso, to_char(data, 'YYYY-MM') as mese, count(*) as fatture,
       sum(importo) as totale, sum(imponibile) as imponibile, sum(imposta) as imposta,
       count(*) filter (where importo is null) as senza_importo
from public.fatture_elenco
group by verso, to_char(data, 'YYYY-MM');

create view public.caricamento_stato with (security_invoker = true) as
select coalesce(esito, 'in coda') as esito, coalesce(motivo, '') as motivo, count(*) as file
from public.drive_file group by 1, 2;

grant select on public.fatture_elenco, public.fatture_mesi, public.caricamento_stato to authenticated;
revoke all on public.fatture_elenco, public.fatture_mesi, public.caricamento_stato from anon;
