-- Lotti › Lotti e archivio: per ogni produzione, da quali lotti fornitore (fattura + fornitore + lotto del fornitore) sono arrivati gli ingredienti
-- scaricati. Serve a cercare un lotto, vedere la scadenza e rintracciare chi ha usato un lotto fornitore (richiamo). Gli annullamenti si sottraggono.
create or replace view public.produzioni_origini with (security_invoker = true) as
select m.produzione_id, p.lotto_codice, p.data_produzione, p.stato, r.nome as ricetta, m.riga_id,
       f.numero as fattura, f.data as data_fattura, s.denominazione as fornitore,
       btrim(regexp_replace(fr.descrizione, '\s+', ' ', 'g')) as descrizione,
       public.lotti_codice_fornitore(fr.descrizione) as lotto_fornitore,
       sum(case when m.tipo = 'storno' then -m.quantita else m.quantita end) as quantita, max(m.unita) as unita
from public.magazzino_movimenti m
join public.produzioni p on p.id = m.produzione_id
join public.ricette r on r.id = p.ricetta_id
join public.fatture_righe fr on fr.id = m.riga_id
join public.fatture f on f.id = fr.fattura_id
join public.soggetti s on s.id = f.soggetto_id
where m.produzione_id is not null
group by m.produzione_id, p.lotto_codice, p.data_produzione, p.stato, r.nome, m.riga_id, f.numero, f.data, s.denominazione, fr.descrizione;
revoke all on public.produzioni_origini from anon;
grant select on public.produzioni_origini to authenticated;
