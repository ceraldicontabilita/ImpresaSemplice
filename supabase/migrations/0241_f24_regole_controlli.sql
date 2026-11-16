-- 0241: regole e funzioni per controllare in automatico gli F24 (ravvedimento, interessi, abbinamento delega-quietanza).
-- Regola confermata dal titolare il 16/11/2026: per INPS (DM10) e INAIL la sanzione e gli interessi sono INCLUSI nell'importo versato (nessun codice separato nel modello).
create table if not exists public.f24_regole_ravvedimento (
  id serial primary key,
  giorni_da integer not null,
  giorni_a integer,
  perc_sanzione numeric(6,3),
  perc_per_giorno numeric(6,3),
  descrizione text not null,
  valida_fino date
);
create table if not exists public.f24_tassi_interessi (
  anno integer primary key,
  tasso_perc numeric(6,3) not null,
  nota text
);
create table if not exists public.f24_regole_codici (
  id serial primary key,
  ambito text not null,
  codice_tributo text,
  regola text not null,
  codice_sanzione text,
  codice_interessi text,
  verificato boolean not null default false,
  nota text
);
alter table public.f24_regole_ravvedimento enable row level security;
alter table public.f24_tassi_interessi enable row level security;
alter table public.f24_regole_codici enable row level security;
create policy lettura_ammessi on public.f24_regole_ravvedimento for select using ((select public.ammesso()));
create policy lettura_ammessi on public.f24_tassi_interessi for select using ((select public.ammesso()));
create policy lettura_ammessi on public.f24_regole_codici for select using ((select public.ammesso()));

insert into public.f24_regole_ravvedimento (giorni_da, giorni_a, perc_sanzione, perc_per_giorno, descrizione, valida_fino) values
 (1, 14, null, 0.100, 'ravvedimento sprint: 0,1% per ogni giorno di ritardo', date '2024-08-31'),
 (15, 30, 1.500, null, 'ravvedimento breve: 1,5% (un decimo del 15%)', date '2024-08-31'),
 (31, 90, 1.670, null, 'ravvedimento breve: 1,67% (un nono del 15%)', date '2024-08-31'),
 (91, null, 3.750, null, 'oltre 90 giorni ma entro il termine della dichiarazione: 3,75% (un ottavo del 30%); oltre, 4,29% e 5%: da controllare a mano', date '2024-08-31');
insert into public.f24_tassi_interessi (anno, tasso_perc, nota) values
 (2017, 0.100, 'tasso legale'), (2018, 0.300, 'tasso legale'), (2019, 0.800, 'tasso legale'), (2020, 0.050, 'tasso legale'),
 (2021, 0.010, 'tasso legale'), (2022, 1.250, 'tasso legale'), (2023, 5.000, 'tasso legale'), (2024, 2.500, 'tasso legale'), (2025, 2.000, 'tasso legale');
insert into public.f24_regole_codici (ambito, codice_tributo, regola, codice_sanzione, codice_interessi, verificato, nota) values
 ('ERARIO', '1001', 'Ritenute lavoro dipendente: sanzione 8906 più interessi legali, gli interessi sono sommati all''importo del tributo (agosto 2022: 905,00 diventa 906,52).', '8906', null, true, 'verificato sull''F24 di agosto 2022 pagato il 04/11/2022'),
 ('REGIONI', '3802', 'Addizionale regionale: interessi sommati al tributo; sanzione calcolata sulla somma di 3802 e 3848 (nell''F24 di agosto 2022 registrata con codice 8906).', '8906', null, false, 'da confermare il codice sanzione 8907 usato in altri F24'),
 ('TRIB.LOCALI', '3848', 'Addizionale comunale: interessi sommati al tributo; sanzione 1,67% separata per ogni comune (Napoli F839, Casoria B990).', '8906', null, false, 'da confermare il codice sanzione per i tributi locali'),
 ('INPS', 'DM10', 'La sanzione e gli interessi sono INCLUSI nell''importo versato: nessun codice separato. La differenza tra versato e dovuto non è un errore (confermato dal titolare).', null, null, true, 'confermato dal titolare il 16/11/2026'),
 ('INAIL', null, 'La sanzione e gli interessi sono INCLUSI nell''importo versato: nessun codice separato. La differenza tra versato e dovuto non è un errore (confermato dal titolare).', null, null, true, 'confermato dal titolare il 16/11/2026'),
 ('CREDITI', '1631', 'Credito da assistenza fiscale 730 (rimborsi IRPEF anticipati ai dipendenti): va in colonna crediti e si compensa con le ritenute 1001; deve tornare con le voci «IRPEF a credito (Mod. 730)» delle buste.', null, null, true, 'agosto 2022: 1.037,12 = rimborso 730 di D''Alma'),
 ('CREDITI', '1701', 'Trattamento integrativo (DL 3/2020) anticipato ai dipendenti: va in colonna crediti; deve tornare con la voce «TRATTAMENTO INT.» delle buste.', null, null, true, 'agosto 2022: 101,92 = Iriwara');

