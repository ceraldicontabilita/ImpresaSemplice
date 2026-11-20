-- 0475: bonifici dal conto SumUp, scrittura dopo le 5 risposte del titolare (20/11/2026). Prova fatta prima (righe attese 2, 2, 4, 1, 25, 10, 4: tutte coincise).
-- Risposte: 1) Pocci 06/11 comprende il fine rapporto; 2) i 3 bonifici da 1.500 € con causale «Rimborso finanziamento infruttifero» vanno tra i finanziamenti dei soci;
-- 3) anche Valerio 01/09 (senza causale) è rimborso finanziamento; 4) Vandemoortele 995,95: agganciare solo le 3 fatture citate; 5) pagamenti legali in Prima nota (spese legali).
-- Nessun drop, nessuna cancellazione: i 4 pagamenti dei soci sono esclusi dal partitario con il motivo (come nella 0196).
-- A) Soci: i 4 bonifici SumUp da 1.500 € (Valerio 01/09 e 30/09, Vincenzo 02/09 e 30/09) sono rimborsi di finanziamento (risposta del titolare, 20/11/2026)
insert into public.finanziamenti_soci (socio, direzione, data, importo, riferimento, movimento_id, fonte, nota)
select v.socio, 'rimborso_a_socio', v.data, 1500.00, v.rif, null, 'ricevuta SumUp (risposta del titolare 20/11/2026)', 'bonifico dal conto SumUp, non negli estratti della banca'
from (values ('CERALDI VALERIO', date '2026-09-01', 'ricevuta SumUp 01/09/2026 rimborso finanziamento (senza causale sulla ricevuta)'),
             ('CERALDI VALERIO', date '2026-09-30', 'ricevuta SumUp 30/09/2026 rimborso finanziamento infruttifero')) v(socio, data, rif)
where not exists (select 1 from public.finanziamenti_soci f where f.socio = v.socio and f.data = v.data and f.importo = 1500.00 and f.direzione = 'rimborso_a_socio');

insert into public.movimenti_soci (socio, categoria, data, periodo, causale, importo, movimento_id, fonte, nota)
select v.socio, 'rimborso_finanziamento', v.data, v.periodo, v.causale, 1500.00, null, 'ricevuta SumUp (risposta del titolare 20/11/2026)', 'bonifico dal conto SumUp'
from (values ('CERALDI VALERIO', date '2026-09-01', 'settembre 2026', 'rimborso finanziamento'),
             ('CERALDI VALERIO', date '2026-09-30', 'settembre 2026', 'rimborso finanziamento infruttifero')) v(socio, data, periodo, causale)
where not exists (select 1 from public.movimenti_soci m where m.socio = v.socio and m.data = v.data and m.importo = 1500.00 and m.categoria = 'rimborso_finanziamento');

-- Vincenzo 02/09 e 30/09 (30/09 = riga del 01/10 già in finanziamenti_soci, un solo pagamento nel conto SumUp) sono già registrati: non si ripetono.
update public.partitario_stipendi
set escluso = true, motivo_esclusione = 'rimborso finanziamento soci (risposta del titolare 20/11/2026): registrato in finanziamenti_soci, non è stipendio'
where tipo = 'acconto' and not escluso
  and riferimento in ('bonifico 01/09/2026 SumUp C9ZWBZKWYY', 'bonifico 30/09/2026 SumUp C9MVWPW6M7', 'bonifico 02/09/2026 SumUp C9K4XRJMEW', 'bonifico 30/09/2026 SumUp C9ZWEZE33Y');

-- B) Pocci 06/11: il bonifico comprende il fine rapporto (risposta del titolare)
update public.partitario_stipendi
set nota = nota || ' | Il titolare (20/11/2026): il bonifico comprende il fine rapporto, per questo supera di 1.071,00 € il netto del cedolino (2.991,76 €); cedolino di fine rapporto non ancora letto.'
where riferimento = 'bonifico 06/11/2026 SumUp COZXPEJQL2' and nota not like '%comprende il fine rapporto%';

-- C) Ricevuta SumUp agganciata a ogni pagamento già nel partitario (stessa data, stesso importo, stesso nome)
update public.pagamenti_riferimenti r
set documento_id = x.doc
from (
  select r2.id rid, (array_agg(distinct s.documento_id))[1] doc
  from public.pagamenti_riferimenti r2
  join public.movimenti_sumup m on r2.riferimento = 'SumUp ' || m.codice
  join public.sumup_bonifici_inviati s on s.data_pagamento = m.data and s.importo = -m.importo
       and lower(s.beneficiario) = lower(regexp_replace(m.riferimento, '\s+IT[0-9A-Z]{20,}.*$', ''))
  where r2.documento_id is null
  group by r2.id
) x
where r.id = x.rid and r.documento_id is null;

