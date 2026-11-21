-- 0586: lista dei bonifici emessi con beneficiario e causale, per il pacchetto mensile del commercialista (richiesta del titolare, 21/11/2026).
-- Fonti (mai dal titolo del file): estratto conto BPM (movimenti_banca, righe «VS.DISP. … FAVORE <beneficiario> …»), resoconto SumUp (movimenti_sumup, «<beneficiario> <IBAN>»).
-- Causale: si legge come è scritta nell'estratto (dopo il beneficiario; «NOTPROVIDE» = nessuna causale scritta); se manca si mostra quella della ricevuta del bonifico (bonifici_elenco / sumup_bonifici_inviati)
-- col suo nome di fonte. Non si deduce mai dal nome della persona. Le commissioni «ADD.SPE» non sono bonifici.
create or replace view public.pacchetto_bonifici_emessi with (security_invoker = true) as
with bpm as (
  select m.id, m.data_contabile as data, -m.importo as importo, (c.banca || ' ' || right(c.iban, 4)) as conto,
         btrim(regexp_replace(regexp_replace(coalesce(substring(m.descrizione from '(?i)FAVORE(.*)$'), ''), '(?i)\s*-\s*ADD\.(TOT|SPE)\s*$', ''), '\s+', ' ', 'g')) as resto,
         btrim(regexp_replace(m.descrizione, '\s+', ' ', 'g')) as descrizione
  from public.movimenti_banca m join public.conti c on c.id = m.conto_id
  where m.importo < 0 and m.descrizione ~* 'vs\.?\s?disp|vostra disposizione' and m.descrizione !~* 'ADD\.SPE'
), p as (
  select b.*,
         btrim(regexp_replace(b.resto, '\s-\s.*$', '')) as pre,
         nullif(btrim(coalesce(substring(b.resto from '\s-\s(.*)$'), '')), '') as dopo
  from bpm b
), q as (
  select p.*, btrim(regexp_replace(p.pre, '(?i)\s*notprovide\s*$', '')) as pre_senza,
         (p.pre ~* 'notprovide\s*$') as notprovide
  from p
), r as (
  select q.*,
         x.controparte as ric_controparte, x.causale as ric_causale, x.drive_id as ric_drive
  from q left join lateral (
    select b.controparte, b.causale, b.drive_id
    from public.bonifici_elenco b
    where b.direzione = 'uscita' and abs(b.importo - q.importo) < 0.005 and b.data_operazione between q.data - 4 and q.data + 1
      and (q.pre_senza = '' or lower(q.pre_senza) like lower(b.controparte) || '%')
    order by abs(b.data_operazione - q.data), (b.causale is null) limit 1) x on true
), s as (
  select r.*,
         coalesce(r.ric_controparte,
                  case when r.pre_senza ~* '\s(STIPENDIO|ACCONTO|SALDO|TFR|RIMBORSO|ANTICIPO|ASSEGNO|FATTURA|FT)\M'
                       then btrim(regexp_replace(r.pre_senza, '(?i)\s(STIPENDIO|ACCONTO|SALDO|TFR|RIMBORSO|ANTICIPO|ASSEGNO|FATTURA|FT)\M.*$', ''))
                       else r.pre_senza end) as benef
  from r
)
select s.data, s.conto, s.importo, upper(s.benef) as beneficiario, 'bonifico'::text as tipo,
       nullif(btrim(concat_ws(' ',
           case when lower(s.pre_senza) like lower(s.benef) || '%' then btrim(substr(s.pre_senza, length(s.benef) + 1)) end,
           case when s.dopo is not null and lower(s.dopo) like lower(s.benef) || '%' then btrim(substr(s.dopo, length(s.benef) + 1)) else s.dopo end)), '') as causale_estratto,
       s.ric_causale as causale_ricevuta, s.notprovide as nessuna_causale_nell_estratto,
       left(s.descrizione, 220) as descrizione_estratto, s.ric_drive as drive_id
from s
union all
select y.data, 'SumUp'::text, -y.importo,
       upper(regexp_replace(y.riferimento, '\s+IT\d{2}[A-Z0-9]{10,}\s*$', '')),
       case when y.riferimento ~* '^ceraldi group' then 'giroconto' else 'bonifico' end,
       null::text, z.causale, null::boolean, left(y.riferimento, 220),
       (select p.drive_id from public.documenti_posizioni p where p.documento_id = z.documento_id order by p.id limit 1)
from public.movimenti_sumup y
left join lateral (
  select x.causale, x.documento_id from public.sumup_bonifici_inviati x
  where abs(x.importo - (-y.importo)) < 0.005 and x.data_pagamento between y.data - 4 and y.data + 1
  order by (lower(x.beneficiario) = lower(regexp_replace(y.riferimento, '\s+IT\d{2}[A-Z0-9]{10,}\s*$', ''))) desc, abs(x.data_pagamento - y.data) limit 1) z on true
where y.importo < 0 and y.riferimento ~ 'IT\d{2}[A-Z0-9]{10,}';
alter view public.pacchetto_bonifici_emessi set (security_invoker = true);
grant select on public.pacchetto_bonifici_emessi to authenticated;
