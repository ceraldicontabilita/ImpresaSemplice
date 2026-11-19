-- 0382 (sul database: 0381_censimento_nomi_ricchi) Nomi più ricchi per bonifici e bollette: data, controparte, numero, importo letti dal contenuto (19/11/2026)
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
         || nullif(left(btrim(regexp_replace(b.controparte, '\s+(Filiale:|IBAN\M).*$', '', 'i')), 45), ''), '')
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

create or replace function public.censimento_nomi_ricchi() returns integer language plpgsql security definer set search_path to '' as $function$
declare n integer;
begin
  if (select auth.role()) in ('anon', 'authenticated') then raise exception 'non permesso'; end if;
  update public.censimento_contenuto c set nome_nuovo = p.nome_ricco
  from public.censimento_nomi_ricchi_proposta p
  where p.documento_id = c.documento_id and p.nome_ricco is distinct from c.nome_nuovo;
  get diagnostics n = row_count; return n;
end $function$;

-- il giro del censimento aggiorna anche i nomi ricchi
select cron.schedule('censimento-contenuto', '* * * * *', $$select public.censisci_contenuto(1500), public.censimento_nomi_ricchi()$$);
