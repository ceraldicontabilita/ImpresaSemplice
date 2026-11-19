-- 0425: bonifici con movimento probabile e controlli aggiornati (19/11/2026).
-- Ricevute senza codice MB coincidente: si cerca un movimento dello stesso conto, stesso importo, da 2 giorni prima a 5 dopo (solo come proposta, nessun collegamento scritto).
create or replace view public.bonifici_probabili with (security_invoker = true) as
select b.documento_id, m.id as movimento_id, m.data_contabile, left(m.descrizione, 120) as descrizione,
       count(*) over (partition by b.documento_id) as k,
       (b.controparte is not null and length(split_part(b.controparte, ' ', 1)) >= 4 and m.descrizione ilike '%' || split_part(b.controparte, ' ', 1) || '%') as nome_nella_descrizione
from public.bonifici_elenco b
join public.movimenti_banca m on m.conto_id = (select c.id from public.conti c where right(c.iban, 6) = '005462')
  and m.importo = -b.importo and m.data_contabile between b.data_operazione - 2 and b.data_operazione + 5
where b.trovato_in_banca is false and b.conto = '5462';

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
  union all select 'bonifici_senza_banca', 'Bonifici', 'Ricevute del conto dell''azienda senza movimento in banca (né per codice né per importo e data)', count(*) filter (where b.conto = '5462' and b.trovato_in_banca is false and not exists (select 1 from public.bonifici_probabili p where p.documento_id = b.documento_id)), count(*) filter (where b.conto = '5462'), 'bonifici', 100,
         'Ricevute lette per cui non si trova il movimento nell''estratto conto 5462: il codice MB non c''è e nessun movimento ha lo stesso importo in quei giorni.' from public.bonifici_elenco b
  union all select 'bonifici_probabili', 'Bonifici', 'Ricevute con un solo movimento probabile (stesso importo, giorni vicini): da confermare', count(*) filter (where p.k = 1), count(distinct p.documento_id), 'bonifici', 101,
         'Il codice MB non coincide, ma c''è un solo movimento con lo stesso importo entro pochi giorni. Va confermato guardando il nome nella descrizione del movimento.' from public.bonifici_probabili p
  union all select 'bonifici_altri_conti', 'Bonifici', 'Ricevute di altri conti (personali o senza conto letto) senza estratto caricato', count(*) filter (where b.conto is distinct from '5462' and b.trovato_in_banca is false), count(*) filter (where b.conto is distinct from '5462'), 'bonifici', 102,
         'Gli estratti di questi conti non sono nel database: non si può cercare il movimento.' from public.bonifici_elenco b
  union all select 'leasys_fatture', 'Noleggi', 'Fatture Leasys della targa HB411GV senza pagamento citato', coalesce(sum(n_fatture - n_fatture_citate),0), coalesce(sum(n_fatture),0), 'veicoli', 110,
         'Nessun bonifico indica queste fatture nella causale.' from public.noleggi_riconciliazione_targa where n_fatture > 0
  union all select 'promemoria_aperti', 'Promemoria', 'Domande aperte per il titolare', count(*) filter (where stato = 'aperto'), count(*), null, 120,
         'Le domande sono nella scheda «Domande per il titolare».' from public.promemoria_titolare
) x;
