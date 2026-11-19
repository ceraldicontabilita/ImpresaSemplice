-- 0419: pagine «Archivio» e «Controlli e consulente» (19/11/2026). Solo viste e una funzione di ricerca: nessun dato nuovo, nessun file toccato.

-- Archivio: tutti i documenti con il tipo letto dal contenuto (categoria/sottotipo) o, per i file strutturati, il tipo di lettura.
create or replace view public.archivio_elenco with (security_invoker = true) as
select d.id as documento_id, d.nome_file,
       coalesce(d.categoria, case d.tipo
         when 'fattura_xml' then 'Fatture elettroniche (XML)' when 'cedolino' then 'Cedolini'
         when 'cedolino_pregresso' then 'Cedolini (anni precedenti)' when 'corrispettivo_xml' then 'Corrispettivi (XML)'
         when 'dichiarazione_770' then 'Modelli 770' when 'estratto_conto' then 'Estratti conto'
         when 'da_classificare' then 'Da classificare' else d.tipo end) as tipo_documento,
       d.sottotipo, d.anno_riferimento, d.dimensione, d.mime, d.esito_lettura, d.letto_il, d.creato_il,
       (select p.drive_id from public.documenti_posizioni p where p.documento_id = d.id order by p.id limit 1) as drive_id
from public.documenti d;

create or replace view public.archivio_tipi with (security_invoker = true) as
select coalesce(d.categoria, case d.tipo
         when 'fattura_xml' then 'Fatture elettroniche (XML)' when 'cedolino' then 'Cedolini'
         when 'cedolino_pregresso' then 'Cedolini (anni precedenti)' when 'corrispettivo_xml' then 'Corrispettivi (XML)'
         when 'dichiarazione_770' then 'Modelli 770' when 'estratto_conto' then 'Estratti conto'
         when 'da_classificare' then 'Da classificare' else d.tipo end) as tipo_documento, count(*) as n
from public.documenti d group by 1;

create or replace view public.archivio_anni with (security_invoker = true) as
select d.anno_riferimento as anno, count(*) as n from public.documenti d where d.anno_riferimento is not null group by 1;

