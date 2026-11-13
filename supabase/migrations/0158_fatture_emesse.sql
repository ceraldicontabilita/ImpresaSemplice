-- Fatture emesse (sezione 2): fatture elettroniche TD01 emesse da Ceraldi Group S.R.L. nel 2026,
-- lette dal file ExportFattureInviate (13 XML). Sola lettura dall'interfaccia.
create table if not exists public.fatture_emesse (
  id bigint generated always as identity primary key,
  numero text not null unique,
  data date not null,
  tipo_documento text not null,
  cessionario_piva text,
  cessionario_nome text,
  importo_totale numeric(12,2) not null,
  file_origine text,
  creato_il timestamptz not null default now()
);
alter table public.fatture_emesse enable row level security;
drop policy if exists lettura_ammessi on public.fatture_emesse;
create policy lettura_ammessi on public.fatture_emesse for select to authenticated using (true);
insert into public.fatture_emesse (numero, data, tipo_documento, cessionario_piva, cessionario_nome, importo_totale, file_origine) values
('FPR 1/26','2026-05-31','TD01','09212351218','Gusto Sano Napoletano',45.00,'IT01879020517A2026_dEuI7.xml'),
('FPR 2/26','2026-05-31','TD01','05155820631','LA BERSAGLIERA S.R.L.',42.00,'IT01879020517A2026_dEt0R.xml'),
('FPR 3/26','2026-05-31','TD01','09212351218','Gusto Sano Napoletano',45.00,'IT01879020517A2026_dEujW.xml'),
('FPR 4/26','2026-05-31','TD01','10236150966','SPARKLE AGENCY S.R.L.',19.50,'IT01879020517A2026_dEtTO.xml'),
('FPR 5/26','2026-06-19','TD01','13251230960','DAZERO S.R.L.',14.50,'IT01879020517A2026_ejPwi.xml'),
('FPR 6/26','2026-06-19','TD01','07223971214','ASPRO CUORE',36.00,'IT01879020517A2026_ejRMT.xml'),
('FPR 7/26','2026-07-20','TD01','09212351218','Gusto Sano Napoletano',45.00,'IT01879020517A2026_eVUxD.xml'),
('FPR 8/26','2026-07-20','TD01','05856331219','ASSOCIAZIONE QUARTIERI SPAGNOLI ONLUS',45.30,'IT01879020517A2026_eVUTj.xml'),
('FPR 9/26','2026-10-05','TD01','09212351218','Gusto Sano Napoletano',45.00,'IT01879020517A2026_gHkcI.xml'),
('FPR 10/26','2026-10-05','TD01','07154331214','SLY PRODUCTION S.R.L.',12.00,'IT01879020517A2026_gHmJe.xml'),
('FPR 11/26','2026-10-05','TD01','03920881210','BAMBU'' SOCIETA'' COOPERATIVA SOCIALE - ONLUS',24.80,'IT01879020517A2026_gHqzA.xml'),
('FPR 12/26','2026-10-05','TD01','09429901219','INSTAZIONE S.R.L.',56.20,'IT01879020517A2026_gHq4G.xml'),
('FPR 13/26','2026-10-05','TD01','01238591216','KIMBO S.P.A.',1830.00,'IT01879020517A2026_gHrQP.xml')
on conflict (numero) do nothing;
