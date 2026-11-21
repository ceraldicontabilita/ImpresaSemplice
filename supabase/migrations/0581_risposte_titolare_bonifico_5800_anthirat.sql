-- 0581: risposte del titolare (21/11/2026).
-- 1) Bonifico di 5.800,00 € del 16/11/2026 (movimento 13446) «a favore di Ceraldi Vincenzo» = stipendio di CERALDI VINCENZO (dichiarato dal titolare).
insert into public.partitario_stipendi (dipendente, data, tipo, riferimento, importo, movimento_id, nota, natura, natura_fonte)
select 'CERALDI VINCENZO', m.data_contabile, 'acconto', 'bonifico ' || to_char(m.data_contabile, 'DD/MM/YYYY'), -m.importo, m.id,
       'associato dal titolare (21/11/2026): stipendio di Vincenzo Ceraldi', 'stipendio', 'dichiarata dal titolare'
from public.movimenti_banca m
where m.id = 13446 and m.importo = -5800.00
  and not exists (select 1 from public.partitario_stipendi p where p.movimento_id = m.id);
update public.promemoria_titolare set stato = 'chiuso'
where argomento like 'Bonifico di 5.800 € del 16/11/2026%' and stato <> 'chiuso';

-- 2) Anthirat Control 003323/26 (170,85 €): pagata in contanti (dichiarato dal titolare; nell'app di Valerio era «bonifico», «da pagare»).
insert into public.fatture_contanti_app (fattura_id, fonte, numero_app, origine_app)
select f.id, 'dichiarato dal titolare, 21/11/2026: pagata in contanti', f.numero, 'dichiarato dal titolare'
from public.fatture f join public.soggetti s on s.id = f.soggetto_id
where s.denominazione ilike 'ANTHIRAT%' and f.numero = '003323/26' and f.verso = 'ricevuta'
on conflict (fattura_id) do nothing;
