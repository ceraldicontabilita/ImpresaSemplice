-- DA APPLICARE (in attesa di conferma del titolare).
-- Controllo 770 ↔ F24, seconda versione.
-- L'Agenzia confronta il rigo del 770 con la quietanza vera: conta la data dell'F24, non quella scritta nel 770.
-- Per ogni rigo si cerca l'F24 dello stesso tributo:
--   erario (1001, 1012, 1040, 1701, 1713…): stesso mese e anno di riferimento;
--   addizionali (3802, 3847, 3848): l'F24 riporta l'anno d'imposta e la rata, non il mese → stesso importo.
-- Tra più F24 possibili si prende quello con la data più vicina a quella del 770.
-- Scadenze: ritenute il 16 del mese dopo (luglio: 20 agosto); 1713 saldo imposta sostitutiva TFR il 16 febbraio;
-- 1712 acconto il 16 dicembre; se cade di sabato o domenica, il lunedì.
-- Un rigo di una dichiarazione è «sostituito» se una dichiarazione successiva dello stesso anno (integrativa)
-- riporta lo stesso tributo per lo stesso periodo.

drop view if exists public.controllo_770;
drop function if exists public.scadenza_ritenuta(int, int);
create function public.scadenza_ritenuta(p_mese int, p_anno int, p_tributo text default null) returns date
language sql immutable set search_path = '' as $$
  select case extract(isodow from d) when 6 then d + 2 when 7 then d + 1 else d end
  from (select case
    when p_tributo = '1713' then make_date(p_anno + 1, 2, 16)
    when p_tributo = '1712' then make_date(p_anno, 12, 16)
    else make_date(p_anno + (p_mese = 12)::int, p_mese % 12 + 1, case when p_mese = 7 then 20 else 16 end) end as d) x
$$;

create view public.controllo_770 as
with r as (
  select d.anno_imposta, d.identificativo, d.data_invio, q.quadro, q.modulo, x.*,
         public.scadenza_ritenuta(x.mese, x.anno, x.tributo) as scadenza,
         exists (select 1 from public.d770_righi x2 join public.d770_quadri q2 on q2.id = x2.quadro_id
                 join public.dichiarazioni_770 d2 on d2.id = q2.dichiarazione_id
                 where d2.anno_modello = d.anno_modello and d2.data_invio > d.data_invio and q2.quadro = q.quadro
                   and x2.tributo = x.tributo and x2.mese = x.mese and x2.anno = x.anno) as sostituito
  from public.d770_righi x join public.d770_quadri q on q.id = x.quadro_id join public.dichiarazioni_770 d on d.id = q.dichiarazione_id
), anni_f24 as (
  select min(data_versamento) as dal, max(data_versamento) as al from public.f24
), m as (
  select r.*, coalesce(f.data_versamento, g.data_versamento) as f24_data, coalesce(f.debito, g.debito) as f24_importo,
         coalesce(f.protocollo, g.protocollo) as f24_protocollo
  from r
  left join lateral (
    select fx.data_versamento, rr.debito, fx.protocollo
    from public.f24_righe rr join public.f24 fx on fx.id = rr.f24_id
    where rr.codice = r.tributo and rr.debito > 0
      and (case when r.tributo ~ '^38' then rr.debito in (r.versato, r.ritenute, r.versato + coalesce(r.interessi, 0))
                else rr.mese = r.mese and rr.anno = r.anno end)
    order by abs(fx.data_versamento - coalesce(r.data_versamento, r.scadenza)), (rr.debito = r.versato) desc
    limit 1
  ) f on true
  -- addizionali pagate su più righe dello stesso F24 (più comuni, o interessi a parte): conta la somma del giorno
  left join lateral (
    select fx.data_versamento, sum(rr.debito) as debito, min(fx.protocollo) as protocollo
    from public.f24_righe rr join public.f24 fx on fx.id = rr.f24_id
    where f.data_versamento is null and r.tributo ~ '^38' and rr.codice = r.tributo and rr.debito > 0
      and fx.data_versamento between coalesce(r.data_versamento, r.scadenza) - 40 and coalesce(r.data_versamento, r.scadenza) + 40
    group by fx.data_versamento
    having sum(rr.debito) in (r.versato, r.ritenute, r.versato + coalesce(r.interessi, 0))
    order by abs(fx.data_versamento - coalesce(r.data_versamento, r.scadenza))
    limit 1
  ) g on true
)
select anno_imposta, identificativo, data_invio, quadro, modulo, n, sezione, mese, anno, tributo,
  ritenute, versato, interessi, ravvedimento, data_versamento, scadenza, sostituito,
  f24_data, f24_importo, f24_protocollo,
  (f24_data is not null and f24_data <> data_versamento) as data_diversa,
  (f24_importo is not null and f24_importo not in (versato, versato + coalesce(interessi, 0))) as importo_diverso,
  case
    when coalesce(versato, 0) = 0 then 'non versato'
    when f24_data is null and (data_versamento < (select dal from anni_f24) or data_versamento > (select al from anni_f24)) then 'F24 non ancora scaricato'
    when f24_data is null then 'F24 non trovato'
    when f24_data > scadenza and not ravvedimento then 'in ritardo senza ravvedimento'
    when f24_data > scadenza then 'in ritardo, ravveduto'
    else 'pagato'
  end as esito
from m;
revoke all on public.controllo_770 from anon, authenticated;
