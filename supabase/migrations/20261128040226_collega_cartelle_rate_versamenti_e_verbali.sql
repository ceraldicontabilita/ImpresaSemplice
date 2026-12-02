-- Rate desunte dalle lettere, importi e totale quadrati al centesimo.
insert into public.riscossione_rateizzi
  (protocollo, ente, data_istanza, data_accoglimento, n_rate, importo_rateizzato,
   di_cui_ruolo, di_cui_mora, di_cui_compensi, cartelle, documento_id, note)
values
  ('313922', 'Agenzia delle entrate-Riscossione', '2015-06-01', '2015-07-06', 60, 34735.22, 30210.49, 1656.70, 2868.03, array['07120130079039185'], '39185e15-0cb9-46c9-959e-54cde0d1d395', 'Lettera e prospetto verificati al centesimo'),
  ('325328', 'Agenzia delle entrate-Riscossione', '2015-07-15', '2015-09-14', 48, 12885.85, 11577.87, 353.48, 954.50, array['07120140090627877'], '5d3f273b-97c8-42ac-a819-d1f2ecee67e0', 'Lettera e prospetto verificati al centesimo'),
  ('812706', 'Agenzia delle entrate-Riscossione', '2024-12-05', '2024-12-05', 18, 13564.47, 13450.95, 113.52, 0.00, array['37120240006692253', '07120240057143449'], '641bf0b3-2db7-4875-9c25-7b980f71d79d', 'Lettera e prospetto verificati al centesimo')
on conflict (protocollo) do nothing;

insert into public.riscossione_rate
  (protocollo, n, scadenza, quota_capitale, quota_mora, quota_interessi, quota_compensi, spese, importo, stato)
