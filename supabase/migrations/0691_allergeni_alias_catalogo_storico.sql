-- Dodici ID del catalogo ingredienti V23 identificano cinque vecchi nomi attraverso la matrice V30.
-- La riga di fattura, il fornitore e il canonico devono coincidere con l'ultimo elenco AMMETTI.
with f(nome,iva,descr,canonico,riga,prove) as (values
('Cioccolato fondente 58% bianco 31,4%', 'IT04352551214', 'IRCA RENO CONCERTO BIANCO 31,4% CF 5 KG (CT 2CF)', 'Cioccolato bianco 31,4%', 251, '[{"stato_fonte":"Composizione parziale","descrizione":"IRCA RENO CONCERTO BIANCO 31,4% CF 5 KG (CT 2CF)","fonte":"IRCA · Reno Concerto cioccolato bianco 31,4%","riga_matrice":251,"presenti":[],"tracce":[],"da_verificare":["latte"],"url":"https://www.ircagroup.com/it/pdf/product/72529"}]'::jsonb),
('Cioccolato fondente 58% bianco 31,4%', 'IT04352551214', 'IRCA SURROGATO NOBEL AVORIO CF 5 KG (CT 2CF)', 'Cioccolato bianco 31,4%', 252, '[{"stato_fonte":"Variante da confermare","descrizione":"IRCA SURROGATO NOBEL AVORIO CF 5 KG (CT 2CF)","fonte":"www.dolcimomentidesign.it · Copertura di surrogato NOBEL IRCA","riga_matrice":252,"presenti":[],"tracce":[],"da_verificare":["soia","latte"],"url":"https://www.dolcimomentidesign.it/cioccolato/15513-copertura-di-surrogato-nobel-irca.html"}]'::jsonb),
('Gocce di Cioccolato fondente 58%', 'IT04352551214', 'IRCA PEPITA CIOCCOLATO NF 1100 CF 5 KG (CT 2CF)', 'Gocce di cioccolato', 273, '[{"stato_fonte":"Documento aziendale","descrizione":"IRCA PEPITA CIOCCOLATO NF 1100 CF 5 KG (CT 2CF)","fonte":"Scheda_prodotto_IRCA476_20260917130909.pdf","riga_matrice":273,"presenti":["soia"],"tracce":["latte"],"da_verificare":[],"url":"https://drive.google.com/file/d/1BICRJoWStwotL80qIHhqUaSsJ6jxgiTX/view?usp=drivesdk"}]'::jsonb),
('Pannacrema Cioccolato fondente 58%', 'IT04352551214', 'PREGEL PANNACREMA CIOCCOLATO CF 1,1 KG (CT 6CF)', 'Pannacrema cioccolato', 285, '[]'::jsonb),
('Scagliette di Cioccolato fondente 58% fondente', 'IT04352551214', 'IRCA SCAGLIETTA PURO FONDENTE CF 1 KG (CT 20CF)', 'Scagliette di cioccolato fondente', 291, '[{"stato_fonte":"Documento aziendale","descrizione":"IRCA SCAGLIETTA PURO FONDENTE CF 1 KG (CT 20CF)","fonte":"Scheda_prodotto_IRCA416_20260917131119.pdf","riga_matrice":291,"presenti":["soia"],"tracce":["latte"],"da_verificare":[],"url":"https://drive.google.com/file/d/1gTW9dOI5V5TZCXGdCe9GrjD1oIYrW5Q-/view?usp=drivesdk"}]'::jsonb),
('Cioccolato fondente 58% bianco 31,4%', 'IT04518411212', 'SURROGATO CIOCCOLATO AVORIO', 'Cioccolato bianco 31,4%', 334, '[]'::jsonb),
('Crema Cioccolato fondente 58% bianco', 'IT04518411212', 'IFS-RIO BLANC Kg13', 'Crema cioccolato bianco', 335, '[]'::jsonb),
('Gocce di Cioccolato fondente 58%', 'IT04518411212', 'GOCCE DI CIOCCOLATA', 'Gocce di cioccolato', 345, '[]'::jsonb),
('Scagliette di Cioccolato fondente 58% fondente', 'IT04518411212', 'SCAGLIETTA FONDENTE x 1kg', 'Scagliette di cioccolato fondente', 361, '[]'::jsonb),
('Cioccolato fondente 58% bianco 31,4%', 'IT01992440618', 'SURROGATO VITORIA DISCHI FONDENTE DA KG 5 (DS00EA)', 'Cioccolato bianco 31,4%', 379, '[{"stato_fonte":"Etichetta pubblicata","descrizione":"SURROGATO VITORIA DISCHI FONDENTE DA KG 5 (DS00EA)","fonte":"masterfood.shop · Copertura Fondente linea Vitòria dischi surrogato GLF","riga_matrice":379,"presenti":[],"tracce":["latte","frutta_guscio"],"da_verificare":[],"url":"https://masterfood.shop/prodotto/copertura-fondente-linea-vitoria-dischi-surrogato-kg5-glf/"}]'::jsonb),
('Gocce di Cioccolato fondente 58%', 'IT01992440618', '*GOCCINE MIGNON DI SURROGATO FONDENTE 1000/HG DA KG 12', 'Gocce di cioccolato', 391, '[{"stato_fonte":"Variante da confermare","descrizione":"*GOCCINE MIGNON DI SURROGATO FONDENTE 1000/HG DA KG 12","fonte":"nutkao_080.pdf","riga_matrice":391,"presenti":[],"tracce":[],"da_verificare":["soia"]}]'::jsonb),
('Scagliette di Cioccolato fondente 58% fondente', 'IT01992440618', 'SCAGLIETTA DI SURROGATO FONDENTE RIO DA KG 2 (DS00AG)', 'Scagliette di cioccolato fondente', 407, '[{"stato_fonte":"Documento aziendale","descrizione":"SCAGLIETTA DI SURROGATO FONDENTE RIO DA KG 2 (DS00AG)","fonte":"glf_021.pdf","riga_matrice":407,"presenti":["soia"],"tracce":["latte","frutta_guscio"],"da_verificare":[]}]'::jsonb)
), legami as (
 select f.*, d.nome_nostro_id id,n.nome attuale,s.denominazione fornitore
 from f join public.soggetti s on s.paese=left(f.iva,2) and s.partita_iva=substr(f.iva,3)
 join public.lotti_decisioni_import d on d.soggetto_id=s.id and d.chiave=public.lotti_chiave(f.descr) and d.attiva
 join public.nomi_nostri n on n.id=d.nome_nostro_id and lower(trim(n.nome))=lower(trim(f.canonico))
), mappa as (
 select nome,min(id::text)::uuid id, array_agg(riga order by riga) righe
 from legami group by nome having count(distinct id)=1 and count(*)=(select count(*) from f where f.nome=legami.nome)
), documenti as (
 select l.nome,jsonb_agg(e.ref||jsonb_build_object('fornitore',l.fornitore,'foglio','Matrice 14 allergeni') order by l.riga) refs
 from legami l cross join lateral jsonb_array_elements(l.prove) e(ref) group by l.nome
)
update public.lotti_dichiarazioni_allergeni a set nome_nostro_id=m.id,metodo='identificativi V23 e referenze approvate',
 fonte=a.fonte||' · Catalogo ingredienti V23 → Matrice V30, righe '||array_to_string(m.righe,', '),
 referenze=coalesce(d.refs,'[]'),
 presenti=array(select distinct c from jsonb_array_elements(d.refs) x cross join lateral jsonb_array_elements_text(x->'presenti') c order by c),
 tracce=array(select distinct c from jsonb_array_elements(d.refs) x cross join lateral jsonb_array_elements_text(x->'tracce') c order by c),
 da_verificare=array(select distinct c from jsonb_array_elements(d.refs) x cross join lateral jsonb_array_elements_text(x->'da_verificare') c order by c)
from mappa m left join documenti d using(nome) where a.nome_file=m.nome and a.nome_nostro_id is null;
do $controllo$ begin
 if (select count(*) from public.lotti_dichiarazioni_allergeni where metodo='identificativi V23 e referenze approvate')<>5 then raise exception 'Vecchi nomi non risolti'; end if;
end $controllo$;
