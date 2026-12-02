create or replace view public.noleggi_costi_verificati with (security_invoker = true) as
with identita as (
  select regexp_replace(lower(denominazione), '[[:space:].]+', '', 'g') as nome,
         count(*) as candidati, (array_agg(id))[1] as id
  from public.soggetti
  where nullif(btrim(denominazione), '') is not null
  group by 1
), costi as (
  select x.*, s.id as fornitore_id, s.paese, s.partita_iva, s.denominazione,
         f.candidati, f.id as fattura_id, f.documento_id as fattura_documento_id,
         n.numero as numero_fascicolo, n.documento_id as documento_fascicolo,
         d.sottotipo,
         case when s.partita_iva is not null and f.candidati = 0
                and d.mime in ('application/xml', 'text/xml')
                and t.testo !~* '<!DOCTYPE'
                and xml_is_well_formed_document(t.testo)
              then xmlparse(document t.testo)
         end as contenuto_xml,
         d.sottotipo = 'scheda contabile (impresa ordinaria)'
           and strpos(t.testo, s.partita_iva) > 0
           and strpos(t.testo, x.fattura) > 0 as scheda_contabile
  from public.import_noleggi_costi x
  left join identita i on i.nome = regexp_replace(lower(x.fornitore), '[[:space:].]+', '', 'g') and i.candidati = 1
  left join public.soggetti s on s.id = i.id and nullif(btrim(s.partita_iva), '') is not null
  left join lateral (
    select count(*) as candidati,
           case when count(*) = 1 then (array_agg(fa.id))[1] end as id,
           case when count(*) = 1 then (array_agg(fa.documento_id))[1] end as documento_id
    from public.fatture fa
    where fa.verso = 'ricevuta' and fa.soggetto_id = s.id
      and fa.numero = x.fattura and fa.data = x.data_fattura
  ) f on true
  left join public.noleggi_fatture_targa n
    on n.targa = x.targa and n.numero = x.fattura and n.data = x.data_fattura
  left join public.documenti d on d.id = n.documento_id and f.candidati = 0
  left join public.documenti_testo t on t.documento_id = d.id
), verificati as (
  select x.*, exists (
    select 1
    from xmltable(
      '/*[local-name()="FatturaElettronica"]/*[local-name()="FatturaElettronicaBody"]/*[local-name()="DatiGenerali"]/*[local-name()="DatiGeneraliDocumento"]'
      passing x.contenuto_xml columns
        numero text path '*[local-name()="Numero"]/text()',
        data_fattura text path '*[local-name()="Data"]/text()',
        paese text path '../../../*[local-name()="FatturaElettronicaHeader"]/*[local-name()="CedentePrestatore"]/*[local-name()="DatiAnagrafici"]/*[local-name()="IdFiscaleIVA"]/*[local-name()="IdPaese"]/text()',
        partita_iva text path '../../../*[local-name()="FatturaElettronicaHeader"]/*[local-name()="CedentePrestatore"]/*[local-name()="DatiAnagrafici"]/*[local-name()="IdFiscaleIVA"]/*[local-name()="IdCodice"]/text()'
    ) xml_fattura
    where btrim(xml_fattura.numero) = x.fattura
      and btrim(xml_fattura.data_fattura) = to_char(x.data_fattura, 'YYYY-MM-DD')
      and btrim(xml_fattura.paese) = x.paese
      and btrim(xml_fattura.partita_iva) = x.partita_iva
    having count(*) = 1
  ) as xml_verificato
  from costi x
)
select x.targa, x.categoria, x.data_fattura, x.fattura, x.fornitore, x.voci, x.imponibile, x.iva, x.totale, x.pagata_nel_file, x.provata_in_banca_nel_file,
       case when x.fornitore_id is null then 'fornitore da verificare'
            when x.candidati > 1 then 'pi� fatture compatibili'
            when x.fattura_id is not null then 'fattura in archivio'
            when x.xml_verificato then 'fattura XML originale fuori registro'
            when x.scheda_contabile then 'solo scheda contabile'
            else 'fattura non trovata' end as fattura_da_noi,
       case when c.stato = 'pagata_in_banca' then 'pagata in banca (collegata)'
            when c.stato in ('pagata_dichiarata', 'pagata_differenza_minima') then 'pagata (dichiarata o con differenza minima)'
            when x.fornitore_id is not null and x.candidati <= 1 and x.numero_fascicolo is not null
              and exists (select 1 from public.noleggi_pagamenti p where p.targa = x.targa and x.fattura = any(p.fatture_citate))
              then 'citata da un bonifico'
            else 'nessun pagamento trovato' end as pagamento_da_noi,
       x.fattura_id,
       coalesce(x.fattura_documento_id, case when x.xml_verificato then x.documento_fascicolo end) as fattura_documento_id,
       x.denominazione as fornitore_verificato,
       x.paese || x.partita_iva as partita_iva_fornitore,
       originale.drive_id as fonte_drive_id
from verificati x
left join public.fatture_pagamento_controllo c on c.id = x.fattura_id
left join lateral (
  select p.drive_id
  from public.documenti_posizioni p
  where (x.xml_verificato or x.scheda_contabile) and p.documento_id = x.documento_fascicolo
    and nullif(btrim(p.drive_id), '') is not null
  order by p.id
  limit 1
) originale on true;

insert into public.fonti_dati(chiave, gruppo, dato, arriva_da, si_legge_da, tabelle, viste, pagine, associazione)
values ('noleggi_costi_fatture', 'Noleggi', 'Fattura del costo per targa',
        'Foglio Costi da fatture, registro delle fatture ricevute e fascicolo veicolo',
        'Numero, data e fornitore della fattura. Cedente, numero e data letti nel contenuto degli XML fuori registro.',
        'import_noleggi_costi, soggetti, fatture, noleggi_fatture_targa, documenti, documenti_testo, documenti_posizioni',
        'noleggi_costi_verificati, fatture_pagamento_controllo', '#/s8/costi-dei-noleggi',
        'Unico fornitore in anagrafica con partita IVA, numero e data esatti. Il pagamento usa l''ID fattura. Le schede contabili sono riscontri separati.')
on conflict (chiave) do update set
  gruppo = excluded.gruppo, dato = excluded.dato, arriva_da = excluded.arriva_da, si_legge_da = excluded.si_legge_da,
  tabelle = excluded.tabelle, viste = excluded.viste, pagine = excluded.pagine, associazione = excluded.associazione, aggiornato_il = now();
