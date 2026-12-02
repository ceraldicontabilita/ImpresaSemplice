-- I movimenti restano negli estratti. Questa vista li espone nel partitario della persona.
create or replace view public.paghe_bonifici_estratto
with (security_invoker = true)
as
with nominativi as materialized (
  select n.chiave, min(d.id::text)::uuid as dipendente_id, min(d.nominativo) as dipendente
  from public.anagrafica_collaboratori d
  cross join lateral (
    select string_agg(parola, ' ' order by parola) as chiave
    from regexp_split_to_table(upper(d.nominativo), '[^[:alnum:]]+') parola
    where parola <> ''
  ) n
  where n.chiave like '% %'
  group by n.chiave
  having count(distinct d.id) = 1
),
bpm as materialized (
  select m.id as movimento_id, m.conto_id,
         upper(substring(m.descrizione from '(?i)\m(MB[[:alnum:]]{6,})\M')) as codice,
         m.data_contabile as data, -m.importo as importo, m.descrizione as mov_descrizione,
         substring(m.descrizione from '(?i)\mFAVORE\M\s+(.+)$') as intestazione
  from public.movimenti_banca m
  join public.conti c on c.id = m.conto_id
  where c.banca = 'Banco BPM' and m.importo < 0 and m.data_contabile is not null
    and m.descrizione ~* '(vs[.]?\s*disp|vostra disposizione|bonifico)' and m.descrizione ~* '\mFAVORE\M'
    and m.descrizione !~* '\mADD[.]SPE\M'
),
bpm_registrati as materialized (
  select m.* from bpm m
  join public.partitario_stipendi p on p.movimento_id = m.movimento_id
),
estratti as (
  select 'bpm:' || m.conto_id::text || ':' || coalesce(m.codice, m.movimento_id::text) as riferimento_banca,
         'Banco BPM'::text as fonti, m.movimento_id, m.data, m.importo, m.mov_descrizione,
         btrim(split_part(m.intestazione, ' - ', 1)) as beneficiario_con_causale,
         nullif(btrim(substring(m.intestazione from '\s-\s(.+)$')), '') as coda
  from bpm m
  where not exists (select 1 from bpm_registrati p where p.movimento_id = m.movimento_id)
    and not exists (
      select 1 from bpm_registrati p
      where p.conto_id = m.conto_id and p.codice = m.codice and p.importo = m.importo
        and abs(p.data - m.data) <= 3
    )
  union all
  select 'sumup:' || m.codice, 'SumUp', null::bigint, m.data, -m.importo, m.riferimento,
         btrim(regexp_replace(m.riferimento, '(?i)\s+IT[0-9]{2}[A-Z0-9]{10,}\s*$', '')), null
  from public.movimenti_sumup m
  where m.importo < 0 and m.data is not null and m.riferimento ~* '\s+IT[0-9]{2}[A-Z0-9]{10,}\s*$'
  union all
  select 'bpm:' || m.conto_id::text || ':' || m.codice, 'Banco BPM', m.movimento_id, m.data, r.importo,
         m.mov_descrizione, r.controparte, r.causale
  from bpm m
  join public.ricevute_bonifico_mb prova on prova.mb = m.codice
  join public.banca_documenti_letti r on r.documento_id = prova.documento_id
  where r.direzione = 'uscita' and r.completo and r.controparte is not null
    and r.data_operazione between m.data - 4 and m.data + 1
    and (r.importo = m.importo or r.importo + r.commissioni = m.importo)
    and not exists (
      select 1 from bpm_registrati p
      where p.conto_id = m.conto_id and p.codice = m.codice
        and (p.importo = m.importo or p.importo = r.importo)
        and abs(p.data - m.data) <= 3
    )
    and not exists (
      select 1 from public.pagamenti_riferimenti p where p.documento_id = r.documento_id
    )
),
beneficiari as (
  select e.*, btrim(regexp_replace(beneficiario_con_causale,
    '(?i)\s+(NOTPROVIDE|STIPENDIO|STIPENDI|RETRIBUZIONE|ACCONTO|SALDO|TFR|RIMBORSO|ANTICIPO|PRESTITO|FINANZIAMENTO|DIVIDENDI|UTILI|FATTURA|FT)\M.*$', '')) as beneficiario
  from estratti e
),
attribuiti as materialized (
  select e.*, d.dipendente_id, d.dipendente,
         nullif(btrim(concat_ws(' ', substring(e.beneficiario_con_causale from length(e.beneficiario) + 1), e.coda)), '') as causale_estratto
  from beneficiari e
  cross join lateral (
    select string_agg(parola, ' ' order by parola) as chiave
    from regexp_split_to_table(upper(e.beneficiario), '[^[:alnum:]]+') parola
    where parola <> ''
  ) nome
  join nominativi d on d.chiave = nome.chiave
),
da_mostrare as (
  select distinct on (a.riferimento_banca) a.*
  from attribuiti a
  where not exists (
    -- La stessa uscita può essere già presente tra i pagamenti storici senza collegamento all'estratto.
    select 1 from public.partitario_stipendi p
    where p.tipo = 'acconto' and p.dipendente_id = a.dipendente_id and p.movimento_id is null
      and p.importo = a.importo and p.data between a.data - 3 and a.data + 3
  )
  and not exists (
    select 1 from attribuiti b
    where b.riferimento_banca = a.riferimento_banca and b.dipendente_id <> a.dipendente_id
  )
  order by a.riferimento_banca, a.importo, (a.causale_estratto is null), a.data, a.movimento_id
),
classificati as (
  select a.*, (coalesce(a.causale_estratto, '') ~* '\m(stipendio|stipendi|retribuzione)\M'
      and coalesce(a.causale_estratto, '') !~* '\m(rimborso|prestito|finanziamento|utili|dividendi|fattura|restituzione|storno|tfr)\M') as stipendio
  from da_mostrare a
)
select riferimento_banca, dipendente_id, dipendente, data, importo, movimento_id,
       mov_descrizione, fonti, case when stipendio then 'stipendio' end as natura,
       not stipendio as escluso, (data >= date '2022-12-01') as nel_perimetro
from classificati
where public.ammesso();

revoke all on public.paghe_bonifici_estratto from public, anon;
grant select on public.paghe_bonifici_estratto to authenticated, service_role;
