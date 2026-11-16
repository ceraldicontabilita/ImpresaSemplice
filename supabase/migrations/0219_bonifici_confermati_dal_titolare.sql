-- 0219: risposte del titolare del 16/11/2026 sui bonifici dell'8 agosto 2023 e del 5 giugno 2025.
-- 1) Le due distinte «beneficiari vari» dell'8 agosto 2023 sono assegnate: 1.350,00 a Dias, 1.450,00 a Moscato.
--    (Il 9 agosto 2023 ci sono altri due bonifici degli stessi importi agli stessi dipendenti, già nel partitario: sono pagamenti distinti in banca.)
-- 2) Confermati: bonifico BNL dell'8 agosto 2023 a Vespa (è di Vespa) e distinta del 5 giugno 2025 da 2.469,00 (Parisi 1.215,00 + Moscato 1.254,00).
-- Solo insert e update.

insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, movimento_id, nota, escluso)
select v.dipendente, v.data, 'acconto', v.riferimento, v.importo, v.movimento_id, v.nota, false
from (values
  ('DIAS MAHATHELGE KRIS', date '2023-08-08', 'bonifico 08/08/2023 MB0B43058435', 1350.00::numeric, 3661::bigint, '[0219] distinta «beneficiari vari» di 1.350,00 dell''8/8/2023 (codice MB0B43058435): assegnata a Dias dal titolare il 16/11/2026. Nessun nome in estratto conto, ricevute e Gmail.'),
  ('MOSCATO EMANUELE', date '2023-08-08', 'bonifico 08/08/2023 MB0B43058010', 1450.00::numeric, 3663::bigint, '[0219] distinta «beneficiari vari» di 1.450,00 dell''8/8/2023 (codice MB0B43058010): assegnata a Moscato dal titolare il 16/11/2026. Nessun nome in estratto conto, ricevute e Gmail.')
) v(dipendente, data, riferimento, importo, movimento_id, nota)
where not exists (select 1 from public.partitario_stipendi p where p.movimento_id = v.movimento_id);

insert into public.pagamenti_riferimenti (partitario_id, dipendente, data, importo, movimento_id, codice_banca, documento_id, causale, fonti, certezza, nota)
select p.id, p.dipendente, p.data, p.importo, p.movimento_id,
  (select min(x.mb) from public.movimenti_banca_mb x where x.movimento_id = p.movimento_id),
  (select r.documento_id from public.ricevute_bonifico_mb r join public.movimenti_banca_mb x on x.mb = r.mb where x.movimento_id = p.movimento_id order by r.documento_id limit 1),
  'ADDEBITO RIEPILOGATIVO PER BONIFICI EMESSI (distinta «beneficiari vari»)',
  'estratto conto + ricevuta per ordinante + indicazione del titolare del 16/11/2026', 'certo',
  'beneficiario indicato dal titolare il 16/11/2026: il nome non risulta in estratto conto, ricevute né Gmail'
from public.partitario_stipendi p
where p.movimento_id in (3661, 3663)
on conflict (partitario_id) do nothing;

update public.pagamenti_riferimenti
set certezza = 'certo', nota = concat_ws(' | ', nullif(nota, ''), '[0219] confermato dal titolare il 16/11/2026')
where certezza = 'da confermare';

update public.partitario_stipendi
set nota = concat_ws(' | ', nullif(nota, ''), '[0219] confermato dal titolare il 16/11/2026')
where id in (select partitario_id from public.pagamenti_riferimenti where nota like '%[0219] confermato dal titolare%')
  and coalesce(nota, '') not like '%[0219] confermato%';

update public.promemoria_titolare set stato = 'chiuso'
where stato = 'aperto' and argomento in (
  'Stipendi: due bonifici dell''8 agosto 2023 senza nome',
  'Stipendi: bonifico BNL dell''8 agosto 2023 a Vespa con causale Moscato',
  'Stipendi: distinta del 5 giugno 2025 di 2.469,00');
