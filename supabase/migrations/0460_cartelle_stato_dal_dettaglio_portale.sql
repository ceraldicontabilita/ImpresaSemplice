-- Stato delle cartelle letto anche dal «dettaglio della cartella» del portale della riscossione (titolare, 20/11/2026)
-- Caso: ritenute 1001 di dicembre 2019 nella cartella 071 2024 00571434 49, rateizzata e pagata per intero, ma senza
-- ricevuta in archivio: la pagina la dava come «In cartella» (aperta).
-- cartelle_stato ora legge dall'ultimo dettaglio del portale carico, importo già pagato, sgravio e totale residuo
-- (nel testo il valore sta PRIMA dell'etichetta). Li usa solo se si leggono tutti e quattro (oggi 2 cartelle: le altre
-- hanno un disegno diverso). pagata = ricevuta, o residuo zero in una lettura, o pagato + sgravato >= carico.
-- Colonne nuove in fondo a cartelle_stato e cartelle_righe_tributi: pagato_portale, sgravio_portale, residuo_portale,
-- data_portale, rateizzata. Già applicato sul database (migrazione cartelle_stato_dal_dettaglio_portale).

create or replace view public.cartelle_stato with (security_invoker = true) as
with base as (
  select l.numero_atto as numero_cartella,
         max(l.ente_creditore) filter (where l.sottotipo = 'cartella_pagamento') as ente_creditore,
         max(l.importo_totale) filter (where l.sottotipo = 'cartella_pagamento') as importo_cartella,
         max(l.data_notifica) as data_notifica,
         (bool_or(l.sottotipo = 'ricevuta_pagamento_ader') or bool_or(l.importo_residuo = 0)) as chiusa_letture,
         max(l.data_atto) filter (where l.sottotipo = 'ricevuta_pagamento_ader') as data_pagamento,
         max(l.importo_totale) filter (where l.sottotipo = 'ricevuta_pagamento_ader') as importo_pagato,
         (array_agg(l.documento_id order by (l.sottotipo = 'cartella_pagamento') desc, l.documento_id))[1] as documento_id,
         bool_or(l.sottotipo = 'ricevuta_pagamento_ader') as ha_ricevuta
    from public.letture_riscossione l
   where l.numero_atto is not null
   group by l.numero_atto
  having bool_or(l.sottotipo = 'cartella_pagamento')
), portale as (
  select distinct on (l.numero_atto) l.numero_atto, l.data_atto,
         public.importo_it((regexp_match(x.t, '(\d[\d.]*,\d{2}) Carico ?affidato'))[1]) as carico,
         public.importo_it((regexp_match(x.t, '(\d[\d.]*,\d{2}) pagato Importo già'))[1]) as pagato,
         public.importo_it((regexp_match(x.t, '(\d[\d.]*,\d{2}) Importo ?oggetto di sgravio'))[1]) as sgravio,
         public.importo_it((regexp_match(x.t, '(\d[\d.]*,\d{2}) Totale residuo'))[1]) as residuo,
         ((regexp_match(x.t, '(Si|No) Rateiz'))[1] = 'Si') as rateizzata
    from public.letture_riscossione l
    join public.documenti_testo t on t.documento_id = l.documento_id
    cross join lateral (select regexp_replace(t.testo, '\s+', ' ', 'g') as t) x
   where l.sottotipo = 'dettaglio_cartella' and l.numero_atto is not null
   order by l.numero_atto, l.data_atto desc nulls last, l.documento_id
)
select b.numero_cartella, b.ente_creditore, b.importo_cartella, b.data_notifica,
       (b.chiusa_letture or coalesce(p.carico is not null and p.pagato is not null and p.sgravio is not null and p.residuo is not null
                                      and p.pagato + p.sgravio >= p.carico, false)) as pagata,
       b.data_pagamento, b.importo_pagato, b.documento_id, b.ha_ricevuta,
       case when p.carico is not null and p.pagato is not null and p.sgravio is not null and p.residuo is not null then p.pagato end as pagato_portale,
       case when p.carico is not null and p.pagato is not null and p.sgravio is not null and p.residuo is not null then p.sgravio end as sgravio_portale,
       case when p.carico is not null and p.pagato is not null and p.sgravio is not null and p.residuo is not null then p.residuo end as residuo_portale,
       case when p.carico is not null and p.pagato is not null and p.sgravio is not null and p.residuo is not null then p.data_atto end as data_portale,
       case when p.carico is not null and p.pagato is not null and p.sgravio is not null and p.residuo is not null then p.rateizzata end as rateizzata
  from base b left join portale p on p.numero_atto = b.numero_cartella;
comment on view public.cartelle_stato is 'Una riga per cartella. pagata = chiusa: c''è la ricevuta, oppure una lettura dice residuo zero, oppure l''ultimo dettaglio del portale dice pagato + sgravato >= carico. I campi *_portale si riempiono solo se il dettaglio del portale si legge per intero (carico, pagato, sgravio, residuo).';

create or replace view public.cartelle_righe_tributi with (security_invoker = true) as
with una as (
  select distinct on (r.numero_cartella) r.numero_cartella, r.documento_id
    from public.cartelle_righe r where r.valida order by r.numero_cartella, r.documento_id
)
select r.numero_cartella, r.riga, r.anno, r.codice as codice_ruolo, r.descrizione, r.importo,
       case r.codice
         when '1001' then array['1001'] when '905A' then array['1001']
         when '914A' then array['3802']
         when '9361' then array['3848', '3847']
         when '1012' then array['1012']
         when '937C' then array['1713', '1712']
         else null end as codici_f24,
       s.ente_creditore, s.importo_cartella, s.data_notifica, s.pagata, s.data_pagamento, s.importo_pagato,
       (select x.drive_id from public.documenti_posizioni x where x.documento_id = r.documento_id order by x.id limit 1) as drive_id,
       s.ha_ricevuta, s.pagato_portale, s.sgravio_portale, s.residuo_portale, s.data_portale, s.rateizzata
  from public.cartelle_righe r
  join una u on u.numero_cartella = r.numero_cartella and u.documento_id = r.documento_id
  join public.cartelle_stato s on s.numero_cartella = r.numero_cartella
 where r.valida;

-- Promemoria 86 (già sul database).
insert into public.promemoria_titolare (argomento, dettaglio, stato, da_riproporre_il)
select 'Cartelle: 0,14 euro rimasti sulla cartella del 770/2020 e una cartella del 2026 ancora aperta (20/11/2026)',
 'Vedi docs/PROMEMORIA_APERTI.md, promemoria 86 (testo completo già sul database).', 'aperto', current_date + 1
where not exists (select 1 from public.promemoria_titolare where argomento like 'Cartelle: 0,14 euro rimasti sulla cartella del 770/2020%');
