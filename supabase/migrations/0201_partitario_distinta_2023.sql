-- Bonifico "BENEFICIARI VARI DISTINTA" del 05/12/2023 (movimento 12991, 2.000 €) associato a MOSCATO EMANUELE
-- con la notifica Gmail "Info Bonifico" dello stesso giorno (abbinamento univoco).
insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, movimento_id, nota)
select 'MOSCATO EMANUELE', date '2023-12-05', 'acconto', 'bonifico 05/12/2023 (beneficiari vari distinta)', 2000.00, 12991,
 'bonifico in distinta: associato al dipendente con notifica Gmail "Info Bonifico" (nome Moscato Emanuele)'
where not exists (select 1 from public.partitario_stipendi p where p.dipendente = 'MOSCATO EMANUELE' and p.tipo='acconto' and not p.escluso and abs(p.importo-2000) < 0.01 and abs(p.data - date '2023-12-05') <= 3)
on conflict (movimento_id) do nothing;
