-- Contenuto dei file .p7m senza XML gemello: fatture lette con carica_fattura_xml (9 nuove, 1 già presente, 2 non intestate alla società),
-- PDF firmati e bilanci XBRL salvati come documenti (da classificare) con il testo, collegati al file .p7m di Drive.
insert into public.documenti (sha256, tipo, nome_file, mime, dimensione, letto_il, esito_lettura, motivo)
select distinct on (e.sha256) e.sha256, 'da_classificare', replace(e.nome, '.p7m', ''),
  case e.contenuto when 'pdf' then 'application/pdf' else 'application/xml' end, e.lunghezza, now(), 'conservato',
  case when coalesce(e.testo, '') <> '' then 'conservato con testo e riferimenti: tipo da riconoscere (contenuto di un file firmato .p7m)'
       else 'conservato senza testo (contenuto di un file firmato .p7m)' end
from public.p7m_estratti e
where e.contenuto in ('pdf', 'bilancio xbrl') and e.sha256 is not null and e.errore is null
  and not exists (select 1 from public.documenti d where d.sha256 = e.sha256)
order by e.sha256, e.drive_id;
insert into public.documenti_testo (documento_id, testo)
select distinct on (d.id) d.id, e.testo from public.p7m_estratti e join public.documenti d on d.sha256 = e.sha256
where e.contenuto in ('pdf', 'bilancio xbrl') and coalesce(e.testo, '') <> ''
  and not exists (select 1 from public.documenti_testo t where t.documento_id = d.id)
order by d.id, e.drive_id;
insert into public.documenti_posizioni (documento_id, drive_id, percorso)
select d.id, e.drive_id, i.parent_id from public.p7m_estratti e join public.documenti d on d.sha256 = e.sha256
join public.drive_inventario i on i.drive_id = e.drive_id
where e.contenuto in ('pdf', 'bilancio xbrl') and e.errore is null
on conflict (drive_id) do nothing;