values
  ('313922', 1, '2015-08-08', 473.45, 28.30, 74.38, 52.06, 5.88, 634.07, 'da_associare'),
  ('313922', 2, '2015-09-08', 469.51, 27.60, 73.10, 44.62, 0.00, 614.83, 'da_associare'),
  ('313922', 3, '2015-10-08', 470.62, 27.60, 71.99, 44.72, 0.00, 614.93, 'da_associare'),
  ('313922', 4, '2015-11-08', 471.74, 27.60, 70.87, 44.83, 0.00, 615.04, 'da_associare'),
  ('313922', 5, '2015-12-08', 472.85, 27.60, 69.76, 44.92, 0.00, 615.13, 'da_associare'),
  ('313922', 6, '2016-01-08', 473.97, 27.60, 68.64, 45.02, 0.00, 615.23, 'da_associare'),
  ('313922', 7, '2016-02-08', 475.09, 27.60, 67.52, 45.13, 0.00, 615.34, 'da_associare'),
  ('313922', 8, '2016-03-08', 476.22, 27.60, 66.39, 45.22, 0.00, 615.43, 'da_associare'),
  ('313922', 9, '2016-04-08', 477.36, 27.60, 65.25, 45.33, 0.00, 615.54, 'da_associare'),
  ('313922', 10, '2016-05-08', 478.49, 27.60, 64.12, 45.43, 0.00, 615.64, 'da_associare'),
  ('313922', 11, '2016-06-08', 479.64, 27.60, 62.97, 45.54, 0.00, 615.75, 'da_associare'),
  ('313922', 12, '2016-07-08', 480.78, 27.60, 61.83, 45.63, 0.00, 615.84, 'da_associare'),
  ('313922', 13, '2016-08-08', 481.93, 27.60, 60.68, 45.74, 0.00, 615.95, 'da_associare'),
  ('313922', 14, '2016-09-08', 483.08, 27.60, 59.53, 45.84, 0.00, 616.05, 'da_associare'),
  ('313922', 15, '2016-10-08', 484.22, 27.60, 58.38, 45.94, 0.00, 616.14, 'da_associare'),
  ('313922', 16, '2016-11-08', 485.39, 27.60, 57.21, 46.05, 0.00, 616.25, 'da_associare'),
  ('313922', 17, '2016-12-08', 486.55, 27.60, 56.05, 46.15, 0.00, 616.35, 'da_associare'),
  ('313922', 18, '2017-01-08', 487.72, 27.60, 54.88, 46.26, 0.00, 616.46, 'da_associare'),
  ('313922', 19, '2017-02-08', 488.91, 27.60, 53.69, 46.37, 0.00, 616.57, 'da_associare'),
  ('313922', 20, '2017-03-08', 490.09, 27.60, 52.51, 46.48, 0.00, 616.68, 'da_associare'),
  ('313922', 21, '2017-04-08', 491.27, 27.60, 51.33, 46.58, 0.00, 616.78, 'da_associare'),
  ('313922', 22, '2017-05-08', 492.46, 27.60, 50.14, 46.69, 0.00, 616.89, 'da_associare'),
  ('313922', 23, '2017-06-08', 493.65, 27.60, 48.95, 46.79, 0.00, 616.99, 'da_associare'),
  ('313922', 24, '2017-07-08', 494.85, 27.60, 47.75, 46.91, 0.00, 617.11, 'da_associare'),
  ('313922', 25, '2017-08-08', 496.05, 27.60, 46.55, 47.01, 0.00, 617.21, 'da_associare'),
  ('313922', 26, '2017-09-08', 497.25, 27.60, 45.35, 47.11, 0.00, 617.31, 'da_associare'),
  ('313922', 27, '2017-10-08', 498.47, 27.60, 44.13, 47.23, 0.00, 617.43, 'da_associare'),
  ('313922', 28, '2017-11-08', 499.67, 27.60, 42.92, 47.33, 0.00, 617.52, 'da_associare'),
  ('313922', 29, '2017-12-08', 500.89, 27.60, 41.70, 47.45, 0.00, 617.64, 'da_associare'),
  ('313922', 30, '2018-01-08', 502.12, 27.60, 40.47, 47.56, 0.00, 617.75, 'da_associare'),
  ('313922', 31, '2018-02-08', 503.35, 27.60, 39.24, 47.67, 0.00, 617.86, 'da_associare'),
  ('313922', 32, '2018-03-08', 504.58, 27.60, 38.01, 47.78, 0.00, 617.97, 'da_associare'),
  ('313922', 33, '2018-04-08', 505.82, 27.60, 36.77, 47.89, 0.00, 618.08, 'da_associare'),
  ('313922', 34, '2018-05-08', 507.07, 27.60, 35.51, 48.00, 0.00, 618.18, 'da_associare'),
  ('313922', 35, '2018-06-08', 508.30, 27.60, 34.27, 48.12, 0.00, 618.29, 'da_associare'),
  ('313922', 36, '2018-07-08', 509.55, 27.60, 33.02, 48.23, 0.00, 618.40, 'da_associare'),
  ('313922', 37, '2018-08-08', 510.81, 27.60, 31.76, 48.34, 0.00, 618.51, 'da_associare'),
  ('313922', 38, '2018-09-08', 512.07, 27.60, 30.50, 48.45, 0.00, 618.62, 'da_associare'),
  ('313922', 39, '2018-10-08', 513.35, 27.60, 29.22, 48.57, 0.00, 618.74, 'da_associare'),
  ('313922', 40, '2018-11-08', 514.61, 27.60, 27.96, 48.68, 0.00, 618.85, 'da_associare'),
  ('313922', 41, '2018-12-08', 515.89, 27.60, 26.68, 48.80, 0.00, 618.97, 'da_associare'),
  ('313922', 42, '2019-01-08', 517.17, 27.60, 25.40, 48.91, 0.00, 619.08, 'da_associare'),
  ('313922', 43, '2019-02-08', 518.46, 27.60, 24.11, 49.03, 0.00, 619.20, 'da_associare'),
  ('313922', 44, '2019-03-08', 519.75, 27.60, 22.82, 49.14, 0.00, 619.31, 'da_associare'),
  ('313922', 45, '2019-04-08', 521.05, 27.60, 21.52, 49.27, 0.00, 619.44, 'da_associare'),
  ('313922', 46, '2019-05-08', 522.34, 27.60, 20.23, 49.38, 0.00, 619.55, 'da_associare'),
  ('313922', 47, '2019-06-08', 523.65, 27.60, 18.92, 49.50, 0.00, 619.67, 'da_associare'),
  ('313922', 48, '2019-07-08', 524.96, 27.60, 17.61, 49.61, 0.00, 619.78, 'da_associare'),
  ('313922', 49, '2019-08-08', 526.27, 27.60, 16.30, 49.74, 0.00, 619.91, 'da_associare'),
  ('313922', 50, '2019-09-08', 527.60, 27.60, 14.97, 49.85, 0.00, 620.02, 'da_associare'),
  ('313922', 51, '2019-10-08', 528.92, 27.60, 13.65, 49.97, 0.00, 620.14, 'da_associare'),
  ('313922', 52, '2019-11-08', 530.24, 27.60, 12.32, 50.09, 0.00, 620.25, 'da_associare'),
  ('313922', 53, '2019-12-08', 531.57, 27.60, 10.99, 50.21, 0.00, 620.37, 'da_associare'),
  ('313922', 54, '2020-01-08', 532.92, 27.60, 9.64, 50.33, 0.00, 620.49, 'da_associare'),
  ('313922', 55, '2020-02-08', 534.26, 27.60, 8.30, 50.45, 0.00, 620.61, 'da_associare'),
  ('313922', 56, '2020-03-08', 535.61, 27.60, 6.95, 50.57, 0.00, 620.73, 'da_associare'),
  ('313922', 57, '2020-04-08', 536.96, 27.60, 5.60, 50.70, 0.00, 620.86, 'da_associare'),
  ('313922', 58, '2020-05-08', 538.32, 27.60, 4.24, 50.81, 0.00, 620.97, 'da_associare'),
  ('313922', 59, '2020-06-08', 539.69, 27.60, 2.87, 50.94, 0.00, 621.10, 'da_associare'),
  ('313922', 60, '2020-07-08', 541.06, 27.60, 1.50, 51.06, 0.00, 621.22, 'da_associare'),
  ('325328', 1, '2015-10-08', 235.25, 7.56, 23.96, 26.16, 5.88, 298.81, 'da_associare'),
  ('325328', 2, '2015-11-08', 230.27, 7.36, 23.38, 18.86, 0.00, 279.87, 'da_associare'),
  ('325328', 3, '2015-12-08', 230.73, 7.36, 22.92, 18.90, 0.00, 279.91, 'da_associare'),
  ('325328', 4, '2016-01-08', 231.19, 7.36, 22.46, 18.95, 0.00, 279.96, 'da_associare'),
  ('325328', 5, '2016-02-08', 231.65, 7.36, 22.00, 18.98, 0.00, 279.99, 'da_associare'),
  ('325328', 6, '2016-03-08', 232.11, 7.36, 21.54, 19.02, 0.00, 280.03, 'da_associare'),
  ('325328', 7, '2016-04-08', 232.57, 7.36, 21.08, 19.05, 0.00, 280.06, 'da_associare'),
  ('325328', 8, '2016-05-08', 233.03, 7.36, 20.62, 19.09, 0.00, 280.10, 'da_associare'),
  ('325328', 9, '2016-06-08', 233.50, 7.36, 20.15, 19.12, 0.00, 280.13, 'da_associare'),
  ('325328', 10, '2016-07-08', 233.95, 7.36, 19.70, 19.16, 0.00, 280.17, 'da_associare'),
  ('325328', 11, '2016-08-08', 234.42, 7.36, 19.23, 19.20, 0.00, 280.21, 'da_associare'),
  ('325328', 12, '2016-09-08', 234.89, 7.36, 18.76, 19.24, 0.00, 280.25, 'da_associare'),
  ('325328', 13, '2016-10-08', 235.36, 7.36, 18.29, 19.28, 0.00, 280.29, 'da_associare'),
  ('325328', 14, '2016-11-08', 235.84, 7.36, 17.81, 19.31, 0.00, 280.32, 'da_associare'),
  ('325328', 15, '2016-12-08', 236.31, 7.36, 17.34, 19.35, 0.00, 280.36, 'da_associare'),
  ('325328', 16, '2017-01-08', 236.79, 7.36, 16.85, 19.38, 0.00, 280.38, 'da_associare'),
  ('325328', 17, '2017-02-08', 237.27, 7.36, 16.37, 19.43, 0.00, 280.43, 'da_associare'),
  ('325328', 18, '2017-03-08', 237.75, 7.36, 15.89, 19.47, 0.00, 280.47, 'da_associare'),
  ('325328', 19, '2017-04-08', 238.23, 7.36, 15.41, 19.51, 0.00, 280.51, 'da_associare'),
  ('325328', 20, '2017-05-08', 238.72, 7.36, 14.92, 19.54, 0.00, 280.54, 'da_associare'),
  ('325328', 21, '2017-06-08', 239.20, 7.36, 14.44, 19.58, 0.00, 280.58, 'da_associare'),
  ('325328', 22, '2017-07-08', 239.69, 7.36, 13.95, 19.62, 0.00, 280.62, 'da_associare'),
  ('325328', 23, '2017-08-08', 240.18, 7.36, 13.46, 19.65, 0.00, 280.65, 'da_associare'),
  ('325328', 24, '2017-09-08', 240.67, 7.36, 12.97, 19.70, 0.00, 280.70, 'da_associare'),
  ('325328', 25, '2017-10-08', 241.16, 7.36, 12.48, 19.74, 0.00, 280.74, 'da_associare'),
  ('325328', 26, '2017-11-08', 241.66, 7.36, 11.98, 19.78, 0.00, 280.78, 'da_associare'),
  ('325328', 27, '2017-12-08', 242.15, 7.36, 11.49, 19.82, 0.00, 280.82, 'da_associare'),
  ('325328', 28, '2018-01-08', 242.65, 7.36, 10.99, 19.85, 0.00, 280.85, 'da_associare'),
  ('325328', 29, '2018-02-08', 243.15, 7.36, 10.49, 19.89, 0.00, 280.89, 'da_associare'),
  ('325328', 30, '2018-03-08', 243.65, 7.36, 9.99, 19.94, 0.00, 280.94, 'da_associare'),
  ('325328', 31, '2018-04-08', 244.16, 7.36, 9.48, 19.98, 0.00, 280.98, 'da_associare'),
  ('325328', 32, '2018-05-08', 244.66, 7.36, 8.98, 20.02, 0.00, 281.02, 'da_associare'),
  ('325328', 33, '2018-06-08', 245.17, 7.36, 8.47, 20.06, 0.00, 281.06, 'da_associare'),
  ('325328', 34, '2018-07-08', 245.69, 7.36, 7.95, 20.10, 0.00, 281.10, 'da_associare'),
  ('325328', 35, '2018-08-08', 246.20, 7.36, 7.44, 20.14, 0.00, 281.14, 'da_associare'),
  ('325328', 36, '2018-09-08', 246.71, 7.36, 6.93, 20.19, 0.00, 281.19, 'da_associare'),
  ('325328', 37, '2018-10-08', 247.23, 7.36, 6.41, 20.23, 0.00, 281.23, 'da_associare'),
  ('325328', 38, '2018-11-08', 247.74, 7.36, 5.90, 20.26, 0.00, 281.26, 'da_associare'),
  ('325328', 39, '2018-12-08', 248.26, 7.36, 5.38, 20.30, 0.00, 281.30, 'da_associare'),
  ('325328', 40, '2019-01-08', 248.78, 7.36, 4.86, 20.34, 0.00, 281.34, 'da_associare'),
  ('325328', 41, '2019-02-08', 249.30, 7.36, 4.34, 20.38, 0.00, 281.38, 'da_associare'),
  ('325328', 42, '2019-03-08', 249.84, 7.36, 3.80, 20.44, 0.00, 281.44, 'da_associare'),
  ('325328', 43, '2019-04-08', 250.36, 7.36, 3.28, 20.48, 0.00, 281.48, 'da_associare'),
  ('325328', 44, '2019-05-08', 250.89, 7.36, 2.75, 20.52, 0.00, 281.52, 'da_associare'),
  ('325328', 45, '2019-06-08', 251.42, 7.36, 2.22, 20.56, 0.00, 281.56, 'da_associare'),
  ('325328', 46, '2019-07-08', 251.95, 7.36, 1.69, 20.60, 0.00, 281.60, 'da_associare'),
  ('325328', 47, '2019-08-08', 252.49, 7.36, 1.15, 20.64, 0.00, 281.64, 'da_associare'),
  ('325328', 48, '2019-09-08', 253.03, 7.36, 0.61, 20.69, 0.00, 281.69, 'da_associare'),
  ('812706', 1, '2024-12-17', 742.01, 6.59, 23.50, 0.00, 5.88, 777.98, 'da_associare'),
  ('812706', 2, '2025-01-17', 723.88, 6.29, 51.54, 0.00, 0.00, 781.71, 'da_associare'),
  ('812706', 3, '2025-02-17', 726.65, 6.29, 48.66, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 4, '2025-03-17', 729.55, 6.29, 45.76, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 5, '2025-04-17', 732.48, 6.29, 42.83, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 6, '2025-05-17', 735.42, 6.29, 39.89, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 7, '2025-06-17', 738.36, 6.29, 36.95, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 8, '2025-07-17', 741.34, 6.29, 33.97, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 9, '2025-08-17', 744.35, 6.29, 30.96, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 10, '2025-09-17', 747.36, 6.29, 27.95, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 11, '2025-10-17', 750.38, 6.29, 24.93, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 12, '2025-11-17', 753.43, 6.29, 21.88, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 13, '2025-12-17', 756.50, 6.29, 18.81, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 14, '2026-01-17', 759.61, 6.29, 15.70, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 15, '2026-02-17', 762.70, 6.29, 12.61, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 16, '2026-03-17', 765.83, 6.29, 9.48, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 17, '2026-04-17', 768.96, 6.29, 6.35, 0.00, 0.00, 781.60, 'da_associare'),
  ('812706', 18, '2026-05-17', 772.14, 6.29, 3.17, 0.00, 0.00, 781.60, 'da_associare')