-- ricerca nel testo letto dai PDF (almeno 4 caratteri, al massimo 300 documenti)
create or replace function public.archivio_cerca_testo(q text) returns setof uuid language sql stable security invoker as
$$ select t.documento_id from public.documenti_testo t
   where length(trim(q)) >= 4
     and t.testo ilike '%' || replace(replace(replace(trim(q), '\', '\\'), '%', '\%'), '_', '\_') || '%'
   limit 300 $$;
grant execute on function public.archivio_cerca_testo(text) to authenticated;

-- Controlli di coerenza: ogni riga conta quante cose guardare e su quante; la pagina rimanda alla scheda giusta.
create or replace view public.controlli_coerenza with (security_invoker = true) as
select * from (
  select 'mutui_quietanze' as codice, 'Mutui' as area, 'Quietanze che non quadrano (capitale + interessi + spese diverso dal totale)' as controllo,
         count(*) filter (where quadra is false) as da_guardare, count(*) as totale, 'mutui' as pannello, 10 as ordine,
         'Ogni quietanza di rata è riletta: capitale più interessi più spese deve dare il totale addebitato.' as spiegazione from public.mutui_pagamenti
  union all select 'mutui_rate_banca', 'Mutui', 'Rate scadute senza addebito in banca', coalesce(sum(rate_scadute_senza_addebito),0), coalesce(sum(rate_nel_piano),0), 'mutui', 11,
         'Per ogni rata del piano già scaduta si cerca l''addebito «MUTUO N.1788 … RATA …» nell''estratto conto.' from public.mutui_elenco
  union all select 'bilanci_depositati', 'Bilancio', 'Bilanci depositati dove attivo e passivo non quadrano', count(*) filter (where quadra is false), count(*), 'bilancio', 20,
         'Ogni bilancio depositato letto: totale attivo uguale a totale passivo.' from public.bilanci_depositati_elenco
  union all select 'dilazioni_inps', 'INPS', 'Rate di dilazioni accolte scadute senza F24 trovato', count(*) filter (where r.pagata_il is null and r.scadenza < current_date), count(*), 'inps', 30,
         'Non vuol dire non pagata: vuol dire che nessun F24 letto ha pagato quella rata.' from public.inps_dilazioni_rate_stato r join public.inps_dilazioni_elenco e using (protocollo) where e.esito = 'accolta'
  union all select 'pagopa_non_eseguiti', 'PagoPA', 'Pagamenti PagoPA non eseguiti (azienda)', count(*) filter (where esito ilike '%non eseguito%'), count(*), 'pagopa', 40,
         'Ricevute in cui la banca scrive che il pagamento non è stato eseguito.' from public.pagopa_pagamenti_elenco where not personale
  union all select 'verbali_senza_pagamento', 'Verbali', 'Verbali con nessun pagamento trovato', count(*) filter (where esito = 'nessun pagamento trovato'), count(*), 'verbali', 50,
         'Non vuol dire non pagato: vuol dire che nell''archivio non c''è una ricevuta o un movimento collegato.' from public.verbali_elenco
  union all select 'verbali_differenza', 'Verbali', 'Pagamenti ridotti: resta una differenza da pagare', count(*) filter (where esito ilike 'ritardo con importo ridotto%'), count(*), 'verbali', 51,
         'Pagato un importo ridotto ma oltre il termine: la differenza è nella scheda.' from public.verbali_elenco
  union all select '770_senza_f24', 'Modello 770', 'Versamenti senza F24 trovato o non versati', count(*) filter (where esito in ('F24 non trovato','non versato')), count(*), '770', 60,
         'Righe del 770 senza un F24 letto che le paghi.' from public.controllo_770
  union all select '770_ritardo', 'Modello 770', 'Versamenti in ritardo senza ravvedimento', count(*) filter (where esito = 'in ritardo senza ravvedimento'), count(*), '770', 61,
         'Pagati dopo la scadenza e senza ravvedimento letto.' from public.controllo_770
  union all select 'fatture_banca', 'Fatture', 'Fatture da collegare alla banca o da decidere', count(*) filter (where stato in ('banca_da_collegare','misto_da_decidere','pagata_in_parte')), count(*), 'collegare', 70,
         'Fatture con metodo di pagamento dichiarato in banca ma senza movimento collegato, o pagate solo in parte.' from public.fatture_pagamento_controllo
  union all select 'pos_giorni', 'Corrispettivi e POS', 'Giorni da verificare (XML, POS e banca non coincidono)', count(*) filter (where esito = 'da_verificare'), count(*), 'coerenza', 80,
         'Confronto giorno per giorno tra corrispettivi elettronici, venduto, POS e SumUp.' from public.coerenza_pos_giornaliera
  union all select 'documenti_attesi', 'Documenti attesi', 'Documenti attesi non trovati o da chiedere', count(*) filter (where esito in ('non_trovato','da_chiedere')), count(*), 'riconcdoc', 90,
         'Documenti che dovrebbero esserci (per esempio un estratto o una ricevuta) e non sono nell''archivio.' from public.attese_documentali_elenco
  union all select 'bonifici_senza_banca', 'Bonifici', 'Ricevute di bonifico senza movimento in banca', count(*) filter (where trovato_in_banca is false), count(*), 'bonifici', 100,
         'Ricevute lette per cui non si trova il movimento nell''estratto conto.' from public.bonifici_elenco
  union all select 'leasys_fatture', 'Noleggi', 'Fatture Leasys della targa HB411GV senza pagamento citato', coalesce(sum(n_fatture - n_fatture_citate),0), coalesce(sum(n_fatture),0), 'veicoli', 110,
         'Nessun bonifico indica queste fatture nella causale.' from public.noleggi_riconciliazione_targa where n_fatture > 0
  union all select 'promemoria_aperti', 'Promemoria', 'Domande aperte per il titolare', count(*) filter (where stato = 'aperto'), count(*), null, 120,
         'Le domande sono nella scheda «Domande per il titolare».' from public.promemoria_titolare
) x;

-- richieste da fare (documenti attesi non trovati o da chiedere)
create or replace view public.richieste_documenti with (security_invoker = true) as
select id, famiglia, periodo, attesa, esito, note, n_candidati from public.attese_documentali_elenco where esito in ('non_trovato','da_chiedere');