-- D) Fornitori: ricevuta SumUp come prova sulle righe di Prima nota già «dichiarato»
update public.prima_nota pn
set riferimento = 'ricevuta SumUp ' || left(s.riferimento_esterno, 12),
    nota = concat_ws(' | ', pn.nota, 'bonifico dal conto SumUp del ' || to_char(s.data_pagamento, 'DD/MM/YYYY') || ' di ' || s.importo || ' € (' || left(s.causale, 70) || ')')
from (values (459, '4cc5326b-9093-47ed-86f4-457f4b69439b'::uuid), (563, '4cc5326b-9093-47ed-86f4-457f4b69439b'::uuid), (582, '4cc5326b-9093-47ed-86f4-457f4b69439b'::uuid),
             (667, 'bfb61399-898d-481c-be45-d33f55ea9ecf'::uuid), (766, '7096fb76-673a-4f09-9926-f3fc85f7fc09'::uuid), (767, 'f4a03a7b-dc9b-4cd1-871d-82aa2fb26745'::uuid),
             (124, '7f02d797-a3df-4e97-88f9-34b870ca185b'::uuid), (278, '7f02d797-a3df-4e97-88f9-34b870ca185b'::uuid), (637, '7f02d797-a3df-4e97-88f9-34b870ca185b'::uuid),
             (990, '86dd5724-f382-4c85-9883-84b8107d7d16'::uuid)) v(pn_id, doc)
join public.sumup_bonifici_inviati s on s.documento_id = v.doc
where pn.id = v.pn_id and pn.registro = 'sumup' and pn.riferimento is null and pn.annullato_il is null;

-- E) Pagamenti legali: Prima nota, spese legali e transazioni (risposta del titolare, 20/11/2026)
insert into public.prima_nota (registro, data, importo, fattura_id, movimento_id, riferimento, metodo, esito, nota, fonte, categoria)
select 'sumup', s.data_pagamento, -s.importo, null, null, 'ricevuta SumUp ' || left(s.riferimento_esterno, 12), 'bonifico', 'dichiarato',
       s.beneficiario || ': ' || s.causale, 'ricevuta SumUp, decisione del titolare 20/11/2026', 'spese legali e transazioni'
from (select distinct on (data_pagamento, importo, beneficiario) * from public.sumup_bonifici_inviati
       where (importo, beneficiario) in ((625.00, 'Comune di Napoli'), (2328.26, 'MM S.p.a.'), (2659.37, 'SUDMETRO SOC. CONS. A R.L.'), (3208.25, 'GENERALI ITALIA SPA'))
       order by data_pagamento, importo, beneficiario, documento_id) s
where not exists (select 1 from public.prima_nota p where p.registro = 'sumup' and p.categoria = 'spese legali e transazioni' and p.data = s.data_pagamento and p.importo = -s.importo and p.annullato_il is null);

-- F) Promemoria: chiuso quello della prova, aperti i punti che restano
update public.promemoria_titolare
set stato = 'chiuso', dettaglio = dettaglio || E'\n\nCHIUSO il 20/11/2026: il titolare ha risposto alle domande (Pocci = fine rapporto; 4 bonifici ai soci = rimborso finanziamento; Vandemoortele 995,95 = agganciare le 3 fatture citate; pagamenti legali = Prima nota spese legali). Scritto con la migrazione 0475.'
where argomento like 'Bonifici dal conto SumUp: prova fatta%' and stato = 'aperto';

insert into public.promemoria_titolare (da_riproporre_il, argomento, dettaglio, stato)
select '2026-11-27', 'Bonifici SumUp: restano 4 punti da chiarire (20/11/2026)',
$t$Dopo le tue risposte ho scritto i bonifici SumUp (migrazione 0475). Restano 4 punti:
1) Vincenzo 26/10 (1.500 €) è nel partitario come acconto stipendio E in finanziamenti_soci come rimborso: è contato due volte. Sono rimborso finanziamento? Stesse domande per i bonifici da 1.500 € del 01/11 (Vincenzo e Valerio): non hanno ricevuta nelle 39 e sono ancora acconto stipendio.
2) Iazzetta 11/09: la causale dice «paga ottobre 2026» ma l'importo (1.379 €) è quello di agosto. Va lasciato su agosto?
3) Pocci: il bonifico del 06/11 comprende il fine rapporto, ma il cedolino di fine rapporto non è nel database. Va messo in 00 DA LEGGERE (o inviato) per chiudere i conti con lui.
4) Vandemoortele: il bonifico di 995,95 € del 06/08 resta con 455,68 € non spiegati se si contano solo le 3 fatture citate (540,27 €). Nota: nella Prima nota ci sono già 396,97 € della fattura 8528020169 dello stesso giorno, e alla fattura 8528021612 mancano 58,71 €: 396,97 + 58,71 = 455,68. Se è così, il bonifico paga anche quelle due. Non l'ho scritto: aspetto un tuo sì.$t$,
'aperto'
where not exists (select 1 from public.promemoria_titolare where argomento like 'Bonifici SumUp: restano 4 punti da chiarire%');
