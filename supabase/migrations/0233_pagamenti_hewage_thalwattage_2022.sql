-- 0233: 5 bonifici 2022 a dipendenti non presenti nell'Excel (Iriwara Hewage e Thalwattage), trovati negli estratti BPM e nella scheda della commercialista. Storico (prima del 2023 il saldo si calcola dall'Excel).
with src(mov, dip) as (values
 (5337, 'IRIWARA HEWAGE PERCY PALTHA'), (5338, 'IRIWARA HEWAGE PERCY PALTHA'), (5369, 'IRIWARA HEWAGE PERCY PALTHA'), (5425, 'IRIWARA HEWAGE PERCY PALTHA'),
 (7872, 'THALWATTAGE SAJEEWANI')),
ins as (
 insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, movimento_id, nota, escluso, storico)
 select s.dip, m.data_contabile, 'acconto', 'bonifico ' || to_char(m.data_contabile, 'DD/MM/YYYY'), -m.importo, m.id,
   '[0233] Movimento di banca (BPM conto principale) con il nome del dipendente; dipendente non presente nel foglio bonifici dell''Excel; confermato dalla scheda contabile della commercialista 2022 («PAG. STIP.»).', false, true
 from src s join public.movimenti_banca m on m.id = s.mov
 returning id, dipendente, data, importo, movimento_id, riferimento)
insert into public.pagamenti_riferimenti (partitario_id, dipendente, data, importo, movimento_id, codice_banca, causale, fonti, certezza, nota, riferimento)
select i.id, i.dipendente, i.data, i.importo, i.movimento_id,
  (select min(x.mb) from public.movimenti_banca_mb x where x.movimento_id = i.movimento_id),
  'bonifico a favore del dipendente', 'estratto conto BPM; scheda contabile della commercialista', 'certo', '[0233]', i.riferimento
from ins i;
