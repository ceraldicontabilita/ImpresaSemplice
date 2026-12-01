create or replace view public.produzioni_origini with (security_invoker=true) as
select m.produzione_id, p.lotto_codice, p.data_produzione, p.stato, r.nome as ricetta,
       m.riga_id, f.numero as fattura, f.data as data_fattura,
       btrim(replace(btrim(coalesce(f.denominazione_fornitore_xml, s.denominazione)), chr(92)||chr(34), chr(34)), chr(34)) as fornitore,
       btrim(regexp_replace(fr.descrizione, '\s+', ' ', 'g')) as descrizione,
       public.lotto_fornitore_con_pdf(fr.lotti_xml, fr.descrizione, fr.lotti_pdf) as lotto_fornitore,
       sum(case when m.tipo='storno' then -m.quantita else m.quantita end) as quantita,
       max(m.unita) as unita, f.id as fattura_id,
       coalesce((p.web_dati#>>array['originiIngredienti',m.riga_id::text,'id'])::uuid, storico.nome_nostro_id, a.nome_nostro_id) as nome_nostro_id,
       coalesce(p.web_dati#>>array['originiIngredienti',m.riga_id::text,'nome'], n_storico.nome, n.nome) as nome_nostro
from public.magazzino_movimenti m
join public.produzioni p on p.id=m.produzione_id
join public.ricette r on r.id=p.ricetta_id
join public.fatture_righe fr on fr.id=m.riga_id
join public.fatture f on f.id=fr.fattura_id
join public.soggetti s on s.id=f.soggetto_id
left join lateral (
  -- Le registrazioni con anteprima hanno già la chiave del gruppo nel movimento.
  select i.nome_nostro_id
  from public.produzioni_ingredienti i
  where p.web_dati->'originiIngredienti' is null and i.produzione_id=p.id and i.esito='scaricato'
    and md5(p.request_id::text||'/'||i.nome_nostro_id::text||'/'||i.famiglia||'/scaricato')::uuid=m.chiave
  order by i.id
  limit 1
) storico on true
left join public.nomi_nostri n_storico on n_storico.id=storico.nome_nostro_id
left join public.articoli_fornitore a on a.soggetto_id=f.soggetto_id and a.chiave=public.lotti_chiave(fr.descrizione)
left join public.nomi_nostri n on n.id=a.nome_nostro_id
where m.produzione_id is not null
group by m.produzione_id, p.id, r.nome, m.riga_id, f.id, s.denominazione, fr.descrizione, fr.lotti_xml,
         fr.lotti_pdf, storico.nome_nostro_id, n_storico.nome, a.nome_nostro_id, n.nome;
