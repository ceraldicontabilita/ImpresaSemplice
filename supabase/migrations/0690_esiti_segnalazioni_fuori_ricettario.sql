-- Conserva le decisioni del catalogo quando un nome del file allergeni coincide
-- con la descrizione XML di una referenza esclusa o della precedente lista superata.
with esiti as (
 select f.nome_file,case
  when bool_and(d.attiva and d.nome_nostro_id is null) then 'referenza esclusa dai lotti'
  when bool_and(not d.attiva) then 'assente dall’ultimo elenco ammessi'
 end stato
 from public.lotti_dichiarazioni_allergeni f join public.lotti_decisioni_import d on d.chiave=public.lotti_chiave(f.nome_file)
 where f.nome_nostro_id is null and f.metodo='da abbinare' group by f.nome_file
)
update public.lotti_dichiarazioni_allergeni f set metodo=e.stato from esiti e
 where e.nome_file=f.nome_file and e.stato is not null;
