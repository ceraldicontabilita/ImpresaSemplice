-- 0239: registro delle deleghe F24 «da pagare» passate dal titolare, associate alle quietanze, con ravvedimento e confronti (770, avvisi, cartelle).
-- Una delega = il modello F24 preparato (importi dovuti). Una o più quietanze (tabella f24_unici) la pagano, anche a pezzi e in ritardo.
create table if not exists public.f24_deleghe (
  id uuid primary key default gen_random_uuid(),
  periodo text not null,
  anno integer not null,
  mese integer not null,
  scadenza date not null,
  data_indicata_in_delega text,
  totale_debito numeric(12,2) not null,
  totale_credito numeric(12,2) not null,
  saldo_delega numeric(12,2) not null,
  stato text not null default 'da pagare' check (stato in ('da pagare','pagato in tempo','pagato in ritardo','non trovato')),
  fonte text,
  nota text,
  creato_il timestamptz not null default now()
);
create table if not exists public.f24_deleghe_righe (
  id bigserial primary key,
  delega_id uuid not null references public.f24_deleghe(id),
  riga integer not null,
  sezione text not null,
  codice text not null,
  riferimento text,
  mese integer,
  anno integer,
  debito numeric(12,2) not null default 0,
  credito numeric(12,2) not null default 0
);
create table if not exists public.f24_deleghe_pagamenti (
  id bigserial primary key,
  delega_id uuid not null references public.f24_deleghe(id),
  parte text not null,
  f24_unico_id uuid,
  protocollo text,
  data_pagamento date not null,
  movimento_id bigint,
  importo_dovuto numeric(12,2),
  importo_versato numeric(12,2),
  giorni_ritardo integer,
  ravveduto boolean not null default false,
  nota text
);
create table if not exists public.f24_deleghe_ravvedimenti (
  id bigserial primary key,
  pagamento_id bigint not null references public.f24_deleghe_pagamenti(id),
  tipo text not null check (tipo in ('sanzione','interessi','tributo aggiunto')),
  codice_tributo text,
  importo numeric(12,2) not null,
  riferito_a text,
  nota text
);
create table if not exists public.f24_deleghe_confronti (
  id bigserial primary key,
  delega_id uuid not null references public.f24_deleghe(id),
  fonte text not null,
  esito text not null,
  nota text
);
alter table public.f24_deleghe enable row level security;
alter table public.f24_deleghe_righe enable row level security;
alter table public.f24_deleghe_pagamenti enable row level security;
alter table public.f24_deleghe_ravvedimenti enable row level security;
alter table public.f24_deleghe_confronti enable row level security;
create policy lettura_ammessi on public.f24_deleghe for select using ((select public.ammesso()));
create policy lettura_ammessi on public.f24_deleghe_righe for select using ((select public.ammesso()));
create policy lettura_ammessi on public.f24_deleghe_pagamenti for select using ((select public.ammesso()));
create policy lettura_ammessi on public.f24_deleghe_ravvedimenti for select using ((select public.ammesso()));
create policy lettura_ammessi on public.f24_deleghe_confronti for select using ((select public.ammesso()));

-- Delega F24 di agosto 2022 (scadenza 16/09/2022), modello «da inviare Entratel» passato dal titolare.
with d as (
  insert into public.f24_deleghe (periodo, anno, mese, scadenza, data_indicata_in_delega, totale_debito, totale_credito, saldo_delega, stato, fonte, nota)
  values ('ritenute e contributi agosto 2022', 2022, 8, date '2022-09-16', '09/2022', 5551.76, 1139.04, 4412.72, 'pagato in ritardo',
          'PDF «F24 Ceraldi ago 22» passato dal titolare il 16/11/2026',
          'Pagata a pezzi tra il 04/11 e il 15/11/2022 (49-60 giorni dopo la scadenza).')
  returning id)
, r as (
  insert into public.f24_deleghe_righe (delega_id, riga, sezione, codice, riferimento, mese, anno, debito, credito)
  select d.id, v.riga, v.sez, v.cod, v.rif, v.mese, v.anno, v.deb, v.cred from d, (values
    (1,'ERARIO','1631','1631 2021',null::int,2021,0.00,1037.12),
    (2,'ERARIO','1001','1001 08 2022',8,2022,905.00,0.00),
    (3,'ERARIO','1701','1701 08 2022',8,2022,0.00,101.92),
    (4,'INPS','DM10','5100 DM10 5124776507 08 2022',8,2022,4167.00,0.00),
    (5,'REGIONI','3802','05 3802 08 2021',8,2021,162.86,0.00),
    (6,'TRIB.LOCALI','3848','B990 3848 08 2021',8,2021,9.55,0.00),
    (7,'TRIB.LOCALI','3848','F839 3848 08 2021',8,2021,53.51,0.00),
    (8,'INAIL','','33400 13882560 91 902022 P',null::int,2022,253.84,0.00)) as v(riga,sez,cod,rif,mese,anno,deb,cred)
  returning 1)
