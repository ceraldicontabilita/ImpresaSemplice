-- Nomi non più tagliati a metà (19/11/2026). Sul database: 0406_censimento_nomi_non_tagliati.
-- 1) limite del nome portato da 150 a 200 caratteri; se serve ancora tagliare, si taglia a fine parola e si mette «…»
create or replace function public.nome_pulito(t text) returns text language sql immutable set search_path to '' as $$
  with p as (select btrim(regexp_replace(regexp_replace(coalesce(t, ''), '[\\/:*?"<>|\r\n\t]+', ' ', 'g'), '\s+', ' ', 'g')) s)
  select case when length(s) <= 200 then s else rtrim(substring(left(s, 199) from '^(.*)\s'), ' -,') || '…' end from p $$;

-- 2) bonifici: la controparte si taglia a fine parola, non a metà
create or replace view public.censimento_nomi_ricchi_proposta with (security_invoker = true) as
with bon as (
  select b.documento_id,
    case when b.sottotipo in ('distinta_stipendi', 'esito_pagamento_stipendio') then 'Bonifico stipendio'
         when b.sottotipo = 'addebito_servizi_vari' then 'Addebito banca'
         when b.sottotipo = 'avviso_operazione_banca' then 'Avviso operazione banca'
         when b.sottotipo = 'bollettino_postale' then 'Bollettino postale'
         else 'Bonifico' end
    || case when b.direzione = 'entrata' then ' ricevuto ' when b.direzione = 'uscita' then ' inviato ' else ' ' end
    || b.data_operazione
    || coalesce(case when b.direzione = 'entrata' then ' - da ' else ' - a ' end
         || nullif(rtrim(substring(btrim(regexp_replace(b.controparte, '\s+(Filiale:|IBAN\M).*$', '', 'i')) || ' ' from '^(.{1,60})\s'), ' .,-'), ''), '')
    || ' - ' || public.euro_testo(b.importo) || ' EUR' base
  from public.bonifici_elenco b
  where b.data_operazione is not null and b.importo is not null
), bol as (
  select d.id documento_id, d.sottotipo, regexp_replace(left(t.testo, 4000), '\s+', ' ', 'g') t
  from public.documenti d join public.documenti_testo t on t.documento_id = d.id
  where d.categoria = 'Utenze' and d.sottotipo ~* '^bolletta (energia|gas|acqua)'
), bol2 as (
  select documento_id, sottotipo,
    coalesce(regexp_match(t, 'fattura elettronica n\. (\d+) del (\d\d)/(\d\d)/(\d{4})'),
             regexp_match(t, 'data di emissione numero cliente (?:gas e luce )?(\d{8,}) (\d\d)\.(\d\d)\.(\d{4})')) m,
    regexp_match(t, 'N\. Fattura elettronica ?(\d+) ([\d.]+,\d\d) €') mt,
    regexp_match(t, 'Del ?(\d\d)\.(\d\d)\.(\d{4})') mtd,
    (regexp_match(t, 'Totale bolletta: ([\d.]+,\d\d) €'))[1] totale
  from bol
), bolf as (
  select documento_id,
    upper(left(sottotipo, 1)) || substr(sottotipo, 2)
    || case when m is not null then ' ' || m[4] || '-' || m[3] || '-' || m[2] || ' - n. ' || m[1]
            when mt is not null and mtd is not null then ' ' || mtd[3] || '-' || mtd[2] || '-' || mtd[1] || ' - n. ' || mt[1] end
    || coalesce(' - ' || coalesce(totale, mt[2]) || ' EUR', '') base
  from bol2
)
select c.documento_id, c.nome_nuovo nome_prima,
       public.nome_pulito(x.base) || substring(c.nome_nuovo from ' \[[0-9a-f]{6}\][^\]]*$') nome_ricco
from public.censimento_contenuto c
join (select * from bon union all select * from bolf) x on x.documento_id = c.documento_id
where c.nome_nuovo is not null and x.base is not null and c.nome_nuovo ~ ' \[[0-9a-f]{6}\][^\]]*$';

-- 3) il tipo di documento non si taglia più (era tagliato a 60 o 70 caratteri)
create or replace function public.censimento_nomi_ricchi() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer; m integer; k integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  -- bonifici e bollette
  update public.censimento_contenuto c set nome_nuovo = p.nome_ricco
  from public.censimento_nomi_ricchi_proposta p
  where p.documento_id = c.documento_id and p.nome_ricco is distinct from c.nome_nuovo;
  get diagnostics n = row_count;
  -- nomi generici (categoria - tipo): il tipo scritto per intero
  update public.censimento_contenuto c
     set nome_nuovo = regexp_replace(public.nome_pulito(d.categoria || ' - ' || d.sottotipo)
                        || substr(c.nome_nuovo, length(public.nome_pulito(d.categoria || ' - ' || left(d.sottotipo, 60))) + 1), '\s+', ' ', 'g')
  from public.documenti d
  where d.id = c.documento_id and length(d.sottotipo) > 60 and c.nome_nuovo ~ ' \[[0-9a-f]{6}\][^\]]*$'
    and c.nome_nuovo like public.nome_pulito(d.categoria || ' - ' || left(d.sottotipo, 60)) || '%'
    and c.nome_nuovo not like public.nome_pulito(d.categoria || ' - ' || d.sottotipo) || '%';
  get diagnostics k = row_count;
  -- altri tipi: tipo letto + dettagli letti (dove il nome è ancora quello generico, o ha il tipo tagliato a 70)
  update public.censimento_contenuto c set nome_nuovo = y.nuovo
  from (
    select c2.documento_id,
           public.nome_pulito(upper(left(coalesce(d.sottotipo, d.categoria), 1)) || substr(coalesce(d.sottotipo, d.categoria), 2) || ' - ' || x.dett)
           || substring(c2.nome_nuovo from ' \[[0-9a-f]{6}\][^\]]*$') nuovo
    from public.censimento_contenuto c2
    join public.censimento_dettagli x on x.documento_id = c2.documento_id
    join public.documenti d on d.id = c2.documento_id
    where c2.nome_nuovo ~ ' \[[0-9a-f]{6}\][^\]]*$'
      and (c2.nome_nuovo like d.categoria || ' - %' or c2.nome_nuovo like d.categoria || ' [%'
           or (length(d.sottotipo) > 70
               and c2.nome_nuovo like public.nome_pulito(upper(left(d.sottotipo, 1)) || left(substr(d.sottotipo, 2), 69)) || '%'))
      and not exists (select 1 from public.censimento_nomi_ricchi_proposta p where p.documento_id = c2.documento_id)
      and not exists (select 1 from public.censimento_nomi_cu_proposta q where q.documento_id = c2.documento_id)
  ) y
  where y.documento_id = c.documento_id and y.nuovo is distinct from c.nome_nuovo;
  get diagnostics m = row_count;
  return n + m + k;
end $function$;

-- i nomi tagliati al vecchio limite si ricalcolano
update public.censimento_contenuto c set categoria_vista = '(da ricensire)'
where c.nome_nuovo is not null and length(regexp_replace(c.nome_nuovo, ' \[[0-9a-f]{6}\][^\]]*$', '')) >= 150
  and c.censito_il < '2026-11-19 19:30+00';
