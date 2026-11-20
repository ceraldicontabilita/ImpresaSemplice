-- 0463: risposta del titolare (20/11/2026): i solleciti intestati ad Antonietta e l'auto FC540LS sono PERSONALI.
-- 1) FC540LS tra i veicoli personali (avviso PagoPA B24120182248 da 55,00 € intestato a Valerio).
-- 2) Tabella verbali_personali: numeri di verbale personali senza targa letta (solleciti intestati ad Antonietta). Le viste «Altri verbali»
--    e «Verbali senza pagamento» li trattano come personali.
-- 3) I 13 solleciti intestati ad Antonietta (categoria «Verbali e sanzioni», senza targa) passano a «File personali - altri intestatari»
--    (come nella 0412); il censimento li porta in «95 File personali».
-- Nessun drop, nessuna cancellazione.

insert into public.veicoli_personali (targa, nota)
values ('FC540LS', 'veicolo personale (titolare, 20/11/2026); avviso PagoPA B24120182248 intestato a Valerio Ceraldi; non è tra i noleggi della società')
on conflict (targa) do nothing;

create table if not exists public.verbali_personali (
  numero_verbale text primary key,
  motivo text not null,
  deciso_il timestamptz not null default now()
);
alter table public.verbali_personali enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where tablename = 'verbali_personali' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.verbali_personali for select to authenticated using ((select public.ammesso()));
  end if;
end $$;
insert into public.verbali_personali (numero_verbale, motivo)
select distinct l.numero_verbale, 'documento intestato ad Antonietta Ceraldi, targa non letta: personale (titolare, 20/11/2026)'
from public.verbali_letti l
where l.intestatario ilike '%ANTONIETTA%' and l.targa is null and l.numero_verbale is not null
on conflict (numero_verbale) do nothing;

with x as (
  select distinct d.id, d.categoria da
  from public.verbali_letti l join public.documenti d on d.id = l.documento_id
  where l.intestatario ilike '%ANTONIETTA%' and l.targa is null and d.categoria = 'Verbali e sanzioni'
), reg as (
  insert into public.categorie_correzioni (documento_id, da, a, motivo)
  select id, da, 'File personali - altri intestatari', 'sollecito intestato ad Antonietta Ceraldi, targa non letta: personale (titolare, 20/11/2026)' from x
  returning documento_id
)
update public.documenti d set categoria = 'File personali - altri intestatari', guardato_il = now()
from reg where reg.documento_id = d.id;

select public.censimento_giro(1500);
update public.censimento_contenuto c set approvato_il = now()
from public.censimento_confronto v
where v.documento_id = c.documento_id and c.approvato_il is null and v.stato = 'cartella diversa' and v.cartella_attuale is not null
  and c.cartella like '95 File personali%' and c.coerente is not false
  and c.documento_id in (select documento_id from public.categorie_correzioni where motivo like 'sollecito intestato ad Antonietta Ceraldi, targa non letta: personale%');