-- Sanzione e interessi attesi per un tributo pagato in ritardo (ravvedimento operoso, regime fino al 31/08/2024).
create or replace function public.f24_ravvedimento_atteso(p_importo numeric, p_scadenza date, p_pagamento date)
returns table(giorni integer, perc_sanzione numeric, sanzione numeric, interessi numeric, totale numeric, fascia text)
language sql stable as $$
  with g as (select greatest(p_pagamento - p_scadenza, 0) as gg),
  f as (
    select g.gg,
      coalesce((select case when r.perc_per_giorno is not null then r.perc_per_giorno * g.gg else r.perc_sanzione end
                from public.f24_regole_ravvedimento r
                where g.gg >= r.giorni_da and (r.giorni_a is null or g.gg <= r.giorni_a) order by r.giorni_da limit 1), 0) as perc,
      (select r.descrizione from public.f24_regole_ravvedimento r
        where g.gg >= r.giorni_da and (r.giorni_a is null or g.gg <= r.giorni_a) order by r.giorni_da limit 1) as fascia
    from g),
  i as (
    select coalesce(sum(p_importo * t.tasso_perc / 100.0 *
      (least(p_pagamento, make_date(t.anno, 12, 31)) - greatest(p_scadenza, make_date(t.anno, 1, 1) - 1))::numeric
      / (case when (make_date(t.anno, 12, 31) - make_date(t.anno, 1, 1)) = 365 then 366 else 365 end)), 0) as v
    from public.f24_tassi_interessi t
    where t.anno between extract(year from p_scadenza)::int and extract(year from p_pagamento)::int
      and least(p_pagamento, make_date(t.anno, 12, 31)) > greatest(p_scadenza, make_date(t.anno, 1, 1) - 1))
  select f.gg::int, f.perc,
    round(p_importo * f.perc / 100.0, 2),
    round(i.v, 2),
    round(p_importo * f.perc / 100.0, 2) + round(i.v, 2),
    f.fascia
  from f, i;
$$;

-- Controllo automatico di una delega registrata: per ogni riga trova la quietanza, i giorni di ritardo e confronta con quanto atteso.
create or replace function public.f24_controlla_delega(p_delega uuid)
returns table(sezione text, codice text, riferimento text, dovuto numeric, versato numeric, data_pagamento date, protocollo text,
              giorni_ritardo integer, differenza numeric, sanzione_attesa numeric, interessi_attesi numeric, esito text)
language sql stable as $$
  with d as (select * from public.f24_deleghe where id = p_delega),
  r as (select dr.* from public.f24_deleghe_righe dr where dr.delega_id = p_delega),
  m as (
    select r.riga, r.sezione, r.codice, r.riferimento, r.debito, r.credito,
      q.data_versamento, q.protocollo, qr.debito as q_deb, qr.credito as q_cred,
      row_number() over (partition by r.riga order by q.data_versamento, q.protocollo) as rn
    from r
    left join public.f24_righe_uniche qr on
      case when r.sezione = 'INAIL' then qr.sezione = 'INAIL'
             and qr.riferimento like '%' || (regexp_match(r.riferimento, '\d{8}'))[1] || '%'
             and qr.riferimento like '%' || (regexp_match(r.riferimento, '\d{6}'))[1] || '%'
           else qr.codice = r.codice and qr.anno is not distinct from r.anno
             and (qr.mese is not distinct from r.mese or qr.riferimento ~ ('(^| |/)0?' || r.mese::text || ' ' || r.anno::text || '$'))
             and (r.codice <> '3848' or split_part(r.riferimento, ' ', 1) = split_part(qr.riferimento, ' ', 1))
             and (r.credito > 0) = (qr.credito > 0)
      end
    left join public.f24_unici q on q.id = qr.f24_id and q.data_versamento >= (select d2.scadenza - 5 from d d2))
  select m.sezione, m.codice, m.riferimento,
    greatest(m.debito, m.credito), greatest(coalesce(m.q_deb, 0), coalesce(m.q_cred, 0)), m.data_versamento, m.protocollo,
    case when m.data_versamento is null then null else (m.data_versamento - (select scadenza from d))::int end,
    case when m.data_versamento is null then null else greatest(coalesce(m.q_deb, 0), coalesce(m.q_cred, 0)) - greatest(m.debito, m.credito) end,
    case when m.debito > 0 and m.data_versamento is not null and m.data_versamento > (select scadenza from d) and m.sezione in ('ERARIO','REGIONI','TRIB.LOCALI')
         then (select a.sanzione from public.f24_ravvedimento_atteso(m.debito, (select scadenza from d), m.data_versamento) a) end,
    case when m.debito > 0 and m.data_versamento is not null and m.data_versamento > (select scadenza from d) and m.sezione in ('ERARIO','REGIONI','TRIB.LOCALI')
         then (select a.interessi from public.f24_ravvedimento_atteso(m.debito, (select scadenza from d), m.data_versamento) a) end,
    case
      when m.data_versamento is null then 'quietanza non trovata'
      when m.credito > 0 then 'credito compensato'
      when m.data_versamento <= (select scadenza from d) and abs(coalesce(m.q_deb, 0) - m.debito) < 0.015 then 'pagato in tempo'
      when m.sezione in ('INPS','INAIL') and coalesce(m.q_deb, 0) >= m.debito - 0.015 then 'ritardo: sanzione e interessi inclusi nell''importo (regola del titolare)'
      when m.sezione in ('ERARIO','REGIONI','TRIB.LOCALI') then 'ritardo: interessi sommati al tributo, sanzione in riga separata'
      else 'da controllare'
    end
  from m where m.rn = 1 order by m.riga;
$$;

-- Le due differenze INPS e INAIL dell'agosto 2022 sono sanzione e interessi inclusi (confermato dal titolare).
update public.f24_deleghe_ravvedimenti set tipo = 'sanzione', nota = 'sanzione e interessi inclusi nell''importo versato (regola del titolare): ' || coalesce(nota, '')
 where tipo = 'tributo aggiunto' and codice_tributo in ('DM10', 'INAIL');
update public.f24_deleghe_pagamenti set nota = replace(replace(nota, 'nel modello non c''è un codice di sanzione separato, da verificare con l''INPS.', 'la differenza è sanzione e interessi inclusi nell''importo (regola del titolare).'), 'interessi, nessun codice separato nel modello.', 'sanzione e interessi inclusi nell''importo (regola del titolare).')
 where parte in ('INPS DM10 agosto 2022', 'INAIL autoliquidazione 902022 P');
