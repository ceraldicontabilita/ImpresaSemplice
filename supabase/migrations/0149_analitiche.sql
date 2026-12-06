-- Ripristinata dal database il 06/12/2026: il file conteneva solo il riassunto, qui sotto c'è il SQL applicato.
-- Applicata il 13/11/2026: viste analitiche_mesi (vendite nette dai corrispettivi e acquisti di merce per mese),
-- analitiche_prezzi (variazione primo→ultimo prezzo degli articoli comprati almeno 2 volte in 12 mesi con la stessa unità; 644 articoli, variazione media 14%),
-- analitiche_articoli (spesa 12 mesi per articolo e fornitore). Pagina: Bilancio › Analitiche.
-- Spreco e ricette più vendute NON hanno dato: nessuno smaltimento registrato, nessuna vendita per ricetta (menu_ordini vuoto).
-- ── SQL applicato (da supabase_migrations.schema_migrations, versione 20261113080740) ──
-- Analitiche (modello: software di analitiche per ristoranti). Solo dati che esistono davvero: corrispettivi (vendite per giorno) e righe di fattura (acquisti).
-- Nessuna vendita per ricetta e nessuno spreco sono registrati oggi: quelle due analisi aspettano il dato (vedi pagina).
create or replace view public.analitiche_mesi with (security_invoker = true) as
with v as (
  select to_char(data, 'YYYY-MM') as mese, sum(venduto) as venduto, sum(imposta) as imposta, count(distinct data) as giorni
  from public.corrispettivi group by 1),
a as (
  select to_char(f.data, 'YYYY-MM') as mese,
         sum(fr.prezzo_totale) filter (where lf.stato = 'merce') as merce,
         sum(fr.prezzo_totale) as totale
  from public.fatture f join public.fatture_righe fr on fr.fattura_id = f.id
  left join public.lotti_fornitori lf on lf.soggetto_id = f.soggetto_id
  where f.verso = 'ricevuta' and not coalesce(f.nota_credito, false) group by 1)
select coalesce(v.mese, a.mese) as mese, v.venduto, v.venduto - v.imposta as venduto_netto, v.giorni, a.merce, a.totale as acquisti_totali
from v full join a on a.mese = v.mese;
grant select on public.analitiche_mesi to authenticated;
revoke all on public.analitiche_mesi from anon;

create or replace view public.analitiche_prezzi with (security_invoker = true) as
with r as (
  select f.soggetto_id, public.lotti_chiave(fr.descrizione) as chiave, fr.descrizione, f.data, fr.prezzo_unitario as p, fr.unita_misura as u, fr.prezzo_totale
  from public.fatture_righe fr join public.fatture f on f.id = fr.fattura_id
  join public.lotti_fornitori lf on lf.soggetto_id = f.soggetto_id and lf.stato = 'merce'
  where f.verso = 'ricevuta' and not coalesce(f.nota_credito, false) and f.data >= current_date - 365 and fr.prezzo_unitario > 0),
x as (
  select soggetto_id, chiave, (array_agg(descrizione order by data desc))[1] as descrizione, (array_agg(u order by data desc))[1] as unita,
         count(distinct data) as acquisti, (array_agg(p order by data asc))[1] as primo, (array_agg(p order by data desc))[1] as ultimo,
         min(data) as dal, max(data) as al, sum(prezzo_totale) as spesa
  from r group by soggetto_id, chiave
  having count(distinct data) >= 2 and count(distinct coalesce(u, '')) = 1)
select s.denominazione as fornitore, x.descrizione, x.unita, x.acquisti, x.primo, x.ultimo, x.dal, x.al, x.spesa,
       round((x.ultimo - x.primo) / x.primo * 100, 1) as variazione
from x join public.soggetti s on s.id = x.soggetto_id;
grant select on public.analitiche_prezzi to authenticated;
revoke all on public.analitiche_prezzi from anon;

create or replace view public.analitiche_articoli with (security_invoker = true) as
select s.denominazione as fornitore, (array_agg(fr.descrizione order by f.data desc))[1] as descrizione, count(distinct f.data) as acquisti,
       sum(fr.prezzo_totale) as spesa, max(f.data) as ultimo_acquisto
from public.fatture_righe fr join public.fatture f on f.id = fr.fattura_id
join public.lotti_fornitori lf on lf.soggetto_id = f.soggetto_id and lf.stato = 'merce'
join public.soggetti s on s.id = f.soggetto_id
where f.verso = 'ricevuta' and not coalesce(f.nota_credito, false) and f.data >= current_date - 365
group by s.denominazione, public.lotti_chiave(fr.descrizione);
grant select on public.analitiche_articoli to authenticated;
revoke all on public.analitiche_articoli from anon;
