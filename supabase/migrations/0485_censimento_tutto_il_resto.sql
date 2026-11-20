-- Censimento di tutti i documenti (titolare, 20/11/2026: «censisci i 6.247»).
-- 1) 6.237 duplicati scartati (stesso contenuto già letto in un altro file): censiti senza cartella, non approvati.
-- 2) 8 fatture XML e 1 estratto conto letti ma senza posizione su Drive: censiti dai dati letti, senza cartella di destinazione.
-- 3) 1 PDF senza testo: «da leggere».
-- Dopo: nessun documento senza censimento; approvazioni invariate (18.994); nessuno spostamento.

insert into public.censimento_contenuto (documento_id, tipo_contenuto, cartella, nome_nuovo, data_documento, coerente, nota, categoria_vista, censito_il, approvato_il)
select d.id, 'Duplicato scartato (' || d.tipo || ')', null, null, null, null,
       'duplicato: ' || coalesce(d.motivo, 'motivo non scritto'), d.categoria, now(), null
  from public.documenti d
 where d.esito_lettura = 'scartato'
   and not exists (select 1 from public.censimento_contenuto c where c.documento_id = d.id)
on conflict (documento_id) do nothing;

insert into public.censimento_contenuto (documento_id, tipo_contenuto, cartella, nome_nuovo, data_documento, coerente, nota, categoria_vista, censito_il, approvato_il)
select x.id,
       case when x.nota_credito then 'Nota di credito ' else 'Fattura ' end || case when x.verso = 'emessa' then 'emessa' else 'ricevuta' end,
       '01 Fatture/' || case when x.verso = 'emessa' then 'Emesse/' else 'Ricevute/' end || extract(year from x.data)::int,
       public.nome_pulito(case when x.nota_credito then 'Nota di credito ' else 'Fattura ' end || case when x.verso = 'emessa' then 'emessa' else 'ricevuta' end
         || ' ' || x.data || ' n. ' || coalesce(x.numero, '?') || ' - ' || coalesce(x.denominazione, 'soggetto non letto') || ' - ' || coalesce(public.euro_testo(x.totale), '?') || ' EUR'
         || case when x.quante > 1 then ' (lotto di ' || x.quante || ')' else '' end) || ' [' || left(x.sha256, 6) || ']' || lower(coalesce(substring(x.nome from '(\.[A-Za-z0-9]{2,5}(\.p7m)?)$'), '.xml')),
       x.data, true, 'censito dai dati della fattura (file senza posizione su Drive)', null, now(), null
  from (
    select distinct on (d.id) d.id, d.sha256, d.nome_file nome, f.verso, f.data, f.numero, f.totale, f.nota_credito, s.denominazione,
           (select count(*) from public.fatture g where g.documento_id = d.id) quante
      from public.documenti d
      join public.fatture f on f.documento_id = d.id
      left join public.soggetti s on s.id = f.soggetto_id
     where d.tipo = 'fattura_xml' and d.esito_lettura = 'letto'
       and not exists (select 1 from public.documenti_posizioni p where p.documento_id = d.id)
       and not exists (select 1 from public.censimento_contenuto c where c.documento_id = d.id)
     order by d.id, f.data, f.indice_corpo
  ) x
on conflict (documento_id) do nothing;

insert into public.censimento_contenuto (documento_id, tipo_contenuto, cartella, nome_nuovo, data_documento, coerente, nota, categoria_vista, censito_il, approvato_il)
select d.id, 'Estratto conto bancario', '03 Banca e pagamenti/Estratti conto/' || min(co.banca) || ' ' || right(min(co.iban), 4),
       null, max(e.data_fine), true, 'censito dai dati dell''estratto (file senza posizione su Drive)', d.categoria, now(), null
  from public.documenti d
  join public.estratti e on e.documento_id = d.id
  join public.conti co on co.id = e.conto_id
 where d.tipo = 'estratto_conto' and d.esito_lettura = 'letto'
   and not exists (select 1 from public.documenti_posizioni p where p.documento_id = d.id)
   and not exists (select 1 from public.censimento_contenuto c where c.documento_id = d.id)
 group by d.id, d.categoria
on conflict (documento_id) do nothing;

insert into public.censimento_contenuto (documento_id, tipo_contenuto, cartella, nome_nuovo, data_documento, coerente, nota, categoria_vista, censito_il, approvato_il)
select d.id, 'Da leggere (senza testo)', null, null, null, null,
       'da leggere: nessun testo estratto, va guardato come immagine; file senza posizione su Drive', d.categoria, now(), null
  from public.documenti d
 where d.esito_lettura = 'conservato' and d.tipo = 'da_classificare' and d.categoria is null and d.guardato_il is null
   and not exists (select 1 from public.censimento_contenuto c where c.documento_id = d.id)
on conflict (documento_id) do nothing;
