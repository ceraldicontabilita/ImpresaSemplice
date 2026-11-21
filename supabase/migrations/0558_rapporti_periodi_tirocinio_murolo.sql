-- 0558: periodi di lavoro di una persona, anche più di uno nello stesso mese (richiesta del titolare, 21/11/2026: «sì per tirocinio»).
-- Perché una tabella nuova: rapporti_lavoro ha un vincolo unico sul nominativo (una riga per persona) ed è letta per nome dalla vista anagrafica_collaboratori:
-- una seconda riga per la stessa persona sarebbe stata rifiutata, e aggirando il vincolo avrebbe duplicato la persona nell'anagrafica. rapporti_lavoro e la vista restano com'erano.
-- Murolo Mario: tirocinio dal 20/11/2024 al 19/11/2025 e assunzione dal 26/11/2025. Fonti lette dal contenuto:
--  - email 19/11/2024 (studio Ferrantini, inoltro di DA.DIF. Consulting): dati UNILAV «DATA INIZIO 20/11/2024 DATA FINE 19/05/2025», cameriere di bar, 800,00 € mensili,
--    tirocinio di inserimento/reinserimento al lavoro (C.01.00), promotore DA.DIF. CONSULTING SRL, PAT INAIL 091431211/24; convenzione n. 416 del 18/11/2024;
--  - proroga: fattura C381 del 15/05/2025 «compenso proroga tirocinio dal 20/05/2025 al 19/11/2025» (email PROROGA MUROLO del 23/05/2025);
--  - assunzione: rapporti_lavoro (26/11/2025) e cedolini da novembre 2025 con data di assunzione 26-11-2025.
create table if not exists public.rapporti_periodi (
  id bigint generated always as identity primary key,
  nominativo text not null,
  tipo text not null check (tipo in ('tirocinio', 'assunzione', 'collaborazione', 'altro')),
  dal date not null,
  al date,
  retribuzione_mensile numeric(10,2),
  ente_promotore text,
  fonte text,
  nota text,
  creato_il timestamptz not null default now(),
  unique (nominativo, tipo, dal)
);
alter table public.rapporti_periodi enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'rapporti_periodi' and policyname = 'lettura_ammessi') then
    create policy lettura_ammessi on public.rapporti_periodi for select using ((select public.ammesso()));
  end if;
end $$;

insert into public.rapporti_periodi (nominativo, tipo, dal, al, retribuzione_mensile, ente_promotore, fonte, nota) values
 ('MUROLO MARIO', 'tirocinio', date '2024-11-20', date '2025-11-19', 800.00, 'DA.DIF. Consulting S.r.l.',
  'email 19/11/2024 (UNILAV: dal 20/11/2024 al 19/05/2025); proroga fino al 19/11/2025: fattura C381 del 15/05/2025 e email del 23/05/2025; convenzione n. 416 del 18/11/2024',
  'Tirocinio extracurriculare, cameriere di bar. Novembre 2025: due periodi nello stesso mese (tirocinio fino al 19/11, assunzione dal 26/11); nei cedolini c''è un solo cedolino di novembre 2025 (netto 121,00 €).'),
 ('MUROLO MARIO', 'assunzione', date '2025-11-26', null, null, null,
  'rapporti_lavoro (assunzione 26/11/2025); cedolini dal 2025-11 con data di assunzione 26-11-2025', 'Assunzione dopo il tirocinio.')
on conflict (nominativo, tipo, dal) do nothing;
