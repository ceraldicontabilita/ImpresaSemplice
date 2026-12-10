-- Viste per la pagina "Partita doppia": ogni riga porta con sé la fattura che la spiega.
create or replace view public.scritture_righe_elenco as
select r.id, r.scrittura_id, r.conto, c.descrizione conto_descrizione, r.dare, r.avere,
  s.data, s.causale, s.origine, s.origine_chiave, s.descrizione,
  case s.origine
    when 'fattura' then s.origine_chiave::uuid
    when 'prima_nota' then (select pn.fattura_id from public.prima_nota pn where pn.id::text = s.origine_chiave)
    when 'banca_collegamento' then (select b.fattura_id from public.banca_collegamenti b where b.id::text = s.origine_chiave)
  end fattura_id
from public.scritture_righe r
join public.scritture s on s.id = r.scrittura_id and s.annullata_il is null
join public.piano_conti c on c.codice = r.conto
where public.ammesso();
grant select on public.scritture_righe_elenco to authenticated;

create or replace view public.partita_doppia_debiti as
select f.id fattura_id, f.numero, f.data, f.denominazione_fornitore_xml fornitore, f.tipo_documento,
  d.residuo residuo_scritture,
  g.importo importo_da_pagare,
  c.stato stato_controllo,
  round(d.residuo - coalesce(g.importo,0), 2) differenza
from (select fattura_id, round(sum(avere - dare),2) residuo from public.scritture_righe_elenco where conto = '200.01' and fattura_id is not null group by 1) d
join public.fatture f on f.id = d.fattura_id
left join public.fatture_da_pagare g on g.id = f.id
left join public.fatture_pagamento_controllo c on c.id = f.id
where public.ammesso() and (abs(d.residuo) > 0.005 or g.id is not null);
grant select on public.partita_doppia_debiti to authenticated;
