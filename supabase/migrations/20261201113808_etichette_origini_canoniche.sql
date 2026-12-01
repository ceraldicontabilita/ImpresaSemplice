create or replace view public.produzioni_origini
with (security_invoker = true)
as
select m.produzione_id, p.lotto_codice, p.data_produzione, p.stato, r.nome as ricetta,
       m.riga_id, f.numero as fattura, f.data as data_fattura,
       coalesce(f.denominazione_fornitore_xml, s.denominazione) as fornitore,
       btrim(regexp_replace(fr.descrizione, '\s+', ' ', 'g')) as descrizione,
       public.lotto_fornitore_con_pdf(fr.lotti_xml, fr.descrizione, fr.lotti_pdf) as lotto_fornitore,
       sum(case when m.tipo = 'storno' then -m.quantita else m.quantita end) as quantita,
       max(m.unita) as unita, f.id as fattura_id,
       a.nome_nostro_id, n.nome as nome_nostro
from public.magazzino_movimenti m
join public.produzioni p on p.id = m.produzione_id
join public.ricette r on r.id = p.ricetta_id
join public.fatture_righe fr on fr.id = m.riga_id
join public.fatture f on f.id = fr.fattura_id
join public.soggetti s on s.id = f.soggetto_id
left join public.articoli_fornitore a
  on a.soggetto_id = f.soggetto_id and a.chiave = public.lotti_chiave(fr.descrizione)
left join public.nomi_nostri n on n.id = a.nome_nostro_id
where m.produzione_id is not null
group by m.produzione_id, p.lotto_codice, p.data_produzione, p.stato, r.nome,
         m.riga_id, f.id, s.denominazione, fr.descrizione, fr.lotti_xml, fr.lotti_pdf,
         a.nome_nostro_id, n.nome;
