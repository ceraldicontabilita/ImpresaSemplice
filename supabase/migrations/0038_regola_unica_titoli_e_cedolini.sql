-- Regola unica per tutti i lettori (richiesta del titolare, 12/11/2026):
--  1. ogni documento letto va nella sua cartella; ogni documento non letto prende davanti al nome il motivo;
--  2. il titolo vale per F24, cedolini, estratti conto, fatture e scansioni, non solo per gli F24.
-- Censimento del 12/11/2026: 14.839 documenti conservati senza categoria. 7.129 sono cedolini che aspettavano
-- il lettore dei cedolini: il suo giro non era più in programma (nessun giro dall'11/11 alle 11:06).
-- Qui: il lettore dei cedolini torna a girare, a blocchi; i fogli presenze prendono la loro categoria.
--  3. (titolare, 12/11/2026) i file metadato delle fatture e le fatture di cortesia vanno eliminati: il gestionale
--     non cancella mai, li porta in «Copie da eliminare/File metadato» e «Copie da eliminare/Fatture di cortesia».
--     Una copia di cortesia si elimina solo se la sua fattura XML è già letta; altrimenti resta, con il titolo
--     «CORTESIA SENZA XML», perché potrebbe essere l'unica copia.

-- Titolo dal motivo, per tutti i lettori. Null = nessun titolo (documento letto, copia, o solo da riconoscere).
create or replace function public.titolo_anomalia(p_motivo text) returns text
language sql immutable set search_path = '' as $$
  select case
    when p_motivo is null then null
    when p_motivo ~ 'nessuna riga tributo' then 'RIGHE MANCANTI'
    when p_motivo ~ 'non distinguibile' then 'DEBITO O CREDITO NON CHIARO'
    when p_motivo ~ 'non quadra' then 'NON QUADRA'
    when p_motivo ~ 'saldo finale non letto' then 'SALDO NON LETTO'
    when p_motivo ~ 'data del versamento non letta' then 'DATA NON LETTA'
    when p_motivo ~ 'IBAN non letto' then 'IBAN NON LETTO'
    when p_motivo ~ 'più dipendenti nello stesso PDF' then 'DA DIVIDERE PER DIPENDENTE'
    when p_motivo ~ 'codice fiscale non letto' then 'CODICE FISCALE NON LETTO'
    when p_motivo ~ 'mese non letto' then 'MESE NON LETTO'
    when p_motivo ~ 'PDF senza testo leggibile' then 'SCANSIONE SENZA TESTO'
    when p_motivo ~ 'non intestata alla società' then 'FATTURA NON DELLA SOCIETÀ'
    when p_motivo ~ 'copia di cortesia: fattura XML non trovata' then 'CORTESIA SENZA XML'
    when p_motivo ~ ' non letto:' then 'NON LETTO'
  end
$$;

create or replace view public.drive_da_spostare as
with azienda as (
  select codice_fiscale as cf from public.f24 where fonte like 'quietanza%' and codice_fiscale is not null
  group by codice_fiscale order by count(*) desc limit 1
), f as (
  select 'xml'::text as coda, drive_id, nome, esito, tentativi_spostamento, spostato_il, spostato_in, titolo
  from public.drive_file where stato = 'fatto' and spostato_il is null and tentativi_spostamento < 3
  union all
  select 'pdf'::text, x.drive_id, x.nome, x.esito, x.tentativi_spostamento, x.spostato_il, x.spostato_in, x.titolo
  from public.drive_pdf x
  where x.stato = 'fatto' and x.tentativi_spostamento < 3
    and (x.spostato_il is null or x.titolo is not null
         or x.drive_id in (select p.drive_id from public.documenti_posizioni p join public.documenti doc on doc.id = p.documento_id
                           where doc.esito_lettura = 'conservato' and public.titolo_anomalia(doc.motivo) is not null))
), d as (
  select f.coda, f.drive_id, f.nome, f.esito, f.tentativi_spostamento, f.spostato_il, f.spostato_in, f.titolo as titolo_messo,
         doc.id as documento_id, doc.tipo, doc.esito_lettura, doc.categoria, doc.anno_riferimento, doc.motivo,
         (select min(p2.id) from public.documenti_posizioni p2 where p2.documento_id = doc.id) = p.id as originale,
         case when doc.esito_lettura = 'conservato' then public.titolo_anomalia(doc.motivo) end as anomalia
  from f
  join public.documenti_posizioni p on p.drive_id = f.drive_id
  join public.documenti doc on doc.id = p.documento_id
), dest as (
  select d.coda, d.drive_id, d.nome, d.documento_id, d.tentativi_spostamento, d.spostato_il,
    case
      when d.spostato_il is not null then d.spostato_in   -- già al suo posto: resta lì, cambia solo il nome
      when d.esito = any (array['copia', 'gia_presente']) or not d.originale then 'Copie da eliminare/Copie identiche'
      when d.esito_lettura = 'scartato' then 'Copie da eliminare/Stesso documento, file diverso'
      -- da eliminare per decisione del titolare (12/11/2026): file metadato delle fatture e copie di cortesia già lette come XML
      when d.esito_lettura = 'conservato' and d.motivo ~ 'tipo: (metadatiFattura|FileMetadati)\)' then 'Copie da eliminare/File metadato'
      when d.esito_lettura = 'conservato' and d.categoria = 'Copia di cortesia' then 'Copie da eliminare/Fatture di cortesia'
      when d.esito_lettura = 'letto' and d.tipo = 'fattura_xml' then (
        select case when min(fa.verso) = 'emessa' then 'Fatture emesse/' else 'Fatture ricevute/' end || extract(year from min(fa.data))::integer
        from public.fatture fa where fa.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'corrispettivo_xml' then (
        select 'Corrispettivi/' || extract(year from c.data)::integer from public.corrispettivi c where c.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'estratto_conto' then (
        select (('Estratti conto/' || min(co.banca)) || ' ') || right(min(co.iban), 4)
        from public.estratti e join public.conti co on co.id = e.conto_id where e.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'f24' and d.categoria = 'F24 - modelli'
           and not exists (select 1 from public.f24_modelli m where m.documento_id = d.documento_id and m.codice_fiscale = (select cf from azienda)) then
        'File personali/F24 modelli/' || coalesce(d.anno_riferimento::text, 'senza anno')
      when d.esito_lettura = 'letto' and d.tipo = 'f24' and d.categoria = 'F24 - modelli' then
        'F24/Modelli/' || coalesce(d.anno_riferimento::text, 'senza anno')
      when d.esito_lettura = 'letto' and d.tipo = 'f24' then (
        select 'F24/' || extract(year from min(x.data_versamento))::integer from public.f24 x where x.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'cedolino' then (
        select 'Personale/Cedolini/' || min(c.anno) from public.cedolini c where c.documento_id = d.documento_id)
      when d.esito_lettura = 'letto' and d.tipo = 'dichiarazione_770' then 'Dichiarazioni/770/' || d.anno_riferimento
      when d.tipo = 'cedolino_pregresso' then 'Copie da eliminare/Cedolini precedenti al 2023'
      when d.esito_lettura = 'conservato' and d.tipo = 'estratto_conto' then 'Conservati da classificare/Estratti che non quadrano'
      when d.esito_lettura = 'conservato' and d.tipo = 'corrispettivo_xml' then 'Conservati da classificare/Corrispettivi non letti'
      when d.esito_lettura = 'conservato' and d.coda = 'xml' then 'Conservati da classificare/XML'
      when d.esito_lettura = 'conservato' and d.categoria = 'altro' then 'Conservati da classificare/PDF'
      when d.esito_lettura = 'conservato' and d.categoria is not null then ('Documenti/' || d.categoria) || coalesce('/' || d.anno_riferimento, '')
      else null
    end as destinazione,
    -- nome che il file deve avere: con il motivo davanti se non è stato letto, altrimenti il suo nome
    case when d.coda = 'pdf' and d.originale and not (d.esito = any (array['copia', 'gia_presente']))
              and coalesce(d.anomalia || ' - ', '') || d.nome <> coalesce(d.titolo_messo, d.nome)
         then coalesce(d.anomalia || ' - ', '') || d.nome end as titolo
  from d
)
select coda, drive_id, nome, documento_id, destinazione, tentativi_spostamento, titolo
from dest
where (spostato_il is null and destinazione is not null) or titolo is not null;

-- Lettore dei cedolini a blocchi di 500 (prima leggeva tutta la coda in un colpo solo). Stessa lettura di prima.
create or replace function public.leggi_cedolini() returns integer
language plpgsql security definer set search_path = '' as $$
declare d uuid; n int := 0; esito text;
begin
  for d in select doc.id from public.documenti doc join public.documenti_testo t on t.documento_id = doc.id
           where doc.tipo = 'da_classificare' and doc.esito_lettura = 'conservato'
             and (left(t.testo, 400) ~* 'LIBRO UNICO DEL LAVORO|BOLLO ISTITUTO|Autorizzazione numerazione unitaria'
                  or (t.testo ~ 'ZUCCHETTI' and t.testo ~ 'PERIODO DI RIFERIMENTO|PERIODOsDIsRETRIBUZIONE'))
             and (doc.motivo is null or doc.motivo not like 'cedolino:%')
           limit 500
  loop
    esito := public.carica_cedolino(d);
    if esito like 'cedolino %' then n := n + 1;
    elsif esito <> 'già letto' then
      -- non letto (per esempio più dipendenti nello stesso PDF): si annota e non si riprova a ogni giro;
      -- il foglio presenze non è un'anomalia: è un altro documento e va nella sua cartella
      update public.documenti set motivo = 'cedolino: ' || esito,
        categoria = case when esito like 'solo foglio presenze%' then coalesce(categoria, 'Personale - presenze') else categoria end
      where id = d;
    end if;
  end loop;
  return n;
end $$;
revoke execute on function public.leggi_cedolini() from public, anon, authenticated;
select cron.schedule('leggi-cedolini', '* * * * *', $$select public.leggi_cedolini()$$);

-- I fogli presenze già trovati vanno in «Documenti/Personale - presenze».
update public.documenti set categoria = 'Personale - presenze'
where categoria is null and esito_lettura = 'conservato' and motivo like 'cedolino: solo foglio presenze%';

-- Copie di cortesia: PDF che dichiara di essere la copia di una fattura elettronica.
--  - se la fattura XML con lo stesso nome è già letta: categoria «Copia di cortesia» (va in Copie da eliminare);
--  - altrimenti resta conservata con il motivo, e si ricontrolla a ogni giro: quando l'XML arriva, passa tra le copie.
create function public.riconosci_cortesia() returns integer
language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  with c as (
    select d.id, exists (select 1 from public.documenti f where f.tipo = 'fattura_xml' and f.esito_lettura = 'letto'
                         and f.nome_file = substring(d.nome_file from '^(.+?\.xml(?:\.p7m)?)')) as xml_letto
    from public.documenti d join public.documenti_testo t on t.documento_id = d.id
    where d.esito_lettura = 'conservato' and d.tipo = 'da_classificare'
      and (d.categoria is null or d.categoria = 'Fatture - copie di cortesia senza XML')
      and (d.motivo like 'conservato con testo%' or d.motivo like 'copia di cortesia:%')
      and left(t.testo, 8000) ~* 'copia analogica|(fattura|copia) di cortesia|privo di valenza fiscale'
  ), u as (
    update public.documenti d set
      categoria = case when c.xml_letto then 'Copia di cortesia' else 'Fatture - copie di cortesia senza XML' end,
      motivo = case when c.xml_letto then 'copia di cortesia: la fattura XML è già letta, da eliminare' else 'copia di cortesia: fattura XML non trovata nel gestionale' end
    from c where c.id = d.id and d.categoria is distinct from (case when c.xml_letto then 'Copia di cortesia' else 'Fatture - copie di cortesia senza XML' end)
    returning d.id
  )
  select count(*) into n from u;
  -- i file già messi altrove tornano da spostare
  update public.drive_pdf f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
  from public.documenti_posizioni p join public.documenti d on d.id = p.documento_id
  where p.drive_id = f.drive_id and d.categoria = 'Copia di cortesia' and f.spostato_il is not null and f.spostato_in not like 'Copie da eliminare/%';
  return n;
end $$;
revoke execute on function public.riconosci_cortesia() from public, anon, authenticated;
select public.riconosci_cortesia();
select cron.schedule('riconosci-cortesia', '*/5 * * * *', $$select public.riconosci_cortesia()$$);

-- I file metadato già messi in «Conservati da classificare/XML» tornano da spostare (una volta).
update public.drive_file f set spostato_il = null, spostato_in = null, tentativi_spostamento = 0
from public.documenti_posizioni p join public.documenti d on d.id = p.documento_id
where p.drive_id = f.drive_id and d.esito_lettura = 'conservato' and d.motivo ~ 'tipo: (metadatiFattura|FileMetadati)\)'
  and f.spostato_in = 'Conservati da classificare/XML';
