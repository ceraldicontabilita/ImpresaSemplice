-- Un’osservazione conserva identità, evento e valuta del Reporting. Una riga operativa
-- consolidata si può aggiornare soltanto se concorda con l’evento sorgente.
create view public.paypal_eventi_documentati with (security_invoker=true) as
with eventi as (
  select o.transaction_id,o.codice_evento,o.valuta,
         jsonb_build_object('transaction_info',coalesce(m.dati_api->'transaction_info','{}'::jsonb) || (o.dati_api->'transaction_info')) dati_api,
         o.stato
  from public.paypal_api_osservazioni o left join public.paypal_movimenti m
    on m.transaction_id=o.transaction_id and m.valuta=o.valuta and m.dati_api#>>'{transaction_info,transaction_event_code}'=o.codice_evento
    and m.dati_api#>>'{transaction_info,transaction_updated_date}'=o.dati_api#>>'{transaction_info,transaction_updated_date}'
  union all
  select p.transaction_id, p.dati_api#>>'{transaction_info,transaction_event_code}',p.valuta,p.dati_api,
         p.dati_api#>>'{transaction_info,transaction_status}'
  from public.paypal_movimenti p
  where p.dati_api ? 'transaction_info' and not exists (
    select 1 from public.paypal_api_osservazioni o where o.transaction_id=p.transaction_id
    and o.codice_evento=p.dati_api#>>'{transaction_info,transaction_event_code}' and o.valuta=p.valuta)
), campi as (
  select transaction_id, codice_evento, valuta, stato, dati_api->'transaction_info' i from eventi
)
select transaction_id, codice_evento, valuta, (i#>>'{transaction_amount,value}')::numeric lordo,
       i->>'paypal_reference_id' riferimento, i->>'paypal_reference_id_type' tipo_riferimento,
       nullif(trim(i->>'bank_reference_id'),'') riferimento_banca, nullif(trim(i->>'invoice_id'),'') numero_fattura,
       (i->>'transaction_initiation_date')::timestamptz::date data
from campi where transaction_id=i->>'transaction_id' and codice_evento=i->>'transaction_event_code'
  and valuta=i#>>'{transaction_amount,currency_code}' and stato='S' and i->>'transaction_status'='S'
  and i#>>'{transaction_amount,value}' ~ '^-?[0-9]+([.][0-9]+)?$';

create view public.paypal_riscontri_certi with (security_invoker=true) as
with eventi as materialized (select * from public.paypal_eventi_documentati),
candidati as (
  select p.transaction_id pagamento_id,g.transaction_id finanziamento_id,
         case when g.codice_evento='T0300' then 'conto' else 'carta' end mezzo,
         p.valuta valuta_pagamento,g.valuta valuta_fondi,p.lordo importo_pagamento,g.lordo importo_fondi,
         p.numero_fattura,g.data data_fondi,g.riferimento_banca,
         count(*) over(partition by p.transaction_id) n_pagamenti,
         count(*) over(partition by g.transaction_id) n_fondi
  from eventi p join eventi g on g.tipo_riferimento='TXN' and g.riferimento=p.transaction_id
    and g.transaction_id<>p.transaction_id and g.codice_evento in ('T0300','T0700') and g.lordo>0
  where p.codice_evento in ('T0003','T0006') and p.lordo<0
    and not exists(select 1 from eventi rev where rev.tipo_riferimento='TXN' and rev.riferimento in (p.transaction_id,g.transaction_id)
      and rev.codice_evento like 'T11%')
    and ((p.valuta=g.valuta and -p.lordo=g.lordo)
      or (p.valuta<>g.valuta and
        (select count(*) from eventi x where x.tipo_riferimento='TXN' and x.riferimento=p.transaction_id and x.codice_evento='T0200')=2 and
        exists(select 1 from eventi x where x.tipo_riferimento='TXN' and x.riferimento=p.transaction_id and x.codice_evento='T0200' and x.valuta=p.valuta and x.lordo=-p.lordo) and
        exists(select 1 from eventi x where x.tipo_riferimento='TXN' and x.riferimento=p.transaction_id and x.codice_evento='T0200' and x.valuta=g.valuta and x.lordo=-g.lordo)))
), fondi as (select * from candidati where n_pagamenti=1 and n_fondi=1),
banca as (
  select f.finanziamento_id, m.id, count(*) over(partition by f.finanziamento_id) n_f,
         count(*) over(partition by m.id) n_b
  from fondi f join public.movimenti_banca m on m.importo=-f.importo_fondi
    and m.data_contabile between f.data_fondi-1 and f.data_fondi+14 and m.descrizione ~* 'paypal'
    -- Il conto EUR BPM è identificato anche nell'estratto. Il mandato SEPA ricorrente non identifica una transazione.
    and m.conto_id='5321b1ef-797c-4d08-a05a-6e1a7e4b2738'::uuid
  join public.estratti e on e.id=m.estratto_id and e.sostituito_il is null
  where f.mezzo='conto' and f.valuta_fondi='EUR'
    and exists (select 1 from regexp_split_to_table(upper(m.descrizione),'[^A-Z0-9]+') token
      where token=upper(f.finanziamento_id) or (length(f.riferimento_banca)>=8 and token=upper(f.riferimento_banca)
      and (select count(*) from eventi z where z.riferimento_banca=f.riferimento_banca and z.codice_evento='T0300')=1))
)
select f.pagamento_id,f.finanziamento_id,b.id movimento_id,f.mezzo,f.valuta_pagamento,f.valuta_fondi,
       f.importo_pagamento,f.importo_fondi,f.numero_fattura,f.data_fondi
from fondi f left join banca b on b.finanziamento_id=f.finanziamento_id and b.n_f=1 and b.n_b=1;

revoke all on public.paypal_eventi_documentati,public.paypal_riscontri_certi from public,anon,authenticated;
grant select on public.paypal_eventi_documentati,public.paypal_riscontri_certi to authenticated, service_role;

create or replace function public.aggancia_paypal_banca() returns integer language plpgsql security definer set search_path='' as $$
declare n integer;
begin
  if coalesce(auth.role(),'')='anon' or (auth.role()='authenticated' and not public.ammesso()) then raise exception 'non autorizzato'; end if;
  perform pg_advisory_xact_lock(hashtext('public.paypal_abbinamenti_documentati'));
  update public.paypal_movimenti g set movimento_banca_id=r.movimento_id
  from public.paypal_riscontri_certi r where r.movimento_id is not null and g.transaction_id=r.finanziamento_id
    and g.valuta=r.valuta_fondi and g.lordo=r.importo_fondi and g.movimento_banca_id is null
    and not exists(select 1 from public.paypal_movimenti altro where altro.movimento_banca_id=r.movimento_id);
  get diagnostics n=row_count; return n;
end $$;
revoke all on function public.aggancia_paypal_banca() from public,anon;
grant execute on function public.aggancia_paypal_banca() to authenticated,service_role;

create or replace function public.dopo_paypal_api() returns integer language plpgsql security definer set search_path='' as $$
declare n integer;
begin
  perform pg_advisory_xact_lock(hashtext('public.paypal_abbinamenti_documentati'));
  update public.paypal_movimenti p set finanziamento_id=r.finanziamento_id,finanziamento=r.mezzo
  from public.paypal_riscontri_certi r join public.paypal_movimenti g on g.transaction_id=r.finanziamento_id
    and g.valuta=r.valuta_fondi and g.lordo=r.importo_fondi
  where p.transaction_id=r.pagamento_id and p.valuta=r.valuta_pagamento and p.lordo=r.importo_pagamento
    and p.finanziamento_id is null and p.finanziamento is null
    and not exists(select 1 from public.paypal_movimenti altro where altro.finanziamento_id=r.finanziamento_id);
  get diagnostics n=row_count;
  perform public.aggancia_paypal_banca(); perform public.aggancia_fatture_estere(); perform public.avvisi_fatture_estere();
  return n;
end $$;

create or replace function public.banca_collega_paypal() returns integer language plpgsql security definer set search_path='' as $$
declare n integer;
begin
  if coalesce(auth.role(),'')='anon' or (auth.role()='authenticated' and not public.ammesso()) then raise exception 'non autorizzato'; end if;
  perform pg_advisory_xact_lock(hashtext('public.paypal_abbinamenti_documentati'));
  lock table public.banca_collegamenti in share row exclusive mode;
  with candidati as (
    select c.id,r.*,count(*) over(partition by c.id) n_fatture,count(*) over(partition by r.movimento_id) n_movimenti
    from public.paypal_riscontri_certi r join public.paypal_movimenti p on p.transaction_id=r.pagamento_id
      and p.lordo=r.importo_pagamento and p.valuta=r.valuta_pagamento
    join public.fatture f on r.numero_fattura=f.numero and length(trim(f.numero))>=4 and f.divisa=r.valuta_pagamento
    join public.fatture_pagamento_controllo c on c.id=f.id and c.dovuto=-r.importo_pagamento
      and lower(trim(c.denominazione))=lower(trim(p.controparte))
    where r.movimento_id is not null and r.valuta_pagamento='EUR' and r.valuta_fondi='EUR'
      and p.data between f.data-5 and f.data+90
  )
  insert into public.banca_collegamenti(fonte,movimento_id,fattura_id,importo,esito,motivo)
  select 'banca',r.movimento_id,r.id,-r.importo_pagamento,'automatico',
         'PayPal: fattura '||r.numero_fattura||', transazione '||r.pagamento_id||', provvista '||r.finanziamento_id||', riferimento bancario verificato.'
  from candidati r join public.fatture_pagamento_controllo c on c.id=r.id
  where r.n_fatture=1 and r.n_movimenti=1 and c.stato='banca_da_collegare' and c.metodo='banca'
    and not exists(select 1 from public.banca_collegamenti b where b.annullato_il is null and (b.fattura_id=r.id or b.movimento_id=r.movimento_id))
    and not exists(select 1 from public.fatture_estere e where e.paypal_id=r.pagamento_id or e.movimento_id=r.movimento_id);
  get diagnostics n=row_count; return n;
end $$;
CREATE OR REPLACE FUNCTION public.aggancia_fatture_estere()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare n int;
begin
  if coalesce(auth.role(), '') = 'anon' then raise exception 'non autorizzato'; elsif coalesce(auth.role(), '') = 'authenticated' and not public.ammesso() then raise exception 'non autorizzato'; end if;
  perform pg_advisory_xact_lock(hashtext('public.aggancia_fatture_estere'));
  -- Le congetture per importo o nome restano fuori dalle conferme automatiche.
  with candidati as (
    select f.documento_id, p.transaction_id,
           count(*) over (partition by f.documento_id) as per_fattura,
           count(*) over (partition by p.transaction_id) as per_pagamento
    from public.fatture_estere f
    join public.paypal_movimenti p on p.valuta = f.valuta and p.lordo = -f.totale
      and p.dati_api #>> '{transaction_info,transaction_status}' = 'S'
      and lower(p.dati_api #>> '{transaction_info,invoice_id}') = lower(trim(f.numero))
      and lower(trim(p.controparte)) = lower(trim(f.fornitore))
      and p.data between f.data - 45 and f.data + 90
    where length(trim(f.numero)) >= 4 and f.totale > 0
      and num_nonnulls(f.paypal_id,f.movimento_id,f.estratto_carta_id,f.movimento_sumup_codice,f.resoconto_commissioni_id) = 0
      and not exists (select 1 from public.fatture_estere altra where altra.paypal_id=p.transaction_id)
  )
  update public.fatture_estere f set paypal_id=c.transaction_id from candidati c
  where f.documento_id=c.documento_id and c.per_fattura=1 and c.per_pagamento=1;
  get diagnostics n = row_count;
  -- Il testo libero dell'estratto, anche con una somma vicina, richiede un riscontro documentale.
  with esiti as (select f.documento_id, case
      when f.estratto_carta_id is not null then 'Pagata con carta, riga ' || f.estratto_carta_riga || ' dell’estratto'
      when f.movimento_sumup_codice is not null then 'Pagata con carta SumUp, transazione ' || f.movimento_sumup_codice
      when f.resoconto_commissioni_id is not null then 'Commissioni trattenute sui versamenti, verificate nel resoconto mensile'
      when f.paypal_id is not null then (
        select 'pagata con PayPal il ' || to_char(p.data, 'DD/MM/YYYY') || ' (' || p.transaction_id || ')'
          || case
               when q.mezzo = 'conto' and q.movimento_id is not null then
                 ', addebitata in banca il ' || (select to_char(m.data_contabile, 'DD/MM/YYYY') || ' (' || co.banca || ')'
                   from public.movimenti_banca m join public.conti co on co.id = m.conto_id where m.id = q.movimento_id)
               when q.mezzo = 'conto' then ', con addebito sul conto: movimento in banca non ancora trovato'
               when q.mezzo = 'carta' then ', con la carta collegata a PayPal: si chiude con l''estratto della carta'
               when q.pagamento_id is null then ', provvista da verificare'
               else ''
             end
        from public.paypal_movimenti p left join public.paypal_riscontri_certi q on q.pagamento_id = p.transaction_id
        where p.transaction_id = f.paypal_id)
      when f.movimento_id is not null then (select 'addebito in banca del ' || to_char(m.data_contabile, 'DD/MM/YYYY') || ' (' || co.banca || ')'
                                              || case when -m.importo > f.totale then ', con ' || replace(to_char(-m.importo - f.totale, 'FM9990.00'), '.', ',') || ' € di commissioni' else '' end
                                            from public.movimenti_banca m join public.conti co on co.id = m.conto_id where m.id = f.movimento_id)
      when f.metodo_letto = 'trattenuta sui versamenti' then 'trattenuta dal fornitore sui versamenti: nessun pagamento da cercare in banca'
      when f.metodo_letto = 'PayPal' then 'PayPal indicato nel documento, transazione da verificare'
      when f.metodo_letto = 'eBay' then 'eBay indicato nel documento, transazione da verificare'
      when f.metodo_letto = 'carta' then 'Carta indicata nel documento, movimento da verificare'
      when f.metodo_letto = 'addebito automatico' then 'addebito automatico: movimento in banca non trovato'
      else 'pagamento non trovato: banca, carta o PayPal'
    end as pagamento from public.fatture_estere f)
  update public.fatture_estere f set pagamento=e.pagamento from esiti e
  where e.documento_id=f.documento_id and f.pagamento is distinct from e.pagamento;
  return n;
end $function$
;