on conflict (protocollo, n) do nothing;

create or replace view public.riscossione_lettere_operativo
with (security_invoker = true) as
with fonti as (
  select l.codice_rateizzazione as protocollo, l.documento_id, l.numero_rate, d.drive_id,
    coalesce(nullif(regexp_replace(t.testo, '[[:space:]]+', '', 'g'), ''), l.documento_id::text) impronta,
    exists (select 1 from public.posta_allegati a join public.documenti x on x.sha256 = a.sha256
            where x.id = l.documento_id) da_posta,
    (regexp_match(t.testo, 'Importo complessivo rateizzato:[[:space:]]*€[[:space:]]*([0-9.''’]+,[0-9]{2})', 'i'))[1] importo_lettera
  from public.letture_riscossione l
  left join public.documenti_testo t on t.documento_id = l.documento_id
  left join lateral (select p.drive_id from public.documenti_posizioni p where p.documento_id = l.documento_id order by p.id limit 1) d on true
  where l.sottotipo = 'rateizzazione_accoglimento' and l.codice_rateizzazione is not null
)
select distinct on (f.protocollo, f.impronta)
  f.protocollo, f.documento_id, f.numero_rate, f.drive_id,
  replace(replace(f.importo_lettera, '''', ''), '’', '') importo_lettera
from fonti f
left join public.riscossione_rateizzi z on z.protocollo = f.protocollo
order by f.protocollo, f.impronta, (f.drive_id is not null) desc, f.da_posta desc,
  (f.documento_id = z.documento_id) desc nulls last, f.documento_id;

create or replace view public.riscossione_legami_cartella_operativo
with (security_invoker = true) as
with riferimenti_letti as (
  select l.codice_rateizzazione protocollo,
    case when length(r.codice[1]) = 17 then r.codice[1] || '000' else r.codice[1] end numero_cartella
  from public.letture_riscossione l
  join public.documenti_testo t on t.documento_id = l.documento_id
  cross join lateral regexp_match(regexp_replace(left(t.testo, 8000), '[[:cntrl:]]', ' ', 'g'), 'ai seguenti documenti(?: di pagamento)?[[:space:]]*:(.+?)Le comunichiamo', 'is') h(testo)
  cross join lateral regexp_matches(h.testo[1], '\m([0-9]{20}|[0-9]{17})(?:\(\*\))?[[:space:]]*€', 'g') r(codice)
  where l.sottotipo = 'rateizzazione_accoglimento' and l.codice_rateizzazione is not null
), legami as (
  select z.protocollo,
    case when v.numero ~ '^[0-9]{17}$' then v.numero || '000' else v.numero end numero_cartella
  from public.riscossione_rateizzi z cross join lateral unnest(z.cartelle) v(numero)
  union
  select r.protocollo, r.numero_cartella from riferimenti_letti r
)
select l.protocollo, l.numero_cartella, s.importo_cartella, s.residuo_portale, s.data_portale
from legami l left join public.cartelle_stato s on s.numero_cartella = l.numero_cartella;

create or replace view public.riscossione_versamenti_operativo
with (security_invoker = true) as
select c.codice_atto, c.data_versamento, c.documento_id, c.f24_id,
  c.imposta_9001, c.sanzioni_9002, c.fonte,
  p.drive_id
from public.f24_codice_atto c
left join lateral (
  select d.drive_id from public.documenti_posizioni d where d.documento_id = c.documento_id order by d.id limit 1
) p on true;

create or replace view public.verbali_ricevute_operativo
with (security_invoker = true) as
select t.*, v.numero_verbale, v.targa
from public.tributi_locali_elenco t
left join public.verbali_letti v using (documento_id)
where concat_ws(' ', t.oggetto, t.tributo) ~* '\m(multa codice della strada|sanzione (stradale|codice della strada)|violazione (del )?codice della strada)\M';

create or replace view public.verbali_iter_operativo
with (security_invoker = true) as
with nuovi as (
  select distinct on (l.numero_verbale) l.*
  from public.verbali_letti l
  where l.sottotipo = 'verbale di accertamento' and nullif(l.numero_verbale,'') is not null
  order by l.numero_verbale, l.completo desc, l.letto_il desc, l.documento_id
), pratiche as (
  select numero, targa, data_violazione, data_notifica, importo_5gg, importo_60gg, documento_id, ente, articolo,
    intestatario, importo_ruolo, drive_id, false as nuovo
  from public.verbali_elenco
  union all
  select n.numero_verbale, n.targa, n.data_violazione, n.data_notifica, n.importo_5gg, n.importo_60gg, n.documento_id, n.ente, n.articolo,
    n.intestatario, n.importo_ruolo, p.drive_id, true
  from nuovi n
  left join lateral (select d.drive_id from public.documenti_posizioni d where d.documento_id = n.documento_id order by d.id limit 1) p on true
  where not exists (select 1 from public.verbali_controllo e where e.numero = n.numero_verbale)
), notifiche as (
  select c.numero, c.targa, c.data_violazione, coalesce(c.data_notifica, n.data_notifica) data_notifica,
    c.importo_5gg, c.importo_60gg, c.documento_id, c.ente, c.articolo, c.intestatario, c.importo_ruolo, c.drive_id, c.nuovo
  from pratiche c
  left join lateral (
    select min(v.data_notifica) as data_notifica from public.verbali_letti v
    where v.numero_verbale = c.numero and v.sottotipo = 'notifica del verbale via PEC (relata)'
    having count(distinct v.data_notifica) = 1
  ) n on true
), prove as (
  select distinct on (c.numero_verbale, coalesce(c.codice_avviso, c.data_pagamento::text || ':' || c.importo_pagato::text))
    c.numero_verbale, c.importo_pagato, c.data_pagamento, c.documento_id
  from public.verbali_letti c
  where c.esito_pagamento = 'eseguito' and c.data_pagamento is not null and c.importo_pagato > 0
  order by c.numero_verbale, coalesce(c.codice_avviso, c.data_pagamento::text || ':' || c.importo_pagato::text),
    (c.sottotipo like 'quietanza%') desc, c.letto_il desc
), comunicazioni as materialized (
  select m.message_id, m.oggetto, m.data
  from public.posta_messaggi m
  where m.oggetto ~* '^(consegna|avvenuta consegna|posta certificata: (consegna|avvenuta consegna))'
    and m.oggetto ~* '(dati (del )?conducente|decurtazione punti|punti patente)'
)
select n.*, a.assegnati, case when cardinality(a.assegnati) = 1 then a.assegnati[1] end conducente,
  veicolo.targa is not null veicolo_personale,
  coalesce(p.documenti, '[]'::jsonb) prove_pagamento, coalesce(p.saldo_5gg,false) saldo_5gg, coalesce(p.saldo_60gg,false) saldo_60gg,
  coalesce((n.data_notifica is not null and n.importo_5gg > 0
    and (now() at time zone 'Europe/Rome')::date between n.data_notifica and n.data_notifica + 5
    and not coalesce(p.saldo_5gg,false) and veicolo.targa is null),false) alert_5_giorni,
  coalesce(t.testo ~* '(sanzion[ei] accessor[iea]|sospensione della patente|confisca del veicolo)',false) as sanzione_citata,
  coalesce(t.testo ~* '(decurtazione.{0,25}punti|comunicare.{0,45}dati.{0,20}conducente|comunicazione.{0,25}dati.{0,20}conducente)',false) as punti_citati,
  m.message_id as pec_comunicazione,
  paghe.drive_id as cedolino_riferimento,
  coalesce(p.saldo_5gg or p.saldo_60gg, false) and cardinality(a.assegnati) = 1
    and veicolo.targa is null and paghe.drive_id is null as verifica_trattenuta
from notifiche n
left join public.veicoli_personali veicolo on veicolo.targa = n.targa
left join public.documenti_testo t on t.documento_id = n.documento_id
left join lateral (
  select array_agg(distinct c.conducente order by c.conducente) as assegnati
  from public.veicoli_conducenti c
  where c.targa = n.targa and c.annullato_il is null and n.data_violazione >= c.dal and (c.al is null or n.data_violazione <= c.al)
    and lower(btrim(c.conducente)) not in ('', 'pool', 'veicolo in pool', 'da assegnare')
) a on true
left join lateral (
  select jsonb_agg(jsonb_build_object('data', v.data_pagamento, 'importo', v.importo_pagato, 'drive_id', doc.drive_id)
                  order by v.data_pagamento, v.documento_id) documenti,
    bool_or(v.data_pagamento between n.data_notifica and n.data_notifica + 5 and v.importo_pagato >= n.importo_5gg) saldo_5gg,
    bool_or(v.data_pagamento between n.data_notifica and n.data_notifica + 60 and v.importo_pagato >= n.importo_60gg) saldo_60gg,
    min(v.data_pagamento) as primo_pagamento
  from prove v
  left join lateral (select d.drive_id from public.documenti_posizioni d where d.documento_id = v.documento_id order by d.id limit 1) doc on true
  where v.numero_verbale = n.numero
) p on true
left join lateral (
  select c.message_id from comunicazioni c
  where n.numero ~ '^[[:alnum:]/-]{7,24}$' and c.oggetto ~* ('(^|[^[:alnum:]])' || n.numero || '([^[:alnum:]]|$)')
    and c.data >= n.data_notifica
  order by c.data desc limit 1
) m on true
left join lateral (
  select d.drive_id from public.cedolini c
  join public.documenti_testo ct on ct.documento_id = c.documento_id
  join lateral (select x.drive_id from public.documenti_posizioni x where x.documento_id = c.documento_id order by x.id limit 1) d on true
  where cardinality(a.assegnati) = 1 and lower(btrim(c.nominativo)) = lower(btrim(a.assegnati[1]))
    and n.numero ~ '^[[:alnum:]/-]{7,24}$'
    and p.primo_pagamento is not null
    and (c.anno * 12 + c.mese) >= extract(year from p.primo_pagamento) * 12 + extract(month from p.primo_pagamento)
    and ct.testo ~* ('(trattenut|multa|verbale)[^\r\n]{0,60}(^|[^[:alnum:]])' || n.numero || '([^[:alnum:]]|$)')
  order by c.anno desc, c.mese desc limit 1
) paghe on true;

grant select on public.riscossione_lettere_operativo, public.riscossione_legami_cartella_operativo,
  public.riscossione_versamenti_operativo, public.verbali_ricevute_operativo, public.verbali_iter_operativo to authenticated;

CREATE OR REPLACE FUNCTION public.alert_riepilogo()
 RETURNS TABLE(gravita text, titolo text, quantita bigint, dettaglio text, pannello text)
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select 'alta'::text, 'Registrazioni con fattura non ancora letta'::text, count(*)::bigint,
    'La fattura non è ancora arrivata alla lettura: la registrazione resta in sospeso'::text, 'primanota'::text
    from public.prima_nota_scarti where risolto_il is null having count(*) > 0
  union all select 'media', 'Fatture da collegare a un pagamento', count(*),
    'Stati: banca da collegare, cassa da verificare, misto da decidere', 'dapagare'
    from public.fatture_pagamento_controllo
    where stato in ('banca_da_collegare','misto_da_decidere','cassa_da_verificare') having count(*) > 0
  union all select 'media', 'Avvisi aperti (cartelle, atti, scadenze)', count(*),
    'Da chiudere quando pagati o risolti', 'avvisi'
    from public.avvisi where chiuso_il is null having count(*) > 0
  union all select 'bassa', 'Documenti letti e non ancora guardati', count(*), 'Senza categoria', 'letti_documenti'
    from public.documenti_alert_lettura where coda = 'letti_documenti' having count(*) > 0
  union all select 'bassa', 'Documenti da verificare dopo la lettura', count(*),
    'Apri l’elenco per vedere il motivo e la scheda del documento', 'scarti_documenti'
    from public.documenti_alert_lettura where coda = 'scarti_documenti' having count(*) > 0
  union all select 'alta', 'Verbali: controllo pagamento nei primi 5 giorni', count(*),
    'Apri Verbali dei noleggi per controllare il pagamento e il termine riportato nel verbale', 'verbali'
    from public.verbali_iter_operativo where alert_5_giorni having count(*) > 0;
$function$;
