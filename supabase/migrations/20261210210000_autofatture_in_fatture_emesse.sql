-- Autofatture (TD17/TD18/TD19) nella pagina Fatture emesse.
-- Le autofatture le emette Ceraldi Group, ma l'XML dello SdI ha la società come cessionario:
-- per questo arrivano dal portale tra le «ricevute» (fatture.verso = 'ricevuta') e la pagina Fatture emesse,
-- che legge solo fatture_emesse (fatture ai clienti), non le mostrava.
-- Non sono ricavi: restano fuori da corrispettivi, da pagare e partita doppia (già escluse per tipo documento).

-- 1. Collega all'XML dello SdI le autofatture registrate per dichiarazione (stesso numero e tipo).
update public.fatture_estere_autofatture a
set fattura_id = x.id
from public.fatture x
where a.fattura_id is null and a.rimosso_il is null
  and x.tipo_documento in ('TD17', 'TD18', 'TD19')
  and upper(btrim(x.numero)) = upper(btrim(a.numero))
  and not exists (select 1 from public.fatture_estere_autofatture b where b.fattura_id = x.id and b.rimosso_il is null);

-- 2. Elenco unico: autofatture registrate (con o senza XML) + XML di autofatture non ancora registrate.
create or replace view public.fatture_emesse_autofatture with (security_invoker = true) as
select a.id as autofattura_id,
       a.numero, a.data_documento as data, a.inviata_il, a.tipo_documento,
       coalesce(a.fattura_id, x.id) as fattura_id,
       a.fattura_estera_id,
       coalesce(fe.fornitore, x.denominazione_fornitore_xml) as fornitore,
       fe.numero as fattura_estera_numero, fe.data as fattura_estera_data, fe.valuta as fattura_estera_valuta, fe.totale as fattura_estera_totale,
       x.imponibile, x.imposta, x.totale,
       c.stato_autofattura,
       case when coalesce(a.fattura_id, x.id) is null then 'XML da caricare' else 'XML dello SdI' end as stato_xml
from public.fatture_estere_autofatture a
left join public.fatture x on x.id = a.fattura_id
  or (a.fattura_id is null and x.tipo_documento in ('TD17', 'TD18', 'TD19') and upper(btrim(x.numero)) = upper(btrim(a.numero)))
left join public.fatture_estere fe on fe.documento_id = a.fattura_estera_id
left join public.fatture_estere_autofattura_controllo c on c.autofattura_id = a.id
where a.rimosso_il is null
union all
select null, l.numero, l.data, null, l.tipo_documento, l.fattura_id, null, l.controparte,
       null, null, null, null, x.imponibile, x.imposta, x.totale, 'da collegare alla fattura estera', 'XML dello SdI'
from public.fatture_estere_autofatture_sdi_libere l
join public.fatture x on x.id = l.fattura_id
where l.data >= date '2026-01-01';
grant select on public.fatture_emesse_autofatture to authenticated;
