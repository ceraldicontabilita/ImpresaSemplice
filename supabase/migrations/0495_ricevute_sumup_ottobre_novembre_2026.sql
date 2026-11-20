-- 0495: 21 ricevute di bonifico del conto SumUp (14/10-01/11/2026) arrivate nello zip «Nuova cartella (2)» del titolare (20/11/2026); lette dal contenuto (testo dei PDF).
-- Nessuna era in sumup_bonifici_inviati; tutte coincidono con movimenti_sumup. 13 pagamenti a fornitori (14 righe di Prima nota, Eureka = 3 fatture), 5 giroconti SumUp -> BPM 5462 (49.000,00 in tutto,
-- tutti accreditati in banca), 3 rimborsi finanziamento infruttifero (Vincenzo 26/10, Vincenzo e Valerio 01/11, 1.500,00 ciascuno: la causale conferma la risposta del titolare).
-- Scrive solo il riferimento della ricevuta e una nota sulle righe già esistenti (i PDF non sono nel database: il titolare può metterli in «00 DA LEGGERE»). Nessun drop, nessuna cancellazione.
-- A) Fornitori: ricevuta SumUp come prova sulle righe di Prima nota già «dichiarato» (riferimento ancora vuoto)
update public.prima_nota pn
set riferimento = 'ricevuta SumUp ' || left(v.ref, 12),
    nota = concat_ws(' | ', nullif(pn.nota, ''), 'ricevuta SumUp del ' || to_char(v.d, 'DD/MM/YYYY') || ' di ' || v.imp_ric || ' € (' || v.causale || '), dallo zip del titolare del 20/11/2026')
from (values
  ('622811f1ea334d608062bdb2661c48cd', date '2026-10-15', 267.00, 267.00, 'Europa 23 srl DDT 3441 del 15 ottobre 2026'),
  ('9ce053abc8bf4acaad1707381af93d02', date '2026-10-15', 712.39, 712.39, 'Fattura 8528029225 Vandemoortele'),
  ('d7e5ec413dc6471bb3d27f7d795d0d05', date '2026-10-15', 2440.00, 2440.00, 'Sponsorizzazione Maglie D10S stagione sportiva 2026/2027'),
  ('bcb9fad833194ddc985eb6755a4edb5d', date '2026-10-19', 306.06, 306.06, 'Vandemoortele fattura 8528022537'),
  ('7a5a56edf7544ec19d682e695ee586', date '2026-10-20', 646.72, 1940.16, 'Fatture 76/D, 77/D, 78/D del 20/10/2026 Eureka Onlus'),
  ('67666d5847a648f7b7ec91433f0225ce', date '2026-10-22', 1360.45, 1360.45, 'F.lli Fiorentino fattura 12588/2026'),
  ('a204e5c744fe40dfa102c400061dd411', date '2026-10-22', 391.76, 391.76, 'Fattura 1/10271 Di Vincenzo Group'),
  ('f4a28f70f9e54d848bdb73821ae0c66d', date '2026-10-26', 308.72, 308.72, 'F.lli Fiorentino fattura 12755/2026'),
  ('d9d08203e666455facf5739b5c8045c4', date '2026-10-27', 487.48, 487.48, 'Distilleria F.lli Caffo fattura 12052 del 21/07'),
  ('8b464fecc3f14be99c09ea66144ccf19', date '2026-10-27', 407.00, 407.00, 'Siro fattura 2/3182'),
  ('41f7ed7a43134c1d9490f68adc0d77', date '2026-10-27', 325.00, 325.00, 'Fattura 1/10612 Di Vincenzo Group'),
  ('23693eac4ec9443390c1d437b7b70958', date '2026-10-28', 702.28, 702.28, 'Fattura 8528030612 Vandemoortele'),
  ('00b4b0267e6043c9a68e3ac26f7eed69', date '2026-10-28', 359.78, 359.78, 'Europa 23 fattura 1856 del 27/10')
) as v(ref, d, imp, imp_ric, causale)
where pn.registro = 'sumup' and pn.metodo = 'bonifico' and pn.annullato_il is null and pn.riferimento is null
  and -pn.importo = v.imp and pn.data between v.d - 1 and v.d + 1;

-- B) Soci: la ricevuta conferma «Rimborso finanziamento infruttifero» (26/10 Vincenzo, 01/11 Vincenzo e Valerio)
update public.pagamenti_riferimenti r
set nota = concat_ws(' | ', nullif(r.nota, ''), 'ricevuta SumUp ' || v.ref || ': causale «Rimborso finanziamento infruttifero» (zip del titolare 20/11/2026)')
from (values ('SumUp C9ZXKBL3P2', '7dfe3119c9aa'), ('SumUp COWG5RBQ7P', '8616cca601f9'), ('SumUp C9ZXMQB2LW', 'c4ed18857e95')) as v(rif, ref)
where r.riferimento = v.rif and coalesce(r.nota, '') not like '%causale «Rimborso finanziamento infruttifero» (zip del titolare%';

update public.finanziamenti_soci f
set nota = concat_ws(' | ', nullif(f.nota, ''), 'ricevuta SumUp ' || v.ref || ' (zip del titolare 20/11/2026)')
from (values ('CERALDI VINCENZO', date '2026-10-26', '7dfe3119c9aa'), ('CERALDI VINCENZO', date '2026-11-01', '8616cca601f9'), ('CERALDI VALERIO', date '2026-11-01', 'c4ed18857e95')) as v(socio, d, ref)
where f.socio = v.socio and f.data = v.d and f.importo = 1500.00 and coalesce(f.nota, '') not like '%ricevuta SumUp ' || v.ref || '%';

-- C) PagoPA 144,48 del 20/10/2022 (promemoria 89): la ricevuta c'è (documento 84c83727-3859-4b55-8afc-08624cc23a21, già nel database) e dimostra il pagamento; la banca (conti 5462, 5627, BNL) non mostra un addebito da 144,48
update public.promemoria_titolare
set dettaglio = dettaglio || E'\n\nAGGIORNAMENTO del 20/11/2026 (sera): la ricevuta del pagamento PagoPA di 144,48 c''è, su Drive e nel database (documento 84c83727-3859-4b55-8afc-08624cc23a21): ricevuta AdER del 20/10/2022 ore 13:33, avviso 37120220000276608000, ente creditore INPS, tributi 144,17 + mora 0,31 = 144,48, PSP Intesa Sanpaolo, IUV 80071050096896457, «transazione eseguita». Quindi il pagamento è provato. Resta da chiarire solo da quale conto o carta è stato pagato: negli estratti di ottobre 2022 dei nostri tre conti (BPM 5462, BPM 5627, BNL 3192) non c''è nessun addebito da 144,48.'
where id = 89 and dettaglio not like '%AGGIORNAMENTO del 20/11/2026 (sera): la ricevuta del pagamento PagoPA di 144,48%';