, p as (
  insert into public.f24_deleghe_pagamenti (delega_id, parte, f24_unico_id, protocollo, data_pagamento, movimento_id, importo_dovuto, importo_versato, giorni_ritardo, ravveduto, nota)
  select d.id, v.parte, v.f24::uuid, v.prot, v.data::date, v.mov, v.dov, v.vers, v.gg, v.rav, v.nota from d, (values
    ('Erario (1001 meno crediti 1631 e 1701), Regione 3802 e tributi locali 3848', '9d2dd769-9a5d-4e25-817a-3883ff91b8e5', '22110434363718687/000001', '2022-11-04', 7117, 12.66::numeric, 12.66::numeric, 49, true,
      'Quietanza AdE del 04/11/2022, addebito in banca (movimento 7117) di 12,66 €: i crediti 1631 (1.037,12) e 1701 (101,92) sono compensati. Ravvedimento: sanzioni 8906 + interessi legali inclusi negli importi dei tributi.'),
    ('INPS DM10 agosto 2022', 'de05228b-30df-4ab3-88d3-738222d6cba8', '22111535295435488/000001', '2022-11-15', 7894, 4167.00::numeric, 4180.00::numeric, 60, true,
      'Pagata il 15/11/2022 nello stesso F24 del DM10 di settembre 2022 (4.000,00) e dei codici 6009/8904/1991. Versati 4.180,00 invece di 4.167,00 (+13,00): nel modello non c''è un codice di sanzione separato, da verificare con l''INPS.'),
    ('INAIL autoliquidazione 902022 P', 'f3bf9f45-b53f-4aa9-9de2-c380b48b8fe7', '22111535375134141/000001', '2022-11-15', 7893, 253.84::numeric, 257.00::numeric, 60, true,
      'Pagata il 15/11/2022 nell''F24 con le ritenute di ottobre 2022. Versati 257,00 invece di 253,84 (+3,16): interessi, nessun codice separato nel modello.')
  ) as v(parte,f24,prot,data,mov,dov,vers,gg,rav,nota)
  returning id, parte)
insert into public.f24_deleghe_ravvedimenti (pagamento_id, tipo, codice_tributo, importo, riferito_a, nota)
select p.id, v.tipo, v.cod, v.imp, v.rif, v.nota from p join (values
  ('Erario (1001 meno crediti 1631 e 1701), Regione 3802 e tributi locali 3848','sanzione','8906',15.11,'1001 08/2022','1,67% di 905,00 (ravvedimento dal 31° al 90° giorno)'),
  ('Erario (1001 meno crediti 1631 e 1701), Regione 3802 e tributi locali 3848','sanzione','8906',3.61,'3802 e 3848 F839','1,67% di 216,37'),
  ('Erario (1001 meno crediti 1631 e 1701), Regione 3802 e tributi locali 3848','sanzione','8906',0.16,'3848 B990','1,67% di 9,55'),
  ('Erario (1001 meno crediti 1631 e 1701), Regione 3802 e tributi locali 3848','interessi','1001',1.52,'1001 08/2022','importo aggiunto: versato 906,52 invece di 905,00'),
  ('Erario (1001 meno crediti 1631 e 1701), Regione 3802 e tributi locali 3848','interessi','3802',0.27,'3802 08/2021','versato 163,13 invece di 162,86'),
  ('Erario (1001 meno crediti 1631 e 1701), Regione 3802 e tributi locali 3848','interessi','3848',0.09,'3848 F839 08/2021','versato 53,60 invece di 53,51'),
  ('Erario (1001 meno crediti 1631 e 1701), Regione 3802 e tributi locali 3848','interessi','3848',0.02,'3848 B990 08/2021','versato 9,57 invece di 9,55'),
  ('INPS DM10 agosto 2022','tributo aggiunto','DM10',13.00,'DM10 08/2022','versato 4.180,00 invece di 4.167,00'),
  ('INAIL autoliquidazione 902022 P','tributo aggiunto','INAIL',3.16,'902022 P','versato 257,00 invece di 253,84')
) as v(parte,tipo,cod,imp,rif,nota) on v.parte = p.parte;

insert into public.f24_deleghe_confronti (delega_id, fonte, esito, nota)
select d.id, v.fonte, v.esito, v.nota from public.f24_deleghe d, (values
  ('770/2023 (anno d''imposta 2022)', 'confermato', 'Ritenute 1001 agosto 2022 versate il 04/11/2022 per 906,52 (quadro ST, invio 12/05/2026, tabella ritenute_770_quietanze); 3802 e 3848 di agosto 2021 idem. Il 770 conferma codice e periodo, non gli importi.'),
  ('avvisi bonari e cartelle esattoriali', 'nessuno trovato', 'Nella tabella avvisi non c''è nessun avviso o cartella per ritenute agosto 2022 (cercati 1001, 08/2022, agosto 2022).'),
  ('buste paga agosto 2022', 'da controllare', 'Il PDF «BUSTE PAGA CERALDI AGO 22» (30 pagine) è stato passato per il confronto con 1001, 3802, 3848 e il DM10: lettura in corso.')
) as v(fonte,esito,nota) where d.anno = 2022 and d.mese = 8;
