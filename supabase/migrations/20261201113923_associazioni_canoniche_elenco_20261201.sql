-- Referenze confermate dal titolare il 01/12/2026, riscontrate su fatture dal 2026.
-- Uova fresche converge nel canonico Uova già usato dalle ricette.
-- Le due grafie in conflitto per Hoplà e i dischi di cioccolato restano in verifica.
with input(piva, chiave, descrizione, nome) as (values
  ('06523851217', 'AGLIO L.CN10G26', 'Aglio L.CN10G26', 'Aglio'),
  ('00986800613', 'MANDOR.DRINK LT.1 VALSOIA', 'MANDOR.DRINK LT.1 VALSOIA', null),
  ('00986800613', 'BURRO G. 8 PORZIO. SORE', 'BURRO  G.  8 PORZIO. SORE', null),
  ('02644480994', 'AQV CMBLL MINI SUGARED 22G 2.64KG', 'AQV CMBLL MINI SUGARED 22G 2.64KG', 'Ciambella mini zuccherata 22 g'),
  ('04518411212', 'SURROGATO CIOCCOLATO AVORIO', 'SURROGATO CIOCCOLATO AVORIO', 'Cioccolato bianco 31,4%'),
  ('06356400637', 'PARMAREGGIO SNACK GR.100', 'PARMAREGGIO SNACK GR.100', 'formaggio parmiggiano'),
  ('04352551214', 'IRCA PEPITA CIOCCOLATO NF 1100 CF 5 KG (CT 2CF)', 'IRCA PEPITA CIOCCOLATO NF 1100 CF 5 KG (CT 2CF)', 'Gocce di cioccolato'),
  ('01637290634', 'CREMA CUCINA E PIZZA UNÌ ML500X20', 'CREMA CUCINA E PIZZA UNÌ ML500X20', 'panna cunina'),
  ('04352551214', 'PREGEL PANNACREMA CIOCCOLATO CF 1,1 KG (CT 6CF)', 'PREGEL PANNACREMA CIOCCOLATO CF 1,1 KG (CT 6CF)', 'Pannacrema cioccolato'),
  ('02827030962', 'L25 OLIO GIRASOLE ARO PF 200', 'L25 OLIO GIRASOLE ARO PF 200', 'olio semi girasole'),
  ('01637290634', 'STRUTTO RAFFINATO UNÌGRÀ KG.25', 'STRUTTO RAFFINATO UNÌGRÀ KG.25', 'Strutto'),
  ('06119081211', 'UOVA MEDIE X6 ALLEVATO A TERRA', 'UOVA MEDIE X6 ALLEVATO A TERRA', 'Uova'),
  ('05157530634', 'CAT.A UOVA FRESCHE COD. 3 - L', 'CAT.A UOVA FRESCHE COD. 3 - L', 'Uova'),
  ('01992440618', 'EUROVO UOVA SFUSE L IN GUSCIO IN CASSA DA PZ 180 (0102)', 'EUROVO UOVA SFUSE L IN GUSCIO IN CASSA DA PZ 180 (0102)', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 26.09.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT  004 CE 001 L, 26.09.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 007 BR 069 L, 05.10.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT  007 BR 069 L, 05.10.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 02.11.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 02.11.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 04.10', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 04.10', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 04.10.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 04.10.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 08.11.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 08.11.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 09.10.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 09.10.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 15.10.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 15.10.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 18.11.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 18.11.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 20.11.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 20.11.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 20.11.206', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 20.11.206', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 21.09.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 21.09.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 23.11.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 23.11.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 25.11.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 25.11.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 26.10.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 004 CE 001 L, 26.10.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 007 BR 069 L, 09.11.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 007 BR 069 L, 09.11.2026', 'Uova'),
  ('07832841212', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 007 BR 069 L, 28.09.2026', 'UOVA CAT.PESO L DA 180 UOVA SFUSE COD AZ 3 IT 007 BR 069 L, 28.09.2026', 'Uova')
), corrispondenze as (
  select a.id, a.soggetto_id, a.chiave, i.descrizione, i.nome, n.id as nome_id
  from input i
  join public.soggetti s on s.paese = 'IT' and regexp_replace(s.partita_iva, '^IT', '', 'i') = i.piva
  join public.articoli_fornitore a on a.soggetto_id = s.id and a.chiave = i.chiave
  join public.lotti_fornitori lf on lf.soggetto_id = s.id and lf.stato = 'merce'
  left join public.nomi_nostri n on lower(btrim(n.nome)) = lower(btrim(i.nome))
  where a.ultima_data >= date '2026-01-01' and (i.nome is null or n.id is not null)
), decisioni as (
  insert into public.lotti_decisioni_import
    (soggetto_id, chiave, descrizione_xml, nome_nostro_id, fonte, registrata_il, attiva)
  select soggetto_id, chiave, descrizione, nome_id, 'Elenco del titolare del 01/12/2026', now(), true
  from corrispondenze
  on conflict (soggetto_id, chiave) do update
    set descrizione_xml = excluded.descrizione_xml, nome_nostro_id = excluded.nome_nostro_id,
        fonte = excluded.fonte, registrata_il = excluded.registrata_il, attiva = true
    where lotti_decisioni_import.nome_nostro_id is distinct from excluded.nome_nostro_id
       or not lotti_decisioni_import.attiva
)
update public.articoli_fornitore a
set nome_nostro_id = c.nome_id, stato = case when c.nome_id is null then 'escluso' else 'associato' end,
    deciso_il = now(), deciso_da = 'Elenco del titolare del 01/12/2026'
from corrispondenze c
where a.id = c.id and (
  a.nome_nostro_id is distinct from c.nome_id
  or a.stato is distinct from case when c.nome_id is null then 'escluso' else 'associato' end
);
