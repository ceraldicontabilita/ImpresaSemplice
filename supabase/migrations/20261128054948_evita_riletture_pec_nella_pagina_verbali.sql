-- Riusa i riferimenti ai verbali e la prova PEC selezionata nella stessa lettura.
create or replace view public.verbali_pec_adempimenti
with (security_invoker=true) as
with fonti as (
  select m.message_id, m.oggetto, m.data,
    case
      when m.oggetto ~* '^(consegna|avvenuta consegna|posta certificata: (consegna|avvenuta consegna))' then 'consegnata'
      when m.oggetto ~* 'avvenuta protocollazione' then 'protocollata'
      when m.oggetto ~* '^(accettazione|posta certificata: accettazione)' then 'accettata'
    end stato,
    left(coalesce(m.testo, ''), 2800) corpo
  from public.posta_messaggi m
  where m.mittente ~* 'posta-certificata@'
    and m.oggetto ~* '(dati (del )?conducente|decurtazione punti|punti patente)'
), riferimenti as (
  select f.*,
    regexp_replace(upper(concat_ws(' ', f.oggetto, inviata.oggetto, left(inviata.testo, 1600))),
      '([A-Z]{1,5})[[:space:]/-]+([0-9]{6,})', '\1\2', 'g') testo_identificativi
  from fonti f
  left join public.posta_messaggi inviata on
    lower(trim(both '<>' from inviata.message_id)) = lower(
      substring(f.corpo from '(?i)Identificativo del messaggio:[[:space:]]*<?([^[:space:]<>]+@[^[:space:]<>]+)'))
    and inviata.mittente ilike '%ceraldigroupsrl@legalmail.it%'
  where f.stato is not null
), verbali_riferimenti as materialized (
  select v.numero, coalesce(v.data_notifica, v.data_violazione) data_riferimento,
    regexp_replace(upper(v.numero),'[^A-Z0-9]','','g') numero_normalizzato
  from public.verbali_iter_operativo v
)
select r.message_id, r.oggetto, r.data, r.stato,
  case when corrispondenze.n = 1 then corrispondenze.numero end numero_collegato,
  (regexp_match(r.testo_identificativi, 'VERBALE[[:space:]]+(?:N[.]?[[:space:]]*)?([A-Z]{0,5}[0-9]{6,14})([^A-Z0-9]|$)'))[1] numero_citato
from riferimenti r
left join lateral (
  select count(*) n, min(v.numero) numero
  from (
    select v.numero
    from verbali_riferimenti v
    where length(v.numero_normalizzato) between 7 and 24
      and r.data >= v.data_riferimento
      and r.testo_identificativi ~ ('(^|[^A-Z0-9])' || v.numero_normalizzato || '([^A-Z0-9]|$)')
  ) v
) corrispondenze on true;

