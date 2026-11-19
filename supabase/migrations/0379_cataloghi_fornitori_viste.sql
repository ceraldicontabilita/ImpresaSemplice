-- 0379: pagina «Cataloghi fornitori» (19/11/2026, richiesta del titolare: «Sì, parti con cataloghi fornitori e Confronto prezzi»).
-- Già applicato sul database il 19/11/2026; questo file lo conserva. Si può rieseguire. Nessuna parola di cancellazione. Solo letture.
-- Il catalogo di un fornitore è l'elenco degli articoli che compaiono nelle sue fatture (articoli_fornitore), con l'ultimo prezzo pagato (ordini_prezzi_ultimi),
-- il nome nostro associato e, se c'è, il prezzo del listino dello stesso fornitore per lo stesso nome nostro (listini_elenco).
-- Il confronto prezzi tra fornitori esiste già: Ordini › Confronta prezzi (scheda «Comparatore prezzi»).
create or replace view public.cataloghi_fornitori_riepilogo with (security_invoker = true) as
select a.soggetto_id, s.denominazione, lf.stato as stato_fornitore,
       count(*) as articoli,
       count(*) filter (where a.stato = 'associato') as associati,
       count(*) filter (where a.stato = 'da_associare') as da_associare,
       count(*) filter (where a.stato = 'escluso') as esclusi,
       max(a.ultima_data) as ultima_data,
       coalesce(max(l.righe), 0) as righe_listino
  from public.articoli_fornitore a
  join public.soggetti s on s.id = a.soggetto_id
  left join public.lotti_fornitori lf on lf.soggetto_id = a.soggetto_id
  left join (select soggetto_id, count(*) as righe from public.listini_elenco where soggetto_id is not null group by soggetto_id) l on l.soggetto_id = a.soggetto_id
 group by a.soggetto_id, s.denominazione, lf.stato;

create or replace view public.cataloghi_fornitori_articoli with (security_invoker = true) as
select a.id, a.soggetto_id, a.chiave, a.descrizione, a.unita_misura, a.stato, a.nome_nostro_id, n.nome as nome_nostro, a.prima_data, a.ultima_data, a.righe,
       p.prezzo_unitario, p.unita as unita_prezzo, p.data_fattura as data_prezzo, p.fattura, p.prezzo_confronto, p.unita_confronto,
       lr.prezzo as prezzo_listino, lr.unita_ordine as unita_listino, lr.prezzo_base as prezzo_listino_base, lr.unita_base as unita_listino_base, lr.data_listino
  from public.articoli_fornitore a
  left join public.nomi_nostri n on n.id = a.nome_nostro_id
  left join public.ordini_prezzi_ultimi p on p.soggetto_id = a.soggetto_id and p.chiave = a.chiave
  left join lateral (select l.prezzo, l.unita_ordine, l.prezzo_base, l.unita_base, l.data_listino from public.listini_elenco l
                      where l.soggetto_id = a.soggetto_id and a.nome_nostro_id is not null and l.nome_nostro_id = a.nome_nostro_id
                      order by l.data_listino desc nulls last, l.id desc limit 1) lr on true;