create or replace view public.verbali_adempimenti_operativo
with (security_invoker=true) as
with persone as (
  select distinct d.dipendente_id as id,
    (select string_agg(w.parola,' ' order by w.parola)
     from regexp_split_to_table(lower(d.nominativo),'[^[:alnum:]]+') w(parola) where w.parola <> '') chiave_nome
  from public.cedolini d
  where d.dipendente_id is not null
), pec_per_verbale as materialized (
  select distinct on (pe.numero_collegato) pe.numero_collegato, pe.message_id, pe.stato, pe.data
  from public.verbali_pec_adempimenti pe
  where pe.numero_collegato is not null
  order by pe.numero_collegato,
    case pe.stato when 'protocollata' then 0 when 'consegnata' then 1 else 2 end,
    pe.data desc, pe.message_id
), dati as (
  select v.*, hr.id valore_hr, prova.giorno data_prova, prova.somma importo_prova,
    buste.n cedolini_controllati, buste.prova_id prova_busta_id,
    vl.conducente_dichiarato, vl.data_dichiarazione_conducente,
    vl.conducente_dichiarato is not null and v.conducente is not null
      and nomi.dichiarato is distinct from nomi.assegnato as conducente_discordante
  from public.verbali_iter_operativo v
  left join public.verbali_letti vl on vl.documento_id=v.documento_id
  cross join lateral (
    select
      (select string_agg(w.parola,' ' order by w.parola)
       from regexp_split_to_table(lower(vl.conducente_dichiarato),'[^[:alnum:]]+') w(parola) where w.parola <> '') dichiarato,
      (select string_agg(w.parola,' ' order by w.parola)
       from regexp_split_to_table(lower(v.conducente),'[^[:alnum:]]+') w(parola) where w.parola <> '') assegnato
  ) nomi
  left join lateral (
    select (array_agg(p.id))[1] id, count(*) n
    from persone p
    where p.chiave_nome = coalesce(nomi.dichiarato, nomi.assegnato)
      and (nomi.dichiarato is null or nomi.assegnato is null or nomi.dichiarato=nomi.assegnato)
    having count(*) = 1
  ) hr on true
  left join lateral (
    select min(p.data) giorno, min(p.importo) somma
    from (
      select distinct e.data, e.importo
      from jsonb_to_recordset(v.prove_pagamento) e(data date, importo numeric, drive_id text)
      where e.drive_id is not null
        and ((e.data between v.data_notifica and v.data_notifica + 5 and e.importo >= v.importo_5gg)
          or (e.data between v.data_notifica and v.data_notifica + 60 and e.importo >= v.importo_60gg))
    ) p
    having count(*) = 1
  ) prova on true
  left join lateral (
    select count(*) n,
      (array_agg(c.documento_id order by c.anno desc,c.mese desc,c.documento_id) filter (
        where exists (
          select 1 from regexp_split_to_table(t.testo, '[[:cntrl:]]+') r(testo_riga)
          where r.testo_riga ~* '\m(trattenut[ae]|recupero|addebito)\M'
            and r.testo_riga ~* '\m(verbale|multa|sanzione|contravvenzione)\M'
            and regexp_replace(upper(v.numero),'[^A-Z0-9]','','g') ~ '^[A-Z0-9]{7,24}$'
            and regexp_replace(upper(r.testo_riga),'([A-Z]{1,5})[[:space:]/-]+([0-9]{6,})','\1\2','g') ~
                ('(^|[^A-Z0-9])' || regexp_replace(upper(v.numero),'[^A-Z0-9]','','g') || '([^A-Z0-9]|$)')
        )
      ))[1] prova_id
    from public.cedolini c
    join public.documenti_testo t on t.documento_id=c.documento_id
    where c.dipendente_id=hr.id and prova.giorno is not null
      and (c.anno * 12 + c.mese) >= (extract(year from prova.giorno) * 12 + extract(month from prova.giorno))
  ) buste on true
)
select d.numero, d.targa, d.data_violazione, d.data_notifica, d.importo_5gg, d.importo_60gg,
  d.documento_id,d.ente,d.articolo,d.intestatario,d.importo_ruolo,d.drive_id,d.nuovo,d.assegnati,d.conducente,
  d.veicolo_personale,d.prove_pagamento,d.saldo_5gg,d.saldo_60gg,d.alert_5_giorni,d.sanzione_citata,d.punti_citati,
  case
    when d.conducente_discordante then 'conducente_discordante'
    when d.veicolo_personale then 'veicolo_personale'
    when d.prova_busta_id is not null then 'riscontro_cedolino'
    when d.data_prova is null or d.targa is null then 'pagamento_da_verificare'
    when d.valore_hr is null then 'conducente_da_verificare'
    when d.cedolini_controllati=0 then 'cedolini_da_trovare'
    else 'proposta'
  end stato_trattenuta,
  d.cedolini_controllati,
  p.drive_id as prova_cedolino_drive,
  d.data_prova,
  d.importo_prova,
  m.id as promemoria_id,
  m.stato as stato_promemoria,
  coalesce(pec.stato, case when d.punti_citati then 'ricevuta_da_trovare' else 'obbligo_da_verificare' end) stato_punti,
  pec.message_id as punti_message_id, pec.data as punti_data,
  case when d.sanzione_citata then
    substring(regexp_replace(t.testo,'[[:space:]]+',' ','g') from
      '(?i)((?:sanzion[ei] accessor[iea]|sospensione della patente|confisca del veicolo).{0,115})')
  end sanzione_riferimento,
  d.conducente_dichiarato, d.data_dichiarazione_conducente, d.conducente_discordante
from dati d
left join lateral (
  select dp.drive_id from public.documenti_posizioni dp where dp.documento_id=d.prova_busta_id order by dp.id limit 1
) p on true
left join public.documenti_testo t on t.documento_id=d.documento_id
left join pec_per_verbale pec on pec.numero_collegato=d.numero
left join lateral (
  select pr.id, pr.stato from public.promemoria_titolare pr
  where pr.argomento = 'Trattenuta verbale ' || d.numero order by pr.id desc limit 1
) m on true;
